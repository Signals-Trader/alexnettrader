import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../services/api_service.dart';
import '../theme/nexus_theme.dart';
import '../widgets/nexus_widgets.dart';

class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> with TickerProviderStateMixin {
  final TextEditingController _capitalCtrl = TextEditingController(text: '1000');
  final TextEditingController _riskCtrl = TextEditingController(text: '2');
  TextEditingController? _slPipsCtrlState;

  TextEditingController get _slPipsCtrl =>
      _slPipsCtrlState ??= TextEditingController(text: '50');

  bool? _backendOnline;
  double _minConfidence = 75;
  bool? _pushAlertsState;
  bool? _autoRefreshState;
  bool? _strictFilterState;

  bool get _pushAlerts => _pushAlertsState ?? true;
  bool get _autoRefresh => _autoRefreshState ?? true;
  bool get _strictFilter => _strictFilterState ?? false;

  Map<String, dynamic>? _social;
  bool _socialLoading = false;

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    _checkBackend();
    _fetchSocial();
  }

  @override
  void dispose() {
    _capitalCtrl.dispose();
    _riskCtrl.dispose();
    _slPipsCtrlState?.dispose();
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _checkBackend() async {
    try {
      final res = await http
          .get(Uri.parse('${ApiService.baseUrl}/health'))
          .timeout(const Duration(seconds: 2));
      if (!mounted) return;
      setState(() => _backendOnline = res.statusCode == 200);
    } catch (_) {
      if (!mounted) return;
      setState(() => _backendOnline = false);
    }
  }

  Future<void> _fetchSocial() async {
    if (!mounted) return;
    setState(() => _socialLoading = true);
    try {
      final res = await http
          .get(Uri.parse('${ApiService.baseUrl}/api/social-intelligence?limit=8'))
          .timeout(const Duration(seconds: 15));
      if (!mounted) return;
      if (res.statusCode == 200) {
        setState(() => _social = jsonMap(res.body));
      }
    } catch (_) {
      // keep previous data
    }
    if (mounted) setState(() => _socialLoading = false);
  }

  Future<Map<String, dynamic>?> _apiGet(String path) async {
    try {
      final res = await http
          .get(Uri.parse('${ApiService.baseUrl}$path'))
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) return jsonMap(res.body);
    } catch (_) {}
    return null;
  }

  void _showLoading() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: NexusColors.cyan),
      ),
    );
  }

  void _closeLoading() {
    if (context.mounted) Navigator.pop(context);
  }

  void _showPanel(String title, Widget content) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: NexusColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(18),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: NexusColors.cyan,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 12),
              content,
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(String text, {Color color = Colors.white70}) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: TextStyle(color: color, fontSize: 12, height: 1.35)),
      );

  Future<void> _openApiService() async {
    _showLoading();
    await _checkBackend();
    _closeLoading();
    _showPanel(
      'API SERVICE',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _line('ស្ថានភាព: ${_backendOnline == true ? "បានតភ្ជាប់ ✅" : "បិទ ❌"}',
              color: _backendOnline == true ? NexusColors.green : NexusColors.red),
          _line('Base URL: ${ApiService.baseUrl}'),
          _line('ទិន្នន័យ: TradingView TVC:GOLD (WebSocket + scanner)'),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: () async {
              _showLoading();
              await _checkBackend();
              _closeLoading();
            },
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('ពិនិត្យឡើងវិញ'),
          ),
        ],
      ),
    );
  }

  void _openGoldSession() {
    _showPanel(
      'GOLD SESSION (XAU/USD)',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _line(_cambodiaSessionStatus(), color: NexusColors.amber),
          _line('CRT Windows: 1AM / 5AM / 9AM EST ជាពេលល្អសម្រាប់ Sweep & Distribution'),
          _line('London Killzone: ១៤:០០–១៦:០០ ម៉ោងខ្មែរ'),
          _line('NY Killzone: ១៩:០០–២១:០០ ម៉ោងខ្មែរ'),
        ],
      ),
    );
  }

  Future<void> _openPatternLib() async {
    _showLoading();
    final d = await _apiGet('/api/ai-agent?timeframe=1H&balance=1000&risk_pct=1');
    _closeLoading();
    if (d == null) {
      _showInfo('Pattern Library', 'មិនអាចទាញទិន្នន័យពី AI Agent បានទេ។ ពិនិត្យ API service។');
      return;
    }
    final fam = (d['catalog_families'] as Map<String, dynamic>? ?? {});
    final patterns = (d['patterns'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    _showPanel(
      'PATTERN LIBRARY',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _line('រូបមន្តសរុប: ${d['catalog_size']}', color: NexusColors.cyan),
          _line('Candlestick ${fam['candle'] ?? 0} • Reversal ${fam['reversal'] ?? 0} • Continuation ${fam['continuation'] ?? 0} • Bilateral ${fam['bilateral'] ?? 0} • SMC ${fam['smc'] ?? 0}'),
          const SizedBox(height: 6),
          _line('រកឃើញ ${d['pattern_count']} រូបមន្ត • Bias ${d['pattern_bias']}',
              color: NexusColors.green),
          const Divider(color: NexusColors.cardBorder),
          ...patterns.take(12).map(
                (p) => _line(
                  '${p['bias']} • ${p['name']} — ${p['detail_kh']}',
                  color: p['bias'] == 'BULL'
                      ? NexusColors.green
                      : p['bias'] == 'BEAR'
                          ? NexusColors.red
                          : NexusColors.amber,
                ),
              ),
        ],
      ),
    );
  }

  Future<void> _openRiskEngine() async {
    _showLoading();
    final d = await _apiGet('/api/ai-agent?timeframe=1H&balance=1000&risk_pct=1');
    _closeLoading();
    if (d == null) {
      _showInfo('Risk Engine', 'មិនអាចទាញទិន្នន័យបានទេ។');
      return;
    }
    final plan = (d['risk_plan'] as Map<String, dynamic>? ?? {});
    final checks = (plan['checks'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    _showPanel(
      'RISK ENGINE (REAL)',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _line('សញ្ញា: ${d['action']} • Confidence ${d['confidence']}%'),
          _line('ហានិភ័យ: ${d['risk_allowed'] == true ? "អនុញ្ញាត ✅" : "ហាមចូល ⛔"}',
              color: d['risk_allowed'] == true ? NexusColors.green : NexusColors.red),
          if (plan.isNotEmpty) ...[
            _line('Lot ${plan['lot_size']} • SL ${plan['sl']} • TP2 ${plan['tp2']} • R:R 1:${plan['rr_tp2']}'),
            _line('ហានិភ័យ ${plan['effective_risk_pct']}% = \$${plan['risk_amount']}'),
          ],
          const Divider(color: NexusColors.cardBorder),
          ...checks.map(
            (c) => _line(
              '${c['status']} • ${c['name']} — ${c['detail']}',
              color: c['status'] == 'PASS' ? NexusColors.green : NexusColors.red,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openLiveFeed() async {
    _showLoading();
    final d = await _apiGet('/api/tick');
    _closeLoading();
    if (d == null || d['ok'] != true) {
      _showInfo('Live Feed', 'មិនអាចទាញតម្លៃ TVC:GOLD ពិតបានទេ។');
      return;
    }
    _showPanel(
      'LIVE FEED • TVC:GOLD',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _line('តម្លៃបច្ចុប្បន្ន: \$${d['price']}', color: NexusColors.cyan),
          _line('Open \$${d['open']} • High \$${d['high']} • Low \$${d['low']}'),
          _line('ប្រែប្រួល: ${d['change_pct']}%',
              color: (d['change_pct'] as num) >= 0 ? NexusColors.green : NexusColors.red),
          _line('TradingView ts: ${d['ts']}', color: NexusColors.textMuted),
        ],
      ),
    );
  }

  Future<void> _openSocialIntel() async {
    if (_social == null) await _fetchSocial();
    final summary = (_social?['summary'] as Map<String, dynamic>? ?? {});
    final items = (_social?['items'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    _showPanel(
      'SOCIAL INTELLIGENCE',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _line('ប្រភព: ${((_social?['sources'] as List<dynamic>? ?? []).where((s) => (s as Map)['ok'] == true).length)} ដំណើរការ • សារសរុប ${summary['total'] ?? 0}',
              color: NexusColors.cyan),
          _line('Sentiment: ${summary['overall_sentiment'] ?? '...'} (Bull ${summary['bullish'] ?? 0} / Bear ${summary['bearish'] ?? 0})',
              color: NexusColors.amber),
          const Divider(color: NexusColors.cardBorder),
          ...((summary['key_insights'] as List<dynamic>? ?? [])
              .map((x) => _line('• $x', color: NexusColors.green))),
          const Divider(color: NexusColors.cardBorder),
          ...items.take(8).map(
                (it) => _line(
                  '[${it['source']}] ${it['sentiment']} — ${it['title']}',
                  color: it['sentiment'].toString().contains('BULL')
                      ? NexusColors.green
                      : it['sentiment'].toString().contains('BEAR')
                          ? NexusColors.red
                          : NexusColors.amber,
                ),
              ),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: _fetchSocial,
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('ស្រង់ឡើងវិញ'),
          ),
        ],
      ),
    );
  }

  Map<String, dynamic> jsonMap(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  String _cambodiaSessionStatus() {
    final utc = DateTime.now().toUtc();
    final kh = utc.add(const Duration(hours: 7));
    final khTime =
        '${kh.hour.toString().padLeft(2, '0')}:${kh.minute.toString().padLeft(2, '0')} (ម៉ោងខ្មែរ)';
    final h = utc.hour;
    final session = (h >= 7 && h < 9)
        ? 'London Killzone (ចលនាខ្លាំង)'
        : (h >= 12 && h < 14)
            ? 'NY Killzone (ចលនាខ្លាំង)'
            : (h >= 7 && h < 21)
                ? 'ម៉ោង London / NY'
                : 'ម៉ោង Asian (ស្ងាត់បន្តិច)';
    return '$khTime • $session';
  }

  @override
  Widget build(BuildContext context) {
    final capital = double.tryParse(_capitalCtrl.text) ?? 0;
    final riskPct = double.tryParse(_riskCtrl.text) ?? 0;
    final slPips = double.tryParse(_slPipsCtrl.text) ?? 50;
    final maxLoss = capital * (riskPct / 100);
    final lotSize = slPips > 0 ? (maxLoss / (slPips * 10.0)) : 0.0;
    final target2R = maxLoss * 2;

    final summary = (_social?['summary'] as Map<String, dynamic>? ?? {});
    final socialItems = (_social?['items'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final activeSources = (_social?['sources'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .where((s) => (s['count'] as int? ?? 0) > 0)
        .toList();
    final sourceValues = activeSources
        .map((s) => (s['count'] as int?) ?? 0)
        .toList();
    final bySource = <String, int>{};
    for (final it in socialItems) {
      final s = (it['source'] ?? 'Other').toString();
      bySource[s] = (bySource[s] ?? 0) + 1;
    }
    final barValues = bySource.values.take(6).toList();

    return Stack(
      children: [
        Positioned.fill(child: CustomPaint(painter: const _BackgroundPainter())),
        ListView(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
          children: [
            // ---------------- HEADER ----------------
            const Text(
              'NEXUS AI INTELLIGENCE',
              style: TextStyle(
                color: NexusColors.cyan,
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.6,
              ),
            ),
            const SizedBox(height: 3),
            const Text(
              'AI ENGINE • PATTERNS • RISK • SOCIAL SIGNALS',
              style: TextStyle(
                color: NexusColors.textMuted,
                fontSize: 10.5,
                letterSpacing: 1.0,
              ),
            ),
            const SizedBox(height: 14),

            // ---------------- AI GENERATION (top box) ----------------
            _neonPanel(
              title: 'AI GENERATION',
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  _topTile(Icons.edit_note_rounded, 'Content\nCreation', '131', NexusColors.purple, _openPatternLib),
                  _topTile(Icons.image_rounded, 'Image\nGeneration', 'FVG/OB', NexusColors.cyan, _openPatternLib),
                  _topTile(Icons.chat_bubble_outline_rounded, 'Ad Copy\nGeneration', '2% CAP', NexusColors.green, _openRiskEngine),
                  _topTile(Icons.mail_rounded, 'Email\nWriting', 'TV:GOLD', NexusColors.amber, _openLiveFeed),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // ---------------- BRAIN + NODE COLUMNS ----------------
            Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _HiveLinesPainter(
                      progress: _pulse.value,
                      leftCount: 6,
                      rightCount: 5,
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          _neonNode(Icons.mail_rounded, 'EMAIL\nMARKETING', NexusColors.blue, _openApiService),
                          _neonNode(Icons.chat_rounded, 'WHATSAPP\nCAMPAIGNS', NexusColors.green, _openGoldSession),
                          _neonNode(Icons.public_rounded, 'SOCIAL MEDIA\nPOSTS', NexusColors.blue, _openSocialIntel),
                          _neonNode(Icons.photo_camera_rounded, 'INSTAGRAM\nADS', NexusColors.magenta, _openPatternLib),
                          _neonNode(Icons.work_rounded, 'LINKEDIN\nOUTREACH', NexusColors.blue, _openRiskEngine),
                          _neonNode(Icons.play_circle_filled_rounded, 'YOUTUBE\nADS', NexusColors.red, _openLiveFeed),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 160,
                      height: 280,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          AnimatedBuilder(
                            animation: _pulse,
                            builder: (_, _) => CustomPaint(
                              painter: _AiBrainPainter(glow: _pulse.value),
                              size: const Size(160, 280),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          _neonNode(Icons.track_changes_rounded, 'SMART\nTARGETING', NexusColors.magenta,
                              () => _showControls()),
                          _neonNode(Icons.campaign_rounded, 'AD\nCAMPAIGNS', NexusColors.magenta,
                              () => _showControls()),
                          _neonNode(Icons.person_rounded, 'PERSONALIZED\nEXPERIENCES', NexusColors.purple,
                              () => _showControls()),
                          _neonNode(Icons.account_tree_rounded, 'AUTOMATED\nWORKFLOWS', NexusColors.magenta,
                              () => _showControls()),
                          _neonNode(Icons.shopping_cart_rounded, 'CONVERSION\nBOOST', NexusColors.magenta,
                              () => _showLotCalc(capital, riskPct, slPips, lotSize, maxLoss, target2R)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),

            // ---------------- DATA & INSIGHTS ----------------
            _neonPanel(
              title: 'DATA & INSIGHTS',
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  _bottomTile(Icons.storage_rounded, 'Collection', '${summary['total'] ?? 0} items', NexusColors.cyan),
                  _bottomTile(Icons.analytics_rounded, 'Analysis', '${summary['overall_sentiment'] ?? '...'}', NexusColors.purple),
                  _bottomTile(Icons.trending_up_rounded, 'Prediction', '${summary['bullish'] ?? 0}B / ${summary['bearish'] ?? 0}S', NexusColors.green),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ---------------- ANALYTICS DASHBOARD (social) ----------------
            _neonPanel(
              title: 'ANALYTICS DASHBOARD',
              padding: const EdgeInsets.all(12),
              titleTrailing: IconButton(
                onPressed: _fetchSocial,
                icon: _socialLoading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: NexusColors.cyan),
                      )
                    : const Icon(Icons.refresh, color: NexusColors.cyan, size: 18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _metric('TOTAL SIGNALS', '${summary['total'] ?? 0}', NexusColors.cyan),
                      _metric('BULLISH', '${summary['bullish'] ?? 0}', NexusColors.green),
                      _metric('BEARISH', '${summary['bearish'] ?? 0}', NexusColors.red),
                      _metric('NET', '${summary['net_sentiment'] ?? 0}', NexusColors.amber),
                    ],
                  ),
                  if (sourceValues.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _chartCard(
                            'CHANNEL PERFORMANCE',
                            SizedBox(
                              height: 78,
                              child: CustomPaint(
                                painter: _DonutPainter(
                                  values: sourceValues,
                                  colors: const [
                                    NexusColors.cyan,
                                    NexusColors.green,
                                    NexusColors.purple,
                                    NexusColors.amber,
                                    NexusColors.magenta,
                                    NexusColors.blue,
                                  ],
                                ),
                              ),
                            ),
                            activeSources
                                .take(4)
                                .map((s) => '${s['name']} ${s['count']}')
                                .toList(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _chartCard(
                            'CAMPAIGN PERFORMANCE',
                            SizedBox(
                              height: 78,
                              child: CustomPaint(
                                painter: _BarPainter(
                                  values: barValues,
                                  color: NexusColors.cyan,
                                ),
                              ),
                            ),
                            const ['Bullish', 'Bearish', 'Neutral', 'By source'],
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  ...((summary['key_insights'] as List<dynamic>? ?? [])
                          .take(3)
                          .map((x) => Padding(
                                padding: const EdgeInsets.only(bottom: 5),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.lightbulb_outline, color: NexusColors.amber, size: 13),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        x.toString(),
                                        style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.3),
                                      ),
                                    ),
                                  ],
                                ),
                              ))),
                  if (socialItems.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const Divider(color: NexusColors.cardBorder, height: 1),
                    const SizedBox(height: 8),
                    ...socialItems.take(5).map((it) => _socialRow(it)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ---------------- QUICK LOT CALC (compact) ----------------
            _neonPanel(
              title: 'LOT SIZE & RISK',
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: _numField('ដើមទុន (\$)', _capitalCtrl)),
                      const SizedBox(width: 8),
                      Expanded(child: _numField('ហានិភ័យ (%)', _riskCtrl)),
                      const SizedBox(width: 8),
                      Expanded(child: _numField('SL (Pips)', _slPipsCtrl)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: NexusColors.bgDark.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: NexusColors.cardBorder),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _miniStat('LOT', lotSize.toStringAsFixed(2), NexusColors.cyan),
                        _miniStat('2R', '+\$${formatNumber(target2R)}', NexusColors.green),
                        _miniStat('MAX LOSS', '\$${formatNumber(maxLoss)}', NexusColors.red),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ---------------- BOTTOM ACTION BAR ----------------
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0B1122), Color(0xFF121B35)],
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: NexusColors.cyan.withValues(alpha: 0.25)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _action(Icons.settings_rounded, 'AUTOMATE', 'Save Time', NexusColors.cyan),
                  _action(Icons.trending_up_rounded, 'OPTIMIZE', 'Better Signals', NexusColors.green),
                  _action(Icons.person_rounded, 'PERSONALIZE', 'Your Rules', NexusColors.purple),
                  _action(Icons.rocket_launch_rounded, 'SCALE', 'Grow Faster', NexusColors.amber),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Center(
              child: Text(
                'NEXUS Gold Intelligence  •  v2.0 • AI + Social',
                style: TextStyle(color: NexusColors.textMuted, fontSize: 10.5),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------- WIDGET HELPERS ----------------
  Widget _neonPanel({
    required String title,
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(12),
    Widget? titleTrailing,
  }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            NexusColors.cardBg.withValues(alpha: 0.92),
            NexusColors.bgSecondary.withValues(alpha: 0.92),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: NexusColors.cyan.withValues(alpha: 0.22)),
        boxShadow: [
          BoxShadow(color: NexusColors.cyan.withValues(alpha: 0.06), blurRadius: 14),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              ?titleTrailing,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _topTile(IconData icon, String label, String badge, Color color, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Column(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(height: 5),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 9.5, height: 1.2),
              ),
              const SizedBox(height: 4),
              Text(
                badge,
                style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _neonNode(IconData icon, String label, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 7),
        padding: const EdgeInsets.fromLTRB(8, 9, 8, 11),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              color.withValues(alpha: 0.18),
              NexusColors.cardBg.withValues(alpha: 0.95),
            ],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.5)),
          boxShadow: [
            BoxShadow(color: color.withValues(alpha: 0.16), blurRadius: 12),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [color, color.withValues(alpha: 0.55)],
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 10),
                ],
              ),
              child: Icon(icon, color: Colors.white, size: 23),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9.2,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
                height: 1.15,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomTile(IconData icon, String label, String value, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(color: Colors.white60, fontSize: 9.5)),
            const SizedBox(height: 2),
            Text(value, style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  Widget _metric(String label, String value, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color: NexusColors.bgDark.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Text(label, style: const TextStyle(color: NexusColors.textMuted, fontSize: 8.5)),
            const SizedBox(height: 2),
            Text(value, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w900)),
          ],
        ),
      ),
    );
  }

  Widget _chartCard(String title, Widget chart, List<String> labels) {
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: NexusColors.bgDark.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: NexusColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: NexusColors.textMuted,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 6),
          chart,
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 3,
            children: labels
                .take(4)
                .map(
                  (l) => Text(
                    l,
                    style: const TextStyle(color: NexusColors.textMuted, fontSize: 8),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _socialRow(Map<String, dynamic> it) {
    final sentiment = (it['sentiment'] ?? '').toString();
    final color = sentiment.contains('BULL')
        ? NexusColors.green
        : sentiment.contains('BEAR')
            ? NexusColors.red
            : NexusColors.amber;
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: color.withValues(alpha: 0.4)),
            ),
            child: Text(sentiment.replaceAll('LEANS_', ''),
                style: TextStyle(color: color, fontSize: 8.5, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (it['title'] ?? '').toString(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 10.5, height: 1.25),
                ),
                const SizedBox(height: 2),
                Text(
                  '${it['source']} • ${it['impact']}',
                  style: const TextStyle(color: NexusColors.textMuted, fontSize: 9),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniStat(String label, String value, Color color) {
    return Column(
      children: [
        Text(label, style: const TextStyle(color: NexusColors.textMuted, fontSize: 9)),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w800)),
      ],
    );
  }

  Widget _action(IconData icon, String title, String sub, Color color) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 3),
          Text(title, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w800)),
          Text(sub, style: const TextStyle(color: NexusColors.textMuted, fontSize: 8)),
        ],
      ),
    );
  }

  Widget _numField(String label, TextEditingController controller) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      onChanged: (_) => setState(() {}),
      style: const TextStyle(color: Colors.white, fontSize: 13),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: NexusColors.textMuted, fontSize: 10),
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  // ---------------- SHEETS ----------------
  void _showInfo(String title, String body) {
    showModalBottomSheet(
      context: context,
      backgroundColor: NexusColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    color: NexusColors.cyan, fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Text(body, style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.4)),
            const SizedBox(height: 18),
          ],
        ),
      ),
    );
  }

  void _showControls() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: NexusColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('កម្រិតទំនុកចិត្ត AI អប្បបរមា',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                Text('${_minConfidence.round()}%',
                    style: const TextStyle(color: NexusColors.green, fontWeight: FontWeight.w800)),
              ],
            ),
            Slider(
              value: _minConfidence,
              min: 50,
              max: 95,
              divisions: 9,
              activeColor: NexusColors.cyan,
              onChanged: (v) => setState(() => _minConfidence = v),
            ),
            const Divider(color: NexusColors.cardBorder),
            _toggleRow('សារជូនដំណឹង AI ភ្លាមៗ', 'លោតសារពេលមាន Signal ច្បាស់', _pushAlerts,
                (v) => setState(() => _pushAlertsState = v)),
            _toggleRow('ទាញតម្លៃមាសស្វ័យប្រវត្តិ', 'TVC:GOLD រៀងរាល់ ២ វិនាទី', _autoRefresh,
                (v) => setState(() => _autoRefreshState = v)),
            _toggleRow('ច្រោះយកតែសញ្ញាច្បាស់', 'លាក់សញ្ញាគ្មានទិសដៅ', _strictFilter,
                (v) => setState(() => _strictFilterState = v)),
          ],
        ),
      ),
    );
  }

  void _showLotCalc(double capital, double riskPct, double slPips,
      double lotSize, double maxLoss, double target2R) {
    showModalBottomSheet(
      context: context,
      backgroundColor: NexusColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('គណនា Lot Size & ហានិភ័យមាស (XAU/USD)',
                style: TextStyle(color: NexusColors.cyan, fontSize: 15, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('ជ្រើស SL រហ័ស:',
                    style: TextStyle(color: NexusColors.textMuted, fontSize: 11)),
                const SizedBox(width: 8),
                ...['30', '50', '100'].map(
                  (p) => GestureDetector(
                    onTap: () => setState(() => _slPipsCtrl.text = p),
                    child: Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _slPipsCtrl.text == p
                            ? NexusColors.purple.withValues(alpha: 0.28)
                            : Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: _slPipsCtrl.text == p ? NexusColors.purple : NexusColors.cardBorder,
                        ),
                      ),
                      child: Text('${p}p',
                          style: const TextStyle(color: Colors.white, fontSize: 10.5)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _miniStat('LOT', lotSize.toStringAsFixed(2), NexusColors.cyan),
                _miniStat('2R', '+\$${formatNumber(target2R)}', NexusColors.green),
                _miniStat('MAX LOSS', '\$${formatNumber(maxLoss)}', NexusColors.red),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _toggleRow(String title, String subtitle, bool value, ValueChanged<bool> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w500)),
                Text(subtitle,
                    style: const TextStyle(color: NexusColors.textMuted, fontSize: 10.5)),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: NexusColors.green,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

// ---------------- CUSTOM PAINTERS ----------------
class _BackgroundPainter extends CustomPainter {
  const _BackgroundPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF050914), Color(0xFF0A1024), Color(0xFF050914)],
        ).createShader(Offset.zero & size),
    );
    final grid = Paint()
      ..color = NexusColors.cyan.withValues(alpha: 0.045)
      ..strokeWidth = 0.6;
    for (double x = 0; x < size.width; x += 28) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = 0; y < size.height; y += 28) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _HiveLinesPainter extends CustomPainter {
  final double progress;
  final int leftCount;
  final int rightCount;

  const _HiveLinesPainter({
    required this.progress,
    required this.leftCount,
    required this.rightCount,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final target = Offset(size.width / 2, size.height * 0.34);
    for (int i = 0; i < leftCount; i++) {
      final y = 28.0 + i * 40;
      _curve(canvas, Offset(0, y), target, NexusColors.cyan, i, 1);
    }
    for (int i = 0; i < rightCount; i++) {
      final y = 28.0 + i * 48;
      _curve(canvas, Offset(size.width, y), target, NexusColors.magenta, i, -1);
    }
  }

  void _curve(
    Canvas canvas,
    Offset from,
    Offset to,
    Color color,
    int i,
    int side,
  ) {
    final c1 = Offset(from.dx + side * 46, from.dy);
    final c2 = Offset(to.dx + side * 70, to.dy + (i - 2) * 6);
    final path = Path()
      ..moveTo(from.dx, from.dy)
      ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, to.dx, to.dy);

    // glow underlay + bright core
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.2
        ..color = color.withValues(alpha: 0.07),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..color = color.withValues(alpha: 0.42),
    );

    // moving data pulse
    final t = (progress + i * 0.15) % 1.0;
    final p = _bezier(from, c1, c2, to, t);
    canvas.drawCircle(p, 3.0, Paint()..color = color.withValues(alpha: 0.18));
    canvas.drawCircle(p, 1.7, Paint()..color = color.withValues(alpha: 0.95));
  }

  Offset _bezier(Offset a, Offset b, Offset c, Offset d, double t) {
    final u = 1 - t;
    return Offset(
      u * u * u * a.dx + 3 * u * u * t * b.dx + 3 * u * t * t * c.dx + t * t * t * d.dx,
      u * u * u * a.dy + 3 * u * u * t * b.dy + 3 * u * t * t * c.dy + t * t * t * d.dy,
    );
  }

  @override
  bool shouldRepaint(covariant _HiveLinesPainter old) => old.progress != progress;
}

