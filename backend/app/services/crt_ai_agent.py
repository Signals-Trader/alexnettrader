"""
Alex Netz Custom AI Agent — Deterministic if / else Rule Engine
Built directly from:
1. មេរៀន Strategy CRT.pdf (Candle Range Theory: Accumulation, Manipulation, Distribution,
   Valid vs Invalid Wick+Close, CRT+ Inside Bar, 3rd Candle Open / TBS, FVG / OTE > 50%,
   EST 1AM/5AM/9AM Windows, 50% TP1 & 100% TP2, Session Filter)
2. Candlestick Reversal Patterns.pdf (Hammer, Shooting Star, Bullish/Bearish Engulfing,
   Morning Star, Evening Star)
3. Risk & Reward Rules (R:R >= 1:1.5 / 1:2 gate, Risk % cap, XAUUSD Lot Sizing)
"""

from __future__ import annotations

from datetime import datetime, timezone
from typing import Any


def _calc_atr(candles: list[dict[str, Any]], period: int = 14) -> float:
    if len(candles) < 2:
        return 2.0
    trs: list[float] = []
    start = max(1, len(candles) - period)
    for i in range(start, len(candles)):
        h = float(candles[i]["high"])
        l = float(candles[i]["low"])
        pc = float(candles[i - 1]["close"])
        tr = max(h - l, abs(h - pc), abs(l - pc))
        trs.append(tr)
    return sum(trs) / len(trs) if trs else 2.0


def _detect_session(utc_hour: int) -> tuple[str, bool, str]:
    """CRT Session Filter + EST 1AM/5AM/9AM CRT Windows (if / else)"""
    est_hour = (utc_hour - 5) % 24
    if 1 <= est_hour < 3:
        return (
            "CRT 1AM-3AM EST (LDN Pre)",
            True,
            "ម៉ោង CRT 1AM-3AM EST (H1/H4 Candle 1-2) — ពេលល្អសម្រាប់រក Sweep និង Entry",
        )
    elif 3 <= est_hour < 5:
        return (
            "London Open (KZ)",
            True,
            "ម៉ោងបើកទីផ្សារ London (Kill Zone) — សមស្របខ្លាំងសម្រាប់ CRT",
        )
    elif 5 <= est_hour < 9:
        return (
            "CRT 5AM-9AM EST (Manipulation)",
            True,
            "ម៉ោង CRT 5AM-9AM EST (H4 Candle 2-3) — ម៉ោង Manipulation/Sweep និង Distribution",
        )
    elif 9 <= est_hour < 12:
        return (
            "CRT 9AM EST / NY Open (KZ)",
            True,
            "ម៉ោង 9AM EST (NY Kill Zone / Candle 3 Distribution) — សមស្របខ្លាំងសម្រាប់ CRT",
        )
    elif 12 <= est_hour < 15:
        return (
            "New York Active",
            True,
            "ទីផ្សារ New York កំពុងដំណើរការ — អាចតាមដាន CRT បាន",
        )
    else:
        return (
            "Asian / Off-Session",
            False,
            "ក្រៅម៉ោង London/NY (Accumulation) — គួររង់ចាំការ Sweep នៅម៉ោង 1AM/5AM/9AM EST",
        )


