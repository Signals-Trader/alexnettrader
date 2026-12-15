import 'dart:async';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/nexus_theme.dart';
import '../widgets/nexus_widgets.dart';
import '../widgets/tradingview_chart.dart';

class MarketsScreen extends StatefulWidget {
  final ValueChanged<String> onSelectAsset;

  const MarketsScreen({super.key, required this.onSelectAsset});

  @override
  State<MarketsScreen> createState() => _MarketsScreenState();
}

class _MarketsScreenState extends State<MarketsScreen> {
  final ApiService _apiService = ApiService();
  String? _tfState;
  double? _livePrice;
  double? _livePct;
  Timer? _tickTimer;
  bool? _tickBusyState;

  String get _tf => _tfState ?? '5M';
  bool get _tickBusy => _tickBusyState ?? false;

  String get _tvInterval => switch (_tf) {
        '1M' => '1',
        '5M' => '5',
        '15M' => '15',
        '1H' => '60',
        '4H' => '240',
        '1D' => 'D',
        _ => '5',
      };

  @override
  void initState() {
    super.initState();
    _pollTick();
    _tickTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _pollTick(),
    );
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    super.dispose();
  }

  Future<void> _pollTick() async {
    if (_tickBusy) return;
    _tickBusyState = true;
    try {
      final tick = await _apiService.fetchLiveTick();
      if (!mounted || tick == null) return;
      final p = (tick['price'] as num?)?.toDouble();
      final pct = (tick['change_pct'] as num?)?.toDouble();
      if (p != null) {
        setState(() {
          _livePrice = p;
          if (pct != null) _livePct = pct;
        });
      }
    } finally {
      _tickBusyState = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tfs = const ['1M', '5M', '15M', '1H', '4H', '1D'];
    final pct = _livePct ?? 0.0;
    final up = pct >= 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 82),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: NexusColors.cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: NexusColors.cyan.withValues(alpha: 0.25),
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const CoinBadge(symbol: 'XAUUSD', size: 28),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'GOLD • TVC:GOLD',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(width: 6),
                              Text(
                                '● LIVE',
                                style: TextStyle(
                                  color: NexusColors.green,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            'TradingView Real-Time Chart • UTC+7',
                            style: TextStyle(
                              color: NexusColors.textMuted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_livePrice != null)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '\$${formatNumber(_livePrice!)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${up ? '+' : ''}${pct.toStringAsFixed(2)}%',
                            style: TextStyle(
                              color: up ? NexusColors.green : NexusColors.red,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: tfs.map((t) {
                    final active = _tf == t;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _tfState = t),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          decoration: BoxDecoration(
                            color: active
                                ? NexusColors.blue
                                : NexusColors.bgDark.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: active
                                  ? NexusColors.cyan.withValues(alpha: 0.6)
                                  : NexusColors.cardBorder,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            t,
                            style: TextStyle(
                              color: active
                                  ? Colors.white
                                  : NexusColors.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                decoration: BoxDecoration(
                  color: NexusColors.bgDark,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: NexusColors.cardBorder,
                  ),
                ),
                child: TradingViewChartWidget(interval: _tvInterval),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