class _AiBrainPainter extends CustomPainter {
  final double glow;

  const _AiBrainPainter({required this.glow});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.34;
    final r = size.width * 0.46;

    // 1. Outer halo
    final halo = Rect.fromCircle(center: Offset(cx, cy), radius: r * 1.7 + glow * 10);
    canvas.drawRect(
      halo,
      Paint()
        ..shader = RadialGradient(
          colors: [
            NexusColors.cyan.withValues(alpha: 0.20 + glow * 0.14),
            NexusColors.purple.withValues(alpha: 0.06),
            Colors.transparent,
          ],
        ).createShader(halo),
    );

    // 2. Hemispheres with gyri folds
    final lobePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..color = NexusColors.cyan.withValues(alpha: 0.72 + glow * 0.24);
    for (int s = -1; s <= 1; s += 2) {
      final rect = Rect.fromCenter(
        center: Offset(cx + s * r * 0.30, cy - r * 0.04),
        width: r * 1.12,
        height: r * 1.30,
      );
      canvas.drawOval(
        rect,
        Paint()..shader = RadialGradient(
          colors: [
            const Color(0xFF1D4ED8).withValues(alpha: 0.50),
            const Color(0xFF7C3AED).withValues(alpha: 0.26),
            Colors.transparent,
          ],
        ).createShader(rect),
      );
      canvas.drawOval(rect, lobePaint);
    }
    for (int i = 0; i < 7; i++) {
      final y = cy - r * 0.52 + i * (r * 0.18);
      final fold = Path()
        ..moveTo(cx - r * 0.86, y)
        ..quadraticBezierTo(cx - r * 0.45, y - 13, cx - r * 0.04, y + 2)
        ..quadraticBezierTo(cx + r * 0.42, y + 15, cx + r * 0.86, y - 3);
      canvas.drawPath(
        fold,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = (i % 2 == 0 ? NexusColors.cyan : NexusColors.purple)
              .withValues(alpha: 0.18 + glow * 0.18),
      );
    }

