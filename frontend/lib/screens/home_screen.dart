import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/market_analysis.dart';
import '../services/api_service.dart';
import '../theme/nexus_theme.dart';
import '../widgets/nexus_widgets.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onOpenSignals;
  final String selectedSymbol;

  const HomeScreen({
    super.key,
    required this.onOpenSignals,
    this.selectedSymbol = 'XAUUSD',
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final ApiService _apiService = ApiService();
  HomeDashboardData? _data;
  String _activeSymbol = 'XAUUSD';
  String _timeframe = '1H';
  bool _hideBalance = false;
  bool _starred = false;
  bool _loading = true;
  bool? _lineChartModeState;
  bool? _showSmaState;
  bool? _showScalperState;
  bool? _showIctState;

  bool get _lineChartMode => _lineChartModeState ?? false;
  bool get _showSma => _showSmaState ?? true;
  bool get _showScalper => _showScalperState ?? false;
  bool get _showIct => _showIctState ?? true;
  Timer? _autoTimer;
  Timer? _tickTimer;
  Timer? _countdownTimer;
  Timer? _aiPollTimer;
  String? _lastPushedSignalKey;
  bool? _isAiPollInFlightState;
  String? _countdownState;
  double? _livePriceOverride;
  double? _livePctOverride;
  bool? _isTickInFlightState;
  bool? _isDashboardInFlightState;
  int? _tvClockOffsetSecState;
  AnimationController? _reactorCtrlState;
  bool? _aiScanningState;
  String? _aiVerdictState;
  int? _aiConfState;
  double? _aiAtrState;

  bool get _isTickInFlight => _isTickInFlightState ?? false;
  bool get _isDashboardInFlight => _isDashboardInFlightState ?? false;
  int get _tvClockOffsetSec => _tvClockOffsetSecState ?? 0;
  bool get _aiScanning => _aiScanningState ?? false;
  String get _aiVerdict => _aiVerdictState ?? 'រង់ចាំ';
  int get _aiConf => _aiConfState ?? 72;
  double get _aiAtr => _aiAtrState ?? 4.15;

  AnimationController get _reactorCtrl => _reactorCtrlState ??=
      AnimationController(
        vsync: this,
        duration: const Duration(seconds: 4),
      )..repeat();

  String get _countdown => _countdownState ?? _computeCountdown(_timeframe);

  String _computeCountdown(String tf) {
    final now = DateTime.now().toUtc();
    final periodSec = switch (tf) {
      '1M' => 60,
      '5M' => 300,
      '15M' => 900,
      '1H' => 3600,
      '4H' => 14400,
      _ => 86400,
    };
    final epochSec = (now.millisecondsSinceEpoch ~/ 1000) + _tvClockOffsetSec;
    final rem = periodSec - (epochSec % periodSec);
    final h = rem ~/ 3600;
    final m = (rem % 3600) ~/ 60;
    final s = rem % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    _activeSymbol = widget.selectedSymbol;
    _data = _apiService.instantDashboard(_activeSymbol, _timeframe);
    _loading = false;
    _load(silent: true);
    _pollLiveTick();
    _pollAiAgentAuto();
    _autoTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _load(silent: true),
    );
    _tickTimer = Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => _pollLiveTick(),
    );
    _aiPollTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _pollAiAgentAuto(),
    );
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final next = _computeCountdown(_timeframe);
      if (next != _countdownState) {
        setState(() => _countdownState = next);
      }
    });
  }

  @override
  void dispose() {
    _reactorCtrlState?.dispose();
    _autoTimer?.cancel();
    _tickTimer?.cancel();
    _aiPollTimer?.cancel();
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _pollAiAgentAuto() async {
    if (_activeSymbol != 'XAUUSD' || (_isAiPollInFlightState ?? false)) return;
    _isAiPollInFlightState = true;
    try {
      final aiRes = await _apiService.fetchCrtAiAgent(_timeframe);
      if (!mounted || aiRes == null) return;
      final action = (aiRes['action'] ?? 'WAIT').toString();
      final conf = (aiRes['confidence'] as num?)?.toInt() ?? _aiConf;
      final crtModel = (aiRes['crt_model'] ?? 'CRT').toString();
      final entry = (aiRes['entry'] as num?)?.toDouble() ?? 0.0;
      final sl = (aiRes['sl'] as num?)?.toDouble() ?? 0.0;
      final tp1 = (aiRes['tp1'] as num?)?.toDouble() ?? 0.0;

      final verdict = switch (action) {
        'BUY' => 'គួរទិញ',
        'SELL' => 'គួរលក់',
        'INVALID_CRT' => 'ហាមចូល',
        _ => 'រង់ចាំ',
      };

      setState(() {
        _aiVerdictState = verdict;
        _aiConfState = conf;
      });

      if (action == 'BUY' || action == 'SELL') {
        final sigKey = '$_timeframe:$action:${sl.toStringAsFixed(1)}:${tp1.toStringAsFixed(1)}';
        if (_lastPushedSignalKey != sigKey) {
          _lastPushedSignalKey = sigKey;
          final isBuy = action == 'BUY';
          final sigColor = isBuy ? const Color(0xFF00E676) : const Color(0xFFFF4D6D);
          final labelKh = isBuy ? 'ទិញ • BUY' : 'លក់ • SELL';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: const Color(0xFF10182B),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 7),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: sigColor.withValues(alpha: 0.7), width: 1.3),
              ),
              content: Row(
                children: [
                  Icon(
                    isBuy ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                    color: sigColor,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AI Signal ($labelKh) • $crtModel',
                          style: TextStyle(
                            color: sigColor,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Entry ${entry.toStringAsFixed(2)} | SL ${sl.toStringAsFixed(2)} | TP1 ${tp1.toStringAsFixed(2)}',
                          style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              action: SnackBarAction(
                label: 'មើល',
                textColor: sigColor,
                onPressed: () => _showAiAgentSheet(aiRes),
              ),
            ),
          );
        }
      }
    } finally {
      _isAiPollInFlightState = false;
    }
  }

  Future<void> _runAiReactorScan(HomeDashboardData data) async {
    if (_aiScanning) return;
    setState(() => _aiScanningState = true);
    _reactorCtrl.duration = const Duration(milliseconds: 900);
    _reactorCtrl.repeat();

    final aiFuture = _apiService.fetchCrtAiAgent(_timeframe);
    final hubFuture = _apiService.fetchSignalsHub(timeframe: _timeframe);
    await _load(silent: true);
    final aiRes = await aiFuture;
    final hub = await hubFuture;
    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;

    final smc = hub.smc;
    String verdict = 'រង់ចាំ';
    int conf = smc.score > 0 ? smc.score : hub.overallConfidence;
    if (aiRes != null) {
      final action = (aiRes['action'] ?? 'WAIT').toString();
      if (action == 'BUY') {
        verdict = 'គួរទិញ';
      } else if (action == 'SELL') {
        verdict = 'គួរលក់';
      } else if (action == 'INVALID_CRT') {
        verdict = 'ហាមចូល';
      } else {
        verdict = 'រង់ចាំ';
      }
      conf = (aiRes['confidence'] as num?)?.toInt() ?? conf;
    }

    _reactorCtrl.duration = const Duration(seconds: 4);
    _reactorCtrl.repeat();
    setState(() {
      _aiScanningState = false;
      _aiVerdictState = verdict;
      _aiConfState = conf;
      _aiAtrState = smc.atr14 > 0 ? smc.atr14 : 4.15;
    });
    if (mounted) {
      if (aiRes != null) {
        _showAiAgentSheet(aiRes);
      } else {
        _showAnalyzeSheet(_data ?? data);
      }
    }
  }

  Future<void> _pollLiveTick() async {
    if (_activeSymbol != 'XAUUSD' || _isTickInFlight) return;
    _isTickInFlightState = true;
    try {
      final tick = await _apiService.fetchLiveTick();
      if (!mounted || tick == null) return;
      final p = (tick['price'] as num?)?.toDouble();
      final pct = (tick['change_pct'] as num?)?.toDouble();
      final tvTs = (tick['ts'] as num?)?.toInt();
      if (tvTs != null) {
        final localSec = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
        _tvClockOffsetSecState = tvTs - localSec;
      }
      if (p == null) return;
      setState(() {
        _livePriceOverride = p;
        if (pct != null) _livePctOverride = pct;
      });
    } finally {
      _isTickInFlightState = false;
    }
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedSymbol != widget.selectedSymbol) {
      _activeSymbol = widget.selectedSymbol;
      _load();
    }
  }

  Future<void> _load({bool silent = false}) async {
    final cached = _apiService.getCachedDashboard(_activeSymbol, _timeframe);
    if (cached != null && _data != cached) {
      setState(() {
        _data = cached;
        _loading = false;
      });
    } else if (!silent && _data == null) {
      setState(() => _loading = true);
    }

    if (_isDashboardInFlight) return;
    _isDashboardInFlightState = true;
    try {
      final reqSymbol = _activeSymbol;
      final reqTf = _timeframe;
      final data = await _apiService.fetchHomeDashboard(
        symbol: reqSymbol,
        timeframe: reqTf,
      );
      if (!mounted || reqSymbol != _activeSymbol || reqTf != _timeframe) return;
      setState(() {
        _data = data;
        _livePriceOverride = null;
        _livePctOverride = null;
        _loading = false;
      });
    } finally {
      _isDashboardInFlightState = false;
    }
  }

  void _changeTimeframe(String tf) {
    if (_timeframe == tf) return;
    setState(() => _timeframe = tf);
    _load();
  }

  void _selectCategorySymbol(String symbol) {
    if (_activeSymbol == symbol) return;
    setState(() => _activeSymbol = symbol);
    _load();
  }

  double? _customGoldOz;
  double? _customCashUsd;

  double get _goldOz => _customGoldOz ?? 30.0;
  double get _cashUsd => _customCashUsd ?? 14500.0;

  void _showPortfolioSheet(HomeDashboardData data) {
    final ozCtrl = TextEditingController(text: _goldOz.toStringAsFixed(1));
    final cashCtrl = TextEditingController(text: _cashUsd.toStringAsFixed(0));

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: NexusColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        final goldVal = _goldOz * data.currentPrice;
        final total = goldVal + _cashUsd;
        final goldPct = total > 0 ? (goldVal / total) * 100 : 0.0;
        final cashPct = 100.0 - goldPct;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            18,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 26,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'គ្រប់គ្រង Portfolio មាស (XAU/USD)',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('មាស (${_goldOz.toStringAsFixed(1)} oz)',
                      style: const TextStyle(color: Colors.white, fontSize: 13)),
                  Text(
                    '\$${formatNumber(goldVal)} (${goldPct.toStringAsFixed(1)}%)',
                    style: const TextStyle(
                        color: NexusColors.amber,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: goldPct / 100,
                  minHeight: 5,
                  backgroundColor: Colors.white10,
                  valueColor: const AlwaysStoppedAnimation<Color>(NexusColors.amber),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('សាច់ប្រាក់បម្រុង (USD)',
                      style: TextStyle(color: Colors.white, fontSize: 13)),
                  Text(
                    '\$${formatNumber(_cashUsd)} (${cashPct.toStringAsFixed(1)}%)',
                    style: const TextStyle(
                        color: NexusColors.cyan,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: ozCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'ចំនួនមាស (oz)',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: cashCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'សាច់ប្រាក់ (\$)',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    setState(() {
                      _customGoldOz = double.tryParse(ozCtrl.text) ?? _goldOz;
                      _customCashUsd = double.tryParse(cashCtrl.text) ?? _cashUsd;
                    });
                    Navigator.pop(ctx);
                  },
                  style: FilledButton.styleFrom(backgroundColor: NexusColors.blue),
                  child: const Text('រក្សាទុក Portfolio'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showNewsSheet() async {
    final news = await _apiService.fetchNews();
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: NexusColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Live Gold & Macro News',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: NexusColors.amber.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${news.length} Live',
                    style: const TextStyle(
                      color: NexusColors.amber,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 340),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: news.length,
                separatorBuilder: (_, _) =>
                    const Divider(color: NexusColors.cardBorder, height: 12),
                itemBuilder: (_, i) {
                  final n = news[i];
                  final sent = n['sentiment'] ?? 'Macro';
                  final color = sent == 'Bullish'
                      ? NexusColors.green
                      : (sent == 'Bearish' ? NexusColors.red : NexusColors.amber);
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      n['title'] ?? '',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      n['meta'] ?? '',
                      style: const TextStyle(
                        color: NexusColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        sent,
                        style: TextStyle(
                          color: color,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAiAgentSheet(Map<String, dynamic> agent) {
    final action = (agent['action'] ?? 'WAIT').toString();
    final actionKh = (agent['action_kh'] ?? 'រង់ចាំ').toString();
    final tf = (agent['timeframe'] ?? _timeframe).toString();
    final phase = (agent['crt_phase'] ?? 'Accumulation').toString();
    final crtModel = (agent['crt_model'] ?? '3-Candle CRT').toString();
    final pattern = (agent['candlestick_pattern'] ?? 'None').toString();
    final sessionName = (agent['session_name'] ?? '').toString();
    final price = (agent['price'] as num?)?.toDouble() ?? 0.0;
    final crtH = (agent['crt_high'] as num?)?.toDouble() ?? 0.0;
    final crtM = (agent['crt_mid'] as num?)?.toDouble() ?? 0.0;
    final crtL = (agent['crt_low'] as num?)?.toDouble() ?? 0.0;
    final entry = (agent['entry'] as num?)?.toDouble() ?? 0.0;
    final sl = (agent['sl'] as num?)?.toDouble() ?? 0.0;
    final tp1 = (agent['tp1'] as num?)?.toDouble() ?? 0.0;
    final tp2 = (agent['tp2'] as num?)?.toDouble() ?? 0.0;
    final tp3 = (agent['tp3'] as num?)?.toDouble() ?? 0.0;
    final rrTp2 = (agent['rr_tp2'] as num?)?.toDouble() ?? 0.0;
    final lotSize = (agent['lot_size'] as num?)?.toDouble() ?? 0.01;
    final riskAmt = (agent['risk_amount'] as num?)?.toDouble() ?? 10.0;
    final conf = (agent['confidence'] as num?)?.toInt() ?? 50;
    final summary = (agent['summary_kh'] ?? '').toString();
    final grade = (agent['signal_grade'] ?? 'NONE').toString();
    final trend = (agent['trend'] ?? 'SIDEWAYS').toString();
    final confCount = (agent['confluence_count'] as num?)?.toInt() ?? 0;
    final effRisk = (agent['effective_risk_pct'] as num?)?.toDouble() ?? 0.0;
    final riskCapped = agent['risk_capped'] == true;
    final recommendation = (agent['recommendation_kh'] ?? '').toString();
    final patterns = (agent['patterns'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final patternBias = (agent['pattern_bias'] ?? 'NEUTRAL').toString();
    final smc = (agent['smc'] as Map<String, dynamic>? ?? <String, dynamic>{});
    final smcDetected = (smc['detected'] as List<dynamic>? ?? []).length;
    final riskPlan = (agent['risk_plan'] as Map<String, dynamic>? ?? <String, dynamic>{});
    final riskAllowed = agent['risk_allowed'] == true;
    final catalogSize = (agent['catalog_size'] as num?)?.toInt() ?? 0;
    final dataSource = (agent['data_source'] ?? '').toString();
    final rules = (agent['rules'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();

    final bool isBuy = action == 'BUY';
    final bool isSell = action == 'SELL';
    final bool isInvalid = action == 'INVALID_CRT';

    final Color badgeColor = isBuy
        ? const Color(0xFF00E676)
        : isSell
            ? const Color(0xFFFF4D6D)
            : isInvalid
                ? const Color(0xFFFF1744)
                : const Color(0xFFFFB020);

    final String heroTitle = isBuy
        ? 'ទិញ • BUY NOW'
        : isSell
            ? 'លក់ • SELL NOW'
            : isInvalid
                ? 'ហាមចូល • INVALID CRT'
                : 'រង់ចាំ • WAIT';

    final IconData heroIcon = isBuy
        ? Icons.trending_up_rounded
        : isSell
            ? Icons.trending_down_rounded
            : isInvalid
                ? Icons.block_rounded
                : Icons.hourglass_top_rounded;

    final List<Color> heroGradient = isBuy
        ? [const Color(0xFF063B27), const Color(0xFF0B1F1B)]
        : isSell
            ? [const Color(0xFF420D1B), const Color(0xFF1F0C15)]
            : isInvalid
                ? [const Color(0xFF3A0B14), const Color(0xFF160B12)]
                : [const Color(0xFF2B210B), const Color(0xFF131826)];

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0A0F1D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.82,
          minChildSize: 0.5,
          maxChildSize: 0.94,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Alex Netz AI Agent • $tf',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'XAU/USD @ ${price.toStringAsFixed(2)} • $crtModel',
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Text(
                      phase,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // HERO BUY / SELL SIGNAL CARD
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: heroGradient,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.7), width: 1.4),
                  boxShadow: [
                    BoxShadow(
                      color: badgeColor.withValues(alpha: 0.18),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                            border: Border.all(color: badgeColor.withValues(alpha: 0.6)),
                          ),
                          child: Icon(heroIcon, color: badgeColor, size: 26),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                heroTitle,
                                style: TextStyle(
                                  color: badgeColor,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.4,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                actionKh,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: badgeColor.withValues(alpha: 0.5)),
                          ),
                          child: Column(
                            children: [
                              Text(
                                '$conf%',
                                style: TextStyle(
                                  color: badgeColor,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const Text(
                                'ទំនុកចិត្ត',
                                style: TextStyle(color: Colors.white60, fontSize: 9.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: (conf / 100.0).clamp(0.0, 1.0),
                        minHeight: 5,
                        backgroundColor: Colors.white12,
                        valueColor: AlwaysStoppedAnimation<Color>(badgeColor),
                      ),
                    ),
                    if (sessionName.isNotEmpty ||
                        pattern != 'None' ||
                        grade != 'NONE' ||
                        confCount > 0 ||
                        riskCapped ||
                        patterns.isNotEmpty ||
                        smcDetected > 0 ||
                        dataSource.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (sessionName.isNotEmpty)
                            _agentTag(Icons.schedule_rounded, sessionName, const Color(0xFF38BDF8)),
                          if (pattern != 'None')
                            _agentTag(Icons.candlestick_chart_rounded, pattern, badgeColor),
                          if (grade != 'NONE')
                            _agentTag(Icons.workspace_premium_rounded, 'Grade $grade', const Color(0xFFFFB020)),
                          if (trend != 'SIDEWAYS')
                            _agentTag(Icons.trending_up_rounded, trend, const Color(0xFF38BDF8)),
                          if (confCount > 0)
                            _agentTag(Icons.auto_awesome_rounded, 'Confluence $confCount', const Color(0xFF00E676)),
                          if (riskCapped)
                            _agentTag(
                              Icons.shield_rounded,
                              'Risk ${effRisk.toStringAsFixed(1)}% (auto-cap)',
                              const Color(0xFFFFB020),
                            ),
                          if (patterns.isNotEmpty)
                            _agentTag(Icons.auto_awesome_rounded, '${patterns.length} patterns', const Color(0xFF00E676)),
                          if (smcDetected > 0)
                            _agentTag(Icons.account_tree_rounded, 'SMC $smcDetected', const Color(0xFF38BDF8)),
                          if (dataSource.isNotEmpty)
                            _agentTag(
                              Icons.cloud_done_rounded,
                              dataSource.length > 24 ? '${dataSource.substring(0, 24)}…' : dataSource,
                              const Color(0xFF9E9EB0),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // CRT Range strip
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF131B2E),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _agentStat('CRT High', crtH.toStringAsFixed(2), const Color(0xFFFF7A59)),
                    Container(width: 1, height: 28, color: Colors.white12),
                    _agentStat('50% (TP1)', crtM.toStringAsFixed(2), const Color(0xFF38BDF8)),
                    Container(width: 1, height: 28, color: Colors.white12),
                    _agentStat('CRT Low', crtL.toStringAsFixed(2), const Color(0xFF00E676)),
                  ],
                ),
              ),
              if (isBuy || isSell) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: badgeColor.withValues(alpha: 0.45)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _agentStat('Entry', entry.toStringAsFixed(2), Colors.white),
                          _agentStat('SL', sl.toStringAsFixed(2), const Color(0xFFFF4D6D)),
                          _agentStat('TP1', tp1.toStringAsFixed(2), const Color(0xFF00E676)),
                          _agentStat('TP2', tp2.toStringAsFixed(2), const Color(0xFF00E676)),
                          if (tp3 > 0)
                            _agentStat('TP3', tp3.toStringAsFixed(2), const Color(0xFF38BDF8)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Divider(color: Colors.white.withValues(alpha: 0.1), height: 1),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _agentStat('Risk:Reward', '1:${rrTp2.toStringAsFixed(2)}', const Color(0xFFFFB020)),
                          _agentStat('Lot Size', lotSize.toStringAsFixed(2), const Color(0xFF38BDF8)),
                          _agentStat('Risk \$', '\$${riskAmt.toStringAsFixed(1)}', Colors.white70),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                summary,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              if (recommendation.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: const Color(0xFF38BDF8).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    recommendation,
                    style: const TextStyle(color: Color(0xFF7DD3FC), fontSize: 12, height: 1.4),
                  ),
                ),
              ],
              if (patterns.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF131B2E),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'រូបមន្តរកឃើញ • $catalogSize formulas • Bias $patternBias',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: patterns.take(10).map((p) {
                          final name = (p['name'] ?? '').toString();
                          final bias = (p['bias'] ?? '').toString();
                          final color = bias == 'BULL'
                              ? const Color(0xFF00E676)
                              : bias == 'BEAR'
                                  ? const Color(0xFFFF4D6D)
                                  : const Color(0xFFFFB020);
                          return _agentTag(Icons.candlestick_chart_rounded, name, color);
                        }).toList(),
                      ),
                      if (smcDetected > 0) ...[
                        const SizedBox(height: 8),
                        Text(
                          'SMC: $smcDetected សញ្ញា (FVG / OB / BOS / CHoCH / Liquidity)',
                          style: const TextStyle(color: Color(0xFF7DD3FC), fontSize: 11.5),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              if (riskPlan.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: riskAllowed
                        ? const Color(0xFF00E676).withValues(alpha: 0.07)
                        : const Color(0xFFFF4D6D).withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: riskAllowed
                          ? const Color(0xFF00E676).withValues(alpha: 0.35)
                          : const Color(0xFFFF4D6D).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        riskAllowed ? 'ហានិភ័យ: អនុញ្ញាត' : 'ហានិភ័យ: ហាមចូល',
                        style: TextStyle(
                          color: riskAllowed ? const Color(0xFF00E676) : const Color(0xFFFF4D6D),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        (riskPlan['recommendation_kh'] ?? '').toString(),
                        style: const TextStyle(color: Colors.white70, fontSize: 11.5, height: 1.35),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              const Text(
                'លក្ខខណ្ឌ AI Agent (if / else CRT + Risk)',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              ...rules.map((r) {
                final st = (r['status'] ?? 'WARN').toString();
                final c = st == 'PASS'
                    ? const Color(0xFF00E676)
                    : st == 'FAIL'
                        ? const Color(0xFFFF4D6D)
                        : const Color(0xFFFFB020);
                final icon = st == 'PASS'
                    ? Icons.check_circle_rounded
                    : st == 'FAIL'
                        ? Icons.cancel_rounded
                        : Icons.schedule_rounded;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: const Color(0xFF131B2E),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, color: c, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (r['title_kh'] ?? '').toString(),
                              style: TextStyle(
                                color: c,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              (r['detail_kh'] ?? '').toString(),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11.5,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _agentStat(String label, String value, Color color) {
    return Column(
      children: [
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10.5)),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(color: color, fontSize: 13.5, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }

  Widget _agentTag(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showAnalyzeSheet(HomeDashboardData data) async {
    final full = await _apiService.fetchFullAnalysis(_activeSymbol, _timeframe);
    if (!mounted) return;
    final ind = full?['indicators'] as Map<String, dynamic>?;
    final sig = (full?['signal'] as String?) ?? 'HOLD';
    final trend = (full?['trend'] as String?) ?? 'SIDEWAYS';
    final source = (full?['source'] as String?) ?? 'Live';

    final highs = data.candles.map((e) => e.high).toList();
    final lows = data.candles.map((e) => e.low).toList();
    final resistance = (ind?['resistance'] as num?)?.toDouble() ??
        (highs.isEmpty ? data.currentPrice : highs.reduce(math.max));
    final support = (ind?['support'] as num?)?.toDouble() ??
        (lows.isEmpty ? data.currentPrice : lows.reduce(math.min));
    final rsi = (ind?['rsi_14'] as num?)?.toDouble() ?? 50.0;
    final sma = (ind?['sma_20'] as num?)?.toDouble() ?? data.currentPrice;
    final ema = (ind?['ema_12'] as num?)?.toDouble() ?? data.currentPrice;

    final sigColor = sig == 'BUY'
        ? NexusColors.green
        : (sig == 'SELL' ? NexusColors.red : NexusColors.amber);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: NexusColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '${data.featuredSymbol} ($_timeframe) Analysis',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: sigColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: sigColor),
                  ),
                  child: Text(
                    '$sig • $trend',
                    style: TextStyle(
                      color: sigColor,
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _miniStat(
                    'Resistance',
                    formatNumber(resistance, decimals: resistance > 100 ? 2 : 4),
                    NexusColors.red,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _miniStat(
                    'Support',
                    formatNumber(support, decimals: support > 100 ? 2 : 4),
                    NexusColors.green,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _miniStat('RSI (14)', rsi.toStringAsFixed(1), NexusColors.cyan),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _miniStat(
                    'SMA (20)',
                    formatNumber(sma, decimals: sma > 100 ? 2 : 4),
                    NexusColors.amber,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _miniStat(
                    'EMA (12)',
                    formatNumber(ema, decimals: ema > 100 ? 2 : 4),
                    NexusColors.purple,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '${data.aiInsight.summary}\nSource: $source',
              style: const TextStyle(
                color: NexusColors.textSecondary,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniStat(String label, String val, Color color) {
    return NexusCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: NexusColors.textMuted, fontSize: 11)),
          const SizedBox(height: 4),
          Text(
            val,
            style: TextStyle(
              color: color,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (_loading && data == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (data == null) {
      return const Center(child: Text('Unable to load terminal'));
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 92),
        children: [
          _buildAiReactorHero(data),
        ],
      ),
    );
  }

  Widget _buildAiReactorHero(HomeDashboardData data) {
    final livePrice = _livePriceOverride ?? data.currentPrice;
    final candles = data.candles;
    final highLevel = candles.isEmpty
        ? livePrice + 18
        : candles.map((e) => e.high).reduce(math.max);
    final lowLevel = candles.isEmpty
        ? livePrice - 18
        : candles.map((e) => e.low).reduce(math.min);

    final verdictColor = _aiVerdict == 'គួរទិញ'
        ? const Color(0xFF10E88A)
        : (_aiVerdict == 'គួរលក់'
            ? NexusColors.red
            : const Color(0xFF00FFA3));

    return Container(
      constraints: BoxConstraints(
        minHeight: MediaQuery.of(context).size.height - 150,
      ),
      padding: const EdgeInsets.fromLTRB(0, 18, 0, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const RadialGradient(
          center: Alignment(0, -0.35),
          radius: 1.0,
          colors: [
            Color(0xFF063830),
            Color(0xFF05181C),
            Color(0xFF060A15),
          ],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            children: [
              // Top Luxury Brand Pill
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFFFFB020).withValues(alpha: 0.14),
                      const Color(0xFF00FFA3).withValues(alpha: 0.08),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: const Color(0xFFFFB020).withValues(alpha: 0.38),
                    width: 1.1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFFB020).withValues(alpha: 0.10),
                      blurRadius: 16,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFFFB020).withValues(alpha: 0.20),
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: Color(0xFFFFC13B),
                        size: 12,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Alex Netz AI',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFB020).withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'GOLD PRO',
                        style: TextStyle(
                          color: Color(0xFFFFC13B),
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Modern Segmented 5M / 1H / 4H Timeframe Bar
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFF061018).withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: ['5M', '1H', '4H'].map((tf) {
                    final active = _timeframe == tf;
                    return GestureDetector(
                      onTap: () => _changeTimeframe(tf),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          gradient: active
                              ? const LinearGradient(
                                  colors: [Color(0xFF00E699), Color(0xFF00B8FF)],
                                )
                              : null,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: active
                              ? [
                                  BoxShadow(
                                    color: const Color(0xFF00D9B5).withValues(alpha: 0.35),
                                    blurRadius: 10,
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          tf,
                          style: TextStyle(
                            color: active ? const Color(0xFF041019) : Colors.white60,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 10),

              // Centerpiece Glowing Neon Plasma Orb (100% matching reference)
              GestureDetector(
                onTap: () => _runAiReactorScan(data),
                child: SizedBox(
                  width: 280,
                  height: 255,
                  child: AnimatedBuilder(
                    animation: _reactorCtrl,
                    builder: (_, __) {
                      return CustomPaint(
                        painter: _AiGoldReactorPainter(
                          progress: _reactorCtrl.value,
                          scanning: _aiScanning,
                          accent: const Color(0xFF00FF88),
                        ),
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _aiScanning
                                      ? 'SCAN'
                                      : formatNumber(livePrice, decimals: 2),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.6,
                                    shadows: [
                                      Shadow(
                                        color: Color(0xAA00FF88),
                                        blurRadius: 16,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _aiScanning
                                      ? 'កំពុងវិភាគ...'
                                      : 'XAU/USD • $_timeframe',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.72),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Curved Dark Lower Panel (100% matching reference)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 8),
            padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF07151A).withValues(alpha: 0.92),
                  const Color(0xFF050811).withValues(alpha: 0.98),
                ],
              ),
            ),
            child: Column(
              children: [
                // 2-Column Clean Key Levels (no boxes, matching reference)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _reactorMetric(
                      icon: Icons.arrow_downward_rounded,
                      iconBg: const Color(0xFF00FF88),
                      value: formatNumber(lowLevel),
                      unit: 'USD',
                      label: 'Support',
                    ),
                    _reactorMetric(
                      icon: Icons.arrow_upward_rounded,
                      iconBg: const Color(0xFFFF9F1C),
                      value: formatNumber(highLevel),
                      unit: 'USD',
                      label: 'Resist',
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Glowing Orange Start Pill Button (100% matching reference)
                GestureDetector(
                  onTap: () => _runAiReactorScan(data),
                  child: Container(
                    width: 210,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFFFB703), Color(0xFFFF7B00)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFF8800).withValues(alpha: 0.50),
                          blurRadius: 22,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _aiScanning ? 'កំពុងវិភាគ...' : 'Start',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Bottom 3-Column Telemetry Strip (clean, unboxed, matching reference)
                Row(
                  children: [
                    Expanded(
                      child: _reactorBottomStat(
                        val: _aiAtr.toStringAsFixed(2),
                        unit: 'pts',
                        label: 'ATR ប្រែប្រួល',
                        icon: Icons.speed_rounded,
                        color: Colors.white,
                      ),
                    ),
                    Expanded(
                      child: _reactorBottomStat(
                        val: _aiVerdict,
                        unit: '',
                        label: 'ស្ថានភាព AI',
                        icon: Icons.auto_awesome_rounded,
                        color: const Color(0xFF00FF88),
                        isHighlight: true,
                      ),
                    ),
                    Expanded(
                      child: _reactorBottomStat(
                        val: '$_aiConf',
                        unit: '%',
                        label: 'ទំនុកចិត្ត AI',
                        icon: Icons.bolt_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _reactorMetric({
    required IconData icon,
    required Color iconBg,
    required String value,
    required String unit,
    required String label,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: iconBg.withValues(alpha: 0.18),
                border: Border.all(color: iconBg.withValues(alpha: 0.55)),
              ),
              child: Icon(icon, color: iconBg, size: 11),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              unit,
              style: TextStyle(
                color: iconBg.withValues(alpha: 0.85),
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _reactorBottomStat({
    required String val,
    required String unit,
    required String label,
    required IconData icon,
    required Color color,
    bool isHighlight = false,
  }) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              val,
              style: TextStyle(
                color: color,
                fontSize: isHighlight ? 16 : 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (unit.isNotEmpty) ...[
              const SizedBox(width: 2),
              Text(
                unit,
                style: const TextStyle(
                  color: NexusColors.textSecondary,
                  fontSize: 10,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 3),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: const Color(0xFF00FFA3), size: 11),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                label,
                style: const TextStyle(
                  color: NexusColors.textMuted,
                  fontSize: 10,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPortfolioCard(HomeDashboardData data) {
    final livePortfolio = _customGoldOz != null || _customCashUsd != null
        ? (_goldOz * (_livePriceOverride ?? data.currentPrice) + _cashUsd)
        : data.portfolioValue;
    final isPos = data.dailyPnl >= 0;
    final pnlColor = isPos ? NexusColors.green : NexusColors.red;

    return GestureDetector(
      onTap: () => _showPortfolioSheet(data),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF172347),
              Color(0xFF0E1630),
              Color(0xFF090E1E),
            ],
          ),
          border: Border.all(
            color: NexusColors.cyan.withValues(alpha: 0.30),
            width: 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: NexusColors.cyan.withValues(alpha: 0.10),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'តម្លៃ Portfolio សរុប',
                        style: TextStyle(
                          color: NexusColors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () => setState(() => _hideBalance = !_hideBalance),
                        child: Icon(
                          _hideBalance
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 16,
                          color: NexusColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _hideBalance
                        ? '••••••••'
                        : '\$${formatNumber(livePortfolio)}',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      gradient: LinearGradient(
                        colors: [
                          NexusColors.cyan.withValues(alpha: 0.22),
                          NexusColors.purple.withValues(alpha: 0.22),
                        ],
                      ),
                      border: Border.all(
                        color: NexusColors.cyan.withValues(alpha: 0.4),
                        width: 0.8,
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.workspace_premium_rounded,
                          size: 13,
                          color: NexusColors.cyan,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'គណនីមាស PRO',
                          style: TextStyle(
                            color: NexusColors.cyan,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        'ចំណេញ/ខាត ថ្ងៃនេះ',
                        style: TextStyle(
                          color: NexusColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                      SizedBox(width: 4),
                      Icon(
                        Icons.info_outline,
                        size: 13,
                        color: NexusColors.textMuted,
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${isPos ? '+' : ''}\$${formatNumber(data.dailyPnl)}',
                    style: TextStyle(
                      color: pnlColor,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: pnlColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${isPos ? '+' : ''}${data.dailyPnlPercent.toStringAsFixed(2)}%',
                      style: TextStyle(
                        color: pnlColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SparklineWidget(
                    data: data.portfolioSparkline,
                    color: pnlColor,
                    height: 24,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoriesRow(List<CategoryMetric> categories) {
    final meta = [
      (Icons.bolt_rounded, const Color(0xFFEAB308), '5M'),
      (Icons.speed_rounded, NexusColors.cyan, '15M'),
      (Icons.trending_up_rounded, NexusColors.green, '1H'),
      (Icons.candlestick_chart_rounded, NexusColors.purple, '4H'),
    ];

    return Row(
      children: List.generate(categories.length, (i) {
        final item = categories[i];
        final (icon, color, tf) = meta[i % meta.length];
        final isSelected = _timeframe == tf;
        final cleanPct = item.changePercent.abs() < 0.005 ? 0.0 : item.changePercent;
        final isPos = cleanPct >= 0;
        final pctColor = isPos ? NexusColors.green : NexusColors.red;
        final pctText = '${isPos ? '+' : ''}${cleanPct.toStringAsFixed(2)}%';

        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: i < categories.length - 1 ? 8 : 0),
            child: GestureDetector(
              onTap: () => _changeTimeframe(tf),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      color.withValues(alpha: isSelected ? 0.18 : 0.09),
                      const Color(0xFF0A1022),
                    ],
                  ),
                  border: Border.all(
                    color: isSelected
                        ? color.withValues(alpha: 0.75)
                        : NexusColors.cardBorder.withValues(alpha: 0.9),
                    width: isSelected ? 1.2 : 1.0,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: color.withValues(alpha: 0.18),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: color.withValues(alpha: 0.16),
                            border: Border.all(
                              color: color.withValues(alpha: 0.45),
                              width: 0.8,
                            ),
                          ),
                          child: Icon(icon, color: color, size: 14),
                        ),
                        if (isSelected)
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: color,
                              boxShadow: [
                                BoxShadow(
                                  color: color.withValues(alpha: 0.8),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item.title,
                      style: const TextStyle(
                        color: NexusColors.textSecondary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatNumber(item.value),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      pctText,
                      style: TextStyle(
                        color: pctColor,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 5),
                    SparklineWidget(
                      data: item.sparkline,
                      color: isPos ? color : NexusColors.red,
                      height: 18,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildCandlestickCard(HomeDashboardData data) {
    final displayPrice = (_activeSymbol == 'XAUUSD' && _livePriceOverride != null)
        ? _livePriceOverride!
        : data.currentPrice;
    final displayPct = (_activeSymbol == 'XAUUSD' && _livePctOverride != null)
        ? _livePctOverride!
        : data.priceChangePercent;
    final isPos = displayPct >= 0;
    final changeColor = isPos ? NexusColors.green : NexusColors.red;
    final timeframes = ['1M', '5M', '15M', '1H', '4H', '1D'];

    final liveCandles = List<CandlePoint>.from(data.candles);
    if (_activeSymbol == 'XAUUSD' &&
        _livePriceOverride != null &&
        liveCandles.isNotEmpty) {
      final last = liveCandles.last;
      liveCandles[liveCandles.length - 1] = CandlePoint(
        timestamp: last.timestamp,
        open: last.open,
        high: math.max(last.high, displayPrice),
        low: math.min(last.low, displayPrice),
        close: displayPrice,
        volume: last.volume,
      );
    }

    final periodHigh = liveCandles.isEmpty
        ? displayPrice
        : liveCandles.map((e) => e.high).reduce(math.max);
    final periodLow = liveCandles.isEmpty
        ? displayPrice
        : liveCandles.map((e) => e.low).reduce(math.min);

    return NexusCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CoinBadge(symbol: data.featuredSymbol, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          data.featuredSymbol,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: NexusColors.green,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      data.featuredName,
                      style: const TextStyle(
                        color: NexusColors.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatNumber(
                      displayPrice,
                      decimals: displayPrice > 100 ? 2 : 4,
                    ),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    '${isPos ? '+' : ''}${formatNumber(data.priceChange, decimals: displayPrice < 10 ? 4 : 2)} (${isPos ? '+' : ''}${displayPct.toStringAsFixed(2)}%)',
                    style: TextStyle(
                      color: changeColor,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => setState(() => _starred = !_starred),
                child: Icon(
                  _starred ? Icons.star : Icons.star_border,
                  color: _starred ? NexusColors.amber : NexusColors.textMuted,
                  size: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: NexusColors.bgDark.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: NexusColors.cardBorder.withValues(alpha: 0.7)),
            ),
            child: Row(
              children: timeframes.map((tf) {
                final active = tf == _timeframe;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => _changeTimeframe(tf),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      decoration: BoxDecoration(
                        gradient: active
                            ? const LinearGradient(
                                colors: [NexusColors.blue, Color(0xFF1D4ED8)],
                              )
                            : null,
                        borderRadius: BorderRadius.circular(7),
                        boxShadow: active
                            ? [
                                BoxShadow(
                                  color: NexusColors.blue.withValues(alpha: 0.45),
                                  blurRadius: 8,
                                ),
                              ]
                            : null,
                      ),
                      child: Center(
                        child: Text(
                          tf,
                          style: TextStyle(
                            color: active
                                ? Colors.white
                                : NexusColors.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text(
                'បន្ថែម:',
                style: TextStyle(color: NexusColors.textMuted, fontSize: 10.5),
              ),
              const SizedBox(width: 6),
              _overlayChip('ICT', _showIct, NexusColors.purple,
                  () => setState(() => _showIctState = !_showIct)),
              const SizedBox(width: 6),
              _overlayChip('SCALP', _showScalper, NexusColors.green,
                  () => setState(() => _showScalperState = !_showScalper)),
              const SizedBox(width: 6),
              _overlayChip('MA', _showSma, NexusColors.amber,
                  () => setState(() => _showSmaState = !_showSma)),
              const Spacer(),
              GestureDetector(
                onTap: () => setState(() => _lineChartModeState = !_lineChartMode),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: NexusColors.cardBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _lineChartMode
                            ? Icons.show_chart_rounded
                            : Icons.candlestick_chart,
                        size: 15,
                        color: NexusColors.cyan,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _lineChartMode ? 'បន្ទាត់' : 'ទៀន',
                        style: const TextStyle(
                          color: NexusColors.textSecondary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          CandlestickVolumeChart(
            candles: liveCandles,
            currentPrice: displayPrice,
            showLineMode: _lineChartMode,
            showSma: _showSma,
            showScalper: _showScalper,
            scalperMarkers: data.scalper?.markers ?? const [],
            showIctZones: _showIct,
            ictZones: data.ictZones ?? const [],
            countdownText: _countdown,
          ),
        ],
      ),
    );
  }

  Widget _overlayChip(
    String label,
    bool active,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
        decoration: BoxDecoration(
          color: active
              ? color.withValues(alpha: 0.16)
              : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: active ? color.withValues(alpha: 0.55) : NexusColors.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? color : NexusColors.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _chartStat(String label, String val) {
    return Row(
      children: [
        Text(
          '$label: ',
          style: const TextStyle(color: NexusColors.textMuted, fontSize: 11),
        ),
        Text(
          val,
          style: const TextStyle(
            color: NexusColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildAiInsightCard(AiInsight insight) {
    return NexusCard(
      padding: const EdgeInsets.all(14),
      borderColor: NexusColors.purple.withValues(alpha: 0.35),
      gradientColors: const [Color(0xFF131538), Color(0xFF0B1024)],
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AiOrb(size: 56),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: NexusColors.blue.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.auto_awesome,
                            size: 11,
                            color: NexusColors.cyan,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'AI INSIGHT',
                            style: TextStyle(
                              color: NexusColors.cyan,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Text(
                      insight.updatedAt,
                      style: const TextStyle(
                        color: NexusColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: NexusColors.green,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  insight.summary,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    height: 1.38,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: insight.tags.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final tag = entry.value;
                    final color = idx == 0
                        ? NexusColors.green
                        : (idx == 1 ? NexusColors.cyan : NexusColors.purple);
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: color.withValues(alpha: 0.35)),
                      ),
                      child: Text(
                        tag,
                        style: TextStyle(
                          color: color,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions(HomeDashboardData data) {
    final scalpCount = data.scalper?.markers.length ?? 0;
    final sigBadge = scalpCount > 0 ? '$scalpCount' : 'LIVE';
    final actions = [
      (Icons.radar_rounded, 'វិភាគ', 'សូចនាករផ្ទាល់', NexusColors.cyan, null),
      (Icons.bolt_rounded, 'សញ្ញា', 'SMC & Scalper', NexusColors.purple, sigBadge),
      (Icons.pie_chart_rounded, 'Portfolio', 'គ្រប់គ្រងមាស', NexusColors.green, null),
      (Icons.newspaper_rounded, 'ព័ត៌មាន', 'មាស & Macro', NexusColors.amber, 'LIVE'),
    ];

    return Row(
      children: List.generate(actions.length, (i) {
        final (icon, title, sub, color, badge) = actions[i];
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: i < actions.length - 1 ? 8 : 0),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  if (title == 'សញ្ញា') {
                    widget.onOpenSignals();
                  } else if (title == 'វិភាគ') {
                    _showAnalyzeSheet(data);
                  } else if (title == 'Portfolio') {
                    _showPortfolioSheet(data);
                  } else if (title == 'ព័ត៌មាន') {
                    _showNewsSheet();
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 13),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        color.withValues(alpha: 0.13),
                        const Color(0xFF0A1022),
                      ],
                    ),
                    border: Border.all(
                      color: color.withValues(alpha: 0.30),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.08),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  color.withValues(alpha: 0.28),
                                  color.withValues(alpha: 0.06),
                                ],
                              ),
                              border: Border.all(
                                color: color.withValues(alpha: 0.65),
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: color.withValues(alpha: 0.3),
                                  blurRadius: 10,
                                ),
                              ],
                            ),
                            child: Icon(icon, color: color, size: 20),
                          ),
                          if (badge != null)
                            Positioned(
                              right: -8,
                              top: -5,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: title == 'សញ្ញា'
                                      ? NexusColors.purple
                                      : NexusColors.amber,
                                  borderRadius: BorderRadius.circular(8),
                                  boxShadow: [
                                    BoxShadow(
                                      color: color.withValues(alpha: 0.5),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                                child: Text(
                                  badge,
                                  style: TextStyle(
                                    color: title == 'សញ្ញា'
                                        ? Colors.white
                                        : Colors.black,
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        sub,
                        style: const TextStyle(
                          color: NexusColors.textSecondary,
                          fontSize: 9.5,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _AiGoldReactorPainter extends CustomPainter {
  final double progress;
  final bool scanning;
  final Color accent;

  _AiGoldReactorPainter({
    required this.progress,
    required this.scanning,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2 - 4;
    final center = Offset(cx, cy);
    final outerR = size.width * 0.37;
    final innerR = size.width * 0.215;

    // 1. Lush emerald nebula smoke billowing behind top-left & top of the orb
    final pulse = 0.94 + 0.06 * math.sin(progress * math.pi * 2);
    for (int b = 0; b < 4; b++) {
      final bx = cx - 20 + math.cos(progress * math.pi * 2 + b * 1.5) * 16;
      final by = cy - 26 + math.sin(progress * math.pi * 2 + b * 1.5) * 12;
      canvas.drawCircle(
        Offset(bx, by),
        outerR * (1.28 - b * 0.10) * pulse,
        Paint()
          ..color = accent.withValues(alpha: scanning ? 0.32 : (0.24 - b * 0.03))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 28),
      );
    }

    // 2. Dark orb interior (covers inner smoke so smoke only glows outside)
    canvas.drawCircle(
      center,
      outerR,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF0A2E22), Color(0xFF030A0F)],
        ).createShader(Rect.fromCircle(center: center, radius: outerR)),
    );

    // 3. Tight, sleek symmetric pedestal stand (matching reference 100%)
    final legPaint = Paint()
      ..color = accent.withValues(alpha: 0.90)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final leftStand = Path()
      ..moveTo(cx - outerR * 0.72, cy + outerR * 0.68)
      ..quadraticBezierTo(cx - outerR * 0.86, cy + outerR * 0.88, cx - outerR * 0.86, cy + outerR * 0.98)
      ..lineTo(cx - outerR * 0.28, cy + outerR * 0.98);
    final rightStand = Path()
      ..moveTo(cx + outerR * 0.72, cy + outerR * 0.68)
      ..quadraticBezierTo(cx + outerR * 0.86, cy + outerR * 0.88, cx + outerR * 0.86, cy + outerR * 0.98)
      ..lineTo(cx + outerR * 0.28, cy + outerR * 0.98);
    canvas.drawPath(leftStand, legPaint);
    canvas.drawPath(rightStand, legPaint);

    // 4. Outer neon green ring
    canvas.drawCircle(
      center,
      outerR,
      Paint()
        ..color = accent.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5,
    );
    canvas.drawCircle(
      center,
      outerR,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // 5. Electric lightning filaments crackling around inner ring
    final startAngle = progress * math.pi * 2;
    final boltPaint = Paint()
      ..color = accent.withValues(alpha: scanning ? 0.90 : 0.65)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < 10; i++) {
      final a = startAngle + (i * math.pi * 2 / 10);
      final p1 = Offset(cx + innerR * math.cos(a), cy + innerR * math.sin(a));
      final midR = innerR + 10 + (i % 3) * 4;
      final p2 = Offset(
        cx + midR * math.cos(a + 0.14),
        cy + midR * math.sin(a + 0.14),
      );
      final p3 = Offset(
        cx + (midR + 9) * math.cos(a - 0.08),
        cy + (midR + 9) * math.sin(a - 0.08),
      );
      final bolt = Path()..moveTo(p1.dx, p1.dy)..lineTo(p2.dx, p2.dy)..lineTo(p3.dx, p3.dy);
      canvas.drawPath(bolt, boltPaint);
    }

    // 6. White-hot inner glowing ring (100% matching reference)
    canvas.drawCircle(
      center,
      innerR,
      Paint()
        ..color = accent.withValues(alpha: 0.85)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9.0,
    );
    canvas.drawCircle(
      center,
      innerR,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );
  }

  @override
  bool shouldRepaint(covariant _AiGoldReactorPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.scanning != scanning ||
      oldDelegate.accent != accent;
}
