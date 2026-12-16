"""
NEXUS Pattern Library — Mr. Tha Thona's complete formula catalog + detectors.

Contains the full knowledge base from the course:
  - Single / Double / Triple / Other candlestick patterns
  - Chart-Based Reversal Patterns (25), Continuation Patterns (25), Bilateral Patterns (17)
  - Smart Money Concepts: FVG, Consequent Encroachment, Order Block,
    Impulse/Displacement, Reaction/Mitigation, BOS, CHoCH, MSS,
    Valid Support/Resistance Zones, Liquidity Sweep, Trendline.

Every formula is embedded in CATALOG. `analyze()` runs the deterministic
detectors on real OHLCV candles and reports what is actually present.
"""

from __future__ import annotations

from typing import Any

# ---------------------------------------------------------------------------
# 1. COMPLETE FORMULA CATALOG (embedded knowledge from the course)
# ---------------------------------------------------------------------------
# family: candle | reversal | continuation | bilateral | smc
# bias: BULL | BEAR | NEUTRAL
CATALOG: dict[str, dict[str, str]] = {}


def _add(name: str, family: str, bias: str, rule: str, desc: str) -> None:
    CATALOG[name] = {"family": family, "bias": bias, "rule": rule, "desc_kh": desc}


# Single candlestick (17)
_add("Doji", "candle", "NEUTRAL", "O≈C; small body, shadows both sides", "ភាពសង្ស័យ (indecision) រវាងអ្នកទិញ/លក់")
_add("Dragonfly Doji", "candle", "BULL", "O≈H≈C; long lower shadow", "បដិសេធតម្លៃចុះ — Bullish reversal")
_add("Gravestone Doji", "candle", "BEAR", "O≈L≈C; long upper shadow", "បដិសេធតម្លៃឡើង — Bearish reversal")
_add("Long-legged Doji", "candle", "NEUTRAL", "O≈C; long upper & lower shadows", "Indecision ខ្លាំង រង់ចាំបញ្ជាក់")
_add("Hammer", "candle", "BULL", "lower wick≥2×body, upper wick small, after downtrend", "Bullish reversal ក្រោម")

_add("Inverted Hammer", "candle", "BULL", "upper wick≥2×body, after downtrend", "Bullish reversal ត្រូវការ confirm")
_add("Hanging Man", "candle", "BEAR", "lower wick≥2×body, after uptrend", "Bearish reversal លើ")
_add("Shooting Star", "candle", "BEAR", "upper wick≥2×body, after uptrend", "Bearish reversal លើ")
_add("Spinning Top", "candle", "NEUTRAL", "small body, moderate wicks both sides", "Indecision / ឈប់សម្រាក")
_add("White Marubozu", "candle", "BULL", "O=L, C=H, no wicks", "កម្លាំងទិញពេញទំហឹង")
_add("Black Marubozu", "candle", "BEAR", "O=H, C=L, no wicks", "កម្លាំងលក់ពេញទំហឹង")
_add("Long White Candle", "candle", "BULL", "large bullish body, tiny wicks", "Momentum ឡើងខ្លាំង")
_add("Long Black Candle", "candle", "BEAR", "large bearish body, tiny wicks", "Momentum ចុះខ្លាំង")
_add("Paper Umbrella", "candle", "BULL", "small body + long lower wick", "ដូច Hammer/Hanging Man — បដិសេធតម្លៃចុះ")
_add("High Wave Candle", "candle", "NEUTRAL", "small body + very long wicks both sides", "ការប្រយុទ្ធខ្លាំង, indecision")
_add("Belt Hold Bullish", "candle", "BULL", "O=low, large bullish body, close near high", "Reversal ឡើងក្រោយ downtrend")
_add("Belt Hold Bearish", "candle", "BEAR", "O=high, large bearish body, close near low", "Reversal ចុះក្រោយ uptrend")

# Double candlestick (14)
_add("Bullish Engulfing", "candle", "BULL", "red then large green engulfing it", "កម្លាំងទិញខ្លាំង — reversal ឡើង")
_add("Bearish Engulfing", "candle", "BEAR", "green then large red engulfing it", "កម្លាំងលក់ខ្លាំង — reversal ចុះ")
_add("Piercing Pattern", "candle", "BULL", "red then green closing >50% of prior", "Bullish reversal")
_add("Dark Cloud Cover", "candle", "BEAR", "green then red closing <50% of prior", "Bearish reversal")
_add("Tweezer Bottoms", "candle", "BULL", "two equal lows, 2nd bullish", "Support រឹងមាំ")
_add("Tweezer Tops", "candle", "BEAR", "two equal highs, 2nd bearish", "Resistance រឹងមាំ")
_add("Matching Low", "candle", "BULL", "two red candles with equal lows in downtrend", "Selling pressure ខ្សោយ")
_add("Matching High", "candle", "BEAR", "two green candles with equal highs in uptrend", "Buying pressure ខ្សោយ")
_add("Harami Bullish", "candle", "BULL", "small green body inside prior big red", "Reversal ឡើង")
_add("Harami Bearish", "candle", "BEAR", "small red body inside prior big green", "Reversal ចុះ")
_add("Harami Cross Bullish", "candle", "BULL", "doji inside prior big red", "Bullish doji confirmation")
_add("Harami Cross Bearish", "candle", "BEAR", "doji inside prior big green", "Bearish doji confirmation")
_add("Kicking Bullish", "candle", "BULL", "bearish marubozu + gap up + bullish marubozu", "Momentum បូរទិសឡើង")
_add("Kicking Bearish", "candle", "BEAR", "bullish marubozu + gap down + bearish marubozu", "Momentum បូរទិសចុះ")

