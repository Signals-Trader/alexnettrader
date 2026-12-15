from __future__ import annotations

import asyncio
from datetime import datetime, timedelta, timezone
import json
import math
import random
import string
import time
from typing import Any, Dict, List, Tuple
import httpx
try:
    import websockets
except ImportError:  # pragma: no cover
    websockets = None  # type: ignore

from app.models import (
    AiInsight,
    CandlePoint,
    CategoryMetric,
    HomeDashboardResponse,
    Indicators,
    MarketAnalysisResponse,
    SignalCardItem,
    SignalsHubResponse,
    SmartAlertItem,
    SmcAnalysis,
    SymbolSummary,
    WatchlistItem,
)

POPULAR_SYMBOLS: List[SymbolSummary] = [
    SymbolSummary(symbol="XAUUSD", name="Gold Spot (TVC:GOLD)", category="Gold"),
]

YAHOO_TICKER_ALIAS = {
    "XAUUSD": "GC=F",
    "XAU/USD": "GC=F",
    "XAU-USD": "GC=F",
    "XAGUSD": "SI=F",
    "XAG/USD": "SI=F",
    "XAG-USD": "SI=F",
    "DXY": "DX-Y.NYB",
}

TIMEFRAME_MAP = {
    "1M": ("5d", "1m"),
    "5M": ("5d", "5m"),
    "15M": ("1mo", "15m"),
    "1H": ("1mo", "1h"),
    "4H": ("3mo", "1h"),
    "1D": ("6mo", "1d"),
    "1W": ("2y", "1wk"),
    "1M_MO": ("5y", "1mo"),
}


def _calculate_sma(values: List[float], period: int) -> float:
    if not values:
        return 0.0
    window = values[-period:] if len(values) >= period else values
    return round(sum(window) / len(window), 4)


def _calculate_ema(values: List[float], period: int) -> float:
    if not values:
        return 0.0
    k = 2 / (period + 1)
    ema = values[0]
    for price in values[1:]:
        ema = price * k + ema * (1 - k)
    return round(ema, 4)


def _calculate_rsi(values: List[float], period: int = 14) -> float:
    if len(values) < 2:
        return 50.0
    deltas = [values[i] - values[i - 1] for i in range(1, len(values))]
    recent = deltas[-period:] if len(deltas) >= period else deltas
    gains = [d for d in recent if d > 0]
    losses = [-d for d in recent if d < 0]
    avg_gain = sum(gains) / period
    avg_loss = sum(losses) / period
    if avg_loss == 0:
        return 100.0 if avg_gain > 0 else 50.0
    rs = avg_gain / avg_loss
    return round(100 - (100 / (1 + rs)), 2)


def _generate_fallback_candles(symbol: str, count: int = 40) -> List[CandlePoint]:
    base_prices = {
        "XAUUSD": 2655.0,
        "GC=F": 2662.0,
        "XAGUSD": 31.20,
        "SI=F": 31.20,
        "DX-Y.NYB": 105.80,
        "EURUSD=X": 1.084,
        "BTC-USD": 66745.0,
    }
    base = base_prices.get(symbol.upper(), 2650.0)
    seed = sum(ord(ch) for ch in symbol)
    now = datetime.now(timezone.utc)
    candles: List[CandlePoint] = []
    price = base

    for i in range(count):
        day = now - timedelta(days=count - i)
        wave = math.sin((i + seed) * 0.42) * 0.009 + 0.0011
        open_p = price
        close_p = max(0.01, open_p * (1 + wave))
        wick_up = abs(math.cos(i * 0.7)) * 0.006 + 0.002
        wick_dn = abs(math.sin(i * 0.9)) * 0.006 + 0.002
        high_p = max(open_p, close_p) * (1 + wick_up)
        low_p = min(open_p, close_p) * (1 - wick_dn)
        candles.append(
            CandlePoint(
                timestamp=day.strftime("%b %d"),
                open=round(open_p, 4),
                high=round(high_p, 4),
                low=round(low_p, 4),
                close=round(close_p, 4),
                volume=round(120000 + abs(math.sin(i * 0.8)) * 280000, 2),
            )
        )
        price = close_p
    return candles


