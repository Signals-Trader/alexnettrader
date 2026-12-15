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
  String _timeframe = '1D';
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
    _autoTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _load(silent: true),
    );
    _tickTimer = Timer.periodic(
      const Duration(milliseconds: 1500),
      (_) => _pollLiveTick(),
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
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _runAiReactorScan(HomeDashboardData data) async {
    if (_aiScanning) return;
    setState(() => _aiScanningState = true);
    _reactorCtrl.duration = const Duration(milliseconds: 900);
    _reactorCtrl.repeat();

    final hub = await _apiService.fetchSignalsHub(timeframe: '15M');
    await _load(silent: true);
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;

    final smc = hub.smc;
    final scalpSig = hub.scalper?.signal ?? 'HOLD';
    final blocked = hub.riskWarning.contains('មិនទាន់ដល់ពេលល្អទេ') ||
        smc.session == 'OFF' ||
        smc.signal == 'NONE';
    String verdict = 'រង់ចាំ';
    if (!blocked) {
      if (smc.signal.startsWith('BUY') && scalpSig != 'SELL') {
        verdict = 'គួរទិញ';
      } else if (smc.signal.startsWith('SELL') && scalpSig != 'BUY') {
        verdict = 'គួរលក់';
      }
    }

    _reactorCtrl.duration = const Duration(seconds: 4);
    _reactorCtrl.repeat();
    setState(() {
      _aiScanningState = false;
      _aiVerdictState = verdict;
      _aiConfState = smc.score > 0 ? smc.score : hub.overallConfidence;
      _aiAtrState = smc.atr14 > 0 ? smc.atr14 : 4.15;
    });
    if (mounted) {
      _showAnalyzeSheet(_data ?? data);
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
          const SizedBox(height: 16),
          GestureDetector(
            onTap: () => _showAnalyzeSheet(data),
            child: _buildAiInsightCard(data.aiInsight),
          ),
          const SizedBox(height: 12),
          _buildQuickActions(data),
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
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const RadialGradient(
          center: Alignment(0, -0.25),
          radius: 1.05,
          colors: [
            Color(0xFF062925),
            Color(0xFF07131E),
            Color(0xFF060A15),
          ],
        ),
        border: Border.all(
          color: const Color(0xFF00FFA3).withValues(alpha: 0.22),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00FFA3).withValues(alpha: 0.08),
            blurRadius: 24,
          ),
        ],
      ),
      child: Column(
        children: [
          // Top Premium Crown Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF0C2220),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFFFFB020).withValues(alpha: 0.35),
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.workspace_premium_rounded,
                  color: Color(0xFFFFB020),
                  size: 16,
                ),
                SizedBox(width: 6),
                Text(
                  'Alex Netz AI • Gold Pro',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Centerpiece Glowing Neon Reactor Orb
          GestureDetector(
            onTap: () => _runAiReactorScan(data),
            child: SizedBox(
              width: 230,
              height: 215,
              child: AnimatedBuilder(
                animation: _reactorCtrl,
                builder: (_, __) {
                  return CustomPaint(
                    painter: _AiGoldReactorPainter(
                      progress: _reactorCtrl.value,
                      scanning: _aiScanning,
                      accent: verdictColor,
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
                                fontSize: 32,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _aiScanning
                                  ? 'កំពុងវិភាគ AI...'
                                  : 'XAU/USD • LIVE',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.78),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.0,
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
          const SizedBox(height: 10),

          // 2-Column Live Key Levels (matching Download / Upload row)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _reactorMetric(
                icon: Icons.arrow_downward_rounded,
                iconBg: const Color(0xFF00FFA3),
                value: formatNumber(lowLevel),
                unit: 'USD',
                label: 'តំបន់ទ្រទ្រង់ (Support)',
              ),
              Container(
                width: 1,
                height: 30,
                color: Colors.white.withValues(alpha: 0.08),
              ),
              _reactorMetric(
                icon: Icons.arrow_upward_rounded,
                iconBg: const Color(0xFFFFB020),
                value: formatNumber(highLevel),
                unit: 'USD',
                label: 'តំបន់ទប់ទល់ (Resist)',
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Glowing Orange Start CTA Pill
          GestureDetector(
            onTap: () => _runAiReactorScan(data),
            child: Container(
              width: 210,
              padding: const EdgeInsets.symmetric(vertical: 13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFB020), Color(0xFFFF7A00)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF8C00).withValues(alpha: 0.42),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: Text(
                _aiScanning ? 'កំពុងវិភាគ AI...' : 'ចាប់ផ្តើមវិភាគ (Start)',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Bottom 3-Column AI Telemetry Strip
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
                  color: verdictColor,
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
    );
  }

  Widget _reactorMetric({
    required IconData icon,
    required Color iconBg,
    required String value,
    required String unit,
    required String label,
  }) {
    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: iconBg.withValues(alpha: 0.16),
            border: Border.all(color: iconBg.withValues(alpha: 0.55)),
          ),
          child: Icon(icon, color: iconBg, size: 13),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 3),
                Text(
                  unit,
                  style: const TextStyle(
                    color: NexusColors.textMuted,
                    fontSize: 9.5,
                  ),
                ),
              ],
            ),
            Text(
              label,
              style: const TextStyle(
                color: NexusColors.textMuted,
                fontSize: 10,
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
    final cy = size.height / 2 - 6;
    final center = Offset(cx, cy);
    final outerR = size.width * 0.41;
    final innerR = size.width * 0.27;

    // 1. Atmospheric neon smoke/aura glow
    final auraPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          accent.withValues(alpha: scanning ? 0.38 : 0.22),
          accent.withValues(alpha: 0.06),
          Colors.transparent,
        ],
        stops: const [0.42, 0.72, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: outerR * 1.28));
    canvas.drawCircle(center, outerR * 1.28, auraPaint);

    // 2. Dark core fill
    canvas.drawCircle(
      center,
      outerR,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF0A2420), Color(0xFF050E16)],
        ).createShader(Rect.fromCircle(center: center, radius: outerR)),
    );

    // 3. Futuristic pedestal stand legs (bottom left & right, matching Image 1)
    final legPaint = Paint()
      ..color = accent.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final leftLeg = Path()
      ..moveTo(cx - outerR * 0.78, cy + outerR * 0.62)
      ..lineTo(cx - outerR * 1.02, cy + outerR * 1.03)
      ..lineTo(cx - outerR * 0.25, cy + outerR * 1.03);
    final rightLeg = Path()
      ..moveTo(cx + outerR * 0.78, cy + outerR * 0.62)
      ..lineTo(cx + outerR * 1.02, cy + outerR * 1.03)
      ..lineTo(cx + outerR * 0.25, cy + outerR * 1.03);
    canvas.drawPath(leftLeg, legPaint);
    canvas.drawPath(rightLeg, legPaint);

    // Subtle horizontal base line
    canvas.drawLine(
      Offset(cx - outerR * 1.15, cy + outerR * 1.06),
      Offset(cx + outerR * 1.15, cy + outerR * 1.06),
      Paint()
        ..color = accent.withValues(alpha: 0.25)
        ..strokeWidth = 1.0,
    );

    // 4. Outer neon ring
    canvas.drawCircle(
      center,
      outerR,
      Paint()
        ..color = accent.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // 5. Rotating energy arc
    final sweepAngle = scanning ? math.pi * 1.1 : math.pi * 0.65;
    final startAngle = progress * math.pi * 2;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: innerR + 10),
      startAngle,
      sweepAngle,
      false,
      Paint()
        ..color = accent.withValues(alpha: scanning ? 0.9 : 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    // 6. Inner glowing ring
    canvas.drawCircle(
      center,
      innerR,
      Paint()
        ..color = accent.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0,
    );
    canvas.drawCircle(
      center,
      innerR,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
  }

  @override
  bool shouldRepaint(covariant _AiGoldReactorPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.scanning != scanning ||
      oldDelegate.accent != accent;
}