# Triple candlestick (12)
_add("Morning Star", "candle", "BULL", "big red + small body + big green closing above midpoint", "Bullish reversal ៣ទៀន")
_add("Evening Star", "candle", "BEAR", "big green + small body + big red closing below midpoint", "Bearish reversal ៣ទៀន")
_add("Morning Doji Star", "candle", "BULL", "red + doji + green", "Bullish reversal ជាមួយ doji")
_add("Evening Doji Star", "candle", "BEAR", "green + doji + red", "Bearish reversal ជាមួយ doji")
_add("Three White Soldiers", "candle", "BULL", "3 consecutive rising green candles, small wicks", "Momentum ទិញខ្លាំង")
_add("Three Black Crows", "candle", "BEAR", "3 consecutive falling red candles, small wicks", "Momentum លក់ខ្លាំង")
_add("Three Inside Up", "candle", "BULL", "red + inside green + green above first high", "Bullish reversal")
_add("Three Inside Down", "candle", "BEAR", "green + inside red + red below first low", "Bearish reversal")
_add("Three Outside Up", "candle", "BULL", "red + engulfing green + higher green", "Bullish continuation")
_add("Three Outside Down", "candle", "BEAR", "green + engulfing red + lower red", "Bearish continuation")
_add("Rising Three Methods", "candle", "BULL", "big green + 3 small reds inside + green above first", "Bullish continuation")
_add("Falling Three Methods", "candle", "BEAR", "big red + 3 small greens inside + red below first", "Bearish continuation")

# Other recognized candlestick (7)
_add("Concealing Baby Swallow", "candle", "BEAR", "3 black then engulfing black", "Bearish continuation")
_add("Upside Tasuki Gap", "candle", "BULL", "gap up then small red not filling gap", "Bullish continuation")
_add("Downside Tasuki Gap", "candle", "BEAR", "gap down then small green not filling gap", "Bearish continuation")
_add("Mat Hold", "candle", "BULL", "strong green + small pullback + strong green", "Continuation ឡើង")
_add("Side-by-Side White Lines", "candle", "BULL", "gap up + 2 similar green candles", "Bullish continuation")
_add("Unique Three River Bottom", "candle", "BULL", "long red + hammer-like + higher green", "Bullish reversal")
_add("Separating Lines", "candle", "NEUTRAL", "same open, opposite close vs prior trend", "Continuation តាម trend មុន")

# Chart reversal (25)
for _n in (
    "Head and Shoulders", "Inverse Head and Shoulders", "Double Top", "Double Bottom",
    "Triple Top", "Triple Bottom", "Rounding Top", "Rounding Bottom", "V-Top Reversal",
    "V-Bottom Reversal", "Broadening Top", "Broadening Bottom", "Rising Wedge",
    "Falling Wedge", "Diamond Top", "Diamond Bottom", "Rectangle Top", "Rectangle Bottom",
    "Expanding Triangle Top", "Expanding Triangle Bottom", "Parabolic Curve Top",
    "Parabolic Curve Bottom", "Spike Top Reversal", "Spike Bottom Reversal", "Adam & Eve",
):
    _add(_n, "reversal", "BEAR" if any(k in _n for k in ("Top", "Shoulders", "Rising", "Bearish", "Spike Top", "Parabolic Curve Top")) else "BULL",
         "chart geometry + breakout confirmation", "ទម្រង់បត់ទិស — រង់ចាំ breakout បញ្ជាក់")

# Chart continuation (25)
for _n in (
    "Ascending Triangle", "Descending Triangle", "Symmetrical Triangle", "Bullish Flag",
    "Bearish Flag", "Bullish Pennant", "Bearish Pennant", "Rectangle", "Bullish Channel",
    "Bearish Channel", "Rising Channel", "Falling Channel", "Cup and Handle",
    "Rounding Bottom (continuation)", "Rounding Top (continuation)", "Bullish Wedge",
    "Bearish Wedge", "Ascending Channel Breakout", "Descending Channel Breakdown",
    "Continuation Gap", "Runaway Gap", "Measured Move Up", "Measured Move Down",
    "Consolidation Zone Breakout", "Flagpole Continuation",
):
    _add(_n, "continuation", "BEAR" if any(k in _n for k in ("Bearish", "Descending", "Falling", "Down", "Breakdown")) else "BULL",
         "impulse + consolidation + breakout", "ទម្រង់បនតាមទិស trend មុន")

# Bilateral patterns (17)
for _n in (
    "Broadening Triangle", "Descending Broadening Wedge", "Ascending Broadening Wedge",
    "Diamond Pattern", "Horizontal Channel", "Megaphone Pattern", "Rectangle (Sideways)",
    "Symmetrical Wedge", "Pennant (Neutral)", "Consolidation Zone", "Flag (Neutral)",
    "Cup without Handle", "Bump and Run", "Expanding Channel", "Volatility Compression",
    "High Base", "Horizontal Triangle",
):
    _add(_n, "bilateral", "NEUTRAL", "symmetry / broadening / compression → breakout decides", "ទម្រង់អាចទៅណាក៏បាន — រង់ចាំ breakout")

