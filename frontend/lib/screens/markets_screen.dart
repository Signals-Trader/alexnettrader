import 'package:flutter/material.dart';
import '../theme/nexus_theme.dart';
import '../widgets/tradingview_chart.dart';

class MarketsScreen extends StatelessWidget {
  final ValueChanged<String> onSelectAsset;

  const MarketsScreen({super.key, required this.onSelectAsset});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 82),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            color: NexusColors.bgDark,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: NexusColors.cardBorder),
          ),
          child: const TradingViewChartWidget(interval: '5'),
        ),
      ),
    );
  }
}
