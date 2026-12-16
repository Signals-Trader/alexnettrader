import asyncio
from datetime import datetime, timezone
from pathlib import Path
from typing import List
from fastapi import FastAPI, WebSocket, WebSocketDisconnect
from fastapi.middleware.cors import CORSMiddleware
from fastapi.middleware.gzip import GZipMiddleware
from fastapi.staticfiles import StaticFiles

from app.models import (
    HomeDashboardResponse,
    MarketAnalysisResponse,
    SignalsHubResponse,
    SymbolSummary,
)
from app.services.crt_ai_agent import run_crt_ai_agent
from app.services.social_intelligence import get_social_intelligence
from app.services.market_analyzer import (
    POPULAR_SYMBOLS,
    _fetch_tradingview_candles,
    _fetch_tvc_gold_quote,
    analyze_symbol,
    fetch_gold_news,
    get_home_dashboard,
    get_signals_hub,
)

app = FastAPI(
    title="NEXUS Market Analysis API",
    description="Python FastAPI backend for NEXUS market intelligence & signals",
    version="1.0.0",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)
app.add_middleware(GZipMiddleware, minimum_size=500)


@app.get("/health")
async def health_check() -> dict[str, str]:
    return {"status": "ok"}


@app.get("/api/symbols", response_model=List[SymbolSummary])
async def list_symbols() -> List[SymbolSummary]:
    return POPULAR_SYMBOLS


@app.get("/api/dashboard", response_model=HomeDashboardResponse)
async def home_dashboard(
    symbol: str = "XAUUSD", timeframe: str = "1D"
) -> HomeDashboardResponse:
    return await get_home_dashboard(symbol=symbol, timeframe=timeframe)


@app.get("/api/signals", response_model=SignalsHubResponse)
async def signals_hub(
    timeframe: str = "5M", sensitivity: str = "Standard"
) -> SignalsHubResponse:
    return await get_signals_hub(timeframe=timeframe, sensitivity=sensitivity)


@app.get("/api/analyze/{symbol}", response_model=MarketAnalysisResponse)
async def get_market_analysis(
    symbol: str, timeframe: str = "1D"
) -> MarketAnalysisResponse:
    return await analyze_symbol(symbol=symbol, timeframe=timeframe)


@app.get("/api/news")
async def get_market_news() -> list[dict[str, str]]:
    return await fetch_gold_news()


@app.get("/api/social-intelligence")
async def social_intelligence_endpoint(limit: int = 12) -> dict[str, object]:
    """Aggregate important public info from social networks & news sources."""
    return await get_social_intelligence(limit=limit)


@app.get("/api/ai-agent")
async def crt_ai_agent_endpoint(
    timeframe: str = "1H",
    balance: float = 1000.0,
    risk_pct: float = 1.0,
) -> dict[str, object]:
    tf = timeframe.upper()
    if tf not in ("5M", "1H", "4H"):
        tf = "1H"
    tv_candles, quote = await asyncio.gather(
        _fetch_tradingview_candles(timeframe=tf, count=60),
        _fetch_tvc_gold_quote(),
    )
    candle_dicts: list[dict[str, object]] = []
    source_label = "TradingView (TVC:GOLD Live)" if tv_candles else "Fallback (Yahoo/Simulated)"
    if tv_candles:
        candle_dicts = [
            {
                "timestamp": c.timestamp,
                "open": c.open,
                "high": c.high,
                "low": c.low,
                "close": c.close,
                "volume": c.volume,
            }
            for c in tv_candles
        ]
    else:
        analysis = await analyze_symbol(symbol="XAUUSD", timeframe=tf)
        candle_dicts = [
            {
                "timestamp": c.timestamp,
                "open": c.open,
                "high": c.high,
                "low": c.low,
                "close": c.close,
                "volume": c.volume,
            }
            for c in analysis.candles
        ]
    live_price = round(quote["close"], 2) if quote else None
    result = run_crt_ai_agent(
        candles=candle_dicts,
        timeframe=tf,
        balance=balance,
        risk_pct=risk_pct,
        live_price=live_price,
        data_source=source_label,
    )
    now_ts = int(datetime.now(timezone.utc).timestamp())
    result["tv_ts"] = int(quote.get("tv_ts", now_ts)) if quote else now_ts
    return result


@app.get("/api/tick")
async def live_tvc_tick() -> dict[str, object]:
    quote = await _fetch_tvc_gold_quote()
    now_ts = int(datetime.now(timezone.utc).timestamp())
    if quote is None:
        return {"ok": False, "ts": now_ts}
    return {
        "ok": True,
        "symbol": "TVC:GOLD",
        "price": round(quote["close"], 2),
        "open": round(quote["open"], 2),
        "high": round(quote["high"], 2),
        "low": round(quote["low"], 2),
        "change_pct": round(quote["change_pct"], 2),
        "ts": int(quote.get("tv_ts", now_ts)),
    }


@app.websocket("/ws/live")
async def ws_live_tvc(websocket: WebSocket) -> None:
    await websocket.accept()
    try:
        while True:
            tick = await live_tvc_tick()
            await websocket.send_json(tick)
            await asyncio.sleep(2.0)
    except WebSocketDisconnect:
        pass


_STATIC_DIR = Path(__file__).resolve().parent.parent / "static"
if _STATIC_DIR.is_dir():
    app.mount("/", StaticFiles(directory=str(_STATIC_DIR), html=True), name="static")