# SMC concepts (14)
_add("Fair Value Gap (FVG)", "smc", "NEUTRAL", "high[i-2] < low[i] (bull) or low[i-2] > high[i] (bear)", "គម្លាតតម្លៃដែលត្រូវបំពេញ (fill)")
_add("Consequent Encroachment (CE)", "smc", "NEUTRAL", "CE = (high[i-2] + low[i]) / 2", "ចំណុចកណ្ដាល FVG — entry zone ល្អ")
_add("Order Block", "smc", "NEUTRAL", "last opposite candle before impulse; bull zone O→L, bear zone H→O", "តំបន់ Smart Money បញ្ចូល order")
_add("Impulse Move (Displacement)", "smc", "NEUTRAL", "body ≥ 1.5×ATR and breaks prior structure", "ភស្តុតាងថា OB មានសុពលភាព")
_add("Reaction / Mitigation", "smc", "NEUTRAL", "price re-enters OB with wick rejection / engulfing", "ការបំពេញ order របស់ Smart Money")
_add("BOS (Break of Structure)", "smc", "NEUTRAL", "body close above prior swing high / below prior swing low", "ការបន trend")
_add("CHoCH (Change of Character)", "smc", "NEUTRAL", "first break opposite to prior structure", "សញ្ញាដំបូងនៃការបត់ទិស")
_add("MSS (Market Structure Shift)", "smc", "NEUTRAL", "CHOCH + new swing + break of that swing", "ការបញ្ជាក់បត់ទិស")
_add("Valid Resistance Zone", "smc", "BEAR", "≥2 touches, bodies do not close above, zone not line", "តំបន់ធន់ពិតប្រាកដ")
_add("Valid Support Zone", "smc", "BULL", "≥2 touches, bodies do not close below, zone not line", "តំបន់ជំនួយពិតប្រាកដ")
_add("Liquidity Sweep", "smc", "NEUTRAL", "wick beyond prior high/low then close back inside", "Stop hunt មុន reversal")
_add("Buy Stop Liquidity", "smc", "BEAR", "above swing highs / equal highs (seller stops)", "Liquidity ខាងលើ — ត្រូវ sweep មុនចុះ")
_add("Sell Stop Liquidity", "smc", "BULL", "below swing lows / equal lows (buyer stops)", "Liquidity ខាងក្រោម — ត្រូវ sweep មុនឡើង")
_add("Trendline", "smc", "NEUTRAL", "≥2 touches on lows (bull) / highs (bear); break = signal", "បន្ទាត់ trend + break/retest")


# ---------------------------------------------------------------------------
# 2. LOW-LEVEL HELPERS
# ---------------------------------------------------------------------------
def _f(v: Any) -> float:
    return float(v)


def _stats(b: dict[str, Any]) -> dict[str, float]:
    o, h, l, c = _f(b["open"]), _f(b["high"]), _f(b["low"]), _f(b["close"])
    rng = max(0.01, h - l)
    return {
        "o": o, "h": h, "l": l, "c": c, "rng": rng,
        "body": abs(c - o), "uw": h - max(o, c), "lw": min(o, c) - l,
        "bull": c > o, "bear": c < o,
    }


def _trend(candles: list[dict[str, Any]], lookback: int = 8) -> str:
    if len(candles) < 3:
        return "SIDEWAYS"
    seq = candles[-min(lookback, len(candles)):]
    if _f(seq[-1]["close"]) > _f(seq[0]["close"]) * 1.002:
        return "UP"
    if _f(seq[-1]["close"]) < _f(seq[0]["close"]) * 0.998:
        return "DOWN"
    return "SIDEWAYS"


def _hit(name: str, detail: str, idx: int = -1) -> dict[str, Any]:
    m = CATALOG.get(name, {"family": "candle", "bias": "NEUTRAL", "desc_kh": ""})
    return {
        "name": name, "family": m["family"], "bias": m["bias"],
        "detail_kh": detail or m["desc_kh"], "index": idx,
        "rule": m.get("rule", ""),
    }


def _swings(candles: list[dict[str, Any]], order: int = 2) -> list[tuple[int, str, float]]:
    out: list[tuple[int, str, float]] = []
    n = len(candles)
    for i in range(order, n - order):
        hs = [_f(candles[j]["high"]) for j in range(i - order, i + order + 1)]
        ls = [_f(candles[j]["low"]) for j in range(i - order, i + order + 1)]
        if _f(candles[i]["high"]) == max(hs):
            out.append((i, "H", _f(candles[i]["high"])))
        if _f(candles[i]["low"]) == min(ls):
            out.append((i, "L", _f(candles[i]["low"])))
    return out


def _linreg_slope(values: list[float]) -> float:
    n = len(values)
    if n < 2:
        return 0.0
    xm = (n - 1) / 2.0
    ym = sum(values) / n
    num = sum((i - xm) * (v - ym) for i, v in enumerate(values))
    den = sum((i - xm) ** 2 for i in range(n))
    return num / den if den else 0.0


