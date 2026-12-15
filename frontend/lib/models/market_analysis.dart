class CandlePoint {
  final String timestamp;
  final double open;
  final double high;
  final double low;
  final double close;
  final double volume;

  const CandlePoint({
    required this.timestamp,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    required this.volume,
  });

  factory CandlePoint.fromJson(Map<String, dynamic> json) {
    return CandlePoint(
      timestamp: json['timestamp'] as String,
      open: (json['open'] as num).toDouble(),
      high: (json['high'] as num).toDouble(),
      low: (json['low'] as num).toDouble(),
      close: (json['close'] as num).toDouble(),
      volume: (json['volume'] as num).toDouble(),
    );
  }
}

class CategoryMetric {
  final String title;
  final double value;
  final double changePercent;
  final List<double> sparkline;

  const CategoryMetric({
    required this.title,
    required this.value,
    required this.changePercent,
    required this.sparkline,
  });

  factory CategoryMetric.fromJson(Map<String, dynamic> json) {
    return CategoryMetric(
      title: json['title'] as String,
      value: (json['value'] as num).toDouble(),
      changePercent: (json['change_percent'] as num).toDouble(),
      sparkline: (json['sparkline'] as List<dynamic>)
          .map((e) => (e as num).toDouble())
          .toList(),
    );
  }
}

class AiInsight {
  final String summary;
  final List<String> tags;
  final String updatedAt;

  const AiInsight({
    required this.summary,
    required this.tags,
    required this.updatedAt,
  });

  factory AiInsight.fromJson(Map<String, dynamic> json) {
    return AiInsight(
      summary: json['summary'] as String,
      tags: (json['tags'] as List<dynamic>).map((e) => e as String).toList(),
      updatedAt: json['updated_at'] as String,
    );
  }
}

class ScalperMarker {
  final int index;
  final String type;
  final double price;

  const ScalperMarker({
    required this.index,
    required this.type,
    required this.price,
  });

  factory ScalperMarker.fromJson(Map<String, dynamic> json) {
    return ScalperMarker(
      index: (json['index'] as num).toInt(),
      type: json['type'] as String,
      price: (json['price'] as num).toDouble(),
    );
  }
}

class ProScalperData {
  final String timeframe;
  final String signal;
  final String bandPosition;
  final double upperBand;
  final double lowerBand;
  final double emaFast;
  final double rsi7;
  final int tpHits;
  final double winRate;
  final String dualConfluence;
  final List<ScalperMarker> markers;

  const ProScalperData({
    required this.timeframe,
    required this.signal,
    required this.bandPosition,
    required this.upperBand,
    required this.lowerBand,
    required this.emaFast,
    required this.rsi7,
    required this.tpHits,
    required this.winRate,
    required this.dualConfluence,
    required this.markers,
  });

