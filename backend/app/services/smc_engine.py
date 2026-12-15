from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timezone
from typing import List, Optional, Tuple

from app.models import CandlePoint, ChartZone, ProScalperData, ScalperMarker, SmcAnalysis


@dataclass
class _OBZone:
    top: float
    bot: float
    bar: int
    is_bull: bool


@dataclass
class _FVGZone:
    top: float
    bot: float
    bar: int
    is_bull: bool


def _ema_series(values: List[float], period: int) -> List[float]:
    if not values:
        return []
    k = 2.0 / (period + 1)
    out = [values[0]]
    for v in values[1:]:
        out.append(v * k + out[-1] * (1.0 - k))
    return out


def _atr_series(candles: List[CandlePoint], period: int = 14) -> List[float]:
    if not candles:
        return []
    trs = [candles[0].high - candles[0].low]
    for i in range(1, len(candles)):
        h, l = candles[i].high, candles[i].low
        pc = candles[i - 1].close
        trs.append(max(h - l, abs(h - pc), abs(l - pc)))
    atrs: List[float] = []
    for i in range(len(trs)):
        start = max(0, i - period + 1)
        window = trs[start : i + 1]
        atrs.append(sum(window) / len(window))
    return atrs


def _grade(score: int) -> str:
    if score >= 85:
        return "A+"
    if score >= 72:
        return "A"
    if score >= 60:
        return "B+"
    if score >= 50:
        return "B"
    return "C"


def _htf_bias_flags(candles: List[CandlePoint]) -> Tuple[bool, bool]:
    if len(candles) < 10:
        return False, False
    closes = [c.close for c in candles]
    if len(closes) >= 200:
        e50 = _ema_series(closes, 50)
        e200 = _ema_series(closes, 200)
        c = closes[-1]
        return (c > e50[-1] and e50[-1] > e200[-1]), (c < e50[-1] and e50[-1] < e200[-1])
    e20 = _ema_series(closes, min(20, len(closes)))
    e50 = _ema_series(closes, min(50, len(closes)))
    c = closes[-1]
    return (c > e20[-1] and e20[-1] >= e50[-1]), (c < e20[-1] and e20[-1] <= e50[-1])


def _session_info(timestamp_str: str | None = None) -> Tuple[str, bool, bool]:
    h = datetime.now(timezone.utc).hour
    if timestamp_str and ":" in timestamp_str:
        try:
            h = int(timestamp_str.split(":")[0])
        except ValueError:
            pass
    in_kz_ldn = 7 <= h < 9
    in_kz_ny = 12 <= h < 14
    in_london = 7 <= h < 16
    in_ny = 12 <= h < 21
    in_any_kz = in_kz_ldn or in_kz_ny
    in_session = in_london or in_ny
    if in_kz_ldn:
        lbl = "LDN KZ"
    elif in_kz_ny:
        lbl = "NY KZ"
    elif in_london:
        lbl = "LONDON"
    elif in_ny:
        lbl = "NEW YORK"
    else:
        lbl = "OFF"
    return lbl, in_any_kz, in_session


def _silver_bullet_window() -> str:
    h = datetime.now(timezone.utc).hour
    if 8 <= h < 9:
        return "LONDON SB"
    if 15 <= h < 16:
        return "NY AM SB"
    if 19 <= h < 20:
        return "NY PM SB"
    return "OUTSIDE SB"