# ---------------------------------------------------------------------------
# 3. CANDLESTICK DETECTOR (full catalog subset, deterministic)
# ---------------------------------------------------------------------------
def detect_candlestick_patterns(
    candles: list[dict[str, Any]], atr: float = 2.0
) -> list[dict[str, Any]]:
    out: list[dict[str, Any]] = []
    if len(candles) < 2:
        return out
    c = _stats(candles[-1])
    p = _stats(candles[-2])
    tr = _trend(candles)
    tol = max(0.15, atr * 0.12)
    i = -1

    # --- single candle ---
    if c["body"] <= c["rng"] * 0.08:
        if c["lw"] >= c["rng"] * 0.55 and c["uw"] <= c["rng"] * 0.12:
            out.append(_hit("Dragonfly Doji" if tr != "UP" else "Bearish Dragonfly Doji",
                            "Doji កន្ទុយក្រោមវែង — បដិសេធតម្លៃចុះ", i))
        elif c["uw"] >= c["rng"] * 0.55 and c["lw"] <= c["rng"] * 0.12:
            out.append(_hit("Gravestone Doji", "Doji កន្ទុយលើវែង — បដិសេធតម្លៃឡើង", i))
        elif c["lw"] >= c["rng"] * 0.25 and c["uw"] >= c["rng"] * 0.25:
            out.append(_hit("Long-legged Doji", "Doji ជើងវែង — ទីផ្សារមិនទាន់ច្បាស់", i))
        else:
            out.append(_hit("Doji", "O≈C — ភាពសង្ស័យ, ត្រូវការ confirmation", i))
    elif c["lw"] >= c["body"] * 2 and c["lw"] >= c["rng"] * 0.5 and c["uw"] <= c["rng"] * 0.15:
        out.append(_hit("Hanging Man" if tr == "UP" else "Hammer",
                        "កន្ទុយក្រោមវែងបដិសេធតម្លៃចុះ", i))
    elif c["uw"] >= c["body"] * 2 and c["uw"] >= c["rng"] * 0.5 and c["lw"] <= c["rng"] * 0.15:
        out.append(_hit("Shooting Star" if tr == "UP" else "Inverted Hammer",
                        "កន្ទុយលើវែងបដិសេធតម្លៃឡើង", i))
    elif c["body"] <= c["rng"] * 0.3 and c["uw"] >= c["rng"] * 0.25 and c["lw"] >= c["rng"] * 0.25:
        out.append(_hit("High Wave Candle" if c["body"] <= c["rng"] * 0.15 else "Spinning Top",
                        "Body តូច មាន wicks សងខាង — indecision", i))
    elif c["body"] >= c["rng"] * 0.9:
        out.append(_hit("White Marubozu" if c["bull"] else "Black Marubozu",
                        "Body ធំស្ទើរគ្មាន wick — momentum ខ្លាំង", i))
    elif c["body"] >= c["rng"] * 0.65 and c["rng"] >= max(0.5, atr * 1.1):
        out.append(_hit("Long White Candle" if c["bull"] else "Long Black Candle",
                        "ទៀនវែង momentum បនទិស", i))
    elif c["bull"] and c["lw"] <= c["rng"] * 0.08 and c["body"] >= c["rng"] * 0.65 and tr == "DOWN":
        out.append(_hit("Belt Hold Bullish", "បើកទាប បិទខ្ពស់ — reversal ឡើង", i))
    elif c["bear"] and c["uw"] <= c["rng"] * 0.08 and c["body"] >= c["rng"] * 0.65 and tr == "UP":
        out.append(_hit("Belt Hold Bearish", "បើកខ្ពស់ បិទទាប — reversal ចុះ", i))

    # --- two candle ---
    if p["bear"] and c["bull"] and c["o"] <= p["c"] and c["c"] >= p["o"] and c["body"] > p["body"]:
        out.append(_hit("Bullish Engulfing", "ទៀនបៃតងលេបទៀនក្រហម", i))
    elif p["bull"] and c["bear"] and c["o"] >= p["c"] and c["c"] <= p["o"] and c["body"] > p["body"]:
        out.append(_hit("Bearish Engulfing", "ទៀនក្រហមលេបទៀនបៃតង", i))
    elif p["bear"] and c["bull"] and c["o"] < p["c"] and p["c"] < c["c"] < p["o"]:
        out.append(_hit("Piercing Pattern", "បិទលើ ៥០% នៃទៀនក្រហមមុន", i))
    elif p["bull"] and c["bear"] and c["o"] > p["c"] and p["o"] < c["c"] < p["c"]:
        out.append(_hit("Dark Cloud Cover", "បិទក្រោម ៥០% នៃទៀនបៃតងមុន", i))
    elif p["bear"] and c["bull"] and abs(c["l"] - p["l"]) <= tol:
        out.append(_hit("Tweezer Bottoms", "Low ស្មើគ្នា ២ដង — support", i))
    elif p["bull"] and c["bear"] and abs(c["h"] - p["h"]) <= tol:
        out.append(_hit("Tweezer Tops", "High ស្មើគ្នា ២ដង — resistance", i))
    elif p["bear"] and c["bear"] and abs(c["l"] - p["l"]) <= tol and tr == "DOWN":
        out.append(_hit("Matching Low", "ទៀនក្រហម២ Low ស្មើ — selling pressure ខ្សោយ", i))
    elif p["bull"] and c["bull"] and abs(c["h"] - p["h"]) <= tol and tr == "UP":
        out.append(_hit("Matching High", "ទៀនបៃតង២ High ស្មើ — buying pressure ខ្សោយ", i))
    elif p["bear"] and p["body"] >= p["rng"] * 0.45 and max(c["o"], c["c"]) < p["o"] and min(c["o"], c["c"]) > p["c"]:
        out.append(_hit("Harami Cross Bullish" if c["body"] <= c["rng"] * 0.12 else "Harami Bullish",
                        "ទៀនតូចក្នុងទៀនក្រហមធំ", i))
    elif p["bull"] and p["body"] >= p["rng"] * 0.45 and c["bear"] and max(c["o"], c["c"]) < p["c"] and min(c["o"], c["c"]) > p["o"]:
        out.append(_hit("Harami Bearish", "ទៀនក្រហមតូចក្នុងទៀនបៃតងធំ", i))
    elif p["bear"] and p["body"] >= p["rng"] * 0.9 and c["bull"] and c["body"] >= c["rng"] * 0.9 and c["o"] > p["h"]:
        out.append(_hit("Kicking Bullish", "Bearish marubozu + gap up + bullish marubozu", i))
    elif p["bull"] and p["body"] >= p["rng"] * 0.9 and c["bear"] and c["body"] >= c["rng"] * 0.9 and c["o"] < p["l"]:
        out.append(_hit("Kicking Bearish", "Bullish marubozu + gap down + bearish marubozu", i))

    # --- three candle ---
    if len(candles) >= 3:
        a = _stats(candles[-3])
        if a["bear"] and a["body"] >= a["rng"] * 0.4 and p["body"] <= a["body"] * 0.4 and c["bull"] and c["c"] >= (a["o"] + a["c"]) / 2:
            out.append(_hit("Morning Doji Star" if p["body"] <= p["rng"] * 0.1 else "Morning Star",
                            "៣ទៀន reversal ឡើង", i))
        if a["bull"] and a["body"] >= a["rng"] * 0.4 and p["body"] <= a["body"] * 0.4 and c["bear"] and c["c"] <= (a["o"] + a["c"]) / 2:
            out.append(_hit("Evening Doji Star" if p["body"] <= p["rng"] * 0.1 else "Evening Star",
                            "៣ទៀន reversal ចុះ", i))
        trio = candles[-3:]
        if all(_stats(x)["bull"] for x in trio) and _f(trio[0]["close"]) < _f(trio[1]["close"]) < _f(trio[2]["close"]):
            out.append(_hit("Three White Soldiers", "៣ទៀនបៃតងឡើងជាប់ — momentum ទិញ", i))
        if all(_stats(x)["bear"] for x in trio) and _f(trio[0]["close"]) > _f(trio[1]["close"]) > _f(trio[2]["close"]):
            out.append(_hit("Three Black Crows", "៣ទៀនក្រហមចុះជាប់ — momentum លក់", i))
        if a["bear"] and p["bull"] and p["c"] > a["h"] and c["bull"] and c["c"] > a["h"]:
            out.append(_hit("Three Inside Up", "red → inside green → green break high", i))
        if a["bull"] and p["bear"] and p["c"] < a["l"] and c["bear"] and c["c"] < a["l"]:
            out.append(_hit("Three Inside Down", "green → inside red → red break low", i))
        if a["bear"] and p["bull"] and p["c"] > a["h"] and c["bull"] and c["c"] > p["c"]:
            out.append(_hit("Three Outside Up", "red → engulfing green → higher green", i))
        if a["bull"] and p["bear"] and p["c"] < a["l"] and c["bear"] and c["c"] < p["c"]:
            out.append(_hit("Three Outside Down", "green → engulfing red → lower red", i))
        if a["h"] < p["h"] and p["h"] < c["h"] and a["l"] < p["l"] and p["l"] < c["l"]:
            out.append(_hit("Expanding Triangle Top", "Higher highs & lower lows ពង្រីក", i))
    return out