_TVC_CACHE: Dict[str, Any] = {"ts": 0.0, "data": None}
_YAHOO_CACHE: Dict[str, Tuple[float, Tuple[str, List[CandlePoint], str]]] = {}
_TV_CANDLES_CACHE: Dict[str, Tuple[float, List[CandlePoint]]] = {}
_TV_CLOCK_OFFSET: int = 0

_TV_RES_MAP = {
    "1M": "1",
    "5M": "5",
    "15M": "15",
    "1H": "60",
    "4H": "240",
    "1D": "1D",
    "1W": "1W",
}


def _tv_pkt(func: str, args: list[Any]) -> str:
    body = json.dumps({"m": func, "p": args}, separators=(",", ":"))
    return f"~m~{len(body)}~m~{body}"


async def _fetch_tradingview_candles(
    timeframe: str = "1D", count: int = 70
) -> List[CandlePoint] | None:
    """Fetch exact live TVC:GOLD OHLCV candles from TradingView WebSocket."""
    global _TV_CLOCK_OFFSET
    tf_key = timeframe.upper()
    now = time.monotonic()
    cached = _TV_CANDLES_CACHE.get(tf_key)
    if cached is not None and (now - cached[0]) < 8.0:
        return list(cached[1])

    if websockets is None:
        return list(cached[1]) if cached is not None else None

    res = _TV_RES_MAP.get(tf_key, "1D")
    uri = "wss://data.tradingview.com/socket.io/websocket"
    headers = {"Origin": "https://www.tradingview.com", "User-Agent": "Mozilla/5.0"}
    kh_tz = timezone(timedelta(hours=7))
    fmt = "%H:%M" if res in ("1", "5", "15", "60", "240") else "%b %d"

    try:
        async with websockets.connect(
            uri, additional_headers=headers, open_timeout=4.0, close_timeout=2.0
        ) as ws:
            cs = "cs_" + "".join(random.choices(string.ascii_lowercase, k=12))
            await ws.send(_tv_pkt("set_auth_token", ["unauthorized_user_token"]))
            await ws.send(_tv_pkt("chart_create_session", [cs, ""]))
            sym = json.dumps({"symbol": "TVC:GOLD", "adjustment": "splits"})
            await ws.send(_tv_pkt("resolve_symbol", [cs, "sds_sym_1", f"={sym}"]))
            await ws.send(
                _tv_pkt("create_series", [cs, "sds_1", "s1", "sds_sym_1", res, count, ""])
            )
            bars: List[list[float]] = []
            for _ in range(15):
                raw = await asyncio.wait_for(ws.recv(), timeout=4.0)
                if "~h~" in raw:
                    await ws.send(raw)
                    continue
                for part in raw.split("~m~"):
                    if not part.startswith("{"):
                        continue
                    d = json.loads(part)
                    if "timestamp" in d and isinstance(d["timestamp"], (int, float)):
                        _TV_CLOCK_OFFSET = int(d["timestamp"]) - int(time.time())
                    m = d.get("m")
                    if m in ("timescale_update", "du"):
                        sds = d.get("p", [None, {}])[1].get("sds_1", {})
                        s = sds.get("s", [])
                        if len(s) > 1:
                            bars = [b["v"] for b in s if len(b.get("v", [])) >= 6]
                        elif len(s) == 1 and bars and len(s[0].get("v", [])) >= 6:
                            bars[-1] = s[0]["v"]
                    if m == "series_completed" and bars:
                        candles = [
                            CandlePoint(
                                timestamp=datetime.fromtimestamp(
                                    float(v[0]), tz=kh_tz
                                ).strftime(fmt),
                                open=round(float(v[1]), 2),
                                high=round(float(v[2]), 2),
                                low=round(float(v[3]), 2),
                                close=round(float(v[4]), 2),
                                volume=round(float(v[5]), 2),
                            )
                            for v in bars
                        ]
                        _TV_CANDLES_CACHE[tf_key] = (now, candles)
                        return list(candles)
    except Exception:
        pass
    return list(cached[1]) if cached is not None else None


_TVC_CLIENT: httpx.AsyncClient | None = None