def run_gold_smc_v3(
    candles: List[CandlePoint],
    htf1_candles: List[CandlePoint],
    htf2_candles: List[CandlePoint],
    d1_candles: List[CandlePoint],
    w1_candles: List[CandlePoint] | None = None,
    timeframe: str = "5M",
    sensitivity: str = "Standard",
    score_min: int = 55,
) -> SmcAnalysis:
    """Port of ICT GOLD SMC PRO v3.0 (Pine v6 Clean Edition)."""
    n = len(candles)
    atrs = _atr_series(candles, 14)
    pivot_len = 5 if n < 120 else 10
    sweep_lb = 8
    event_lb = 8
    ob_lb = 15
    fvg_min_mult = 0.15
    mom_bars = 10

    htf1_bull, htf1_bear = _htf_bias_flags(htf1_candles)
    htf2_bull, htf2_bear = _htf_bias_flags(htf2_candles)
    htf_bull = htf1_bull and htf2_bull
    htf_bear = htf1_bear and htf2_bear

    if len(d1_candles) >= 2:
        pdh = round(d1_candles[-2].high, 2)
        pdl = round(d1_candles[-2].low, 2)
    else:
        pdh = round(max(c.high for c in candles), 2)
        pdl = round(min(c.low for c in candles), 2)

    if w1_candles and len(w1_candles) >= 2:
        pwh = round(w1_candles[-2].high, 2)
        pwl = round(w1_candles[-2].low, 2)
    else:
        pwh = pdh
        pwl = pdl

    sess_lbl, _, _ = _session_info()
    closes_all = [x.close for x in candles]
    ema21_all = _ema_series(closes_all, 21)
    ema55_all = _ema_series(closes_all, 55)

    last_ph: Optional[float] = None
    last_pl: Optional[float] = None
    ms_dir = 0
    ob_zones: List[_OBZone] = []
    fvg_zones: List[_FVGZone] = []
    vi_zones: List[_FVGZone] = []

    last_sweep_bull_bar = -999
    last_sweep_bear_bar = -999
    last_struct_bull_bar = -999
    last_struct_bear_bar = -999
    last_sig_bar = -100

    sig_count_total = 0
    stat_wins = 0
    stat_losses = 0

    t_entry: Optional[float] = None
    t_sl: Optional[float] = None
    t_tp1: Optional[float] = None
    t_tp2: Optional[float] = None
    t_tp3: Optional[float] = None
    t_long = False
    t_bar: Optional[int] = None
    t_tp1_hit = False

    # Final bar snapshot values
    cur_bull_score = 0
    cur_bear_score = 0
    cur_sweep_lbl = "-"
    cur_in_bull_ob = False
    cur_in_bear_ob = False
    cur_in_bull_fvg = False
    cur_in_bear_fvg = False
    cur_in_bull_vi = False
    cur_in_bear_vi = False
    cur_in_prem = False
    cur_in_disc = False
    cur_fire_long = False
    cur_fire_short = False
    cur_sig_long = False
    cur_sig_short = False

    for i in range(n):
        c = candles[i]
        atr = max(atrs[i], 0.01)
        atr_slice = atrs[max(0, i - 49) : i + 1]
        atr_ma = sum(atr_slice) / len(atr_slice)
        body = abs(c.close - c.open)

        # Pivot High / Low (confirmed pivot_len bars ago)
        if i >= pivot_len * 2:
            p_idx = i - pivot_len
            win = candles[p_idx - pivot_len : p_idx + pivot_len + 1]
            if candles[p_idx].high == max(x.high for x in win):
                last_ph = candles[p_idx].high
            if candles[p_idx].low == min(x.low for x in win):
                last_pl = candles[p_idx].low

        bos_bull = False
        bos_bear = False
        choch_bull = False
        choch_bear = False

        if i > 0:
            prev_c = candles[i - 1].close
            if last_ph is not None and c.close > last_ph and prev_c <= last_ph:
                if ms_dir == -1:
                    choch_bull = True
                else:
                    bos_bull = True
                ms_dir = 1
                last_struct_bull_bar = i
            if last_pl is not None and c.close < last_pl and prev_c >= last_pl:
                if ms_dir == 1:
                    choch_bear = True
                else:
                    bos_bear = True
                ms_dir = -1
                last_struct_bear_bar = i

        # Liquidity Sweeps
        sweep_bull = False
        sweep_bear = False
        if i >= sweep_lb:
            prior = candles[i - sweep_lb : i]
            swept_hi = max(x.high for x in prior)
            swept_lo = min(x.low for x in prior)
            sweep_bull = c.low < swept_lo and c.close > swept_lo
            sweep_bear = c.high > swept_hi and c.close < swept_hi
            if sweep_bull:
                last_sweep_bull_bar = i
            if sweep_bear:
                last_sweep_bear_bar = i

        # Order Blocks on CHOCH or BOS
        if choch_bull or bos_bull:
            for k in range(1, min(ob_lb, i) + 1):
                ck = candles[i - k]
                if ck.close < ck.open and abs(ck.close - ck.open) > atr * 0.35:
                    ob_zones.append(_OBZone(ck.open, ck.close, i - k, True))
                    break
        if choch_bear or bos_bear:
            for k in range(1, min(ob_lb, i) + 1):
                ck = candles[i - k]
                if ck.close > ck.open and abs(ck.close - ck.open) > atr * 0.35:
                    ob_zones.append(_OBZone(ck.close, ck.open, i - k, False))
                    break

        in_bull_ob = False
        in_bear_ob = False
        kept_obs: List[_OBZone] = []
        for z in ob_zones:
            if z.is_bull and c.low <= z.top and c.close >= z.bot:
                in_bull_ob = True
            if not z.is_bull and c.high >= z.bot and c.close <= z.top:
                in_bear_ob = True
            broken = (z.is_bull and c.close < z.bot) or (not z.is_bull and c.close > z.top)
            if not broken:
                kept_obs.append(z)
        ob_zones = kept_obs[-10:]

        # Fair Value Gaps
        if i >= 2:
            c2 = candles[i - 2]
            fvg_min_pts = atr * fvg_min_mult
            if c2.high < c.low and (c.low - c2.high) >= fvg_min_pts:
                fvg_zones.append(_FVGZone(c.low, c2.high, i - 2, True))
            if c2.low > c.high and (c2.low - c.high) >= fvg_min_pts:
                fvg_zones.append(_FVGZone(c2.low, c.high, i - 2, False))

        in_bull_fvg = False
        in_bear_fvg = False
        kept_fvgs: List[_FVGZone] = []
        for z in fvg_zones:
            if z.is_bull and c.low <= z.top and c.close >= z.bot:
                in_bull_fvg = True
            if not z.is_bull and c.high >= z.bot and c.close <= z.top:
                in_bear_fvg = True
            filled = (z.is_bull and c.low < z.bot) or (not z.is_bull and c.high > z.top)
            if not filled:
                kept_fvgs.append(z)
        fvg_zones = kept_fvgs[-12:]

        # Volume Imbalance (VI): gap between prev close and current open
        if i >= 1:
            pc = candles[i - 1].close
            co = c.open
            if co > pc and (co - pc) >= atr * 0.08:
                vi_zones.append(_FVGZone(co, pc, i - 1, True))
            elif co < pc and (pc - co) >= atr * 0.08:
                vi_zones.append(_FVGZone(pc, co, i - 1, False))

        in_bull_vi = False
        in_bear_vi = False
        kept_vis: List[_FVGZone] = []
        for z in vi_zones:
            if z.is_bull and c.low <= z.top and c.close >= z.bot:
                in_bull_vi = True
            if not z.is_bull and c.high >= z.bot and c.close <= z.top:
                in_bear_vi = True
            filled_vi = (z.is_bull and c.low < z.bot) or (not z.is_bull and c.high > z.top)
            if not filled_vi:
                kept_vis.append(z)
        vi_zones = kept_vis[-6:]

        # Premium / Discount (50-bar range)
        rng_win = candles[max(0, i - 49) : i + 1]
        rng_hi = max(x.high for x in rng_win)
        rng_lo = min(x.low for x in rng_win)
        in_prem = c.close > rng_hi - (rng_hi - rng_lo) * 0.25
        in_disc = c.close < rng_lo + (rng_hi - rng_lo) * 0.25

        recent_sweep_bull = (i - last_sweep_bull_bar) <= event_lb
        recent_sweep_bear = (i - last_sweep_bear_bar) <= event_lb
        recent_struct_bull = (i - last_struct_bull_bar) <= event_lb
        recent_struct_bear = (i - last_struct_bear_bar) <= event_lb

        def calc_score(is_long: bool) -> int:
            _, bar_kz, bar_sess = _session_info(c.timestamp)
            bar_bull_ema = c.close > ema21_all[i] and ema21_all[i] >= ema55_all[i]
            bar_bear_ema = c.close < ema21_all[i] and ema21_all[i] <= ema55_all[i]
            s = 0
            if is_long:
                s += 20 if sweep_bull else (15 if recent_sweep_bull else 0)
                s += 15 if htf_bull else (10 if (htf1_bull or bar_bull_ema) else 0)
                s += 14 if (bos_bull or choch_bull) else (10 if recent_struct_bull else (5 if ms_dir == 1 else 0))
                s += 10 if in_bull_ob else 0
                s += 10 if in_bull_fvg else 0
                s += 8 if in_disc else 0
            else:
                s += 20 if sweep_bear else (15 if recent_sweep_bear else 0)
                s += 15 if htf_bear else (10 if (htf1_bear or bar_bear_ema) else 0)
                s += 14 if (bos_bear or choch_bear) else (10 if recent_struct_bear else (5 if ms_dir == -1 else 0))
                s += 10 if in_bear_ob else 0
                s += 10 if in_bear_fvg else 0
                s += 8 if in_prem else 0
            s += 10 if bar_kz else (5 if bar_sess else 0)
            s += 5 if atr > atr_ma else 0
            s -= 15 if atr > atr_ma * 3 else 0
            return min(max(s, 0), 100)

        bull_score = calc_score(True)
        bear_score = calc_score(False)

        # Momentum Filter
        mom_allow_long = True
        mom_allow_short = True
        if i >= mom_bars:
            mom_norm = (c.close - candles[i - mom_bars].close) / (atr * mom_bars)
            mom_win = candles[i - mom_bars + 1 : i + 1]
            b_cnt = sum(1 for x in mom_win if x.close > x.open)
            s_cnt = sum(1 for x in mom_win if x.close < x.open)
            dom_bull = (mom_norm > 1.5) or (b_cnt >= mom_bars * 0.7)
            dom_bear = (mom_norm < -1.5) or (s_cnt >= mom_bars * 0.7)
            mom_allow_long = not dom_bear
            mom_allow_short = not dom_bull

        eff_min = 52 if sensitivity == "Standard" else score_min
        if sensitivity == "Strict":
            raw_long = recent_sweep_bull and recent_struct_bull and (in_bull_ob or in_bull_fvg) and bull_score >= score_min
            raw_short = recent_sweep_bear and recent_struct_bear and (in_bear_ob or in_bear_fvg) and bear_score >= score_min
        elif sensitivity == "Aggressive":
            raw_long = bull_score >= eff_min and (ms_dir == 1 or recent_struct_bull)
            raw_short = bear_score >= eff_min and (ms_dir == -1 or recent_struct_bear)
        elif sensitivity == "Maximum":
            raw_long = bull_score >= 45
            raw_short = bear_score >= 45
        else:  # Standard
            raw_long = recent_sweep_bull and recent_struct_bull and bull_score >= eff_min
            raw_short = recent_sweep_bear and recent_struct_bear and bear_score >= eff_min

        sig_long = raw_long and mom_allow_long
        sig_short = raw_short and mom_allow_short
        fire_long = sig_long and (i - last_sig_bar > 5)
        fire_short = sig_short and (i - last_sig_bar > 5)

        if fire_long or fire_short:
            last_sig_bar = i
            sig_count_total += 1
            t_entry = round(c.close, 2)
            t_long = fire_long
            t_bar = i
            t_tp1_hit = False
            if fire_long:
                t_sl = round(c.close - atr * 1.0, 2)
                t_tp1 = round(c.close + atr * 1.0, 2)
                t_tp2 = round(c.close + atr * 2.0, 2)
                t_tp3 = round(c.close + atr * 3.0, 2)
            else:
                t_sl = round(c.close + atr * 1.0, 2)
                t_tp1 = round(c.close - atr * 1.0, 2)
                t_tp2 = round(c.close - atr * 2.0, 2)
                t_tp3 = round(c.close - atr * 3.0, 2)
        elif t_bar is not None and t_sl is not None and t_tp1 is not None and t_tp3 is not None and i > t_bar:
            hit_sl = (c.low <= t_sl) if t_long else (c.high >= t_sl)
            hit_tp3 = (c.high >= t_tp3) if t_long else (c.low <= t_tp3)
            expired = (i - t_bar) > 200
            if hit_sl or hit_tp3 or expired:
                if t_tp1_hit or hit_tp3:
                    stat_wins += 1
                else:
                    stat_losses += 1
                t_bar = None
                t_entry = None
                t_sl = None
                t_tp1 = None
                t_tp2 = None
                t_tp3 = None
            else:
                if (t_long and c.high >= t_tp1) or (not t_long and c.low <= t_tp1):
                    t_tp1_hit = True

        if i == n - 1:
            cur_bull_score = bull_score
            cur_bear_score = bear_score
            cur_sweep_lbl = (
                "SSL *"
                if sweep_bull
                else ("BSL *" if sweep_bear else ("SSL recent" if recent_sweep_bull else ("BSL recent" if recent_sweep_bear else "-")))
            )
            cur_in_bull_ob = in_bull_ob
            cur_in_bear_ob = in_bear_ob
            cur_in_bull_fvg = in_bull_fvg
            cur_in_bear_fvg = in_bear_fvg
            cur_in_bull_vi = in_bull_vi
            cur_in_bear_vi = in_bear_vi
            cur_in_prem = in_prem
            cur_in_disc = in_disc
            cur_fire_long = fire_long
            cur_fire_short = fire_short
            cur_sig_long = sig_long
            cur_sig_short = sig_short

    sig_lbl = (
        "BUY"
        if cur_fire_long
        else ("SELL" if cur_fire_short else ("BUY (wait)" if cur_sig_long else ("SELL (wait)" if cur_sig_short else "NONE")))
    )
    top_score = max(cur_bull_score, cur_bear_score)
    total_closed = stat_wins + stat_losses
    win_rate = round((stat_wins / total_closed) * 100, 1) if total_closed > 0 else 0.0

    # Build active chart zones mapped to the last 36 candles
    offset = max(0, n - 36)
    chart_zones: List[ChartZone] = []
    for z in ob_zones[-4:]:
        chart_zones.append(
            ChartZone(
                kind="OB",
                is_bull=z.is_bull,
                start_index=max(0, z.bar - offset),
                top=round(z.top, 2),
                bot=round(z.bot, 2),
                label="+OB" if z.is_bull else "-OB",
            )
        )
    for z in fvg_zones[-4:]:
        chart_zones.append(
            ChartZone(
                kind="FVG",
                is_bull=z.is_bull,
                start_index=max(0, z.bar - offset),
                top=round(z.top, 2),
                bot=round(z.bot, 2),
                label="FVG",
            )
        )
    for z in vi_zones[-3:]:
        chart_zones.append(
            ChartZone(
                kind="VI",
                is_bull=z.is_bull,
                start_index=max(0, z.bar - offset),
                top=round(z.top, 2),
                bot=round(z.bot, 2),
                label="VI",
            )
        )

    return SmcAnalysis(
        timeframe=timeframe.upper(),
        signal=sig_lbl,
        grade=_grade(top_score),
        score=top_score,
        htf_bias="BULL" if htf_bull else ("BEAR" if htf_bear else "NEUT"),
        structure="BULL" if ms_dir == 1 else ("BEAR" if ms_dir == -1 else "----"),
        zone="PREMIUM" if cur_in_prem else ("DISCOUNT" if cur_in_disc else "EQUIL"),
        bull_score=cur_bull_score,
        bear_score=cur_bear_score,
        session=sess_lbl,
        sweep=cur_sweep_lbl,
        ob_touch="BULL" if cur_in_bull_ob else ("BEAR" if cur_in_bear_ob else "NO"),
        fvg_touch="BULL" if cur_in_bull_fvg else ("BEAR" if cur_in_bear_fvg else "NO"),
        pdh=pdh,
        pdl=pdl,
        atr_14=round(atrs[-1], 2) if atrs else 0.0,
        wins=stat_wins,
        losses=stat_losses,
        win_rate=win_rate,
        sig_count=sig_count_total,
        sensitivity=sensitivity,
        active_trade=t_bar is not None,
        entry=t_entry,
        sl=t_sl,
        tp1=t_tp1,
        tp2=t_tp2,
        tp3=t_tp3,
        sb_window=_silver_bullet_window(),
        vi_touch="BULL" if cur_in_bull_vi else ("BEAR" if cur_in_bear_vi else "NO"),
        pwh=pwh,
        pwl=pwl,
        zones=chart_zones,
    )