    // 3. Neural network nodes
    final rnd = math.Random(11);
    final nodes = <Offset>[];
    for (int i = 0; i < 30; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final rad = math.sqrt(rnd.nextDouble()) * r * 0.94;
      nodes.add(Offset(cx + math.cos(a) * rad, cy + math.sin(a) * rad * 1.06));
    }
    final link = Paint()
      ..color = NexusColors.cyan.withValues(alpha: 0.22 + glow * 0.10)
      ..strokeWidth = 0.8;
    for (int i = 0; i < nodes.length; i++) {
      for (int j = i + 1; j < nodes.length; j++) {
        if ((nodes[i] - nodes[j]).distance < r * 0.50) {
          canvas.drawLine(nodes[i], nodes[j], link);
        }
      }
    }
    for (int i = 0; i < nodes.length; i++) {
      canvas.drawCircle(
        nodes[i],
        1.6 + (i % 3 == 0 ? glow * 1.6 : 0),
        Paint()..color = (i % 5 == 0 ? NexusColors.magenta : NexusColors.cyan)
            .withValues(alpha: 0.92),
      );
    }

    // 4. Circuit traces descending to the pedestal
    final baseY = size.height * 0.86;
    for (int i = 0; i < 9; i++) {
      final x = cx + (i - 4) * r * 0.20;
      final startY = cy + r * 0.52;
      final trace = Path()
        ..moveTo(x, startY)
        ..lineTo(x, startY + (i % 2 == 0 ? 14 : 24))
        ..lineTo(x + (i % 2 == 0 ? -10 : 10), startY + 30)
        ..lineTo(x + (i % 2 == 0 ? -10 : 10), baseY);
      final c = i.isEven ? NexusColors.cyan : NexusColors.purple;
      canvas.drawPath(trace, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..color = c.withValues(alpha: 0.06));
      canvas.drawPath(trace, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = c.withValues(alpha: 0.48 + glow * 0.22));
      final dotY = startY + (baseY - startY) * ((glow + i * 0.12) % 1.0);
      canvas.drawCircle(Offset(x + (i % 2 == 0 ? -10 : 10), dotY), 1.8,
          Paint()..color = c.withValues(alpha: 0.95));
    }

