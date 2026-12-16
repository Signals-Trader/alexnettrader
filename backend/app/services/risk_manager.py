"""
Real Risk & Money Management Engine — XAUUSD
Based on the Risk & Reward rules of Mr. Tha Thona's course:
  - Risk per trade <= 1% (hard cap 2%)
  - R:R minimum 1:1.5, preferred 1:2
  - Correct XAUUSD lot sizing (100 oz contract, $100 per $1 move per 1.00 lot)
  - Daily risk budget / daily loss stop / max drawdown guard
  - Consecutive-loss and exposure protection

This module is deterministic and side-effect free except for the optional
DailyState object that the caller owns and updates after each closed trade.
"""

from __future__ import annotations

from dataclasses import dataclass, field
from datetime import datetime, timezone
from typing import Any


@dataclass(frozen=True)
class InstrumentSpec:
    name: str = "XAUUSD"
    contract_size: float = 100.0        # 1.00 lot = 100 oz of gold
    usd_per_price_unit_per_lot: float = 100.0
    lot_step: float = 0.01
    min_lot: float = 0.01
    max_lot: float = 100.0
    tick_size: float = 0.01


XAUUSD = InstrumentSpec()


@dataclass
class RiskConfig:
    risk_pct: float = 1.0
    max_risk_pct: float = 2.0
    min_rr: float = 1.5
    preferred_rr: float = 2.0
    max_daily_risk_pct: float = 5.0
    max_daily_loss_pct: float = 5.0
    max_drawdown_pct: float = 10.0
    max_open_positions: int = 3
    max_consecutive_losses: int = 3
    instrument: InstrumentSpec = field(default_factory=lambda: XAUUSD)


@dataclass
class DailyState:
    date: str = ""
    starting_balance: float = 0.0
    peak_equity: float = 0.0
    realized_pnl: float = 0.0
    risk_used: float = 0.0            # % of balance already risked today
    trades: int = 0
    wins: int = 0
    losses: int = 0
    consecutive_losses: int = 0
    open_positions: int = 0

    def rollover(self, balance: float, today: str) -> None:
        if self.date != today:
            self.date = today
            self.starting_balance = balance
            self.peak_equity = balance
            self.realized_pnl = 0.0
            self.risk_used = 0.0
            self.trades = 0
            self.wins = 0
            self.losses = 0
            self.consecutive_losses = 0


def position_size(
    risk_amount: float, risk_dist: float, spec: InstrumentSpec = XAUUSD
) -> tuple[float, float]:
    """Return (lot_size, actual_risk_usd) using correct XAUUSD contract math.

    lot = risk_amount / (stop_distance * usd_per_price_unit_per_lot)
    rounded DOWN to the broker lot step so risk is never exceeded.
    """
    if risk_dist <= 0 or risk_amount <= 0:
        return spec.min_lot, 0.0
    raw = risk_amount / (risk_dist * spec.usd_per_price_unit_per_lot)
    steps = int(raw / spec.lot_step)
    lot = round(steps * spec.lot_step, 2)
    lot = max(spec.min_lot, min(lot, spec.max_lot))
    actual_risk = lot * risk_dist * spec.usd_per_price_unit_per_lot
    return lot, round(actual_risk, 2)


def clamp_risk(requested: float, cfg: RiskConfig) -> tuple[float, bool]:
    """Hard-cap the requested risk percentage. Returns (effective, was_capped)."""
    req = max(0.0, float(requested))
    cap = max(0.0, float(cfg.max_risk_pct))
    return (min(req, cap), req > cap)