def _detect_candlestick_patterns(
    candles: list[dict[str, Any]],
    atr: float = 2.0,
) -> tuple[str, str, str]:
    """
    Detect Candlestick Reversal & Momentum Patterns (Lessons 2 & 5):
    Hammer, Inverted Hammer, Hanging Man, Shooting Star,
    Dragonfly Doji, Gravestone Doji, Long-legged Doji,
    Bullish/Bearish Marubozu, Bullish/Bearish Engulfing, Morning Star, Evening Star.
    Returns (pattern_name, bias ['BULL'|'BEAR'|'NONE'], detail_kh)
    """
    if len(candles) < 4:
        return "None", "NONE", "មិនទាន់មានទៀនគ្រប់សម្រាប់វាយតម្លៃ Pattern"

    p2 = candles[-4]
    p1 = candles[-3]
    c = candles[-2]

    def _stats(bar: dict[str, Any]) -> tuple[float, float, float, float, float, float, float, float]:
        o = float(bar["open"])
        h = float(bar["high"])
        l = float(bar["low"])
        cl = float(bar["close"])
        rng = max(0.01, h - l)
        body = abs(cl - o)
        uw = h - max(o, cl)
        lw = min(o, cl) - l
        return o, h, l, cl, rng, body, uw, lw

    c_o, c_h, c_l, c_c, c_rng, c_body, c_uw, c_lw = _stats(c)
    p1_o, p1_h, p1_l, p1_c, p1_rng, p1_body, _, _ = _stats(p1)
    p2_o, p2_h, p2_l, p2_c, p2_rng, p2_body, _, _ = _stats(p2)

    # Local 4-6 bar trend context for Hammer/Hanging Man & Inverted Hammer/Shooting Star
    ref_idx = max(0, len(candles) - 7)
    ref_close = float(candles[ref_idx]["close"])
    in_uptrend = p1_c > ref_close
    in_downtrend = p1_c < ref_close

    # 1. Morning Star (3-candle Bullish Reversal)
    if (
        p2_c < p2_o
        and p2_body >= p2_rng * 0.45
        and p1_body <= p2_body * 0.40
        and c_c > c_o
        and c_c >= (p2_o + p2_c) / 2.0
    ):
        return (
            "Morning Star",
            "BULL",
            "មាន Pattern Morning Star (ទៀន៣បញ្ជាក់ការត្រឡប់ឡើង Bullish)",
        )

    # 2. Evening Star (3-candle Bearish Reversal)
    if (
        p2_c > p2_o
        and p2_body >= p2_rng * 0.45
        and p1_body <= p2_body * 0.40
        and c_c < c_o
        and c_c <= (p2_o + p2_c) / 2.0
    ):
        return (
            "Evening Star",
            "BEAR",
            "មាន Pattern Evening Star (ទៀន៣បញ្ជាក់ការត្រឡប់ចុះ Bearish)",
        )

    # 3. Bullish Engulfing
    if p1_c < p1_o and c_c > c_o and c_o <= p1_c and c_c >= p1_o and c_body > p1_body:
        return (
            "Bullish Engulfing",
            "BULL",
            "មាន Pattern Bullish Engulfing (ទៀនបៃតងលេបទៀនក្រហម — កម្លាំងទិញខ្លាំង)",
        )

    # 4. Bearish Engulfing
    if p1_c > p1_o and c_c < c_o and c_o >= p1_c and c_c <= p1_o and c_body > p1_body:
        return (
            "Bearish Engulfing",
            "BEAR",
            "មាន Pattern Bearish Engulfing (ទៀនក្រហមលេបទៀនបៃតង — កម្លាំងលក់ខ្លាំង)",
        )

    # 4b. Piercing Pattern (2.3 - Bullish Reversal) & Dark Cloud Cover (2.4 - Bearish Reversal)
    if p1_c < p1_o and c_c > c_o and c_o < p1_c and c_c > (p1_o + p1_c) / 2.0 and c_c < p1_o:
        return (
            "Piercing Pattern",
            "BULL",
            "មាន Piercing Pattern (ទៀនបៃតងបិទលើស 50% នៃទៀនក្រហមមុន — Bullish Reversal)",
        )
    if p1_c > p1_o and c_c < c_o and c_o > p1_c and c_c < (p1_o + p1_c) / 2.0 and c_c > p1_o:
        return (
            "Dark Cloud Cover",
            "BEAR",
            "មាន Dark Cloud Cover (ទៀនក្រហមបិទក្រោម 50% នៃទៀនបៃតងមុន — Bearish Reversal)",
        )

    # 4c. Tweezer Bottoms (2.5) & Tweezer Tops (2.6)
    tol = max(0.15, atr * 0.12)
    if p1_c < p1_o and c_c > c_o and abs(c_l - p1_l) <= tol:
        return (
            "Tweezer Bottoms",
            "BULL",
            "មាន Tweezer Bottoms (Low ស្មើគ្នា — តំបន់ Support រឹងមាំ សញ្ញា Bullish)",
        )
    if p1_c > p1_o and c_c < c_o and abs(c_h - p1_h) <= tol:
        return (
            "Tweezer Tops",
            "BEAR",
            "មាន Tweezer Tops (High ស្មើគ្នា — តំបន់ Resistance រឹងមាំ សញ្ញា Bearish)",
        )

    # 4d. Matching Low (2.7) & Matching High (2.8)
    if p1_c < p1_o and c_c < c_o and abs(c_l - p1_l) <= tol and in_downtrend:
        return (
            "Matching Low",
            "BULL",
            "មាន Matching Low (ទៀនក្រហម២ប៉ះ Support ស្មើគ្នា — កម្លាំងលក់ខ្សោយ)",
        )
    if p1_c > p1_o and c_c > c_o and abs(c_h - p1_h) <= tol and in_uptrend:
        return (
            "Matching High",
            "BEAR",
            "មាន Matching High (ទៀនបៃតង២ប៉ះ Resistance ស្មើគ្នា — កម្លាំងទិញខ្សោយ)",
        )

    # 4e. Bullish Harami (2.9), Harami Cross Bullish (2.11) & Bearish Harami (2.10)
    if p1_c < p1_o and p1_body >= p1_rng * 0.45 and max(c_o, c_c) < p1_o and min(c_o, c_c) > p1_c:
        if c_body <= c_rng * 0.12:
            return (
                "Bullish Harami Cross",
                "BULL",
                "មាន Bullish Harami Cross (Doji ក្នុងទៀនក្រហមធំ — សញ្ញាបត់ឡើង)",
            )
        if c_c > c_o:
            return (
                "Bullish Harami",
                "BULL",
                "មាន Bullish Harami (ទៀនបៃតងតូចក្នុងទៀនក្រហមធំ — កម្លាំងលក់ខ្សោយ)",
            )
    if p1_c > p1_o and p1_body >= p1_rng * 0.45 and c_c < c_o and max(c_o, c_c) < p1_c and min(c_o, c_c) > p1_o:
        return (
            "Bearish Harami",
            "BEAR",
            "មាន Bearish Harami (ទៀនក្រហមតូចក្នុងទៀនបៃតងធំ — កម្លាំងទិញខ្សោយ)",
        )

    # 5. Dragonfly Doji & Gravestone Doji & Long-legged Doji
    if c_body <= c_rng * 0.12:
        if c_lw >= c_rng * 0.60 and c_uw <= c_rng * 0.12:
            if in_uptrend:
                return (
                    "Bearish Dragonfly Doji",
                    "BEAR",
                    "មាន Bearish Dragonfly Doji នៅចុង Uptrend — ប្រយ័ត្ន Reversal ចុះ",
                )
            return (
                "Dragonfly Doji",
                "BULL",
                "មាន Dragonfly Doji (រាងអក្សរ T) — Buyers ទាញតម្លៃឡើងវិញខ្លាំង (Bullish Reversal)",
            )
        if c_uw >= c_rng * 0.60 and c_lw <= c_rng * 0.12:
            return (
                "Gravestone Doji",
                "BEAR",
                "មាន Gravestone Doji (ឈើចិញ្ចើមផ្នូរ) — Sellers ទាញតម្លៃចុះវិញខ្លាំង (Bearish Reversal)",
            )
        if c_uw >= c_rng * 0.30 and c_lw >= c_rng * 0.30:
            return (
                "Long-legged Doji",
                "NONE",
                "មាន Long-legged Doji — ទីផ្សារសង្ស័យខ្លាំង (Indecision) គួររង់ចាំទៀនបញ្ជាក់",
            )

    # 6. Hammer (bottom) vs Hanging Man (top)
    if c_lw >= max(0.01, c_body) * 2.0 and c_lw >= c_rng * 0.55 and c_uw <= c_rng * 0.15 and c_body <= c_rng * 0.35:
        if in_uptrend:
            return (
                "Hanging Man",
                "BEAR",
                "មាន Pattern Hanging Man នៅចុង Uptrend — សញ្ញា Bearish Reversal",
            )
        return (
            "Hammer",
            "BULL",
            "មាន Pattern Hammer (កន្ទុយក្រោមវែងបដិសេធតម្លៃចុះ — សញ្ញា Bullish)",
        )

    # 7. Inverted Hammer (bottom) vs Shooting Star (top)
    if c_uw >= max(0.01, c_body) * 2.0 and c_uw >= c_rng * 0.55 and c_lw <= c_rng * 0.15 and c_body <= c_rng * 0.35:
        if in_downtrend:
            return (
                "Inverted Hammer",
                "BULL",
                "មាន Pattern Inverted Hammer នៅចុង Downtrend — កម្លាំងលក់ចាប់ផ្តើមខ្សោយ (Bullish Reversal)",
            )
        return (
            "Shooting Star",
            "BEAR",
            "មាន Pattern Shooting Star (កន្ទុយលើវែងបដិសេធតម្លៃឡើង — សញ្ញា Bearish)",
        )

    # 8. Bullish / Bearish Marubozu (Strong Momentum)
    if c_body >= c_rng * 0.85:
        if c_c > c_o:
            return (
                "Bullish Marubozu",
                "BULL",
                "មាន Bullish Marubozu — កម្លាំងទិញខ្លាំងពេញទំហឹង (Momentum ឡើង)",
            )
        if c_c < c_o:
            return (
                "Bearish Marubozu",
                "BEAR",
                "មាន Bearish Marubozu — កម្លាំងលក់ខ្លាំងពេញទំហឹង (Momentum ចុះ)",
            )

    # 9. Bullish / Bearish Belt Hold (1.16 & 1.17)
    if c_body >= c_rng * 0.65:
        if c_c > c_o and c_lw <= c_rng * 0.08 and c_uw <= c_rng * 0.22 and in_downtrend:
            return (
                "Bullish Belt Hold",
                "BULL",
                "មាន Bullish Belt Hold នៅចុង Downtrend — Buyers គ្រប់គ្រងទីផ្សារ (Reversal ឡើង)",
            )
        if c_c < c_o and c_uw <= c_rng * 0.08 and c_lw <= c_rng * 0.22 and in_uptrend:
            return (
                "Bearish Belt Hold",
                "BEAR",
                "មាន Bearish Belt Hold នៅចុង Uptrend — Sellers គ្រប់គ្រងទីផ្សារ (Reversal ចុះ)",
            )

    # 10. Long White / Long Black Momentum Candle (1.12 & 1.13)
    if c_body >= c_rng * 0.68 and c_rng >= max(0.5, atr * 1.15):
        if c_c > c_o:
            return (
                "Long White Candle",
                "BULL",
                "មាន Long White Candle — Momentum ឡើងខ្លាំង (Bullish Continuation/Reversal)",
            )
        if c_c < c_o:
            return (
                "Long Black Candle",
                "BEAR",
                "មាន Long Black Candle — Momentum ចុះខ្លាំង (Bearish Continuation/Reversal)",
            )

    # 11. High Wave Candle (1.15) & Spinning Top (1.9)
    if c_body <= c_rng * 0.28 and c_uw >= c_rng * 0.25 and c_lw >= c_rng * 0.25:
        if c_rng >= max(0.5, atr * 1.1) and c_body <= c_rng * 0.18:
            return (
                "High Wave Candle",
                "NONE",
                "មាន High Wave Candle (រលកខ្ពស់) — ការប្រយុទ្ធខ្លាំង រង់ចាំទៀនបញ្ជាក់បន្ទាប់",
            )
        return (
            "Spinning Top",
            "NONE",
            "មាន Spinning Top — ទីផ្សារសង្ស័យ/ឈប់សម្រាក (Indecision)",
        )

    return "None", "NONE", "មិនទាន់មាន Candlestick Reversal Pattern ច្បាស់លាស់ទេ"