    // 5. Glowing pedestal (double ring)
    for (final ring in [
      Rect.fromCenter(center: Offset(cx, baseY), width: r * 2.1, height: 24),
      Rect.fromCenter(center: Offset(cx, baseY - 3), width: r * 1.55, height: 14),
    ]) {
      canvas.drawOval(
        ring,
        Paint()..shader = RadialGradient(
          colors: [
            NexusColors.cyan.withValues(alpha: 0.30 + glow * 0.22),
            const Color(0xFF7C3AED).withValues(alpha: 0.10),
            Colors.transparent,
          ],
        ).createShader(ring),
      );
      canvas.drawOval(
        ring,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = NexusColors.cyan.withValues(alpha: 0.70 + glow * 0.2),
      );
    }

    // 6. AI chip with label
    final chip = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy), width: r * 0.70, height: r * 0.46),
      const Radius.circular(9),
    );
    canvas.drawRRect(chip, Paint()
      ..color = NexusColors.bgDark.withValues(alpha: 0.92));
    canvas.drawRRect(chip, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = NexusColors.cyan.withValues(alpha: 0.9));
    for (int i = -2; i <= 2; i++) {
      canvas.drawLine(
        Offset(cx + i * r * 0.16, chip.top),
        Offset(cx + i * r * 0.16, chip.top - 6),
        Paint()..color = NexusColors.cyan.withValues(alpha: 0.6)..strokeWidth = 1.2,
      );
      canvas.drawLine(
        Offset(cx + i * r * 0.16, chip.bottom),
        Offset(cx + i * r * 0.16, chip.bottom + 6),
        Paint()..color = NexusColors.cyan.withValues(alpha: 0.6)..strokeWidth = 1.2,
      );
    }
    final label = TextPainter(
      text: const TextSpan(
        text: 'AI',
        style: TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w900,
          letterSpacing: 2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(canvas, Offset(cx - label.width / 2, cy - label.height / 2));
  }

  @override
  bool shouldRepaint(covariant _AiBrainPainter old) => old.glow != glow;
}

