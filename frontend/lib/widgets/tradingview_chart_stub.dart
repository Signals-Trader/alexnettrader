import 'package:flutter/material.dart';
import '../theme/nexus_theme.dart';

class TradingViewChartWidget extends StatelessWidget {
  final String interval;
  final bool showDrawingTools;
  const TradingViewChartWidget({
    super.key,
    this.interval = '5',
    this.showDrawingTools = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: NexusColors.bgDark,
      alignment: Alignment.center,
      child: const Text(
        'TradingView Live Chart (TVC:GOLD)',
        style: TextStyle(color: NexusColors.textSecondary, fontSize: 13),
      ),
    );
  }
}