def _detect_fvg(candles: list[dict[str, Any]], direction: str) -> tuple[bool, float, float]:
    """Detect most recent Fair Value Gap (FVG) in last 15 candles for BUY/SELL."""
    if len(candles) < 4 or direction not in ("BUY", "SELL"):
        return False, 0.0, 0.0
    start = max(2, len(candles) - 15)
    for i in range(len(candles) - 1, start - 1, -1):
        b0 = candles[i - 2]
        b2 = candles[i]
        if direction == "BUY" and float(b0["high"]) < float(b2["low"]):
            return True, round(float(b0["high"]), 2), round(float(b2["low"]), 2)
        if direction == "SELL" and float(b0["low"]) > float(b2["high"]):
            return True, round(float(b2["high"]), 2), round(float(b0["low"]), 2)
    return False, 0.0, 0.0


def _detect_order_block(
    candles: list[dict[str, Any]],
    current_price: float,
    atr: float,
) -> dict[str, Any]:
    """
    Order Block (OB) Mitigation Detector (from Lesson 4):
    - Bullish OB: last bearish candle before strong bullish impulse -> BUY when price mitigates OB
    - Bearish OB: last bullish candle before strong bearish impulse -> SELL when price mitigates OB
    """
    if len(candles) < 6:
        return {"hit": False, "action": "NONE", "ob_low": 0.0, "ob_high": 0.0, "detail_kh": "មិនទាន់មាន Order Block (OB) ច្បាស់លាស់"}

    sl_buf = max(0.8, round(atr * 0.25, 2))
    start = max(0, len(candles) - 30)
    for i in range(len(candles) - 3, start - 1, -1):
        ob = candles[i]
        imp = candles[i + 1]
        ob_o, ob_h, ob_l, ob_c = float(ob["open"]), float(ob["high"]), float(ob["low"]), float(ob["close"])
        imp_body = abs(float(imp["close"]) - float(imp["open"]))
        if imp_body < max(0.8, atr * 0.85):
            continue

        # Bullish OB: bearish candle followed by strong bullish impulse closing above OB high
        if ob_c < ob_o and float(imp["close"]) > ob_h:
            if (ob_l - sl_buf * 0.2) <= current_price <= ob_h:
                return {
                    "hit": True,
                    "action": "BUY",
                    "ob_low": round(ob_l, 2),
                    "ob_high": round(ob_h, 2),
                    "sl": round(ob_l - sl_buf, 2),
                    "detail_kh": f"តម្លៃចុះមកប៉ះ Bullish OB ({ob_l:.2f}-{ob_h:.2f}) — ចំណុច ENTRY BUY LONG!",
                }

        # Bearish OB: bullish candle followed by strong bearish impulse closing below OB low
        if ob_c > ob_o and float(imp["close"]) < ob_l:
            if ob_l <= current_price <= (ob_h + sl_buf * 0.2):
                return {
                    "hit": True,
                    "action": "SELL",
                    "ob_low": round(ob_l, 2),
                    "ob_high": round(ob_h, 2),
                    "sl": round(ob_h + sl_buf, 2),
                    "detail_kh": f"តម្លៃឡើងមកប៉ះ Bearish OB ({ob_l:.2f}-{ob_h:.2f}) — ចំណុច ENTRY SELL!",
                }

    return {"hit": False, "action": "NONE", "ob_low": 0.0, "ob_high": 0.0, "detail_kh": "តម្លៃមិនទាន់ប៉ះតំបន់ Order Block (OB) ទេ"}