  factory ProScalperData.fromJson(Map<String, dynamic> json) {
    return ProScalperData(
      timeframe: json['timeframe'] as String,
      signal: json['signal'] as String,
      bandPosition: json['band_position'] as String,
      upperBand: (json['upper_band'] as num).toDouble(),
      lowerBand: (json['lower_band'] as num).toDouble(),
      emaFast: (json['ema_fast'] as num).toDouble(),
      rsi7: (json['rsi_7'] as num).toDouble(),
      tpHits: (json['tp_hits'] as num).toInt(),
      winRate: (json['win_rate'] as num).toDouble(),
      dualConfluence: json['dual_confluence'] as String,
      markers: (json['markers'] as List<dynamic>? ?? [])
          .map((e) => ScalperMarker.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class ChartZone {
  final String kind;
  final bool isBull;
  final int startIndex;
  final double top;
  final double bot;
  final String label;

  const ChartZone({
    required this.kind,
    required this.isBull,
    required this.startIndex,
    required this.top,
    required this.bot,
    required this.label,
  });

  factory ChartZone.fromJson(Map<String, dynamic> json) {
    return ChartZone(
      kind: json['kind'] as String,
      isBull: json['is_bull'] as bool,
      startIndex: (json['start_index'] as num).toInt(),
      top: (json['top'] as num).toDouble(),
      bot: (json['bot'] as num).toDouble(),
      label: json['label'] as String,
    );
  }
}

class HomeDashboardData {
  final double portfolioValue;
  final double dailyPnl;
  final double dailyPnlPercent;
  final List<double> portfolioSparkline;
  final List<CategoryMetric> categories;
  final String featuredSymbol;
  final String featuredName;
  final double currentPrice;
  final double priceChange;
  final double priceChangePercent;
  final List<CandlePoint> candles;
  final AiInsight aiInsight;
  final ProScalperData? scalper;
  final List<ChartZone>? ictZones;

  const HomeDashboardData({
    required this.portfolioValue,
    required this.dailyPnl,
    required this.dailyPnlPercent,
    required this.portfolioSparkline,
    required this.categories,
    required this.featuredSymbol,
    required this.featuredName,
    required this.currentPrice,
    required this.priceChange,
    required this.priceChangePercent,
    required this.candles,
    required this.aiInsight,
    this.scalper,
    this.ictZones,
  });

  factory HomeDashboardData.fromJson(Map<String, dynamic> json) {
    return HomeDashboardData(
      portfolioValue: (json['portfolio_value'] as num).toDouble(),
      dailyPnl: (json['daily_pnl'] as num).toDouble(),
      dailyPnlPercent: (json['daily_pnl_percent'] as num).toDouble(),
      portfolioSparkline: (json['portfolio_sparkline'] as List<dynamic>)
          .map((e) => (e as num).toDouble())
          .toList(),
      categories: (json['categories'] as List<dynamic>)
          .map((e) => CategoryMetric.fromJson(e as Map<String, dynamic>))
          .toList(),
      featuredSymbol: json['featured_symbol'] as String,
      featuredName: json['featured_name'] as String,
      currentPrice: (json['current_price'] as num).toDouble(),
      priceChange: (json['price_change'] as num).toDouble(),
      priceChangePercent: (json['price_change_percent'] as num).toDouble(),
      candles: (json['candles'] as List<dynamic>)
          .map((e) => CandlePoint.fromJson(e as Map<String, dynamic>))
          .toList(),
      aiInsight: AiInsight.fromJson(json['ai_insight'] as Map<String, dynamic>),
      scalper: json['scalper'] != null
          ? ProScalperData.fromJson(json['scalper'] as Map<String, dynamic>)
          : null,
      ictZones: (json['ict_zones'] as List<dynamic>? ?? [])
          .map((e) => ChartZone.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class SignalCardItem {
  final String symbol;
  final String direction;
  final String action;
  final double price;
  final double changePercent;
  final int confidence;
  final List<double> sparkline;

  const SignalCardItem({
    required this.symbol,
    required this.direction,
    required this.action,
    required this.price,
    required this.changePercent,
    required this.confidence,
    required this.sparkline,
  });

  factory SignalCardItem.fromJson(Map<String, dynamic> json) {
    return SignalCardItem(
      symbol: json['symbol'] as String,
      direction: json['direction'] as String,
      action: json['action'] as String,
      price: (json['price'] as num).toDouble(),
      changePercent: (json['change_percent'] as num).toDouble(),
      confidence: (json['confidence'] as num).toInt(),
      sparkline: (json['sparkline'] as List<dynamic>)
          .map((e) => (e as num).toDouble())
          .toList(),
    );
  }
}

class WatchlistItem {
  final String symbol;
  final String name;
  final double price;
  final double changePercent;
  final int opportunity;
  bool starred;
  final List<double> sparkline;

  WatchlistItem({
    required this.symbol,
    required this.name,
    required this.price,
    required this.changePercent,
    required this.opportunity,
    required this.starred,
    required this.sparkline,
  });

  factory WatchlistItem.fromJson(Map<String, dynamic> json) {
    return WatchlistItem(
      symbol: json['symbol'] as String,
      name: json['name'] as String,
      price: (json['price'] as num).toDouble(),
      changePercent: (json['change_percent'] as num).toDouble(),
      opportunity: (json['opportunity'] as num).toInt(),
      starred: json['starred'] as bool,
      sparkline: (json['sparkline'] as List<dynamic>)
          .map((e) => (e as num).toDouble())
          .toList(),
    );
  }
}

class SmartAlertItem {
  final String id;
  final String title;
  final String subtitle;
  bool enabled;
  final String accent;

  SmartAlertItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.enabled,
    required this.accent,
  });

  factory SmartAlertItem.fromJson(Map<String, dynamic> json) {
    return SmartAlertItem(
      id: json['id'] as String,
      title: json['title'] as String,
      subtitle: json['subtitle'] as String,
      enabled: json['enabled'] as bool,
      accent: json['accent'] as String,
    );
  }
}

class SmcAnalysis {
  final String timeframe;
  final String signal;
  final String grade;
  final int score;
  final String htfBias;
  final String structure;
  final String zone;
  final int bullScore;
  final int bearScore;
  final String session;
  final String sweep;
  final String obTouch;
  final String fvgTouch;
  final double pdh;
  final double pdl;
  final double atr14;
  final int wins;
  final int losses;
  final double winRate;
  final int sigCount;
  final String sensitivity;
  final bool activeTrade;
  final double? entry;
  final double? sl;
  final double? tp1;
  final double? tp2;
  final double? tp3;
  final String sbWindow;
  final String viTouch;
  final double pwh;
  final double pwl;

  const SmcAnalysis({
    required this.timeframe,
    required this.signal,
    required this.grade,
    required this.score,
    required this.htfBias,
    required this.structure,
    required this.zone,
    required this.bullScore,
    required this.bearScore,
    required this.session,
    required this.sweep,
    required this.obTouch,
    required this.fvgTouch,
    required this.pdh,
    required this.pdl,
    required this.atr14,
    required this.wins,
    required this.losses,
    required this.winRate,
    this.sigCount = 0,
    this.sensitivity = 'Standard',
    this.activeTrade = false,
    this.entry,
    this.sl,
    this.tp1,
    this.tp2,
    this.tp3,
    this.sbWindow = 'OUTSIDE SB',
    this.viTouch = 'NO',
    this.pwh = 0.0,
    this.pwl = 0.0,
  });

  factory SmcAnalysis.fromJson(Map<String, dynamic> json) {
    return SmcAnalysis(
      timeframe: json['timeframe'] as String,
      signal: json['signal'] as String,
      grade: json['grade'] as String,
      score: (json['score'] as num).toInt(),
      htfBias: json['htf_bias'] as String,
      structure: json['structure'] as String,
      zone: json['zone'] as String,
      bullScore: (json['bull_score'] as num).toInt(),
      bearScore: (json['bear_score'] as num).toInt(),
      session: json['session'] as String,
      sweep: json['sweep'] as String,
      obTouch: json['ob_touch'] as String,
      fvgTouch: json['fvg_touch'] as String,
      pdh: (json['pdh'] as num).toDouble(),
      pdl: (json['pdl'] as num).toDouble(),
      atr14: (json['atr_14'] as num).toDouble(),
      wins: (json['wins'] as num).toInt(),
      losses: (json['losses'] as num).toInt(),
      winRate: (json['win_rate'] as num).toDouble(),
      sigCount: (json['sig_count'] as num?)?.toInt() ?? 0,
      sensitivity: (json['sensitivity'] as String?) ?? 'Standard',
      activeTrade: (json['active_trade'] as bool?) ?? false,
      entry: (json['entry'] as num?)?.toDouble(),
      sl: (json['sl'] as num?)?.toDouble(),
      tp1: (json['tp1'] as num?)?.toDouble(),
      tp2: (json['tp2'] as num?)?.toDouble(),
      tp3: (json['tp3'] as num?)?.toDouble(),
      sbWindow: (json['sb_window'] as String?) ?? 'OUTSIDE SB',
      viTouch: (json['vi_touch'] as String?) ?? 'NO',
      pwh: (json['pwh'] as num?)?.toDouble() ?? 0.0,
      pwl: (json['pwl'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class SignalsHubData {
  final int signalsToday;
  final int hitRate;
  final double avgReturn;
  final List<double> hubSparkline;
  final List<SignalCardItem> topSignals;
  final List<WatchlistItem> watchlist;
  final List<SmartAlertItem> smartAlerts;
  final int overallConfidence;
  final String confidenceLabel;
  final SmcAnalysis smc;
  final ProScalperData? scalper;
  final String dataSource;
  final String analyzedAt;
  final String riskWarning;

  const SignalsHubData({
    required this.signalsToday,
    required this.hitRate,
    required this.avgReturn,
    required this.hubSparkline,
    required this.topSignals,
    required this.watchlist,
    required this.smartAlerts,
    required this.overallConfidence,
    required this.confidenceLabel,
    required this.smc,
    this.scalper,
    this.dataSource = 'Simulated Live',
    this.analyzedAt = '',
    this.riskWarning = '',
  });

  factory SignalsHubData.fromJson(Map<String, dynamic> json) {
    return SignalsHubData(
      signalsToday: (json['signals_today'] as num).toInt(),
      hitRate: (json['hit_rate'] as num).toInt(),
      avgReturn: (json['avg_return'] as num).toDouble(),
      hubSparkline: (json['hub_sparkline'] as List<dynamic>)
          .map((e) => (e as num).toDouble())
          .toList(),
      topSignals: (json['top_signals'] as List<dynamic>)
          .map((e) => SignalCardItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      watchlist: (json['watchlist'] as List<dynamic>)
          .map((e) => WatchlistItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      smartAlerts: (json['smart_alerts'] as List<dynamic>)
          .map((e) => SmartAlertItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      overallConfidence: (json['overall_confidence'] as num).toInt(),
      confidenceLabel: json['confidence_label'] as String,
      smc: SmcAnalysis.fromJson(json['smc'] as Map<String, dynamic>),
      scalper: json['scalper'] != null
          ? ProScalperData.fromJson(json['scalper'] as Map<String, dynamic>)
          : null,
      dataSource: (json['data_source'] as String?) ?? 'Local Fallback',
      analyzedAt: (json['analyzed_at'] as String?) ?? '',
      riskWarning: (json['risk_warning'] as String?) ?? '',
    );
  }
}