# ---------------------------------------------------------------------------
# 4. CHART PATTERN DETECTOR (swing-based, high-confidence subset)
# ---------------------------------------------------------------------------
def detect_chart_patterns(candles: list[dict[str, Any]], atr: float = 2.0) -> list[dict[str, Any]]:
    out: list[dict[str, Any]] = []
    if len(candles) < 20:
        return out
    sw = _swings(candles, 2)
    highs = [s for s in sw if s[1] == "H"]
    lows = [s for s in sw if s[1] == "L"]
    tol = max(0.3, atr * 0.4)
    price = _f(candles[-1]["close"])

    # Double / Triple top & bottom
    if len(highs) >= 2:
        h1, h2 = highs[-2], highs[-1]
        if abs(h1[2] - h2[2]) <= tol:
            neck = min(_f(candles[k]["low"]) for k in range(h1[0], h2[0] + 1))
            if price < neck:
                out.append(_hit("Double Top", "កំពូល២ស្មើ + បំបែក neckline ចុះ", -1))
            else:
                out.append(_hit("Double Top", "កំពូល២ស្មើ — រង់ចាំ breakdown", -1))
    if len(lows) >= 2:
        l1, l2 = lows[-2], lows[-1]
        if abs(l1[2] - l2[2]) <= tol:
            neck = max(_f(candles[k]["high"]) for k in range(l1[0], l2[0] + 1))
            if price > neck:
                out.append(_hit("Double Bottom", "បាត២ស្មើ + breakout ឡើង", -1))
            else:
                out.append(_hit("Double Bottom", "បាត២ស្មើ — រង់ចាំ breakout", -1))
    if len(highs) >= 3 and abs(highs[-3][2] - highs[-2][2]) <= tol and abs(highs[-2][2] - highs[-1][2]) <= tol:
        out.append(_hit("Triple Top", "កំពូល៣ស្មើ — resistance ខ្លាំង", -1))
    if len(lows) >= 3 and abs(lows[-3][2] - lows[-2][2]) <= tol and abs(lows[-2][2] - lows[-1][2]) <= tol:
        out.append(_hit("Triple Bottom", "បាត៣ស្មើ — support ខ្លាំង", -1))

    # Head & Shoulders / Inverse
    if len(highs) >= 3:
        a, b, cc = highs[-3], highs[-2], highs[-1]
        if b[2] > a[2] + tol and b[2] > cc[2] + tol and abs(a[2] - cc[2]) <= tol * 1.5:
            out.append(_hit("Head and Shoulders", "ស្មា-ក្បាល-ស្មា — bearish reversal", -1))
    if len(lows) >= 3:
        a, b, cc = lows[-3], lows[-2], lows[-1]
        if b[2] < a[2] - tol and b[2] < cc[2] - tol and abs(a[2] - cc[2]) <= tol * 1.5:
            out.append(_hit("Inverse Head and Shoulders", "ស្មា-ក្បាល-ស្មាបញ្ច្រាស — bullish reversal", -1))

    # Triangles / wedges from slope of last highs & lows
    if len(highs) >= 3 and len(lows) >= 3:
        hs = [x[2] for x in highs[-3:]]
        ls = [x[2] for x in lows[-3:]]
        hs_slope, ls_slope = _linreg_slope(hs), _linreg_slope(ls)
        if abs(hs_slope) < tol * 0.1:
            out.append(_hit("Ascending Triangle", "Resistance ផ្ដេក + support ឡើង", -1))
        elif abs(ls_slope) < tol * 0.1:
            out.append(_hit("Descending Triangle", "Support ផ្ដេក + resistance ចុះ", -1))
        elif hs_slope < 0 < ls_slope:
            out.append(_hit("Symmetrical Triangle", "Resistance ចុះ + support ឡើង ជិតគ្នា", -1))
        elif hs_slope > 0 and ls_slope > 0 and hs_slope > ls_slope:
            out.append(_hit("Broadening Top", "Higher highs & higher lows ពង្រីក", -1))
        elif hs_slope < 0 and ls_slope < 0 and abs(ls_slope) > abs(hs_slope):
            out.append(_hit("Broadening Bottom", "Lower lows & lower highs ពង្រីក", -1))
        elif hs_slope > 0 and ls_slope > 0 and ls_slope > hs_slope:
            out.append(_hit("Rising Wedge", "បន្ទាត់ទាំងពីរឡើង ជិតគ្នា — bearish reversal", -1))
        elif hs_slope < 0 and ls_slope < 0 and hs_slope > ls_slope:
            out.append(_hit("Falling Wedge", "បន្ទាត់ទាំងពីរចុះ ជិតគ្នា — bullish reversal", -1))

    # Rectangle / consolidation range
    if len(highs) >= 2 and len(lows) >= 2:
        rh = max(x[2] for x in highs[-3:]) - min(x[2] for x in highs[-3:])
        rl = max(x[2] for x in lows[-3:]) - min(x[2] for x in lows[-3:])
        if rh <= tol and rl <= tol:
            out.append(_hit("Rectangle", "តម្លៃរត់ក្នុងប្រអប់ — រង់ចាំ breakout", -1))

    # Flag / Pennant: strong impulse then tight consolidation
    if len(candles) >= 12:
        impulse = _f(candles[-11]["close"]) - _f(candles[-12]["close"])
        if abs(impulse) >= atr * 1.5:
            recent = [_stats(x) for x in candles[-5:]]
            if max(x["h"] for x in recent) - min(x["l"] for x in recent) <= abs(impulse) * 0.5:
                if impulse > 0:
                    out.append(_hit("Bullish Pennant", "Impulse ឡើង + សមាកតូច — continuation", -1))
                else:
                    out.append(_hit("Bearish Pennant", "Impulse ចុះ + សមាកតូច — continuation", -1))

    # V / Spike reversal
    if len(lows) >= 1 and len(candles) >= 6:
        li = lows[-1][0]
        if li >= 3 and li <= len(candles) - 3:
            before = _f(candles[li - 3]["close"])
            after = _f(candles[-1]["close"])
            if before > lows[-1][2] + atr and after > lows[-1][2] + atr:
                out.append(_hit("V-Bottom Reversal", "ធ្លាក់លឿន ឡើងវិញលឿន — panic bottom", -1))
    if len(highs) >= 1 and len(candles) >= 6:
        hi = highs[-1][0]
        if hi >= 3 and hi <= len(candles) - 3:
            before = _f(candles[hi - 3]["close"])
            after = _f(candles[-1]["close"])
            if before < highs[-1][2] - atr and after < highs[-1][2] - atr:
                out.append(_hit("V-Top Reversal", "ឡើងលឿន ធ្លាក់វិញលឿន — panic top", -1))
    return out