def _detect_market_structure_bos(
    candles: list[dict[str, Any]],
    current_price: float,
    atr: float,
) -> dict[str, Any]:
    """
    Market Structure + BOS Engine (Lesson 3: BUY @Low HL+HH+BOS / SELL @High LH+LL+BOS).
    Returns bias ('BULL'|'BEAR'|'NONE'), setup_action ('BUY'|'SELL'|'NONE'),
    tag, sl, tp1, tp2, detail_kh.
    """
    if len(candles) < 12:
        return {
            "bias": "NONE",
            "setup_action": "NONE",
            "tag": "NEUTRAL",
            "sl": 0.0,
            "tp1": 0.0,
            "tp2": 0.0,
            "detail_kh": "ទិន្នន័យទៀនមិនទាន់គ្រប់សម្រាប់វាយតម្លៃ Structure (HH/HL/LH/LL)",
        }

    window = candles[-50:]
    swing_highs: list[tuple[int, float]] = []
    swing_lows: list[tuple[int, float]] = []

    for i in range(2, len(window) - 2):
        h = float(window[i]["high"])
        l = float(window[i]["low"])
        if (
            h >= float(window[i - 1]["high"])
            and h >= float(window[i - 2]["high"])
            and h >= float(window[i + 1]["high"])
            and h >= float(window[i + 2]["high"])
        ):
            swing_highs.append((i, h))
        if (
            l <= float(window[i - 1]["low"])
            and l <= float(window[i - 2]["low"])
            and l <= float(window[i + 1]["low"])
            and l <= float(window[i + 2]["low"])
        ):
            swing_lows.append((i, l))

    if len(swing_highs) < 2 or len(swing_lows) < 2:
        return {
            "bias": "NONE",
            "setup_action": "NONE",
            "tag": "SIDEWAYS",
            "sl": 0.0,
            "tp1": 0.0,
            "tp2": 0.0,
            "detail_kh": "ទីផ្សារមិនទាន់បង្កើត Swing HH/HL ឬ LH/LL ច្បាស់លាស់ទេ",
        }

    prev_sh, last_sh = swing_highs[-2][1], swing_highs[-1][1]
    prev_sl, last_sl = swing_lows[-2][1], swing_lows[-1][1]
    last_close = float(window[-2]["close"])
    sl_buf = max(0.8, round(atr * 0.25, 2))

    # Bullish BOS: HH + HL or recent close broke above last swing high
    bull_bos = (last_sh > prev_sh and last_sl > prev_sl) or (last_close > last_sh)
    # Bearish BOS: LH + LL or recent close broke below last swing low
    bear_bos = (last_sh < prev_sh and last_sl < prev_sl) or (last_close < last_sl)

    if bull_bos and not bear_bos:
        leg = max(1.0, last_sh - last_sl)
        # Pullback into HL / Discount zone (below 65% of leg, above last_sl)
        in_buy_zone = last_sl < current_price <= (last_sl + leg * 0.65)
        sl = round(last_sl - sl_buf, 2)
        tp1 = round(last_sh, 2)
        tp2 = round(last_sh + leg * 0.5, 2)
        if in_buy_zone:
            return {
                "bias": "BULL",
                "setup_action": "BUY",
                "tag": "BOS • BUY @HL",
                "sl": sl,
                "tp1": tp1,
                "tp2": tp2,
                "detail_kh": f"Bullish BOS (HH={last_sh:.2f}, HL={last_sl:.2f}) — តម្លៃចុះមកតំបន់ BUY @Low (HL)!",
            }
        return {
            "bias": "BULL",
            "setup_action": "NONE",
            "tag": "BULLISH BOS (HH/HL)",
            "sl": sl,
            "tp1": tp1,
            "tp2": tp2,
            "detail_kh": f"ទំនោរឡើង Bullish BOS (HH={last_sh:.2f}, HL={last_sl:.2f}) — រង់ចាំ Pullback មក HL ដើម្បី BUY",
        }

    if bear_bos and not bull_bos:
        leg = max(1.0, last_sh - last_sl)
        # Pullback into LH / Premium zone (above 35% of leg, below last_sh)
        in_sell_zone = (last_sh - leg * 0.65) <= current_price < last_sh
        sl = round(last_sh + sl_buf, 2)
        tp1 = round(last_sl, 2)
        tp2 = round(last_sl - leg * 0.5, 2)
        if in_sell_zone:
            return {
                "bias": "BEAR",
                "setup_action": "SELL",
                "tag": "BOS • SELL @LH",
                "sl": sl,
                "tp1": tp1,
                "tp2": tp2,
                "detail_kh": f"Bearish BOS (LH={last_sh:.2f}, LL={last_sl:.2f}) — តម្លៃឡើងមកតំបន់ SELL @High (LH)!",
            }
        return {
            "bias": "BEAR",
            "setup_action": "NONE",
            "tag": "BEARISH BOS (LH/LL)",
            "sl": sl,
            "tp1": tp1,
            "tp2": tp2,
            "detail_kh": f"ទំនោរចុះ Bearish BOS (LH={last_sh:.2f}, LL={last_sl:.2f}) — រង់ចាំ Pullback មក LH ដើម្បី SELL",
        }

    # CHoCH (Change of Character): prior downtrend (LH/LL) broken above last_sh, or prior uptrend (HH/HL) broken below last_sl
    if last_sh < prev_sh and last_sl < prev_sl and last_close > last_sh:
        leg = max(1.0, last_sh - last_sl)
        return {
            "bias": "BULL",
            "setup_action": "BUY",
            "tag": "CHoCH • BULLISH",
            "sl": round(last_sl - sl_buf, 2),
            "tp1": round(last_sh + leg * 0.5, 2),
            "tp2": round(last_sh + leg * 1.2, 2),
            "detail_kh": f"Bullish CHoCH! តម្លៃទម្លុះលើ LH ({last_sh:.2f}) ប្តូរពី Downtrend ទៅ Uptrend — ចំណុច BUY!",
        }
    if last_sh > prev_sh and last_sl > prev_sl and last_close < last_sl:
        leg = max(1.0, last_sh - last_sl)
        return {
            "bias": "BEAR",
            "setup_action": "SELL",
            "tag": "CHoCH • BEARISH",
            "sl": round(last_sh + sl_buf, 2),
            "tp1": round(last_sl - leg * 0.5, 2),
            "tp2": round(last_sl - leg * 1.2, 2),
            "detail_kh": f"Bearish CHoCH! តម្លៃទម្លុះក្រោម HL ({last_sl:.2f}) ប្តូរពី Uptrend ទៅ Downtrend — ចំណុច SELL!",
        }

    return {
        "bias": "NONE",
        "setup_action": "NONE",
        "tag": "CONSOLIDATION",
        "sl": 0.0,
        "tp1": 0.0,
        "tp2": 0.0,
        "detail_kh": "Structure កំពុងប្តូរទិសដៅ (មិនទាន់មាន BOS ច្បាស់លាស់)",
    }