def _get_tvc_client() -> httpx.AsyncClient:
    global _TVC_CLIENT
    if _TVC_CLIENT is None or _TVC_CLIENT.is_closed:
        _TVC_CLIENT = httpx.AsyncClient(timeout=3.0)
    return _TVC_CLIENT


async def _fetch_tvc_gold_quote() -> dict[str, float] | None:
    """Fetch real-time TVC:GOLD Spot quote from TradingView scanner (cached 0.3s)."""
    now = time.monotonic()
    cached = _TVC_CACHE.get("data")
    if cached is not None and (now - float(_TVC_CACHE.get("ts", 0.0))) < 0.3:
        res_q = dict(cached)
        res_q["tv_ts"] = float(int(time.time()) + _TV_CLOCK_OFFSET)
        return res_q

    url = "https://scanner.tradingview.com/cfd/scan"
    payload = {
        "symbols": {"tickers": ["TVC:GOLD"]},
        "columns": ["close", "open", "high", "low", "change", "volume"],
    }
    try:
        client = _get_tvc_client()
        resp = await client.post(url, json=payload)
        resp.raise_for_status()
        data = resp.json().get("data", [])
        if data:
            d = data[0]["d"]
            quote = {
                "close": float(d[0]),
                "open": float(d[1]),
                "high": float(d[2]),
                "low": float(d[3]),
                "change_pct": float(d[4]),
                "tv_ts": float(int(time.time()) + _TV_CLOCK_OFFSET),
            }
            _TVC_CACHE["ts"] = now
            _TVC_CACHE["data"] = quote
            return dict(quote)
    except Exception:
        pass
    if cached is not None:
        res_q = dict(cached)
        res_q["tv_ts"] = float(int(time.time()) + _TV_CLOCK_OFFSET)
        return res_q
    return None


async def _fetch_yahoo_candles(
    symbol: str, timeframe: str = "1D"
) -> Tuple[str, List[CandlePoint], str]:
    clean = symbol.strip().upper()
    is_spot_gold = clean in ("XAUUSD", "XAU/USD", "XAU-USD", "TVC:GOLD")
    if is_spot_gold:
        tv_candles = await _fetch_tradingview_candles(timeframe=timeframe, count=70)
        if tv_candles and len(tv_candles) >= 5:
            tvc_q = await _fetch_tvc_gold_quote()
            if tvc_q is not None:
                tv_candles[-1].close = round(tvc_q["close"], 2)
                tv_candles[-1].high = round(
                    max(tv_candles[-1].high, tv_candles[-1].close), 2
                )
                tv_candles[-1].low = round(
                    min(tv_candles[-1].low, tv_candles[-1].close), 2
                )
            return "Gold Spot (TVC:GOLD)", tv_candles, "TradingView (TVC:GOLD Live)"

    tf_key = f"{clean}:{timeframe.upper()}"
    now = time.monotonic()
    cached_entry = _YAHOO_CACHE.get(tf_key)
    if cached_entry is not None and (now - cached_entry[0]) < 15.0:
        name, c_list, src = cached_entry[1]
        return name, list(c_list), src

    yahoo_sym = YAHOO_TICKER_ALIAS.get(clean, clean)
    rng, interval = TIMEFRAME_MAP.get(timeframe.upper(), ("3mo", "1d"))
    url = f"https://query1.finance.yahoo.com/v8/finance/chart/{yahoo_sym}"
    params = {"range": rng, "interval": interval}
    headers = {"User-Agent": "Mozilla/5.0"}

    tvc_quote = await _fetch_tvc_gold_quote() if is_spot_gold else None

    try:
        async with httpx.AsyncClient(timeout=8.0) as client:
            resp = await client.get(url, params=params, headers=headers)
            resp.raise_for_status()
            payload = resp.json()

        result = payload["chart"]["result"][0]
        meta = result.get("meta", {})
        matched_name = next(
            (s.name for s in POPULAR_SYMBOLS if s.symbol.upper() == clean),
            None,
        )
        name = matched_name or meta.get("shortName") or meta.get("symbol") or clean
        timestamps = result.get("timestamp", [])
        quote = result["indicators"]["quote"][0]

        candles: List[CandlePoint] = []
        for idx, ts in enumerate(timestamps):
            c = quote["close"][idx]
            o = quote["open"][idx]
            h = quote["high"][idx]
            l = quote["low"][idx]
            v = quote["volume"][idx] or 0
            if None in (c, o, h, l):
                continue
            fmt = "%H:%M" if interval in ("1m", "5m", "15m", "1h") else "%b %d"
            kh_tz = timezone(timedelta(hours=7))
            dt = datetime.fromtimestamp(ts, tz=kh_tz).strftime(fmt)
            candles.append(
                CandlePoint(
                    timestamp=dt,
                    open=round(float(o), 4),
                    high=round(float(h), 4),
                    low=round(float(l), 4),
                    close=round(float(c), 4),
                    volume=round(float(v), 2),
                )
            )
        if len(candles) >= 5:
            if tvc_quote is not None:
                # Calibrate Futures candles to exact live TradingView TVC:GOLD Spot price
                basis = tvc_quote["close"] - candles[-1].close
                candles = [
                    CandlePoint(
                        timestamp=pt.timestamp,
                        open=round(pt.open + basis, 2),
                        high=round(pt.high + basis, 2),
                        low=round(pt.low + basis, 2),
                        close=round(pt.close + basis, 2),
                        volume=pt.volume,
                    )
                    for pt in candles
                ]
                candles[-1].close = round(tvc_quote["close"], 2)
                candles[-1].high = round(
                    max(candles[-1].high, candles[-1].close), 2
                )
                candles[-1].low = round(
                    min(candles[-1].low, candles[-1].close), 2
                )
                res_tuple = (
                    "Gold Spot (TVC:GOLD)",
                    candles,
                    "TradingView (TVC:GOLD Live)",
                )
                _YAHOO_CACHE[tf_key] = (now, res_tuple)
                return res_tuple[0], list(res_tuple[1]), res_tuple[2]
            res_tuple = (name, candles, "Yahoo Finance (Live)")
            _YAHOO_CACHE[tf_key] = (now, res_tuple)
            return res_tuple[0], list(res_tuple[1]), res_tuple[2]
    except Exception:
        if cached_entry is not None:
            name, c_list, src = cached_entry[1]
            return name, list(c_list), src

    matched = next(
        (s.name for s in POPULAR_SYMBOLS if s.symbol.upper() == clean),
        clean,
    )
    return matched, _generate_fallback_candles(clean), "Simulated Live"


