import 'dart:async';
import 'package:flutter/material.dart';
import '../models/market_analysis.dart';
import '../services/api_service.dart';
import '../theme/nexus_theme.dart';
import '../widgets/nexus_widgets.dart';

class SignalsScreen extends StatefulWidget {
  final ValueChanged<String> onSelectAsset;

  const SignalsScreen({super.key, required this.onSelectAsset});

  @override
  State<SignalsScreen> createState() => _SignalsScreenState();
}

class _SignalsScreenState extends State<SignalsScreen> {
  final ApiService _apiService = ApiService();
  SignalsHubData? _data;
  bool _loading = true;
  bool _scanning = false;
  bool _sortByScore = false;
  String? _timeframeState;
  String? _sensitivityState;
  Timer? _autoTimer;

  String get _timeframe => _timeframeState ?? '15M';
  String get _sensitivity => _sensitivityState ?? 'Standard';

  @override
  void initState() {
    super.initState();
    _data = _apiService.instantSignalsHub(
      timeframe: _timeframe,
      sensitivity: _sensitivity,
    );
    _loading = false;
    _load(silent: true);
    _autoTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _load(silent: true),
    );
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    final cached = _apiService.getCachedSignalsHub(
      timeframe: _timeframe,
      sensitivity: _sensitivity,
    );
    if (cached != null) {
      setState(() {
        _data = cached;
        _loading = false;
      });
    } else if (!silent && _data == null) {
      setState(() => _loading = true);
    }
    final data = await _apiService.fetchSignalsHub(
      timeframe: _timeframe,
      sensitivity: _sensitivity,
    );
    if (!mounted) return;
    setState(() {
      _data = data;
      _loading = false;
    });
  }

  void _changeTimeframe(String tf) {
    if (_timeframe == tf) return;
    setState(() => _timeframeState = tf);
    _load();
  }

  void _changeSensitivity(String s) {
    if (_sensitivity == s) return;
    setState(() => _sensitivityState = s);
    _load();
  }

  Future<void> _runAiScan() async {
    if (_scanning) return;
    setState(() => _scanning = true);
    await Future<void>.delayed(const Duration(milliseconds: 650));
    await _load();
    if (!mounted) return;
    setState(() => _scanning = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('AI Signal Hub refreshed • 24 active opportunities'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _showSignalDetail(SignalCardItem s) {
    final isBuy = s.action == 'BUY';
    final isSell = s.action == 'SELL';
    final color = isBuy
        ? NexusColors.green
        : (isSell ? NexusColors.red : NexusColors.amber);
    final tp = isBuy ? s.price * 1.035 : s.price * 0.965;
    final sl = isBuy ? s.price * 0.982 : s.price * 1.018;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: NexusColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CoinBadge(symbol: s.symbol, size: 34),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${s.symbol} • ${s.direction}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'AI Confidence: ${s.confidence}%',
                      style: TextStyle(color: color, fontSize: 12),
                    ),
                  ],
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: color),
                  ),
                  child: Text(
                    s.action,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: _levelBox('Entry', formatNumber(s.price), Colors.white)),
                const SizedBox(width: 8),
                Expanded(child: _levelBox('Target (TP)', formatNumber(tp), NexusColors.green)),
                const SizedBox(width: 8),
                Expanded(child: _levelBox('Stop Loss', formatNumber(sl), NexusColors.red)),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  final sym = s.symbol == 'XAU/USD'
                      ? 'XAUUSD'
                      : (s.symbol == 'XAG/USD'
                          ? 'XAGUSD'
                          : (s.symbol == 'DXY'
                              ? 'DX-Y.NYB'
                              : s.symbol.replaceAll('/USDT', '-USD')));
                  widget.onSelectAsset(sym);
                },
                style: FilledButton.styleFrom(backgroundColor: NexusColors.blue),
                icon: const Icon(Icons.candlestick_chart_rounded),
                label: const Text('Open Live Chart Terminal'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _levelBox(String label, String val, Color color) {
    return NexusCard(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: NexusColors.textMuted, fontSize: 11)),
          const SizedBox(height: 4),
          Text(
            '\$$val',
            style: TextStyle(
              color: color,
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  void _showAllSignalsSheet(List<SignalCardItem> signals) {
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
            const Text(
              'All Active AI Signals',
              style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            ...signals.map((s) {
              final isBuy = s.action == 'BUY';
              final color = isBuy ? NexusColors.green : NexusColors.red;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CoinBadge(symbol: s.symbol, size: 32),
                title: Text(
                  '${s.symbol} (${s.direction})',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Price: \$${formatNumber(s.price)} • Confidence ${s.confidence}%',
                  style: const TextStyle(color: NexusColors.textMuted, fontSize: 12),
                ),
                trailing: Text(
                  s.action,
                  style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 14),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _showSignalDetail(s);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  void _showCreateAlertDialog(SignalsHubData data) {
    final titleCtrl = TextEditingController(text: 'BTC Breakout');
    final targetCtrl = TextEditingController(text: 'Above \$70,000');

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: NexusColors.cardBg,
        title: const Text('New Smart Alert', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Alert Name'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: targetCtrl,
              decoration: const InputDecoration(labelText: 'Condition (e.g. Above \$70,000)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (titleCtrl.text.trim().isNotEmpty) {
                setState(() {
                  data.smartAlerts.insert(
                    0,
                    SmartAlertItem(
                      id: DateTime.now().millisecondsSinceEpoch.toString(),
                      title: titleCtrl.text.trim(),
                      subtitle: targetCtrl.text.trim(),
                      enabled: true,
                      accent: 'green',
                    ),
                  );
                });
              }
              Navigator.pop(ctx);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  void _showConfidenceBreakdown(SignalsHubData data) {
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
            Text(
              'Market Confidence • ${data.overallConfidence}%',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            _confRow('Trend Momentum', 0.88, NexusColors.green),
            _confRow('Volume Confirmation', 0.84, NexusColors.cyan),
            _confRow('AI Pattern Accuracy', 0.82, NexusColors.purple),
            _confRow('Volatility Stability', 0.79, NexusColors.amber),
          ],
        ),
      ),
    );
  }

  Widget _confRow(String label, double val, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(color: Colors.white, fontSize: 13)),
              Text(
                '${(val * 100).round()}%',
                style: TextStyle(color: color, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: val,
              minHeight: 5,
              backgroundColor: Colors.white10,
              valueColor: AlwaysStoppedAnimation<Color>(color),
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
      return const Center(child: Text('Unable to load AI Signal Hub'));
    }

    final watchlist = List<WatchlistItem>.from(data.watchlist);
    if (_sortByScore) {
      watchlist.sort((a, b) => b.opportunity.compareTo(a.opportunity));
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
        children: [
          _buildAiSignalHubCard(data),
          const SizedBox(height: 10),
          _buildLiveVerdictBanner(data),
          const SizedBox(height: 12),
          _buildSmcMatrixCard(data.smc),
          if (data.scalper != null) ...[
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => _showScalperPlanSheet(data.scalper!, data.topSignals.first.price),
              child: _buildProScalperCard(data.scalper!),
            ),
          ],
          const SizedBox(height: 16),
          _buildSectionHeader(
            'Top Signals',
            'View All',
            onTap: () => _showAllSignalsSheet(data.topSignals),
          ),
          const SizedBox(height: 10),
          _buildTopSignalsRow(data.topSignals),
          const SizedBox(height: 16),
          _buildSectionHeader(
            'My Watchlist',
            _sortByScore ? 'Sorted by Score' : 'Sort by Score',
            onTap: () => setState(() => _sortByScore = !_sortByScore),
          ),
          const SizedBox(height: 10),
          _buildWatchlistCard(watchlist),
          const SizedBox(height: 16),
          _buildSectionHeader(
            'Smart Alerts',
            '+ New Alert',
            onTap: () => _showCreateAlertDialog(data),
          ),
          const SizedBox(height: 10),
          _buildSmartAlertsRow(data.smartAlerts),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: () => _showConfidenceBreakdown(data),
            child: _buildMarketConfidenceCard(data),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveVerdictBanner(SignalsHubData data) {
    final smc = data.smc;
    final scalpSig = data.scalper?.signal ?? 'HOLD';
    final hasRiskBlock = data.riskWarning.contains('មិនទាន់ដល់ពេលល្អទេ') ||
        smc.session == 'OFF' ||
        (smc.signal == 'NONE' && scalpSig == 'HOLD');

    final isBuy = !hasRiskBlock &&
        (smc.signal.startsWith('BUY') || scalpSig == 'BUY');
    final isSell = !hasRiskBlock &&
        (smc.signal.startsWith('SELL') || scalpSig == 'SELL');

    final color = isBuy
        ? NexusColors.green
        : (isSell ? NexusColors.red : NexusColors.amber);
    final actionText = isBuy
        ? 'គួរទិញ • BUY XAU/USD'
        : (isSell
            ? 'គួរលក់ • SELL XAU/USD'
            : 'មិនទាន់ដល់ពេលល្អទេ • រង់ចាំសិន');

    return NexusCard(
      padding: const EdgeInsets.all(12),
      borderColor: color.withValues(alpha: 0.45),
      gradientColors: [
        color.withValues(alpha: 0.14),
        const Color(0xFF0A1022),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isBuy
                    ? Icons.trending_up_rounded
                    : (isSell
                        ? Icons.trending_down_rounded
                        : Icons.shield_outlined),
                color: color,
                size: 19,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  actionText,
                  style: TextStyle(
                    color: color,
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '${data.dataSource}${data.analyzedAt.isNotEmpty ? ' • ${data.analyzedAt}' : ''}',
                style: const TextStyle(color: NexusColors.textMuted, fontSize: 9.5),
              ),
            ],
          ),
          if (data.riskWarning.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  hasRiskBlock
                      ? Icons.warning_amber_rounded
                      : Icons.verified_outlined,
                  color: hasRiskBlock ? NexusColors.amber : NexusColors.green,
                  size: 14,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    data.riskWarning,
                    style: const TextStyle(
                      color: NexusColors.textSecondary,
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _nextKillzoneKhmer() {
    final now = DateTime.now().toUtc();
    final minsNow = now.hour * 60 + now.minute;
    const ldnStart = 7 * 60;
    const nyStart = 12 * 60;
    if (minsNow >= ldnStart && minsNow < 9 * 60) {
      return 'កំពុងបើក London KZ';
    }
    if (minsNow >= nyStart && minsNow < 14 * 60) {
      return 'កំពុងបើក NY KZ';
    }
    int diff = minsNow < ldnStart
        ? ldnStart - minsNow
        : (minsNow < nyStart ? nyStart - minsNow : (24 * 60 - minsNow) + ldnStart);
    final nextName = minsNow < ldnStart || minsNow >= nyStart ? 'London KZ' : 'NY KZ';
    final h = diff ~/ 60;
    final m = diff % 60;
    return '$nextName ក្នុង ${h}ម ${m}ន';
  }

  Widget _buildSmcMatrixCard(SmcAnalysis smc) {
    final sigColor = smc.signal.startsWith('BUY')
        ? NexusColors.green
        : (smc.signal.startsWith('SELL') ? NexusColors.red : NexusColors.amber);
    final tfs = ['1M', '5M', '15M', '1H', '4H'];
    final sensList = ['Strict', 'Standard', 'Aggressive', 'Maximum'];

    final sigKhmer = smc.signal.startsWith('BUY')
        ? 'គួរទិញ (BUY)'
        : (smc.signal.startsWith('SELL') ? 'គួរលក់ (SELL)' : 'រង់ចាំ (NONE)');
    final zoneKhmer = smc.zone == 'PREMIUM'
        ? 'តំបន់ថ្លៃ'
        : (smc.zone == 'DISCOUNT' ? 'តំបន់ថោក' : 'កណ្ដាល');

    Color biasColor(String val) {
      if (val == 'BULL' ||
          val == 'DISCOUNT' ||
          val == 'YES' ||
          val.startsWith('SSL')) {
        return NexusColors.green;
      }
      if (val == 'BEAR' || val == 'PREMIUM' || val.startsWith('BSL')) {
        return NexusColors.red;
      }
      return NexusColors.textSecondary;
    }

    return NexusCard(
      padding: const EdgeInsets.all(14),
      borderColor: NexusColors.amber.withValues(alpha: 0.35),
      gradientColors: const [Color(0xFF10172F), Color(0xFF090E1F)],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bolt_rounded, color: NexusColors.amber, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'ICT GOLD SMC PRO v3 • ${smc.sigCount} សញ្ញា',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              ...tfs.map((tf) {
                final active = tf == _timeframe;
                return Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: GestureDetector(
                    onTap: () => _changeTimeframe(tf),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: active
                            ? NexusColors.blue
                            : Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        tf,
                        style: TextStyle(
                          color: active ? Colors.white : NexusColors.textMuted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 26,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: sensList.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final s = sensList[i];
                final active = s == _sensitivity;
                return GestureDetector(
                  onTap: () => _changeSensitivity(s),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: active
                          ? NexusColors.purple.withValues(alpha: 0.28)
                          : Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: active ? NexusColors.purple : NexusColors.cardBorder,
                      ),
                    ),
                    child: Text(
                      s,
                      style: TextStyle(
                        color: active ? Colors.white : NexusColors.textMuted,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: NexusColors.cardBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _smcPair('សញ្ញា (Signal)', sigKhmer, sigColor),
                _smcPair('កម្រិត (Grade)', '${smc.grade} (${smc.score}/100)', sigColor),
                _smcPair('ម៉ោងទីផ្សារ', smc.session, NexusColors.amber),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _smcRow('ទិសដៅធំ (HTF)', smc.htfBias, biasColor(smc.htfBias),
              'រចនាសម្ព័ន្ធ', smc.structure, biasColor(smc.structure)),
          _smcRow('តំបន់តម្លៃ', zoneKhmer, biasColor(smc.zone),
              'Sweep ទឹកប្រាក់', smc.sweep, biasColor(smc.sweep)),
          _smcRow('ពិន្ទុឡើង (Bull)', '${smc.bullScore}/100', NexusColors.green,
              'ពិន្ទុចុះ (Bear)', '${smc.bearScore}/100', NexusColors.red),
          _smcRow('ប៉ះ OB', smc.obTouch, biasColor(smc.obTouch),
              'ប៉ះ FVG', smc.fvgTouch, biasColor(smc.fvgTouch)),
          _smcRow(
            'ប៉ះ VI',
            smc.viTouch,
            biasColor(smc.viTouch),
            'ម៉ោង SB',
            smc.sbWindow,
            smc.sbWindow == 'OUTSIDE SB'
                ? NexusColors.textMuted
                : NexusColors.cyan,
          ),
          if (smc.pwh > 0 && smc.pwl > 0)
            _smcRow('ខ្ពស់សប្តាហ៍ (PWH)', formatNumber(smc.pwh), NexusColors.red,
                'ទាបសប្តាហ៍ (PWL)', formatNumber(smc.pwl), NexusColors.green),
          if (smc.activeTrade && smc.entry != null && smc.sl != null) ...[
            const Divider(color: NexusColors.cardBorder, height: 14),
            _smcRow(
              'ចំណុចចូល (Entry)',
              formatNumber(smc.entry!),
              Colors.amberAccent,
              'កាត់ខាត (SL)',
              formatNumber(smc.sl!),
              NexusColors.red,
            ),
            _smcRow(
              'TP1 / TP2',
              '${formatNumber(smc.tp1 ?? 0)} / ${formatNumber(smc.tp2 ?? 0)}',
              NexusColors.green,
              'TP3 (3R)',
              formatNumber(smc.tp3 ?? 0),
              NexusColors.green,
            ),
          ] else
            _smcRow('ខ្ពស់ម្សិលមិញ', formatNumber(smc.pdh), NexusColors.red,
                'ទាបម្សិលមិញ', formatNumber(smc.pdl), NexusColors.green),
          _smcRow(
            'ATR(14)',
            '${smc.atr14.toStringAsFixed(2)} pts',
            NexusColors.amber,
            'អត្រាឈ្នះ (WR)',
            '${smc.winRate}% (${smc.wins}W/${smc.losses}L)',
            NexusColors.cyan,
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: NexusColors.cyan.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: NexusColors.cyan.withValues(alpha: 0.25)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded,
                        size: 14, color: NexusColors.cyan),
                    const SizedBox(width: 5),
                    Text(
                      _nextKillzoneKhmer(),
                      style: const TextStyle(
                        color: NexusColors.cyan,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: () => widget.onSelectAsset('XAUUSD'),
                  child: const Row(
                    children: [
                      Text(
                        'បើកក្រាហ្វិក',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(width: 3),
                      Icon(Icons.arrow_forward_ios_rounded,
                          size: 11, color: NexusColors.cyan),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showScalperPlanSheet(ProScalperData scalper, double price) {
    final isBuy = scalper.signal == 'BUY';
    final isSell = scalper.signal == 'SELL';
    final color = isBuy
        ? NexusColors.green
        : (isSell ? NexusColors.red : NexusColors.amber);
    final bandHalf = (scalper.upperBand - scalper.lowerBand) / 2;
    final atrApprox = bandHalf > 0 ? bandHalf / 1.65 : 3.5;
    final tp = isBuy
        ? price + atrApprox * 1.1
        : (isSell ? price - atrApprox * 1.1 : price);
    final sl = isBuy
        ? price - atrApprox * 1.2
        : (isSell ? price + atrApprox * 1.2 : price);

    final dualKhmer = scalper.dualConfluence.contains('BUY')
        ? 'គួរទិញ (BUY)'
        : (scalper.dualConfluence.contains('SELL')
            ? 'គួរលក់ (SELL)'
            : 'រង់ចាំសិន');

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
                const Icon(Icons.speed_rounded, color: NexusColors.cyan, size: 22),
                const SizedBox(width: 8),
                Text(
                  'គម្រោង PRO SCALPER • ${scalper.timeframe}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: color),
                  ),
                  child: Text(
                    dualKhmer,
                    style: TextStyle(
                      color: color,
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: _levelBox('តម្លៃផ្ទាល់', formatNumber(price), Colors.white)),
                const SizedBox(width: 8),
                Expanded(child: _levelBox('គោលដៅ (TP)', formatNumber(tp), NexusColors.green)),
                const SizedBox(width: 8),
                Expanded(child: _levelBox('កាត់ខាត (SL)', formatNumber(sl), NexusColors.red)),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'តំបន់ពពក: ${scalper.bandPosition} • RSI(7): ${scalper.rsi7.toStringAsFixed(1)} • ឈ្នះ TP: ${scalper.tpHits} (${scalper.winRate}%)',
              style: const TextStyle(color: NexusColors.textSecondary, fontSize: 12),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  widget.onSelectAsset('XAUUSD');
                },
                style: FilledButton.styleFrom(backgroundColor: NexusColors.blue),
                icon: const Icon(Icons.candlestick_chart_rounded),
                label: const Text('បើកក្រាហ្វិក Scalper ផ្ទាល់'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProScalperCard(ProScalperData scalper) {
    final isBuy = scalper.signal == 'BUY';
    final isSell = scalper.signal == 'SELL';
    final sigColor = isBuy
        ? NexusColors.green
        : (isSell ? NexusColors.red : NexusColors.amber);
    final dualColor = scalper.dualConfluence.contains('BUY')
        ? NexusColors.green
        : (scalper.dualConfluence.contains('SELL')
            ? NexusColors.red
            : NexusColors.cyan);

    final sigKhmer = isBuy ? 'គួរទិញ (BUY)' : (isSell ? 'គួរលក់ (SELL)' : 'រង់ចាំ');
    final dualKhmer = scalper.dualConfluence == 'SUPER BUY'
        ? 'ទិញខ្លាំង (SUPER)'
        : (scalper.dualConfluence == 'SUPER SELL'
            ? 'លក់ខ្លាំង (SUPER)'
            : (scalper.dualConfluence.contains('BUY')
                ? 'ទិញលឿន (BUY)'
                : (scalper.dualConfluence.contains('SELL')
                    ? 'លក់លឿន (SELL)'
                    : 'រង់ចាំសិន')));
    final bandKhmer = scalper.bandPosition == 'UPPER BAND'
        ? 'ពពកលើ (ថ្លៃ)'
        : (scalper.bandPosition == 'LOWER BAND'
            ? 'ពពកក្រោម (ថោក)'
            : 'កណ្ដាលពពក');
    final bandMeter = scalper.bandPosition == 'UPPER BAND'
        ? 0.88
        : (scalper.bandPosition == 'LOWER BAND' ? 0.14 : 0.50);
    final rsiLabel = scalper.rsi7 >= 70
        ? '${scalper.rsi7.toStringAsFixed(1)} (ថ្លៃពេក)'
        : (scalper.rsi7 <= 30
            ? '${scalper.rsi7.toStringAsFixed(1)} (ថោកពេក)'
            : scalper.rsi7.toStringAsFixed(1));

    return NexusCard(
      padding: const EdgeInsets.all(14),
      borderColor: NexusColors.cyan.withValues(alpha: 0.35),
      gradientColors: const [Color(0xFF0E1B34), Color(0xFF080E1D)],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.speed_rounded, color: NexusColors.cyan, size: 18),
              const SizedBox(width: 6),
              Text(
                'PRO SCALPER • ${scalper.timeframe}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: dualColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: dualColor.withValues(alpha: 0.6)),
                ),
                child: Text(
                  dualKhmer,
                  style: TextStyle(
                    color: dualColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _smcRow('សញ្ញា (Scalp)', sigKhmer, sigColor,
              'តំបន់ពពក', bandKhmer, NexusColors.cyan),
          _smcRow('ពពកក្រហមលើ', formatNumber(scalper.upperBand), NexusColors.red,
              'ពពកបៃតងក្រោម', formatNumber(scalper.lowerBand), NexusColors.green),
          _smcRow('RSI (7)', rsiLabel, NexusColors.amber,
              'ឈ្នះ TP / អត្រា', '${scalper.tpHits} (${scalper.winRate}%)', NexusColors.green),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text(
                'កម្រិតពពក:',
                style: TextStyle(color: NexusColors.textMuted, fontSize: 10.5),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: bandMeter,
                    minHeight: 5,
                    backgroundColor: NexusColors.green.withValues(alpha: 0.25),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      bandMeter > 0.7 ? NexusColors.red : NexusColors.cyan,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'ចុចមើល TP/SL ›',
                style: TextStyle(
                  color: NexusColors.cyan,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _smcPair(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: NexusColors.textMuted, fontSize: 10)),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _smcRow(
    String l1,
    String v1,
    Color c1,
    String l2,
    String v2,
    Color c2,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        children: [
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(l1, style: const TextStyle(color: NexusColors.textMuted, fontSize: 11)),
                Text(v1, style: TextStyle(color: c1, fontSize: 11.5, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(l2, style: const TextStyle(color: NexusColors.textMuted, fontSize: 11)),
                Text(v2, style: TextStyle(color: c2, fontSize: 11.5, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(
    String title,
    String action, {
    VoidCallback? onTap,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        GestureDetector(
          onTap: onTap,
          child: Text(
            action,
            style: const TextStyle(
              color: NexusColors.cyan,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAiSignalHubCard(SignalsHubData data) {
    return NexusCard(
      padding: const EdgeInsets.all(14),
      borderColor: NexusColors.purple.withValues(alpha: 0.4),
      gradientColors: const [Color(0xFF15193C), Color(0xFF0A1024)],
      child: Column(
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: _runAiScan,
                child: const AiOrb(size: 62),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'AI Signal Hub',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        GestureDetector(
                          onTap: _runAiScan,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: NexusColors.green.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: NexusColors.green.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _scanning ? Icons.sync : Icons.circle,
                                  size: _scanning ? 12 : 7,
                                  color: NexusColors.green,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _scanning ? 'Scanning' : 'Live',
                                  style: const TextStyle(
                                    color: NexusColors.green,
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
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(
                            data.riskWarning.contains('មិនទាន់ដល់ពេលល្អទេ')
                                ? 'មិនទាន់ដល់សំណាង • ទីផ្សារមានហានិភ័យ សូមរង់ចាំសញ្ញាច្បាស់លាស់សិន'
                                : 'កំពុងវិភាគមាស XAU/USD ផ្ទាល់តាមនាទី (ICT SMC & Pro Scalper)',
                            style: const TextStyle(
                              color: NexusColors.textSecondary,
                              fontSize: 11.5,
                              height: 1.38,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: SparklineWidget(
                            data: data.hubSparkline,
                            color: NexusColors.green,
                            height: 36,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: NexusColors.cardBorder),
            ),
            child: Row(
              children: [
                _statCol('Signals (${data.smc.timeframe})', '${data.signalsToday}', Colors.white),
                _vDivider(),
                _statCol('Win Rate', '${data.hitRate}%', Colors.white),
                _vDivider(),
                _statCol(
                  'Avg. Return',
                  '+${data.avgReturn.toStringAsFixed(2)}%',
                  NexusColors.green,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCol(String label, String value, Color valueColor) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: NexusColors.textMuted, fontSize: 10.5),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: valueColor,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _vDivider() {
    return Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: NexusColors.cardBorder,
    );
  }

  Widget _buildTopSignalsRow(List<SignalCardItem> signals) {
    return Row(
      children: List.generate(signals.length, (i) {
        final s = signals[i];
        final isBuy = s.action == 'BUY';
        final isSell = s.action == 'SELL';
        final accent = isBuy
            ? (i == 0 ? NexusColors.green : NexusColors.purple)
            : (isSell ? NexusColors.red : NexusColors.amber);
        final actionColor = isBuy
            ? NexusColors.green
            : (isSell ? NexusColors.red : NexusColors.amber);

        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: i < signals.length - 1 ? 8 : 0),
            child: GestureDetector(
              onTap: () => _showSignalDetail(s),
              child: NexusCard(
                padding: const EdgeInsets.all(10),
                borderColor: accent.withValues(alpha: 0.4),
                borderRadius: 14,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CoinBadge(symbol: s.symbol, size: 22),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.symbol,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                s.direction,
                                style: TextStyle(
                                  color: actionColor,
                                  fontSize: 9.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s.action,
                      style: TextStyle(
                        color: actionColor,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatNumber(s.price),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      () {
                        final p = s.changePercent.abs() < 0.005 ? 0.0 : s.changePercent;
                        return '${p >= 0 ? '+' : ''}${p.toStringAsFixed(2)}%';
                      }(),
                      style: TextStyle(color: actionColor, fontSize: 10.5),
                    ),
                    const SizedBox(height: 6),
                    SparklineWidget(
                      data: s.sparkline,
                      color: accent,
                      height: 26,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Confidence',
                          style: TextStyle(
                            color: NexusColors.textMuted,
                            fontSize: 9.5,
                          ),
                        ),
                        Text(
                          '${s.confidence}%',
                          style: TextStyle(
                            color: accent,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: s.confidence / 100.0,
                        minHeight: 3.5,
                        backgroundColor: Colors.white12,
                        valueColor: AlwaysStoppedAnimation<Color>(accent),
                      ),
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

  Widget _buildWatchlistCard(List<WatchlistItem> items) {
    return NexusCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Column(
        children: [
          const Row(
            children: [
              SizedBox(width: 26),
              Expanded(
                flex: 3,
                child: Text(
                  'Asset',
                  style: TextStyle(color: NexusColors.textMuted, fontSize: 11),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'Price',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: NexusColors.textMuted, fontSize: 11),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  '24H %',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: NexusColors.textMuted, fontSize: 11),
                ),
              ),
              SizedBox(
                width: 64,
                child: Text(
                  'Opportunity',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: NexusColors.textMuted, fontSize: 11),
                ),
              ),
            ],
          ),
          const Divider(color: NexusColors.cardBorder, height: 16),
          ...items.asMap().entries.map((entry) {
            final idx = entry.key;
            final item = entry.value;
            final cleanPct = item.changePercent.abs() < 0.005 ? 0.0 : item.changePercent;
            final isPos = cleanPct >= 0;
            final color = isPos ? NexusColors.green : NexusColors.red;
            final ringColor = idx == 0
                ? NexusColors.green
                : (idx == 1
                    ? NexusColors.purple
                    : (idx == 2 ? NexusColors.red : NexusColors.cyan));

            return InkWell(
              onTap: () {
                final sym = item.symbol == 'XAU/USD'
                    ? 'XAUUSD'
                    : (item.symbol == 'XAG/USD'
                        ? 'XAGUSD'
                        : (item.symbol == 'DXY'
                            ? 'DX-Y.NYB'
                            : item.symbol.replaceAll('/USDT', '-USD')));
                widget.onSelectAsset(sym);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => setState(() => item.starred = !item.starred),
                      child: Icon(
                        item.starred ? Icons.star : Icons.star_border,
                        size: 18,
                        color: item.starred
                            ? NexusColors.amber
                            : NexusColors.textMuted,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: Row(
                        children: [
                          CoinBadge(symbol: item.symbol, size: 24),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.symbol,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  item.name,
                                  style: const TextStyle(
                                    color: NexusColors.textMuted,
                                    fontSize: 10,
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
                      child: Text(
                        formatNumber(
                          item.price,
                          decimals: item.price < 10 ? 4 : 2,
                        ),
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 38,
                            child: SparklineWidget(
                              data: item.sparkline,
                              color: color,
                              height: 18,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${isPos ? '+' : ''}${cleanPct.toStringAsFixed(2)}%',
                            style: TextStyle(
                              color: color,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 48,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: OpportunityRing(
                          score: item.opportunity,
                          color: ringColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSmartAlertsRow(List<SmartAlertItem> alerts) {
    return SizedBox(
      height: 98,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: alerts.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final alert = alerts[index];
          final color = alert.accent == 'green'
              ? NexusColors.green
              : NexusColors.purple;
          return SizedBox(
            width: 182,
            child: NexusCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              borderRadius: 14,
              borderColor: alert.enabled
                  ? color.withValues(alpha: 0.35)
                  : NexusColors.cardBorder,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.notifications_active_outlined,
                          color: color, size: 17),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          alert.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          alert.subtitle,
                          style: const TextStyle(
                            color: NexusColors.textMuted,
                            fontSize: 10.5,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Transform.scale(
                        scale: 0.72,
                        child: Switch(
                          value: alert.enabled,
                          activeThumbColor: Colors.white,
                          activeTrackColor: NexusColors.green,
                          onChanged: (val) =>
                              setState(() => alert.enabled = val),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMarketConfidenceCard(SignalsHubData data) {
    return NexusCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderColor: NexusColors.cyan.withValues(alpha: 0.3),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: NexusColors.cyan.withValues(alpha: 0.14),
              border: Border.all(
                color: NexusColors.cyan.withValues(alpha: 0.6),
                width: 1.5,
              ),
            ),
            child: const Icon(Icons.track_changes, color: NexusColors.cyan),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Overall Market Confidence',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      data.confidenceLabel,
                      style: const TextStyle(
                        color: NexusColors.green,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: data.overallConfidence / 100.0,
                          minHeight: 4,
                          backgroundColor: Colors.white12,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            NexusColors.green,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '${data.overallConfidence}%',
            style: const TextStyle(
              color: NexusColors.green,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