def _rsi_series(values: List[float], period: int = 7) -> List[float]:
    if len(values) < 2:
        return [50.0] * len(values)
    out = [50.0]
    for i in range(1, len(values)):
        start = max(1, i - period + 1)
        deltas = [values[j] - values[j - 1] for j in range(start, i + 1)]
        gains = sum(d for d in deltas if d > 0) / period
        losses = sum(-d for d in deltas if d < 0) / period
        if losses == 0:
            out.append(100.0 if gains > 0 else 50.0)
        else:
            rs = gains / losses
            out.append(100.0 - (100.0 / (1.0 + rs)))
    return out


def compute_pro_scalper(
    candles: List[CandlePoint],
    timeframe: str = "1M",
    smc_signal: str = "NONE",
) -> ProScalperData:
    """Pro Scalper dynamic ATR-band & RSI(7) rejection engine."""
    if not candles:
        return ProScalperData(
            timeframe=timeframe,
            signal="HOLD",
            band_position="MID",
            upper_band=0.0,
            lower_band=0.0,
            ema_fast=0.0,
            rsi_7=50.0,
            tp_hits=0,
            win_rate=0.0,
            dual_confluence="WAIT",
            markers=[],
        )

    closes = [c.close for c in candles]
    ema21 = _ema_series(closes, 21)
    ema9 = _ema_series(closes, 9)
    atrs = _atr_series(candles, 14)
    rsi7 = _rsi_series(closes, 7)

    markers: List[ScalperMarker] = []
    last_sig_idx = -10
    open_dir: Optional[str] = None
    open_entry = 0.0
    tp_hits = 0
    losses = 0
    cur_signal = "HOLD"

    for i in range(len(candles)):
        c = candles[i]
        atr = max(atrs[i], 0.01)
        upper = ema21[i] + atr * 1.65
        lower = ema21[i] - atr * 1.65
        r = rsi7[i]

        # Check TP/SL for open scalp
        if open_dir == "BUY":
            if c.high >= open_entry + atr * 1.1:
                markers.append(ScalperMarker(index=i, type="TP", price=c.low))
                tp_hits += 1
                open_dir = None
            elif c.low <= open_entry - atr * 1.2:
                losses += 1
                open_dir = None
        elif open_dir == "SELL":
            if c.low <= open_entry - atr * 1.1:
                markers.append(ScalperMarker(index=i, type="TP", price=c.high))
                tp_hits += 1
                open_dir = None
            elif c.high >= open_entry + atr * 1.2:
                losses += 1
                open_dir = None

        # New scalp signal on band rejection + RSI(7) + candle confirmation
        if i >= 5 and (i - last_sig_idx) >= 4:
            buy_cond = (c.low <= lower * 1.001 or r <= 34) and c.close > c.open and ema9[i] >= ema9[i - 1] * 0.999
            sell_cond = (c.high >= upper * 0.999 or r >= 66) and c.close < c.open and ema9[i] <= ema9[i - 1] * 1.001
            if buy_cond:
                markers.append(ScalperMarker(index=i, type="BUY", price=c.low))
                last_sig_idx = i
                open_dir = "BUY"
                open_entry = c.close
                if i >= len(candles) - 2:
                    cur_signal = "BUY"
            elif sell_cond:
                markers.append(ScalperMarker(index=i, type="SELL", price=c.high))
                last_sig_idx = i
                open_dir = "SELL"
                open_entry = c.close
                if i >= len(candles) - 2:
                    cur_signal = "SELL"

    # Check current bar scalp state
    last_atr = max(atrs[-1], 0.01)
    upper_now = round(ema21[-1] + last_atr * 1.65, 2)
    lower_now = round(ema21[-1] - last_atr * 1.65, 2)
    last_close = closes[-1]

    if last_close >= upper_now * 0.998:
        band_pos = "UPPER BAND"
    elif last_close <= lower_now * 1.002:
        band_pos = "LOWER BAND"
    else:
        band_pos = "MID CHANNEL"

    if cur_signal == "HOLD":
        if open_dir in ("BUY", "SELL"):
            cur_signal = open_dir
        elif (
            rsi7[-1] >= 75
            and last_close >= upper_now * 0.998
            and ema9[-1] < ema9[-2]
            and not smc_signal.startswith("BUY")
        ):
            cur_signal = "SELL"
        elif (
            rsi7[-1] <= 25
            and last_close <= lower_now * 1.002
            and ema9[-1] > ema9[-2]
            and not smc_signal.startswith("SELL")
        ):
            cur_signal = "BUY"

    total = tp_hits + losses
    win_rate = round((tp_hits / total) * 100, 1) if total > 0 else 0.0

    if cur_signal == "BUY" and smc_signal.startswith("BUY"):
        dual = "SUPER BUY"
    elif cur_signal == "SELL" and smc_signal.startswith("SELL"):
        dual = "SUPER SELL"
    elif cur_signal in ("BUY", "SELL"):
        dual = f"SCALP {cur_signal}"
    else:
        dual = "WAIT"

    return ProScalperData(
        timeframe=timeframe.upper(),
        signal=cur_signal,
        band_position=band_pos,
        upper_band=upper_now,
        lower_band=lower_now,
        ema_fast=round(ema9[-1], 2),
        rsi_7=round(rsi7[-1], 1),
        tp_hits=tp_hits,
        win_rate=win_rate,
        dual_confluence=dual,
        markers=markers[-12:],
    )