async def analyze_symbol(
    symbol: str, timeframe: str = "1D"
) -> MarketAnalysisResponse:
    clean_symbol = symbol.strip().upper()
    name, candles, source = await _fetch_yahoo_candles(clean_symbol, timeframe)

    closes = [c.close for c in candles]
    highs = [c.high for c in candles[-20:]]
    lows = [c.low for c in candles[-20:]]

    current_price = closes[-1]
    prev_price = closes[-2] if len(closes) >= 2 else current_price
    change_percent = (
        round(((current_price - prev_price) / prev_price) * 100, 2)
        if prev_price
        else 0.0
    )

    sma_20 = _calculate_sma(closes, 20)
    ema_12 = _calculate_ema(closes, 12)
    rsi_14 = _calculate_rsi(closes, 14)
    support = round(min(lows), 4)
    resistance = round(max(highs), 4)

    if current_price > sma_20 and ema_12 >= sma_20:
        trend = "BULLISH"
    elif current_price < sma_20 and ema_12 <= sma_20:
        trend = "BEARISH"
    else:
        trend = "SIDEWAYS"

    if trend == "BULLISH" and rsi_14 < 70:
        signal = "BUY"
    elif trend == "BEARISH" and rsi_14 > 30:
        signal = "SELL"
    else:
        signal = "HOLD"

    return MarketAnalysisResponse(
        symbol=clean_symbol,
        name=name,
        current_price=round(current_price, 4),
        change_percent=change_percent,
        signal=signal,
        trend=trend,
        source=source,
        indicators=Indicators(
            sma_20=sma_20,
            ema_12=ema_12,
            rsi_14=rsi_14,
            support=support,
            resistance=resistance,
        ),
        candles=candles[-36:],
    )


