import 'dart:async';
import 'package:flutter/material.dart';
import '../models/market_analysis.dart';
import '../services/api_service.dart';
import '../theme/nexus_theme.dart';
import '../widgets/nexus_widgets.dart';

class WatchlistScreen extends StatefulWidget {
  final ValueChanged<String> onSelectAsset;

  const WatchlistScreen({super.key, required this.onSelectAsset});

  @override
  State<WatchlistScreen> createState() => _WatchlistScreenState();
}

class _WatchlistScreenState extends State<WatchlistScreen> {
  final ApiService _apiService = ApiService();
  List<WatchlistItem> _items = [];
  List<SmartAlertItem>? _alertsState;
  String? _filterState;
  String? _sortByState;
  String? _queryState;
  bool _loading = true;
  Timer? _autoTimer;
  Timer? _tickTimer;
  double? _liveTickPrice;

  List<SmartAlertItem> get _alerts => _alertsState ??= [];
  String get _filter => _filterState ?? 'All';
  String get _sortBy => _sortByState ?? 'Default';
  String get _query => _queryState ?? '';

  @override
  void initState() {
    super.initState();
    final instant = _apiService.instantSignalsHub(timeframe: '5M');
    _items = List<WatchlistItem>.from(instant.watchlist);
    _alertsState = List<SmartAlertItem>.from(instant.smartAlerts);
    _loading = false;
    _load(silent: true);
    _autoTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _load(silent: true),
    );
    _tickTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _pollTick(),
    );
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _tickTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent && _items.isEmpty) {
      setState(() => _loading = true);
    }
    final hub = await _apiService.fetchSignalsHub(timeframe: '5M');
    if (!mounted) return;
    setState(() {
      _items = List<WatchlistItem>.from(hub.watchlist);
      if (_alertsState == null || _alertsState!.isEmpty) {
        _alertsState = List<SmartAlertItem>.from(hub.smartAlerts);
      }
      _loading = false;
    });
  }

  Future<void> _pollTick() async {
    final tick = await _apiService.fetchLiveTick();
    if (!mounted || tick == null) return;
    final p = (tick['price'] as num?)?.toDouble();
    if (p != null) {
      setState(() => _liveTickPrice = p);
    }
  }

  bool _isAlertTriggered(SmartAlertItem alert, double livePrice) {
    if (!alert.enabled) return false;
    final clean = alert.subtitle.replaceAll(',', '');
    final match = RegExp(r'([0-9]+(?:\.[0-9]+)?)').firstMatch(clean);
    if (match == null) return false;
    final target = double.tryParse(match.group(1) ?? '');
    if (target == null) return false;
    if (clean.toLowerCase().contains('above')) return livePrice >= target;
    if (clean.toLowerCase().contains('below')) return livePrice <= target;
    return false;
  }

  void _addGoldAlertDialog() {
    final basePrice = _liveTickPrice ?? (_items.isNotEmpty ? _items.first.price : 3700.0);
    final priceCtrl = TextEditingController(text: (basePrice + 10).toStringAsFixed(0));
    String dir = 'Above';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: NexusColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            18,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'បង្កើតការជូនដំណឹងតម្លៃមាស (XAU/USD)',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('ឡើងលើ (Above)'),
                    selected: dir == 'Above',
                    onSelected: (_) => setModalState(() => dir = 'Above'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('ធ្លាក់ក្រោម (Below)'),
                    selected: dir == 'Below',
                    onSelected: (_) => setModalState(() => dir = 'Below'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'តម្លៃគោលដៅ (\$)',
                  prefixIcon: const Icon(Icons.notifications_active_outlined,
                      color: NexusColors.cyan),
                  filled: true,
                  fillColor: NexusColors.bgDark,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    final val = double.tryParse(priceCtrl.text.trim());
                    if (val != null) {
                      setState(() {
                        _alerts.insert(
                          0,
                          SmartAlertItem(
                            id: DateTime.now().millisecondsSinceEpoch.toString(),
                            title: dir == 'Above'
                                ? 'XAU/USD ឡើងដល់គោលដៅ'
                                : 'XAU/USD ធ្លាក់ដល់គោលដៅ',
                            subtitle: '$dir \$${formatNumber(val, decimals: 0)}',
                            enabled: true,
                            accent: dir == 'Above' ? 'green' : 'purple',
                          ),
                        );
                      });
                    }
                    Navigator.pop(ctx);
                  },
                  style: FilledButton.styleFrom(backgroundColor: NexusColors.blue),
                  child: const Text('រក្សាទុក Alert'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showItemActions(WatchlistItem item) {
    final cleanPct = item.changePercent.abs() < 0.005 ? 0.0 : item.changePercent;
    final isPos = cleanPct >= 0;
    final livePrice = _liveTickPrice ?? item.price;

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
          children: [
            Row(
              children: [
                const CoinBadge(symbol: 'XAUUSD', size: 34),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.symbol,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '\$${formatNumber(livePrice)} • ពិន្ទុ AI ${item.opportunity}/100',
                      style: TextStyle(
                        color: isPos ? NexusColors.green : NexusColors.red,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.candlestick_chart_rounded,
                  color: NexusColors.cyan),
              title: const Text('បើកក្រាហ្វិក Candlestick ផ្ទាល់',
                  style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(ctx);
                widget.onSelectAsset('XAUUSD');
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.notifications_active_outlined,
                  color: NexusColors.purple),
              title: const Text('ដាក់ Alert រហ័ស (+0.5%)',
                  style: TextStyle(color: Colors.white)),
              onTap: () {
                final target = livePrice * 1.005;
                setState(() {
                  _alerts.insert(
                    0,
                    SmartAlertItem(
                      id: DateTime.now().millisecondsSinceEpoch.toString(),
                      title: 'XAU/USD +0.5% Target',
                      subtitle: 'Above \$${formatNumber(target, decimals: 0)}',
                      enabled: true,
                      accent: 'green',
                    ),
                  );
                });
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _items.where((e) {
      final matchesQuery = _query.isEmpty ||
          e.symbol.toLowerCase().contains(_query.toLowerCase()) ||
          e.name.toLowerCase().contains(_query.toLowerCase());
      if (!matchesQuery) return false;
      return switch (_filter) {
        'Starred' => e.starred,
        'Bullish' => e.changePercent >= 0,
        'Bearish' => e.changePercent < 0,
        _ => true,
      };
    }).toList();

    if (_sortBy == 'Score') {
      filtered.sort((a, b) => b.opportunity.compareTo(a.opportunity));
    } else if (_sortBy == 'Change') {
      filtered.sort((a, b) => b.changePercent.compareTo(a.changePercent));
    }

    final avgScore = _items.isEmpty
        ? 0
        : (_items.fold<int>(0, (s, e) => s + e.opportunity) / _items.length)
            .round();
    final gainers = _items.where((e) => e.changePercent >= 0).length;
    final losers = _items.length - gainers;
    final liveSpot = _liveTickPrice ?? (_items.isNotEmpty ? _items.first.price : 3700.0);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'បញ្ជីតាមដានមាស',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'តាមដាន XAU/USD តាម Timeframe & Alerts',
                      style: TextStyle(color: NexusColors.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: _addGoldAlertDialog,
                style: FilledButton.styleFrom(
                  backgroundColor: NexusColors.blue,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                icon: const Icon(Icons.add_alert_rounded, size: 17),
                label: const Text('Alert'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildSummaryCard(avgScore, gainers, losers),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _queryState = v),
                  decoration: InputDecoration(
                    hintText: 'ស្វែងរក 5M, 15M, 1H, 4H...',
                    prefixIcon: const Icon(Icons.search, size: 19, color: NexusColors.cyan),
                    filled: true,
                    fillColor: NexusColors.cardBg,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: NexusColors.cardBorder),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                color: NexusColors.cardBg,
                onSelected: (v) => setState(() => _sortByState = v),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'Default', child: Text('លំនាំដើម')),
                  PopupMenuItem(value: 'Score', child: Text('តាមពិន្ទុ AI')),
                  PopupMenuItem(value: 'Change', child: Text('តាម % 24H')),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
                  decoration: BoxDecoration(
                    color: NexusColors.cardBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: NexusColors.cardBorder),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.sort, size: 16, color: NexusColors.cyan),
                      const SizedBox(width: 5),
                      Text(
                        _sortBy == 'Score'
                            ? 'ពិន្ទុ'
                            : (_sortBy == 'Change' ? '%' : 'តម្រៀប'),
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _filterChip('ទាំងអស់ (${_items.length})', 'All'),
                const SizedBox(width: 8),
                _filterChip('ផ្កាយ (${_items.where((e) => e.starred).length})', 'Starred'),
                const SizedBox(width: 8),
                _filterChip('ឡើង ($gainers)', 'Bullish'),
                const SizedBox(width: 8),
                _filterChip('ចុះ ($losers)', 'Bearish'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_loading && _items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (filtered.isEmpty)
            const NexusCard(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'មិនមានទិន្នន័យត្រូវនឹងការស្វែងរកទេ។',
                  style: TextStyle(color: NexusColors.textSecondary),
                ),
              ),
            )
          else
            ...filtered.map((item) {
              final cleanPct = item.changePercent.abs() < 0.005 ? 0.0 : item.changePercent;
              final isPos = cleanPct >= 0;
              final color = isPos ? NexusColors.green : NexusColors.red;
              final shownPrice = _liveTickPrice ?? item.price;

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GestureDetector(
                  onTap: () => _showItemActions(item),
                  child: NexusCard(
                    padding: const EdgeInsets.all(13),
                    gradientColors: [
                      color.withValues(alpha: 0.08),
                      const Color(0xFF0A1022),
                    ],
                    borderColor: color.withValues(alpha: 0.28),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () => setState(() => item.starred = !item.starred),
                          child: Icon(
                            item.starred ? Icons.star_rounded : Icons.star_outline_rounded,
                            color: item.starred ? NexusColors.amber : NexusColors.textMuted,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const CoinBadge(symbol: 'XAUUSD', size: 32),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      item.symbol,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13.5,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: color.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      isPos ? 'ទិញ' : 'លក់',
                                      style: TextStyle(
                                        color: color,
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                item.name,
                                style: const TextStyle(
                                  color: NexusColors.textMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: SparklineWidget(
                            data: item.sparkline,
                            color: color,
                            height: 24,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '\$${formatNumber(shownPrice)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              '${isPos ? '+' : ''}${cleanPct.toStringAsFixed(2)}%',
                              style: TextStyle(color: color, fontSize: 11.5),
                            ),
                          ],
                        ),
                        const SizedBox(width: 10),
                        OpportunityRing(score: item.opportunity, color: color),
                      ],
                    ),
                  ),
                ),
              );
            }),
          if (_alerts.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'ការជូនដំណឹងតម្លៃមាស',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${_alerts.where((a) => a.enabled).length} កំពុងបើក',
                  style: const TextStyle(
                    color: NexusColors.green,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ..._alerts.take(4).map(
              (a) {
                final aColor = a.accent == 'green'
                    ? NexusColors.green
                    : NexusColors.purple;
                final triggered = _isAlertTriggered(a, liveSpot);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: NexusCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    borderColor: triggered
                        ? NexusColors.amber
                        : (a.enabled
                            ? aColor.withValues(alpha: 0.35)
                            : NexusColors.cardBorder),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: aColor.withValues(alpha: 0.14),
                            border: Border.all(
                              color: aColor.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Icon(
                            Icons.notifications_active_outlined,
                            color: aColor,
                            size: 17,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      a.title,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (triggered) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 5, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: NexusColors.amber,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Text(
                                        'ដល់គោលដៅ!',
                                        style: TextStyle(
                                          color: Colors.black,
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              Text(
                                a.subtitle.replaceAll(r'\$', r'$'),
                                style: const TextStyle(
                                  color: NexusColors.textMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: a.enabled,
                          activeThumbColor: Colors.white,
                          activeTrackColor: NexusColors.green,
                          onChanged: (v) => setState(() => a.enabled = v),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryCard(int avgScore, int gainers, int losers) {
    return NexusCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      gradientColors: const [Color(0xFF141D3D), Color(0xFF0A1024)],
      borderColor: NexusColors.cyan.withValues(alpha: 0.28),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _summaryStat('កំពុងតាមដាន', '${_items.length}', Colors.white),
          _summaryStat('ពិន្ទុ AI មធ្យម', '$avgScore/100', NexusColors.cyan),
          _summaryStat('ឡើង / ចុះ', '$gainers / $losers', NexusColors.green),
        ],
      ),
    );
  }

  Widget _summaryStat(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: NexusColors.textMuted, fontSize: 10.5),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _filterChip(String label, String value) {
    final active = _filter == value;
    return GestureDetector(
      onTap: () => setState(() => _filterState = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: active
              ? const LinearGradient(colors: [NexusColors.cyan, NexusColors.blue])
              : null,
          color: active ? null : NexusColors.cardBg,
          border: Border.all(
            color: active ? Colors.transparent : NexusColors.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : NexusColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