class _DonutPainter extends CustomPainter {
  final List<int> values;
  final List<Color> colors;

  const _DonutPainter({required this.values, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final center = rect.center;
    final radius = size.width / 2 - 3;
    final total = values.fold<int>(0, (a, b) => a + b);
    if (total == 0) {
      canvas.drawCircle(center, radius, Paint()..color = NexusColors.cardBorder);
    } else {
      double start = -math.pi / 2;
      for (int i = 0; i < values.length; i++) {
        if (values[i] <= 0) continue;
        final sweep = values[i] / total * math.pi * 2;
        canvas.drawArc(
          rect,
          start,
          sweep,
          true,
          Paint()..color = colors[i % colors.length],
        );
        start += sweep;
      }
    }
    canvas.drawCircle(center, radius * 0.57, Paint()..color = NexusColors.bgDark);
    final tp = TextPainter(
      text: TextSpan(
        text: '$total',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.values.join(',') != values.join(',');
}

class _BarPainter extends CustomPainter {
  final List<int> values;
  final Color color;

  const _BarPainter({required this.values, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final maxValue = values.reduce(math.max);
    final slot = size.width / values.length;
    for (int i = 0; i < values.length; i++) {
      final h = values[i] / maxValue * (size.height - 4);
      final r = Rect.fromLTWH(i * slot + slot * 0.22, size.height - h, slot * 0.56, h);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(3)),
        Paint()..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [color.withValues(alpha: 0.30), color],
        ).createShader(r),
      );
    }
    canvas.drawLine(
      Offset(0, size.height - 0.5),
      Offset(size.width, size.height - 0.5),
      Paint()..color = NexusColors.cardBorder..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _BarPainter old) =>
      old.values.join(',') != values.join(',');
}