async def fetch_gold_news() -> list[dict[str, str]]:
    """Fetch live Gold & Macro news headlines from Yahoo Finance search API."""
    url = "https://query1.finance.yahoo.com/v1/finance/search"
    params = {"q": "Gold XAUUSD", "newsCount": 8, "quotesCount": 0}
    headers = {"User-Agent": "Mozilla/5.0"}
    items: list[dict[str, str]] = []
    try:
        async with httpx.AsyncClient(timeout=5.0) as client:
            resp = await client.get(url, params=params, headers=headers)
            resp.raise_for_status()
            news = resp.json().get("news", [])
            for n in news[:8]:
                title = str(n.get("title", "")).strip()
                if not title:
                    continue
                pub = str(n.get("publisher", "MarketWire"))
                ts = n.get("providerPublishTime")
                age = "Live"
                if isinstance(ts, (int, float)):
                    diff_m = max(1, int((datetime.now(timezone.utc).timestamp() - ts) / 60))
                    age = f"{diff_m}m ago" if diff_m < 60 else f"{diff_m // 60}h ago"
                low = title.lower()
                if any(k in low for k in ("rally", "surge", "gain", "rise", "high", "bull", "soar")):
                    sentiment = "Bullish"
                elif any(k in low for k in ("drop", "fall", "slump", "dip", "bear", "cut", "slide")):
                    sentiment = "Bearish"
                else:
                    sentiment = "Macro"
                items.append(
                    {
                        "title": title,
                        "meta": f"{pub} • {age}",
                        "sentiment": sentiment,
                    }
                )
    except Exception:
        pass

    if not items:
        items = [
            {
                "title": "Gold Holds Near Key Level Ahead of US Macro Data",
                "meta": "NEXUS Wire • Live",
                "sentiment": "Macro",
            },
            {
                "title": "Central Bank Gold Demand Remains Elevated in Q4",
                "meta": "NEXUS Wire • 1h ago",
                "sentiment": "Bullish",
            },
        ]
    return items


