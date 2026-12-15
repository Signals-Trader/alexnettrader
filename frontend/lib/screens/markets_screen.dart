import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/nexus_theme.dart';
import '../widgets/tradingview_chart.dart';

class MarketsScreen extends StatefulWidget {
  final ValueChanged<String> onSelectAsset;

  const MarketsScreen({super.key, required this.onSelectAsset});

  @override
  State<MarketsScreen> createState() => _MarketsScreenState();
}

class _MarketsScreenState extends State<MarketsScreen> {
  String? _tfState;
  String? _countdownState;
  bool? _showToolsState;
  Timer? _timer;

  String get _tf => _tfState ?? '5M';
  String get _countdown => _countdownState ?? _calcCountdown(_tf);
  bool get _showTools => _showToolsState ?? false;

  String get _tvInterval => switch (_tf) {
        '1M' => '1',
        '5M' => '5',
        '15M' => '15',
        '1H' => '60',
        '4H' => '240',
        '1D' => 'D',
        _ => '5',
      };

  String _calcCountdown(String tf) {
    final nowSec = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    final period = switch (tf) {
      '1M' => 60,
      '5M' => 300,
      '15M' => 900,
      '1H' => 3600,
      '4H' => 14400,
      _ => 86400,
    };
    final rem = period - (nowSec % period);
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
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final next = _calcCountdown(_tf);
      if (next != _countdownState) {
        setState(() => _countdownState = next);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const tfs = ['1M', '5M', '15M', '1H', '4H', '1D'];

    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 82),
      child: Column(
        children: [
          // Sleek styled custom TradingView toolbar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF101936), Color(0xFF0A1024)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: NexusColors.cyan.withValues(alpha: 0.28),
              ),
            ),
            child: Row(
              children: [
                ...tfs.map((t) {
                  final active = _tf == t;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _tfState = t;
                        _countdownState = _calcCountdown(t);
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        padding: const EdgeInsets.symmetric(vertical: 5.5),
                        decoration: BoxDecoration(
                          gradient: active
                              ? const LinearGradient(
                                  colors: [NexusColors.cyan, NexusColors.blue],
                                )
                              : null,
                          color: active
                              ? null
                              : NexusColors.bgDark.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: active
                                ? NexusColors.cyan.withValues(alpha: 0.7)
                                : NexusColors.cardBorder,
                          ),
                          boxShadow: active
                              ? [
                                  BoxShadow(
                                    color:
                                        NexusColors.cyan.withValues(alpha: 0.25),
                                    blurRadius: 8,
                                  ),
                                ]
                              : null,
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
                }),
                const SizedBox(width: 6),
                Tooltip(
                  message: 'ឧបករណ៍គូសក្រាហ្វ (Drawing Tools)',
                  child: GestureDetector(
                    onTap: () => setState(() => _showToolsState = !_showTools),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        gradient: _showTools
                            ? const LinearGradient(
                                colors: [NexusColors.cyan, NexusColors.purple],
                              )
                            : null,
                        color: _showTools
                            ? null
                            : NexusColors.bgDark.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: _showTools
                              ? NexusColors.cyan
                              : NexusColors.cardBorder,
                        ),
                      ),
                      child: Icon(
                        Icons.settings_outlined,
                        color: _showTools
                            ? Colors.white
                            : NexusColors.textSecondary,
                        size: 15,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: NexusColors.green.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: NexusColors.green.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        color: NexusColors.green,
                        size: 12,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _countdown,
                        style: const TextStyle(
                          color: NexusColors.green,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                decoration: BoxDecoration(
                  color: NexusColors.bgDark,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: NexusColors.cardBorder),
                ),
                child: TradingViewChartWidget(
                  interval: _tvInterval,
                  showDrawingTools: _showTools,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
