from typing import List, Literal
from pydantic import BaseModel


class CandlePoint(BaseModel):
    timestamp: str
    open: float
    high: float
    low: float
    close: float
    volume: float


class Indicators(BaseModel):
    sma_20: float
    ema_12: float
    rsi_14: float
    support: float
    resistance: float


class MarketAnalysisResponse(BaseModel):
    symbol: str
    name: str
    current_price: float
    change_percent: float
    signal: Literal["BUY", "SELL", "HOLD"]
    trend: Literal["BULLISH", "BEARISH", "SIDEWAYS"]
    source: str
    indicators: Indicators
    candles: List[CandlePoint]


class SymbolSummary(BaseModel):
    symbol: str
    name: str
    category: str


class CategoryMetric(BaseModel):
    title: str
    value: float
    change_percent: float
    sparkline: List[float]


class AiInsight(BaseModel):
    summary: str
    tags: List[str]
    updated_at: str


class ScalperMarker(BaseModel):
    index: int
    type: Literal["BUY", "SELL", "TP"]
    price: float


class ProScalperData(BaseModel):
    timeframe: str
    signal: Literal["BUY", "SELL", "HOLD"]
    band_position: str
    upper_band: float
    lower_band: float
    ema_fast: float
    rsi_7: float
    tp_hits: int
    win_rate: float
    dual_confluence: str
    markers: List[ScalperMarker]


class ChartZone(BaseModel):
    kind: Literal["OB", "FVG", "VI"]
    is_bull: bool
    start_index: int
    top: float
    bot: float
    label: str


class HomeDashboardResponse(BaseModel):
    portfolio_value: float
    daily_pnl: float
    daily_pnl_percent: float
    portfolio_sparkline: List[float]
    categories: List[CategoryMetric]
    featured_symbol: str
    featured_name: str
    current_price: float
    price_change: float
    price_change_percent: float
    candles: List[CandlePoint]
    ai_insight: AiInsight
    scalper: ProScalperData | None = None
    ict_zones: List[ChartZone] = []


class SignalCardItem(BaseModel):
    symbol: str
    direction: str
    action: Literal["BUY", "SELL", "HOLD"]
    price: float
    change_percent: float
    confidence: int
    sparkline: List[float]


class WatchlistItem(BaseModel):
    symbol: str
    name: str
    price: float
    change_percent: float
    opportunity: int
    starred: bool
    sparkline: List[float]


class SmartAlertItem(BaseModel):
    id: str
    title: str
    subtitle: str
    enabled: bool
    accent: str


class SmcAnalysis(BaseModel):
    timeframe: str
    signal: str
    grade: str
    score: int
    htf_bias: str
    structure: str
    zone: str
    bull_score: int
    bear_score: int
    session: str
    sweep: str
    ob_touch: str
    fvg_touch: str
    pdh: float
    pdl: float
    atr_14: float
    wins: int
    losses: int
    win_rate: float
    sig_count: int = 0
    sensitivity: str = "Standard"
    active_trade: bool = False
    entry: float | None = None
    sl: float | None = None
    tp1: float | None = None
    tp2: float | None = None
    tp3: float | None = None
    sb_window: str = "OUTSIDE SB"
    vi_touch: str = "NO"
    pwh: float = 0.0
    pwl: float = 0.0
    zones: List[ChartZone] = []


class SignalsHubResponse(BaseModel):
    signals_today: int
    hit_rate: int
    avg_return: float
    hub_sparkline: List[float]
    top_signals: List[SignalCardItem]
    watchlist: List[WatchlistItem]
    smart_alerts: List[SmartAlertItem]
    overall_confidence: int
    confidence_label: str
    smc: SmcAnalysis
    scalper: ProScalperData | None = None
    data_source: str = "Yahoo Finance (Live)"
    analyzed_at: str = ""
    risk_warning: str = ""