def evaluate_trade(
    *,
    entry: float,
    sl: float,
    tp1: float,
    tp2: float,
    balance: float,
    equity: float | None = None,
    direction: str,
    cfg: RiskConfig | None = None,
    state: DailyState | None = None,
) -> dict[str, Any]:
    """Full pre-trade risk check and position plan.

    Returns a dict with `allowed`, `reasons`, `checks`, and `plan`.
    Never raises on bad inputs — it fails closed (allowed=False).
    """
    cfg = cfg or RiskConfig()
    equity = float(equity if equity is not None else balance)
    balance = max(1.0, float(balance))
    today = datetime.now(timezone.utc).strftime("%Y-%m-%d")

    if state is None:
        state = DailyState(date=today, starting_balance=balance, peak_equity=equity)
    state.rollover(balance, today)
    state.peak_equity = max(state.peak_equity, equity)

    eff_risk, capped = clamp_risk(cfg.risk_pct, cfg)
    risk_amount = round(balance * eff_risk / 100.0, 2)
    risk_dist = round(abs(float(entry) - float(sl)), 2)

    lot, actual_risk = position_size(risk_amount, risk_dist, cfg.instrument)
    reward_1 = abs(float(tp1) - float(entry)) * lot * cfg.instrument.usd_per_price_unit_per_lot
    reward_2 = abs(float(tp2) - float(entry)) * lot * cfg.instrument.usd_per_price_unit_per_lot
    rr_1 = round(reward_1 / actual_risk, 2) if actual_risk > 0 else 0.0
    rr_2 = round(reward_2 / actual_risk, 2) if actual_risk > 0 else 0.0

    checks: list[dict[str, Any]] = []
    reasons: list[str] = []

    def add(name: str, ok: bool, detail: str, hard: bool = True) -> None:
        checks.append({"name": name, "status": "PASS" if ok else "FAIL", "detail": detail, "hard": hard})
        if not ok and hard:
            reasons.append(detail)

    # 1. Stop loss must exist and be on the correct side
    sl_ok = (
        (direction == "BUY" and float(sl) < float(entry))
        or (direction == "SELL" and float(sl) > float(entry))
    )
    add("stop_loss_valid", sl_ok, "Stop Loss មិនត្រឹមត្រូវទិសដៅ (BUY→SL ក្រោម, SELL→SL លើ)" if not sl_ok else "SL ត្រឹមត្រូវ")
    add("stop_distance", risk_dist >= cfg.instrument.tick_size, "ចម្ងាយ SL តូចពេក", not sl_ok)

    # 2. Risk cap (hard rule #1)
    add("risk_cap", not capped, f"ហានិភ័យ {cfg.risk_pct:.2f}% លើស cap {cfg.max_risk_pct:.2f}% — បានកាត់មក {eff_risk:.2f}%", capped)

    # 3. Reward:Risk gate (hard rule #2)
    rr_ok = rr_2 >= cfg.min_rr
    add("risk_reward", rr_ok, f"R:R ដល់ TP2 = 1:{rr_2:.2f} < 1:{cfg.min_rr:.2f} — ហាមចូល", not rr_ok)

    # 4. daily risk budget already spent
    daily_ok = (state.risk_used + eff_risk) <= cfg.max_daily_risk_pct
    add("daily_risk_budget", daily_ok, f"ហានិភ័យប្រចាំថ្ងៃអស់ {state.risk_used:.2f}% + {eff_risk:.2f}% > {cfg.max_daily_risk_pct:.2f}%", not daily_ok)

    # 5. daily loss stop
    day_pnl_pct = (state.realized_pnl / state.starting_balance * 100.0) if state.starting_balance else 0.0
    loss_ok = day_pnl_pct > -cfg.max_daily_loss_pct
    add("daily_loss_stop", loss_ok, f"ថ្ងៃនេះចាញ់ {abs(day_pnl_pct):.2f}% ដល់កំណត់ {cfg.max_daily_loss_pct:.2f}% — ឈប់ជួញដូរ", not loss_ok)

    # 6. drawdown guard
    dd_pct = ((state.peak_equity - equity) / state.peak_equity * 100.0) if state.peak_equity else 0.0
    dd_ok = dd_pct < cfg.max_drawdown_pct
    add("drawdown_guard", dd_ok, f"Drawdown {dd_pct:.2f}% ដល់ {cfg.max_drawdown_pct:.2f}% — កុំបើក Position ថ្មី", not dd_ok)

    # 7. consecutive losses
    loss_streak_ok = state.consecutive_losses < cfg.max_consecutive_losses
    add("loss_streak", loss_streak_ok, f"ចាញ់ជាប់ {state.consecutive_losses} ដង — សម្រាកមួយរយៈ", not loss_streak_ok)

    # 8. exposure / open positions
    exposure_ok = state.open_positions < cfg.max_open_positions
    add("exposure", exposure_ok, f"មាន Position បើក {state.open_positions} ហើយ (អតិបរមា {cfg.max_open_positions})", not exposure_ok)

    allowed = all(c["status"] == "PASS" for c in checks if c["hard"])

    return {
        "allowed": allowed,
        "symbol": cfg.instrument.name,
        "direction": direction,
        "requested_risk_pct": round(float(cfg.risk_pct), 2),
        "effective_risk_pct": round(eff_risk, 2),
        "risk_capped": capped,
        "risk_amount": risk_amount,
        "actual_risk_amount": actual_risk,
        "risk_dist": risk_dist,
        "entry": round(float(entry), 2),
        "sl": round(float(sl), 2),
        "tp1": round(float(tp1), 2),
        "tp2": round(float(tp2), 2),
        "lot_size": lot,
        "reward_tp1": round(reward_1, 2),
        "reward_tp2": round(reward_2, 2),
        "rr_tp1": rr_1,
        "rr_tp2": rr_2,
        "rr_preferred_met": rr_2 >= cfg.preferred_rr,
        "checks": checks,
        "reasons": reasons,
        "daily_state": {
            "date": state.date,
            "realized_pnl": round(state.realized_pnl, 2),
            "risk_used_pct": round(state.risk_used, 2),
            "trades": state.trades,
            "wins": state.wins,
            "losses": state.losses,
            "consecutive_losses": state.consecutive_losses,
            "open_positions": state.open_positions,
            "daily_pnl_pct": round(day_pnl_pct, 2),
            "drawdown_pct": round(dd_pct, 2),
        },
        "recommendation_kh": (
            f"អនុញ្ញាតចូល {direction} • Lot {lot:.2f} • SL {sl:.2f} • TP1 {tp1:.2f} • TP2 {tp2:.2f} "
            f"• ហានិភ័យ ${actual_risk:.2f} ({eff_risk:.2f}%) • R:R 1:{rr_2:.2f}"
            if allowed
            else "ហាមចូល — " + "; ".join(reasons[:3])
        ),
    }