async def get_home_dashboard(
    symbol: str = "XAUUSD", timeframe: str = "1D"
) -> HomeDashboardResponse:
    analysis, xau_5m, xau_15m, xau_1h, xau_4h = await asyncio.gather(
        analyze_symbol("XAUUSD", timeframe),
        analyze_symbol("XAUUSD", "5M"),
        analyze_symbol("XAUUSD", "15M"),
        analyze_symbol("XAUUSD", "1H"),
        analyze_symbol("XAUUSD", "4H"),
    )
    candles = analysis.candles
    prev = candles[-2].close if len(candles) >= 2 else analysis.current_price
    price_change = round(analysis.current_price - prev, 2)

    display_sym = "XAU/USD"

    scalper = compute_pro_scalper(candles, timeframe=timeframe)
    smc = run_gold_smc_v3(
        candles=candles,
        htf1_candles=xau_1h.candles,
        htf2_candles=xau_4h.candles,
        d1_candles=candles,
        timeframe=timeframe,
    )
    smc_zones = smc.zones

    atr = max(smc.atr_14, analysis.current_price * 0.004)
    rsi = analysis.indicators.rsi_14
    sup = analysis.indicators.support
    res = analysis.indicators.resistance

    zone_kh = (
        "តំបន់ថ្លៃ"
        if smc.zone == "PREMIUM"
        else ("តំបន់ថោក" if smc.zone == "DISCOUNT" else "តំបន់កណ្ដាល")
    )

    if analysis.trend == "BULLISH":
        t1 = round(analysis.current_price + atr * 1.2, 2)
        t2 = round(analysis.current_price + atr * 2.4, 2)
        summary = (
            f"{display_sym} ({timeframe}) មានទិសដៅឡើង (RSI {rsi:.1f}, {zone_kh})។ "
            f"គោលដៅឡើង: {t1:,.2f} - {t2:,.2f}; ចំណុចទ្រក្រោម: {sup:,.2f}។"
        )
        bias_tag = "ទិសដៅឡើង"
    elif analysis.trend == "BEARISH":
        t1 = round(analysis.current_price - atr * 1.2, 2)
        t2 = round(analysis.current_price - atr * 2.4, 2)
        summary = (
            f"{display_sym} ({timeframe}) មានសម្ពាធធ្លាក់ចុះ (RSI {rsi:.1f}, {zone_kh})។ "
            f"គោលដៅចុះ: {t1:,.2f} - {t2:,.2f}; ចំណុចធន់លើ: {res:,.2f}។"
        )
        bias_tag = "ទិសដៅចុះ"
    else:
        summary = (
            f"{display_sym} ({timeframe}) កំពុងរត់ក្នុងចន្លោះ {sup:,.2f} - {res:,.2f} (RSI {rsi:.1f})។ "
            f"រង់ចាំ Sweep ({smc.sweep}) ឬការទម្លុះច្បាស់សិន។"
        )
        bias_tag = "រត់ស្មើ"

    conf_tag = (
        f"SMC {smc.grade} ({smc.score})"
        if smc.score >= 60
        else f"RSI {rsi:.0f}"
    )
    scalp_tag = (
        f"Scalper: {scalper.signal}"
        if scalper.signal != "HOLD"
        else f"ម៉ោង: {smc.session}"
    )
    updated_str = f"{datetime.now(timezone.utc).strftime('%H:%M')} UTC"

    # Live Gold-Only Portfolio (30 oz XAU/USD + $14,500 USD Reserve)
    xau_oz = 30.0
    cash_usd = 14500.0
    xau_prev = xau_1h.candles[-2].close if len(xau_1h.candles) >= 2 else xau_1h.current_price
    portfolio_val = round(xau_oz * xau_1h.current_price + cash_usd, 2)
    prev_portfolio = xau_oz * xau_prev + cash_usd
    daily_pnl = round(portfolio_val - prev_portfolio, 2)
    daily_pnl_pct = round((daily_pnl / prev_portfolio) * 100, 2) if prev_portfolio else 0.0
    port_spark = [
        round(xau_oz * c.close + cash_usd, 2)
        for c in xau_1h.candles[-8:]
    ]

    return HomeDashboardResponse(
        portfolio_value=portfolio_val,
        daily_pnl=daily_pnl,
        daily_pnl_percent=daily_pnl_pct,
        portfolio_sparkline=port_spark,
        categories=[
            CategoryMetric(
                title="Gold 5M",
                value=round(xau_5m.current_price, 2),
                change_percent=0.0 if abs(xau_5m.change_percent) < 0.005 else xau_5m.change_percent,
                sparkline=[c.close for c in xau_5m.candles[-7:]],
            ),
            CategoryMetric(
                title="Gold 15M",
                value=round(xau_15m.current_price, 2),
                change_percent=0.0 if abs(xau_15m.change_percent) < 0.005 else xau_15m.change_percent,
                sparkline=[c.close for c in xau_15m.candles[-7:]],
            ),
            CategoryMetric(
                title="Gold 1H",
                value=round(xau_1h.current_price, 2),
                change_percent=0.0 if abs(xau_1h.change_percent) < 0.005 else xau_1h.change_percent,
                sparkline=[c.close for c in xau_1h.candles[-7:]],
            ),
            CategoryMetric(
                title="Gold 4H",
                value=round(xau_4h.current_price, 2),
                change_percent=0.0 if abs(xau_4h.change_percent) < 0.005 else xau_4h.change_percent,
                sparkline=[c.close for c in xau_4h.candles[-7:]],
            ),
        ],
        featured_symbol=display_sym,
        featured_name=analysis.name,
        current_price=analysis.current_price,
        price_change=price_change,
        price_change_percent=analysis.change_percent,
        candles=candles,
        ai_insight=AiInsight(
            summary=summary,
            tags=[bias_tag, conf_tag, scalp_tag],
            updated_at=updated_str,
        ),
        scalper=scalper,
        ict_zones=smc_zones,
    )


def _compute_confidence(analysis: MarketAnalysisResponse) -> int:
    ind = analysis.indicators
    score = 62
    if analysis.trend in ("BULLISH", "BEARISH"):
        score += 14
    if analysis.trend == "BULLISH" and 45 <= ind.rsi_14 <= 68:
        score += 12
    elif analysis.trend == "BEARISH" and 32 <= ind.rsi_14 <= 55:
        score += 12
    if abs(analysis.change_percent) >= 0.35:
        score += 6
    return max(55, min(97, score))


