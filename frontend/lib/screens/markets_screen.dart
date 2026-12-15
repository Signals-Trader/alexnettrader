import 'dart:async';
import 'package:flutter/material.dart';
import '../models/market_analysis.dart';
import '../services/api_service.dart';
import '../theme/nexus_theme.dart';
import '../widgets/nexus_widgets.dart';

class MarketsScreen extends StatefulWidget {
  final ValueChanged<String> onSelectAsset;

  const MarketsScreen({super.key, required this.onSelectAsset});

  @override
  State<MarketsScreen> createState() => _MarketsScreenState();
}

class _MarketsScreenState extends State<MarketsScreen> {
  final ApiService _apiService = ApiService();
  SignalsHubData? _hub;
  bool _loading = true;
  Timer? _autoTimer;
  Timer? _tickTimer;
  double? _liveTickPrice;

  @override
  void initState() {
    super.initState();
    _hub = _apiService.instantSignalsHub(timeframe: '5M');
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
    if (!silent && _hub == null) setState(() => _loading = true);
    final hub = await _apiService.fetchSignalsHub(timeframe: '5M');
    if (!mounted) return;
    setState(() {
      _hub = hub;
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

  String _khmerTfSubtitle(int idx, String fallback) {
    return switch (idx) {
      0 => '5M • Scalping លឿនទាន់នាទី',
      1 => '15M • ជួញដូរក្នុងថ្ងៃ (Intraday)',
      2 => '1H • និន្នាការមធ្យម (Swing)',
      3 => '4H • ទិសដៅធំ (HTF Bias)',
      _ => fallback,
    };
  }

  @override
  Widget build(BuildContext context) {
    final hub = _hub;
    if (_loading && hub == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final items = hub?.watchlist ?? const <WatchlistItem>[];
    final spotPrice = _liveTickPrice ??
        (items.isNotEmpty ? items.first.price : 3702.85);
    final hasRisk = hub != null &&
        (hub.riskWarning.contains('មិនទាន់ដល់ពេលល្អទេ') ||
            hub.smc.session == 'OFF');

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
        children: [
          const Text(
            'ទីផ្សារមាស (XAU/USD)',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'ទិន្នន័យផ្ទាល់ពី ${hub?.dataSource ?? 'TradingView TVC:GOLD'}',
            style: const TextStyle(color: NexusColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 12),
          if (hub != null)
            NexusCard(
              padding: const EdgeInsets.all(14),
              gradientColors: const [Color(0xFF172347), Color(0xFF0A1024)],
              borderColor: const Color(0xFFEAB308).withValues(alpha: 0.45),
              child: Column(
                children: [
                  Row(
                    children: [
                      const CoinBadge(symbol: 'XAUUSD', size: 38),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'XAU/USD • មាស (Gold Spot)',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              'ម៉ោងទីផ្សារ: ${hub.smc.session} • ${hub.smc.sbWindow}',
                              style: const TextStyle(
                                color: NexusColors.cyan,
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
                            '\$${formatNumber(spotPrice)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16.5,
                            ),
                          ),
                          Text(
                            'ATR: ${hub.smc.atr14.toStringAsFixed(2)} pts',
                            style: const TextStyle(
                              color: NexusColors.amber,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: (hasRisk ? NexusColors.amber : NexusColors.green)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: (hasRisk ? NexusColors.amber : NexusColors.green)
                            .withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          hasRisk ? Icons.shield_outlined : Icons.verified_outlined,
                          size: 15,
                          color: hasRisk ? NexusColors.amber : NexusColors.green,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            hasRisk
                                ? 'មិនទាន់ដល់ពេលល្អទេ • រង់ចាំសញ្ញាច្បាស់លាស់សិន'
                                : 'ទីផ្សារមានសញ្ញាល្អ • អាចតាមដានចូលទីផ្សារបាន',
                            style: TextStyle(
                              color: hasRisk ? NexusColors.amber : NexusColors.green,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          const Text(
            'តារាងមាសតាម Timeframe',
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          ...items.asMap().entries.map((entry) {
            final idx = entry.key;
            final item = entry.value;
            final cleanPct =
                item.changePercent.abs() < 0.005 ? 0.0 : item.changePercent;
            final isPos = cleanPct >= 0;
            final color = isPos ? NexusColors.green : NexusColors.red;
            final shownPrice = _liveTickPrice ?? item.price;

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GestureDetector(
                onTap: () => widget.onSelectAsset('XAUUSD'),
                child: NexusCard(
                  padding: const EdgeInsets.all(14),
                  borderColor: color.withValues(alpha: 0.25),
                  child: Row(
                    children: [
                      const CoinBadge(symbol: 'XAUUSD', size: 32),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.symbol,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              _khmerTfSubtitle(idx, item.name),
                              style: const TextStyle(
                                color: NexusColors.textMuted,
                                fontSize: 10.5,
                              ),
                              overflow: TextOverflow.ellipsis,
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
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '\$${formatNumber(shownPrice)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            '${isPos ? '+' : ''}${cleanPct.toStringAsFixed(2)}%',
                            style: TextStyle(
                              color: color,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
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
          if (hub != null) ...[
            const SizedBox(height: 6),
            const Text(
              'កម្រិតតម្លៃសំខាន់ៗ (Key Levels)',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            NexusCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _keyLvl('ខ្ពស់ម្សិលមិញ', formatNumber(hub.smc.pdh), NexusColors.red),
                  _keyLvl('ទាបម្សិលមិញ', formatNumber(hub.smc.pdl), NexusColors.green),
                  _keyLvl('ខ្ពស់សប្តាហ៍', formatNumber(hub.smc.pwh), NexusColors.red),
                  _keyLvl('ទាបសប្តាហ៍', formatNumber(hub.smc.pwl), NexusColors.green),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _keyLvl(String label, String val, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: NexusColors.textMuted, fontSize: 10)),
        const SizedBox(height: 3),
        Text(
          val,
          style: TextStyle(
            color: color,
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