def register_result(
    state: DailyState, pnl: float, balance: float, cfg: RiskConfig | None = None
) -> dict[str, Any]:
    """Record a closed trade and update the daily guard state."""
    cfg = cfg or RiskConfig()
    state.realized_pnl += float(pnl)
    state.trades += 1
    if pnl > 0:
        state.wins += 1
        state.consecutive_losses = 0
    else:
        state.losses += 1
        state.consecutive_losses += 1
    state.open_positions = max(0, state.open_positions - 1)
    return {
        "realized_pnl": round(state.realized_pnl, 2),
        "trades": state.trades,
        "wins": state.wins,
        "losses": state.losses,
        "win_rate": round(state.wins / state.trades * 100.0, 1) if state.trades else 0.0,
        "consecutive_losses": state.consecutive_losses,
    }


def open_position(state: DailyState, risk_pct: float = 0.0) -> None:
    """Call only when a trade is actually opened (not on analysis)."""
    state.open_positions += 1
    state.risk_used += max(0.0, float(risk_pct))


def get_daily_state(balance: float, equity: float | None = None) -> DailyState:
    """Process-local daily risk state (wire to DB/broker in production)."""
    today = datetime.now(timezone.utc).strftime("%Y-%m-%d")
    st = _DAILY_STATES.get(today)
    if st is None:
        st = DailyState(date=today, starting_balance=float(balance), peak_equity=float(equity or balance))
        _DAILY_STATES[today] = st
    st.rollover(float(balance), today)
    st.peak_equity = max(st.peak_equity, float(equity or balance))
    return st


_DAILY_STATES: dict[str, DailyState] = {}