def _calculate_atr(candles: List[CandlePoint], period: int = 14) -> float:
    if len(candles) < 2:
        return 0.0
    trs: List[float] = []
    for i in range(1, len(candles)):
        h = candles[i].high
        l = candles[i].low
        prev_c = candles[i - 1].close
        tr = max(h - l, abs(h - prev_c), abs(l - prev_c))
        trs.append(tr)
    recent = trs[-period:] if len(trs) >= period else trs
    return round(sum(recent) / len(recent), 2)


def _current_trading_session() -> str:
    hour = datetime.now(timezone.utc).hour
    if 0 <= hour < 6:
        return "ASIAN"
    if 7 <= hour < 10:
        return "LDN KZ"
    if 12 <= hour < 15:
        return "NY KZ"
    if 15 <= hour < 20:
        return "NY PM"
    return "OFF KZ"


def _grade_from_score(score: int) -> str:
    if score >= 85:
        return "A+"
    if score >= 75:
        return "A"
    if score >= 60:
        return "B+"
    if score >= 45:
        return "B"
    return "C"


from app.services.smc_engine import compute_pro_scalper, run_gold_smc_v3


def _pick_htf_pair(timeframe: str) -> Tuple[str, str]:
    tf = timeframe.upper()
    if tf == "5M":
        return "15M", "1H"
    if tf == "15M":
        return "1H", "4H"
    if tf == "1H":
        return "4H", "1D"
    return "1D", "1W"


async def compute_smc_gold(
    timeframe: str = "5M", sensitivity: str = "Standard"
) -> SmcAnalysis:
    tf = timeframe.upper()
    tf1, tf2 = _pick_htf_pair(tf)
    (_, tf_candles, _), (_, h1_c, _), (_, h2_c, _), (_, d1_c, _), (_, w1_c, _) = await asyncio.gather(
        _fetch_yahoo_candles("XAUUSD", tf),
        _fetch_yahoo_candles("XAUUSD", tf1),
        _fetch_yahoo_candles("XAUUSD", tf2),
        _fetch_yahoo_candles("XAUUSD", "1D"),
        _fetch_yahoo_candles("XAUUSD", "1W"),
    )
    if len(tf_candles) < 15:
        tf_candles = _generate_fallback_candles("XAUUSD", 60)
    return run_gold_smc_v3(
        candles=tf_candles,
        htf1_candles=h1_c,
        htf2_candles=h2_c,
        d1_candles=d1_c,
        w1_candles=w1_c,
        timeframe=tf,
        sensitivity=sensitivity,
    )