def run_crt_ai_agent(
    candles: list[dict[str, Any]],
    timeframe: str = "1H",
    balance: float = 1000.0,
    risk_pct: float = 1.0,
    live_price: float | None = None,
) -> dict[str, Any]:
    """
    Pure if / else AI Agent evaluating XAUUSD CRT Strategy + Risk & Reward.
    """
    tf = timeframe.upper()
    if len(candles) < 4:
        return {
            "agent_name": "Alex Netz AI Agent (CRT + R:R)",
            "timeframe": tf,
            "price": live_price or 0.0,
            "action": "WAIT",
            "action_kh": "រង់ចាំ (ទិន្នន័យមិនទាន់គ្រប់)",
            "crt_phase": "Accumulation",
            "crt_high": 0.0,
            "crt_low": 0.0,
            "crt_mid": 0.0,
            "entry": 0.0,
            "sl": 0.0,
            "tp1": 0.0,
            "tp2": 0.0,
            "rr_tp1": 0.0,
            "rr_tp2": 0.0,
            "risk_pct": risk_pct,
            "risk_amount": round(balance * risk_pct / 100.0, 2),
            "lot_size": 0.01,
            "confidence": 20,
            "session_name": "Unknown",
            "summary_kh": "មិនទាន់មានទិន្នន័យទៀនគ្រប់គ្រាន់ដើម្បីវិភាគ CRT នៅឡើយទេ។",
            "rules": [],
        }

    # Reference CRT candles:
    # c1 = Candle 1 (Accumulation Range: CRT H & CRT L)
    # c2 = Candle 2 (Manipulation / Sweep & Close check)
    # c3 = Candle 3 (Current live Distribution candle)
    c1 = candles[-3]
    c2 = candles[-2]
    c3 = candles[-1]
    crt_model = "3-Candle CRT"

    # CRT+ Inside Bar check (Lesson 1 Page 9):
    # If c2 is inside c1, look back up to 3 prior candles for a Mother Candle swept by c2
    if float(c2["high"]) <= float(c1["high"]) and float(c2["low"]) >= float(c1["low"]):
        for idx in range(max(0, len(candles) - 6), len(candles) - 3):
            mother = candles[idx]
            m_h = float(mother["high"])
            m_l = float(mother["low"])
            if float(c2["high"]) > m_h or float(c2["low"]) < m_l:
                c1 = mother
                crt_model = "CRT+ Inside Bar"
                break

    c1_h = float(c1["high"])
    c1_l = float(c1["low"])
    crt_mid = round((c1_h + c1_l) / 2.0, 2)
    crt_range = max(0.01, c1_h - c1_l)

    c2_o = float(c2["open"])
    c2_h = float(c2["high"])
    c2_l = float(c2["low"])
    c2_c = float(c2["close"])
    c3_o = float(c3["open"])

    current_price = round(float(live_price if live_price is not None else c3["close"]), 2)
    atr = _calc_atr(candles, 14)
    sl_buffer = max(0.8, round(atr * 0.25, 2))

    now_utc = datetime.now(timezone.utc)
    session_name, session_ok, session_detail = _detect_session(now_utc.hour)

    rules: list[dict[str, str]] = []

    # RULE 1: Accumulation Range (Candle 1)
    min_valid_range = max(0.5, atr * 0.35)
    if crt_range >= min_valid_range:
        rules.append({
            "id": "crt_range",
            "title_kh": "១. ទៀនទី១ (Accumulation CRT Range)",
            "status": "PASS",
            "detail_kh": f"CRT H = {c1_h:.2f} | 50% = {crt_mid:.2f} | CRT L = {c1_l:.2f} (ទំហំ {crt_range:.2f}$)",
        })
    else:
        rules.append({
            "id": "crt_range",
            "title_kh": "១. ទៀនទី១ (Accumulation CRT Range)",
            "status": "WARN",
            "detail_kh": f"ទំហំទៀនទី១ តូចពេក ({crt_range:.2f}$) — ទីផ្សារកំពុងស្ងាត់",
        })

    # RULE 2 & 3: Manipulation Sweep + Valid/Invalid Close (if / else from PDF Page 6)
    swept_high = c2_h > c1_h or float(c3["high"]) > c1_h
    swept_low = c2_l < c1_l or float(c3["low"]) < c1_l

    # Check Candle 2 sweep + close inside CRT H / CRT L
    c2_swept_high = c2_h > c1_h
    c2_swept_low = c2_l < c1_l
    c2_closed_inside = c1_l <= c2_c <= c1_h

    action = "WAIT"
    crt_phase = "Accumulation"
    action_kh = "រង់ចាំ (WAIT)"
    confidence = 35

    entry = current_price
    sl = 0.0
    tp1 = crt_mid
    tp2 = 0.0

    if c2_swept_high and not c2_swept_low:
        if c2_c <= c1_h:
            # VALID BEARISH CRT: Swept CRT H with Wick and Closed BACK INSIDE
            action = "SELL"
            crt_phase = "Distribution"
            action_kh = "លក់ (SELL • VALID CRT)"
            confidence = 78 if session_ok else 65
            sl = round(c2_h + sl_buffer, 2)
            tp1 = crt_mid
            tp2 = round(c1_l, 2)
            rules.append({
                "id": "crt_sweep",
                "title_kh": "២. ទៀនទី២ (Manipulation Sweep)",
                "status": "PASS",
                "detail_kh": f"បាន Sweep លើ CRT H ({c1_h:.2f}) ដល់ {c2_h:.2f} រួចទាញក្បាលចុះ",
            })
            rules.append({
                "id": "crt_valid_close",
                "title_kh": "៣. លក្ខខណ្ឌ Close (Valid vs Invalid)",
                "status": "PASS",
                "detail_kh": f"VALID CRT: ទៀនទី២ Close ({c2_c:.2f}) ចូលក្នុង Range វិញ -> អនុញ្ញាតឱ្យរក SELL",
            })
        else:
            # INVALID CRT: Closed ABOVE CRT H
            action = "INVALID_CRT"
            crt_phase = "Invalid Breakout"
            action_kh = "ហាមចូល (INVALID CRT)"
            confidence = 15
            rules.append({
                "id": "crt_sweep",
                "title_kh": "២. ទៀនទី២ (Manipulation Sweep)",
                "status": "WARN",
                "detail_kh": f"បានទម្លុះលើ CRT H ({c1_h:.2f}) ដល់ {c2_h:.2f}",
            })
            rules.append({
                "id": "crt_valid_close",
                "title_kh": "៣. លក្ខខណ្ឌ Close (Valid vs Invalid)",
                "status": "FAIL",
                "detail_kh": f"INVALID CRT: ទៀន Close លើស CRT H ({c2_c:.2f} > {c1_h:.2f}) — កុំចូល SELL ដាច់ខាត!",
            })

    elif c2_swept_low and not c2_swept_high:
        if c2_c >= c1_l:
            # VALID BULLISH CRT: Swept CRT L with Wick and Closed BACK INSIDE
            action = "BUY"
            crt_phase = "Distribution"
            action_kh = "ទិញ (BUY • VALID CRT)"
            confidence = 78 if session_ok else 65
            sl = round(c2_l - sl_buffer, 2)
            tp1 = crt_mid
            tp2 = round(c1_h, 2)
            rules.append({
                "id": "crt_sweep",
                "title_kh": "២. ទៀនទី២ (Manipulation Sweep)",
                "status": "PASS",
                "detail_kh": f"បាន Sweep ក្រោម CRT L ({c1_l:.2f}) ដល់ {c2_l:.2f} រួចទាញក្បាលឡើង",
            })
            rules.append({
                "id": "crt_valid_close",
                "title_kh": "៣. លក្ខខណ្ឌ Close (Valid vs Invalid)",
                "status": "PASS",
                "detail_kh": f"VALID CRT: ទៀនទី២ Close ({c2_c:.2f}) ចូលក្នុង Range វិញ -> អនុញ្ញាតឱ្យរក BUY",
            })
        else:
            # INVALID CRT: Closed BELOW CRT L
            action = "INVALID_CRT"
            crt_phase = "Invalid Breakout"
            action_kh = "ហាមចូល (INVALID CRT)"
            confidence = 15
            rules.append({
                "id": "crt_sweep",
                "title_kh": "២. ទៀនទី២ (Manipulation Sweep)",
                "status": "WARN",
                "detail_kh": f"បានទម្លុះក្រោម CRT L ({c1_l:.2f}) ដល់ {c2_l:.2f}",
            })
            rules.append({
                "id": "crt_valid_close",
                "title_kh": "៣. លក្ខខណ្ឌ Close (Valid vs Invalid)",
                "status": "FAIL",
                "detail_kh": f"INVALID CRT: ទៀន Close ក្រោម CRT L ({c2_c:.2f} < {c1_l:.2f}) — កុំចូល BUY ដាច់ខាត!",
            })

    elif c2_swept_high and c2_swept_low:
        # Outside bar swept both sides — noisy manipulation
        action = "WAIT"
        crt_phase = "Manipulation"
        action_kh = "រង់ចាំ (Sweep ទាំងសងខាង)"
        confidence = 25
        rules.append({
            "id": "crt_sweep",
            "title_kh": "២. ទៀនទី២ (Manipulation Sweep)",
            "status": "FAIL",
            "detail_kh": "ទៀនទី២ Sweep ទាំង CRT H និង CRT L — ទីផ្សាររញ៉េរញ៉ៃ គួររង់ចាំ",
        })
        rules.append({
            "id": "crt_valid_close",
            "title_kh": "៣. លក្ខខណ្ឌ Close (Valid vs Invalid)",
            "status": "WARN",
            "detail_kh": "មិនមានទិសដៅច្បាស់លាស់ — រង់ចាំទៀនបន្ទាប់",
        })

    else:
        # Neither side swept yet (still Inside Bar / Accumulation)
        crt_phase = "Manipulation" if (swept_high or swept_low) else "Accumulation"
        rules.append({
            "id": "crt_sweep",
            "title_kh": "២. ទៀនទី២ (Manipulation Sweep)",
            "status": "WARN",
            "detail_kh": f"មិនទាន់ Sweep CRT H ({c1_h:.2f}) ឬ CRT L ({c1_l:.2f}) ទេ — កំពុងរង់ចាំ",
        })
        rules.append({
            "id": "crt_valid_close",
            "title_kh": "៣. លក្ខខណ្ឌ Close (Valid vs Invalid)",
            "status": "WARN",
            "detail_kh": "រង់ចាំទៀន Sweep ក្បាល/កន្ទុយ រួច Close ចូលក្នុង Range វិញ",
        })

    # RULE 4: Wick Rejection / Confirmation Check
    c2_range = max(0.01, c2_h - c2_l)
    upper_wick = c2_h - max(c2_o, c2_c)
    lower_wick = min(c2_o, c2_c) - c2_l
    if action == "SELL":
        wick_ratio = upper_wick / c2_range
        if wick_ratio >= 0.25:
            confidence += 8
            rules.append({
                "id": "crt_confirm",
                "title_kh": "៤. ការបញ្ជាក់ Wick Rejection (LTF)",
                "status": "PASS",
                "detail_kh": f"មាន Upper Wick បដិសេធតម្លៃ {wick_ratio*100:.0f}% — បញ្ជាក់កម្លាំងលក់",
            })
        else:
            rules.append({
                "id": "crt_confirm",
                "title_kh": "៤. ការបញ្ជាក់ Wick Rejection (LTF)",
                "status": "WARN",
                "detail_kh": f"Upper Wick នៅតិច ({wick_ratio*100:.0f}%) — គួរចូលតិច ឬរង់ចាំ FVG 5M",
            })
    elif action == "BUY":
        wick_ratio = lower_wick / c2_range
        if wick_ratio >= 0.25:
            confidence += 8
            rules.append({
                "id": "crt_confirm",
                "title_kh": "៤. ការបញ្ជាក់ Wick Rejection (LTF)",
                "status": "PASS",
                "detail_kh": f"មាន Lower Wick បដិសេធតម្លៃ {wick_ratio*100:.0f}% — បញ្ជាក់កម្លាំងទិញ",
            })
        else:
            rules.append({
                "id": "crt_confirm",
                "title_kh": "៤. ការបញ្ជាក់ Wick Rejection (LTF)",
                "status": "WARN",
                "detail_kh": f"Lower Wick នៅតិច ({wick_ratio*100:.0f}%) — គួរចូលតិច ឬរង់ចាំ FVG 5M",
            })
    else:
        rules.append({
            "id": "crt_confirm",
            "title_kh": "៤. ការបញ្ជាក់ Wick Rejection (LTF)",
            "status": "WARN",
            "detail_kh": "មិនទាន់មានសញ្ញាបញ្ជាក់ BUY/SELL ច្បាស់លាស់",
        })

    # RULE 5: Candlestick Reversal Pattern (Lesson 2: Hammer, Shooting Star, Engulfing, Morning/Evening Star)
    pattern_name, pattern_bias, pattern_detail = _detect_candlestick_patterns(candles, atr)
    if action == "BUY" and pattern_bias == "BULL":
        confidence += 8
        rules.append({
            "id": "candlestick_pattern",
            "title_kh": f"៥. Candlestick Reversal ({pattern_name})",
            "status": "PASS",
            "detail_kh": pattern_detail,
        })
    elif action == "SELL" and pattern_bias == "BEAR":
        confidence += 8
        rules.append({
            "id": "candlestick_pattern",
            "title_kh": f"៥. Candlestick Reversal ({pattern_name})",
            "status": "PASS",
            "detail_kh": pattern_detail,
        })
    elif action in ("BUY", "SELL") and pattern_bias != "NONE":
        confidence -= 6
        rules.append({
            "id": "candlestick_pattern",
            "title_kh": f"៥. Candlestick Reversal ({pattern_name})",
            "status": "WARN",
            "detail_kh": f"{pattern_detail} — ផ្ទុយទិសដៅ {action} គួរប្រុងប្រយ័ត្ន",
        })
    else:
        rules.append({
            "id": "candlestick_pattern",
            "title_kh": f"៥. Candlestick Reversal ({pattern_name})",
            "status": "PASS" if pattern_bias != "NONE" else "WARN",
            "detail_kh": pattern_detail,
        })

    # RULE 6: CRT Entry Model — 3rd Candle Open (TBS), FVG & OTE > 50% (Lesson 1 Pages 4, 7, 8, 10, 11)
    has_fvg, fvg_bot, fvg_top = _detect_fvg(candles, action)
    if action == "SELL":
        in_premium = current_price >= crt_mid
        above_c3_open = current_price >= c3_o
        in_fvg = has_fvg and (fvg_bot <= current_price <= fvg_top)
        if above_c3_open or in_premium or in_fvg:
            confidence += 6
            fvg_note = f" + FVG ({fvg_bot:.2f}-{fvg_top:.2f})" if has_fvg else ""
            rules.append({
                "id": "crt_entry_model",
                "title_kh": "៦. ចំណុចចូល CRT (3rd Open / FVG / >50%)",
                "status": "PASS",
                "detail_kh": f"តម្លៃ ({current_price:.2f}) នៅលើ Open ទៀនទី៣ ({c3_o:.2f}) ឬ Premium (>50%){fvg_note} — ចំណុច Sell ល្អ",
            })
        else:
            rules.append({
                "id": "crt_entry_model",
                "title_kh": "៦. ចំណុចចូល CRT (3rd Open / FVG / >50%)",
                "status": "WARN",
                "detail_kh": f"តម្លៃធ្លាក់ក្រោម Open ទៀនទី៣ ({c3_o:.2f}) ហើយ — គួររង់ចាំ Pullback ឡើងទៅ >50% ឬ FVG",
            })
    elif action == "BUY":
        in_discount = current_price <= crt_mid
        below_c3_open = current_price <= c3_o
        in_fvg = has_fvg and (fvg_bot <= current_price <= fvg_top)
        if below_c3_open or in_discount or in_fvg:
            confidence += 6
            fvg_note = f" + FVG ({fvg_bot:.2f}-{fvg_top:.2f})" if has_fvg else ""
            rules.append({
                "id": "crt_entry_model",
                "title_kh": "៦. ចំណុចចូល CRT (3rd Open / FVG / >50%)",
                "status": "PASS",
                "detail_kh": f"តម្លៃ ({current_price:.2f}) នៅក្រោម Open ទៀនទី៣ ({c3_o:.2f}) ឬ Discount (<50%){fvg_note} — ចំណុច Buy ល្អ",
            })
        else:
            rules.append({
                "id": "crt_entry_model",
                "title_kh": "៦. ចំណុចចូល CRT (3rd Open / FVG / >50%)",
                "status": "WARN",
                "detail_kh": f"តម្លៃឡើងផុត Open ទៀនទី៣ ({c3_o:.2f}) ហើយ — គួររង់ចាំ Pullback ចុះមក <50% ឬ FVG",
            })
    else:
        rules.append({
            "id": "crt_entry_model",
            "title_kh": "៦. ចំណុចចូល CRT (3rd Open / FVG / >50%)",
            "status": "WARN",
            "detail_kh": "រង់ចាំការបើកទៀនទី៣ (Distribution) និង FVG/MSS នៅ LTF (M5/M15)",
        })

    # RULE 7: Market Structure + BOS (BUY @Low HL/HH or SELL @High LH/LL)
    ms = _detect_market_structure_bos(candles, current_price, atr)
    if action == "WAIT" and ms["setup_action"] in ("BUY", "SELL"):
        action = ms["setup_action"]
        crt_model = ms["tag"]
        crt_phase = "BOS Pullback"
        action_kh = (
            "ទិញ (BUY @Low • BOS)" if action == "BUY" else "លក់ (SELL @High • BOS)"
        )
        confidence = 76 if session_ok else 64
        sl = ms["sl"]
        tp1 = ms["tp1"]
        tp2 = ms["tp2"]
        rules.append({
            "id": "market_structure_bos",
            "title_kh": f"៧. Market Structure ({ms['tag']})",
            "status": "PASS",
            "detail_kh": ms["detail_kh"],
        })
    elif (action == "BUY" and ms["bias"] == "BULL") or (action == "SELL" and ms["bias"] == "BEAR"):
        confidence += 8
        rules.append({
            "id": "market_structure_bos",
            "title_kh": f"៧. Market Structure ({ms['tag']})",
            "status": "PASS",
            "detail_kh": ms["detail_kh"],
        })
    elif action in ("BUY", "SELL") and ms["bias"] != "NONE":
        confidence -= 5
        rules.append({
            "id": "market_structure_bos",
            "title_kh": f"៧. Market Structure ({ms['tag']})",
            "status": "WARN",
            "detail_kh": f"{ms['detail_kh']} — ផ្ទុយ Structure ធំ គួរប្រុងប្រយ័ត្ន",
        })
    else:
        rules.append({
            "id": "market_structure_bos",
            "title_kh": f"៧. Market Structure ({ms['tag']})",
            "status": "PASS" if ms["bias"] != "NONE" else "WARN",
            "detail_kh": ms["detail_kh"],
        })

    # RULE 8: Order Block (OB) & FVG Mitigation (Lesson 4)
    ob = _detect_order_block(candles, current_price, atr)
    fvg_buy, fvg_b_bot, fvg_b_top = _detect_fvg(candles, "BUY")
    fvg_sell, fvg_s_bot, fvg_s_top = _detect_fvg(candles, "SELL")
    fvg_hit_buy = fvg_buy and (fvg_b_bot <= current_price <= fvg_b_top)
    fvg_hit_sell = fvg_sell and (fvg_s_bot <= current_price <= fvg_s_top)

    if action == "WAIT" and ob["hit"]:
        action = ob["action"]
        crt_model = "OB • ENTRY BUY LONG" if action == "BUY" else "OB • ENTRY SELL"
        crt_phase = "OB Mitigation"
        action_kh = "ទិញ (OB • BUY LONG)" if action == "BUY" else "លក់ (OB • SELL)"
        confidence = 75 if session_ok else 64
        sl = ob["sl"]
        risk_d = max(1.0, abs(entry - sl))
        tp1 = round(entry + risk_d * 1.2 if action == "BUY" else entry - risk_d * 1.2, 2)
        tp2 = round(entry + risk_d * 2.2 if action == "BUY" else entry - risk_d * 2.2, 2)
        rules.append({
            "id": "ob_fvg",
            "title_kh": "៨. Order Block (OB) & FVG Zone",
            "status": "PASS",
            "detail_kh": ob["detail_kh"],
        })
    elif action == "WAIT" and (fvg_hit_buy or fvg_hit_sell):
        action = "BUY" if fvg_hit_buy else "SELL"
        crt_model = "FVG • Mitigation"
        crt_phase = "FVG Mitigation"
        action_kh = "ទិញ (FVG • BUY)" if action == "BUY" else "លក់ (FVG • SELL)"
        confidence = 73 if session_ok else 62
        sl = round((fvg_b_bot - sl_buffer) if action == "BUY" else (fvg_s_top + sl_buffer), 2)
        risk_d = max(1.0, abs(entry - sl))
        tp1 = round(entry + risk_d * 1.2 if action == "BUY" else entry - risk_d * 1.2, 2)
        tp2 = round(entry + risk_d * 2.2 if action == "BUY" else entry - risk_d * 2.2, 2)
        fvg_rng = f"{fvg_b_bot:.2f}-{fvg_b_top:.2f}" if action == "BUY" else f"{fvg_s_bot:.2f}-{fvg_s_top:.2f}"
        fvg_ce = round(((fvg_b_bot + fvg_b_top) / 2.0) if action == "BUY" else ((fvg_s_bot + fvg_s_top) / 2.0), 2)
        rules.append({
            "id": "ob_fvg",
            "title_kh": "៨. Order Block (OB) & FVG + CE (50%)",
            "status": "PASS",
            "detail_kh": f"តម្លៃចូលមកបំពេញ Fair Value Gap ({fvg_rng} | CE 50%: {fvg_ce:.2f}) — ចំណុច {action} តាម FVG!",
        })
    elif ob["hit"] and ob["action"] == action:
        confidence += 7
        rules.append({
            "id": "ob_fvg",
            "title_kh": "៨. Order Block (OB) & FVG Zone",
            "status": "PASS",
            "detail_kh": ob["detail_kh"],
        })
    else:
        rules.append({
            "id": "ob_fvg",
            "title_kh": "៨. Order Block (OB) & FVG Zone",
            "status": "PASS" if has_fvg else "WARN",
            "detail_kh": (
                f"មាន FVG ({fvg_bot:.2f}-{fvg_top:.2f}) រួចរាល់" if has_fvg else ob["detail_kh"]
            ),
        })

    # RULE 9: Risk & Reward (R:R) + Position Sizing Gate
    risk_amount = round(balance * (risk_pct / 100.0), 2)
    rr_tp1 = 0.0
    rr_tp2 = 0.0
    tp3 = 0.0
    lot_size = 0.01

    if action in ("BUY", "SELL") and sl > 0:
        risk_dist = abs(entry - sl)
        if risk_dist < 0.2:
            risk_dist = max(1.0, atr * 0.5)
            sl = round(entry - risk_dist if action == "BUY" else entry + risk_dist, 2)

        # Ensure TP1, TP2 & TP3 make sense relative to current entry
        if action == "SELL" and entry <= tp1:
            tp1 = round(entry - risk_dist * 1.0, 2)
        if action == "SELL" and entry <= tp2:
            tp2 = round(entry - risk_dist * 2.0, 2)
        if action == "BUY" and entry >= tp1:
            tp1 = round(entry + risk_dist * 1.0, 2)
        if action == "BUY" and entry >= tp2:
            tp2 = round(entry + risk_dist * 2.0, 2)
        tp3 = round(entry + risk_dist * 3.0 if action == "BUY" else entry - risk_dist * 3.0, 2)

        rr_tp1 = round(abs(tp1 - entry) / risk_dist, 2)
        rr_tp2 = round(abs(tp2 - entry) / risk_dist, 2)
        # XAUUSD: 1.00 price move * 1.00 lot = $100
        lot_size = round(max(0.01, risk_amount / (risk_dist * 100.0)), 2)

        if rr_tp2 < 1.5:
            action = "WAIT"
            action_kh = "បដិសេធ (R:R ទាបពេក)"
            confidence = min(confidence, 40)
            rules.append({
                "id": "risk_reward",
                "title_kh": "៨. ច្បាប់ Risk & Reward (R:R >= 1:1.5)",
                "status": "FAIL",
                "detail_kh": f"R:R ដល់ TP2 មានត្រឹម 1:{rr_tp2:.2f} (< 1:1.5) — មិនសមនឹងហានិភ័យ កុំចូល!",
            })
        elif rr_tp2 >= 2.0:
            confidence += 10
            rules.append({
                "id": "risk_reward",
                "title_kh": "៨. ច្បាប់ Risk & Reward (R:R >= 1:2)",
                "status": "PASS",
                "detail_kh": f"R:R ល្អឥតខ្ចោះ 1:{rr_tp2:.2f} | ហានិភ័យ {risk_pct:.1f}% (${risk_amount:.2f}) -> {lot_size:.2f} Lot",
            })
        else:
            rules.append({
                "id": "risk_reward",
                "title_kh": "៨. ច្បាប់ Risk & Reward (R:R >= 1:1.5)",
                "status": "WARN",
                "detail_kh": f"R:R មធ្យម 1:{rr_tp2:.2f} | ហានិភ័យ {risk_pct:.1f}% (${risk_amount:.2f}) -> {lot_size:.2f} Lot",
            })
    else:
        rules.append({
            "id": "risk_reward",
            "title_kh": "៨. ច្បាប់ Risk & Reward & Lot Size",
            "status": "WARN",
            "detail_kh": f"ហានិភ័យកំណត់ {risk_pct:.1f}% (${risk_amount:.2f}) — រង់ចាំសញ្ញាចូលដើម្បីគណនា Lot",
        })

    # RULE 9: Session Filter + EST CRT Windows
    rules.append({
        "id": "session",
        "title_kh": f"៩. ម៉ោងជួញដូរ ({session_name})",
        "status": "PASS" if session_ok else "WARN",
        "detail_kh": session_detail,
    })

    # Final risk_pct cap check
    if risk_pct > 2.0:
        rules.append({
            "id": "risk_cap",
            "title_kh": "១០. ការការពារគណនី (Max Risk <= 2%)",
            "status": "FAIL",
            "detail_kh": f"ហានិភ័យ {risk_pct:.1f}% លើសពី 2% — គួរបន្ថយមក 1% ដើម្បីការពារដើមទុន!",
        })

    confidence = max(10, min(98, confidence))
    pattern_tag = f" | Pattern: {pattern_name}" if pattern_name != "None" else ""

    if action == "BUY":
        trigger_desc = (
            ms["detail_kh"]
            if crt_phase == "BOS Pullback"
            else f"ទៀនទី២បាន Sweep ក្រោម CRT L ({c1_l:.2f}) រួច Close ចូលក្នុង Range វិញ"
        )
        summary_kh = (
            f"XAUUSD ({tf} • {crt_model}) មានសញ្ញា BUY! {trigger_desc}{pattern_tag}។ "
            f"គោលដៅ TP1 = {tp1:.2f}, TP2 = {tp2:.2f}, SL = {sl:.2f} (R:R 1:{rr_tp2:.2f})។"
        )
    elif action == "SELL":
        trigger_desc = (
            ms["detail_kh"]
            if crt_phase == "BOS Pullback"
            else f"ទៀនទី២បាន Sweep លើ CRT H ({c1_h:.2f}) រួច Close ចូលក្នុង Range វិញ"
        )
        summary_kh = (
            f"XAUUSD ({tf} • {crt_model}) មានសញ្ញា SELL! {trigger_desc}{pattern_tag}។ "
            f"គោលដៅ TP1 = {tp1:.2f}, TP2 = {tp2:.2f}, SL = {sl:.2f} (R:R 1:{rr_tp2:.2f})។"
        )
    elif action == "INVALID_CRT":
        summary_kh = (
            f"XAUUSD ({tf} • {crt_model}) ជា INVALID CRT — ទៀនទី២បាន Close ផុតពី CRT Range ({c1_l:.2f} - {c1_h:.2f})។ "
            f"តាមច្បាប់ CRT ហាមចូលប្រឆាំងទិសដៅដាច់ខាត! រង់ចាំទៀនថ្មី។"
        )
    elif action_kh == "បដិសេធ (R:R ទាបពេក)":
        summary_kh = (
            f"XAUUSD ({tf} • {crt_model}) មានសញ្ញា ({crt_phase}){pattern_tag} ប៉ុន្តែ R:R ដល់ TP2 មានត្រឹម 1:{rr_tp2:.2f} (< 1:1.5) — "
            f"មិនសមនឹងហានិភ័យ សូមរង់ចាំ Pullback ដើម្បីទទួលបាន R:R ល្អជាងនេះ។"
        )
    else:
        summary_kh = (
            f"XAUUSD ({tf} • {crt_model}) កំពុងស្ថិតក្នុងដំណាក់កាល {crt_phase} (CRT Range: {c1_l:.2f} - {c1_h:.2f}, 50%: {crt_mid:.2f}){pattern_tag}។ "
            f"មិនទាន់មាន Sweep + Close ឬ BOS Pullback ច្បាស់លាស់ទេ — សូមរង់ចាំ។"
        )

    return {
        "agent_name": "Alex Netz AI Agent (CRT + BOS + OB/FVG + Candlestick + R:R)",
        "timeframe": tf,
        "price": current_price,
        "action": action,
        "action_kh": action_kh,
        "crt_phase": crt_phase,
        "crt_model": crt_model,
        "structure_tag": ms["tag"],
        "candlestick_pattern": pattern_name,
        "fvg_detected": has_fvg,
        "ob_hit": ob["hit"],
        "crt_high": round(c1_h, 2),
        "crt_low": round(c1_l, 2),
        "crt_mid": crt_mid,
        "entry": round(entry, 2),
        "sl": round(sl, 2),
        "tp1": round(tp1, 2),
        "tp2": round(tp2, 2),
        "tp3": round(tp3, 2),
        "rr_tp1": rr_tp1,
        "rr_tp2": rr_tp2,
        "risk_pct": round(risk_pct, 2),
        "risk_amount": risk_amount,
        "lot_size": lot_size,
        "confidence": confidence,
        "session_name": session_name,
        "summary_kh": summary_kh,
        "rules": rules,
    }