# ---------------------------------------------------------------------------
# 5. SMC DETECTOR (FVG/CE, OB, displacement, mitigation, BOS/CHoCH, liquidity)
# ---------------------------------------------------------------------------
def detect_smc(candles: list[dict[str, Any]], atr: float = 2.0) -> dict[str, Any]:
    result: dict[str, Any] = {
        "fvgs": [], "ce": [], "order_blocks": [], "impulses": [], "mitigations": [],
        "structure": [], "liquidity_sweeps": [], "sr_zones": [], "trendlines": [],
        "detected": [], "summary_kh": [],
    }
    n = len(candles)
    if n < 6:
        return result

    # FVG + Consequent Encroachment (last 30 bars)
    start = max(2, n - 30)
    for i in range(n - 1, start - 1, -1):
        b0, b2 = _stats(candles[i - 2]), _stats(candles[i])
        if b0["h"] < b2["l"]:
            ce = round((b0["h"] + b2["l"]) / 2, 2)
            result["fvgs"].append({"type": "BULLISH", "low": round(b0["h"], 2), "high": round(b2["l"], 2), "index": i})
            result["ce"].append({"value": ce, "fvg_type": "BULLISH", "index": i})
            result["detected"].append(_hit("Fair Value Gap (FVG)", f"Bullish FVG {b0['h']:.2f}-{b2['l']:.2f}", i))
            result["detected"].append(_hit("Consequent Encroachment (CE)", f"CE = {ce:.2f}", i))
            break
        if b0["l"] > b2["h"]:
            ce = round((b0["l"] + b2["h"]) / 2, 2)
            result["fvgs"].append({"type": "BEARISH", "low": round(b2["h"], 2), "high": round(b0["l"], 2), "index": i})
            result["ce"].append({"value": ce, "fvg_type": "BEARISH", "index": i})
            result["detected"].append(_hit("Fair Value Gap (FVG)", f"Bearish FVG {b2['h']:.2f}-{b0['l']:.2f}", i))
            result["detected"].append(_hit("Consequent Encroachment (CE)", f"CE = {ce:.2f}", i))
            break

    # Order Block + Impulse + Mitigation (zone = O→L for bull, H→O for bear)
    price = _f(candles[-1]["close"])
    for i in range(n - 3, max(1, n - 30) - 1, -1):
        ob, imp = _stats(candles[i]), _stats(candles[i + 1])
        impulse_body = imp["body"]
        impulse_ok = impulse_body >= max(0.8, atr * 1.2)
        if not impulse_ok:
            continue
        if ob["bear"] and imp["bull"] and imp["c"] > ob["h"]:
            low, high = ob["l"], ob["o"]
            result["order_blocks"].append({"type": "BULLISH", "low": round(low, 2), "high": round(high, 2), "index": i})
            result["impulses"].append({"type": "BULLISH", "body": round(impulse_body, 2), "index": i + 1})
            if low - atr * 0.2 <= price <= high + atr * 0.2:
                result["mitigations"].append({"type": "BULLISH", "zone": f"{low:.2f}-{high:.2f}", "index": -1})
            result["detected"].append(_hit("Order Block", f"Bullish OB {low:.2f}-{high:.2f}", i))
            result["detected"].append(_hit("Impulse Move (Displacement)", f"Impulse {impulse_body:.2f} បំបែក structure", i + 1))
            break
        if ob["bull"] and imp["bear"] and imp["c"] < ob["l"]:
            low, high = ob["o"], ob["h"]
            result["order_blocks"].append({"type": "BEARISH", "low": round(low, 2), "high": round(high, 2), "index": i})
            result["impulses"].append({"type": "BEARISH", "body": round(impulse_body, 2), "index": i + 1})
            if low - atr * 0.2 <= price <= high + atr * 0.2:
                result["mitigations"].append({"type": "BEARISH", "zone": f"{low:.2f}-{high:.2f}", "index": -1})
            result["detected"].append(_hit("Order Block", f"Bearish OB {low:.2f}-{high:.2f}", i))
            result["detected"].append(_hit("Impulse Move (Displacement)", f"Impulse {impulse_body:.2f} បំបែក structure", i + 1))
            break
    if result["mitigations"]:
        result["detected"].append(_hit("Reaction / Mitigation", "តម្លៃត្រឡប់មក OB zone វិញ", -1))

    # BOS / CHoCH / MSS from swing sequence
    sw = _swings(candles[-45:], 2)
    sh = [x for x in sw if x[1] == "H"]
    sl = [x for x in sw if x[1] == "L"]
    if len(sh) >= 2 and len(sl) >= 2:
        ps, ls = sh[-2][2], sl[-2][2]
        lsh, lsl = sh[-1][2], sl[-1][2]
        prev_up = lsh > ps
        prev_down = lsl < ls
        if prev_up and price > lsh:
            result["structure"].append({"type": "BOS", "bias": "BULL", "level": round(lsh, 2)})
            result["detected"].append(_hit("BOS (Break of Structure)", f"Body close លើ swing high {lsh:.2f}", -1))
        elif prev_down and price < lsl:
            result["structure"].append({"type": "BOS", "bias": "BEAR", "level": round(lsl, 2)})
            result["detected"].append(_hit("BOS (Break of Structure)", f"Body close ក្រោម swing low {lsl:.2f}", -1))
        elif prev_down and price > lsh:
            result["structure"].append({"type": "CHoCH", "bias": "BULL", "level": round(lsh, 2)})
            result["detected"].append(_hit("CHoCH (Change of Character)", "បត់ពី down ទៅ up", -1))
        elif prev_up and price < lsl:
            result["structure"].append({"type": "CHoCH", "bias": "BEAR", "level": round(lsl, 2)})
            result["detected"].append(_hit("CHoCH (Change of Character)", "បត់ពី up ទៅ down", -1))

    # Liquidity sweep (wick beyond prior extreme then close back inside)
    for i in range(n - 1, max(2, n - 20) - 1, -1):
        cur, prev = _stats(candles[i]), _swings(candles[:i], 2)
        ph = [x[2] for x in prev if x[1] == "H"]
        pl = [x[2] for x in prev if x[1] == "L"]
        if ph and cur["h"] > max(ph[-2:]) and cur["c"] < max(ph[-2:]):
            result["liquidity_sweeps"].append({"type": "BUY_STOP", "level": round(max(ph[-2:]), 2), "index": i})
            result["detected"].append(_hit("Buy Stop Liquidity", "Sweep លើ swing high រួច close ចុះវិញ — bearish", i))
            result["detected"].append(_hit("Liquidity Sweep", "Stop hunt លើ — រង់ចាំ reversal", i))
            break
        if pl and cur["l"] < min(pl[-2:]) and cur["c"] > min(pl[-2:]):
            result["liquidity_sweeps"].append({"type": "SELL_STOP", "level": round(min(pl[-2:]), 2), "index": i})
            result["detected"].append(_hit("Sell Stop Liquidity", "Sweep ក្រោម swing low រួច close ឡើងវិញ — bullish", i))
            result["detected"].append(_hit("Liquidity Sweep", "Stop hunt ក្រោម — រង់ចាំ reversal", i))
            break

    # Valid Support / Resistance zones (clustered touches >=2)
    window = candles[-60:]
    sw2 = _swings(window, 2)
    for kind, label in (("H", "Valid Resistance Zone"), ("L", "Valid Support Zone")):
        pts = [x[2] for x in sw2 if x[1] == kind]
        clusters: list[list[float]] = []
        for p in pts:
            placed = False
            for cl in clusters:
                if abs(cl[0] - p) <= atr * 0.35:
                    cl.append(p)
                    placed = True
                    break
            if not placed:
                clusters.append([p])
        for cl in clusters:
            if len(cl) >= 2:
                level = round(sum(cl) / len(cl), 2)
                result["sr_zones"].append({"type": label, "level": level, "touches": len(cl)})
                result["detected"].append(_hit(label, f"តំបន់ {level:.2f} ប៉ះ {len(cl)}ដង — valid", -1))
                break

    # Trendline from swing lows/highs + break detection
    if len(sl) >= 3:
        vals = [x[2] for x in sl[-3:]]
        slope = _linreg_slope(vals)
        if slope > 0 and price < vals[-1] - atr * 0.5:
            result["trendlines"].append({"type": "BULLISH", "broken": True, "level": round(vals[-1], 2)})
            result["detected"].append(_hit("Trendline", "បំបែកបន្ទាត់ support ឡើង — bearish signal", -1))
        elif slope < 0 and price > vals[-1] + atr * 0.5:
            result["trendlines"].append({"type": "BEARISH", "broken": True, "level": round(vals[-1], 2)})
            result["detected"].append(_hit("Trendline", "បំបែកបន្ទាត់ resistance ចុះ — bullish signal", -1))

    result["summary_kh"] = [d["detail_kh"] for d in result["detected"][:10]]
    return result