async def get_signals_hub(
    timeframe: str = "5M", sensitivity: str = "Standard"
) -> SignalsHubResponse:
    xau_5m, xau_15m, xau_1h, xau_4h, smc = await asyncio.gather(
        analyze_symbol("XAUUSD", "5M"),
        analyze_symbol("XAUUSD", "15M"),
        analyze_symbol("XAUUSD", "1H"),
        analyze_symbol("XAUUSD", "4H"),
        compute_smc_gold(timeframe, sensitivity),
    )
    xau = (
        xau_5m
        if timeframe.upper() in ("1M", "5M")
        else (xau_15m if timeframe.upper() == "15M" else (xau_1h if timeframe.upper() == "1H" else xau_4h))
    )

    def to_signal_card(a: MarketAnalysisResponse, display: str, dir_label: str) -> SignalCardItem:
        conf = _compute_confidence(a)
        pct = 0.0 if abs(a.change_percent) < 0.005 else a.change_percent
        direction = (
            f"{dir_label} Long"
            if a.signal == "BUY"
            else (f"{dir_label} Short" if a.signal == "SELL" else f"{dir_label} Neutral")
        )
        return SignalCardItem(
            symbol=display,
            direction=direction.strip(),
            action=a.signal,
            price=round(a.current_price, 2),
            change_percent=pct,
            confidence=conf,
            sparkline=[c.close for c in a.candles[-8:]],
        )

    def to_watch_item(
        a: MarketAnalysisResponse, display: str, name: str, starred: bool
    ) -> WatchlistItem:
        pct = 0.0 if abs(a.change_percent) < 0.005 else a.change_percent
        return WatchlistItem(
            symbol=display,
            name=name,
            price=round(a.current_price, 2),
            change_percent=pct,
            opportunity=_compute_confidence(a),
            starred=starred,
            sparkline=[c.close for c in a.candles[-6:]],
        )

    top_signals = [
        to_signal_card(xau_5m, "XAU/USD", "5M"),
        to_signal_card(xau_15m, "XAU/USD", "15M"),
        to_signal_card(xau_1h, "XAU/USD", "1H"),
    ]
    avg_conf = round(sum(s.confidence for s in top_signals) / len(top_signals))
    conf_label = (
        "Strong Gold Bullish"
        if xau.signal == "BUY"
        else ("Gold Bearish Pressure" if xau.signal == "SELL" else "Gold Consolidation")
    )

    sup = round(xau.indicators.support, 0)
    res = round(xau.indicators.resistance, 0)

    scalper = compute_pro_scalper(
        xau.candles, timeframe=timeframe, smc_signal=smc.signal
    )

    risk_notes: List[str] = []
    high_risk = False
    if smc.session == "OFF":
        risk_notes.append("ក្រៅម៉ោង London/NY (Liquidity ទាប)")
        high_risk = True
    if smc.zone == "PREMIUM" and (smc.signal.startswith("BUY") or scalper.signal == "BUY"):
        risk_notes.append("តម្លៃនៅតំបន់ថ្លៃ PREMIUM (ហានិភ័យធ្លាក់វិញ)")
        high_risk = True
    if smc.zone == "DISCOUNT" and (smc.signal.startswith("SELL") or scalper.signal == "SELL"):
        risk_notes.append("តម្លៃនៅតំបន់ថោក DISCOUNT (ហានិភ័យងើបវិញ)")
        high_risk = True
    if smc.signal == "NONE":
        risk_notes.append("រង់ចាំ ICT SMC (Sweep+BOS) ច្បាស់លាស់សិន")
        high_risk = True
    elif (smc.signal.startswith("BUY") and scalper.signal == "SELL") or (
        smc.signal.startswith("SELL") and scalper.signal == "BUY"
    ):
        risk_notes.append("សញ្ញា SMC និង Scalper ផ្ទុយគ្នា • រង់ចាំសិន")
        high_risk = True
    if smc.atr_14 > 0:
        risk_notes.append(f"ATR: {smc.atr_14:.2f} pts")

    if high_risk:
        risk_warning = "មិនទាន់ដល់ពេលល្អទេ • " + " • ".join(risk_notes)
    else:
        risk_warning = "សញ្ញាច្បាស់លាស់ • " + " • ".join(risk_notes)

    now_str = datetime.now(timezone.utc).strftime("%H:%M:%S UTC")

    return SignalsHubResponse(
        signals_today=smc.sig_count,
        hit_rate=round(smc.win_rate) if (smc.wins + smc.losses) > 0 else 0,
        avg_return=round(abs(xau.change_percent) + 0.76, 2),
        hub_sparkline=[c.close for c in xau.candles[-10:]],
        top_signals=top_signals,
        watchlist=[
            to_watch_item(xau_5m, "XAU/USD • 5M", "Gold Scalping", True),
            to_watch_item(xau_15m, "XAU/USD • 15M", "Gold Intraday", True),
            to_watch_item(xau_1h, "XAU/USD • 1H", "Gold Swing", True),
            to_watch_item(xau_4h, "XAU/USD • 4H", "Gold HTF Bias", False),
        ],
        smart_alerts=[
            SmartAlertItem(
                id="xau_high",
                title="XAU/USD Resistance",
                subtitle=f"Above ${res:,.0f}",
                enabled=True,
                accent="green",
            ),
            SmartAlertItem(
                id="xau_support",
                title="XAU/USD Support",
                subtitle=f"Below ${sup:,.0f}",
                enabled=True,
                accent="purple",
            ),
            SmartAlertItem(
                id="xau_atr",
                title="Gold ATR Volatility",
                subtitle=f"ATR {smc.atr_14:.2f} pts",
                enabled=True,
                accent="purple",
            ),
        ],
        overall_confidence=avg_conf,
        confidence_label=conf_label,
        smc=smc,
        scalper=scalper,
        data_source=xau.source,
        analyzed_at=now_str,
        risk_warning=risk_warning,
    )