def analyze(candles: list[dict[str, Any]], atr: float = 2.0) -> dict[str, Any]:
    """Run every detector and return a single structured report."""
    candle_patterns = detect_candlestick_patterns(candles, atr)
    chart_patterns = detect_chart_patterns(candles, atr)
    smc = detect_smc(candles, atr)
    all_patterns = candle_patterns + chart_patterns + smc["detected"]
    return {
        "catalog_size": len(CATALOG),
        "catalog_families": {
            fam: sum(1 for m in CATALOG.values() if m["family"] == fam)
            for fam in ("candle", "reversal", "continuation", "bilateral", "smc")
        },
        "candlestick_patterns": candle_patterns,
        "chart_patterns": chart_patterns,
        "smc": smc,
        "detected": all_patterns,
        "detected_count": len(all_patterns),
        "bullish_count": sum(1 for p in all_patterns if p["bias"] == "BULL"),
        "bearish_count": sum(1 for p in all_patterns if p["bias"] == "BEAR"),
        "bias": (
            "BULL" if sum(1 for p in all_patterns if p["bias"] == "BULL")
            > sum(1 for p in all_patterns if p["bias"] == "BEAR") + 1
            else "BEAR" if sum(1 for p in all_patterns if p["bias"] == "BEAR")
            > sum(1 for p in all_patterns if p["bias"] == "BULL") + 1
            else "NEUTRAL"
        ),
    }
