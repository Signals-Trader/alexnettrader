// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';

class TradingViewChartWidget extends StatefulWidget {
  final String interval;
  final bool showDrawingTools;
  const TradingViewChartWidget({
    super.key,
    this.interval = '5',
    this.showDrawingTools = false,
  });

  @override
  State<TradingViewChartWidget> createState() => _TradingViewChartWidgetState();
}

class _TradingViewChartWidgetState extends State<TradingViewChartWidget> {
  static int _counter = 0;
  late String _viewType;

  @override
  void initState() {
    super.initState();
    _registerView();
  }

  @override
  void didUpdateWidget(covariant TradingViewChartWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.interval != widget.interval ||
        oldWidget.showDrawingTools != widget.showDrawingTools) {
      _registerView();
    }
  }

  void _registerView() {
    _counter += 1;
    _viewType =
        'tv-gold-chart-${widget.interval}-${widget.showDrawingTools}-$_counter';
    final interval = widget.interval;
    final hideSide = !widget.showDrawingTools;
    final htmlDoc = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <style>
    html, body {
      margin: 0;
      padding: 0;
      width: 100%;
      height: 100%;
      background-color: #060A15;
      overflow: hidden;
    }
    .tradingview-widget-container,
    .tradingview-widget-container__widget {
      width: 100%;
      height: 100%;
    }
  </style>
</head>
<body>
  <div class="tradingview-widget-container">
    <div class="tradingview-widget-container__widget"></div>
    <script type="text/javascript" src="https://s3.tradingview.com/external-embedding/embed-widget-advanced-chart.js" async>
    {
      "autosize": true,
      "symbol": "TVC:GOLD",
      "interval": "$interval",
      "timezone": "Asia/Phnom_Penh",
      "theme": "dark",
      "style": "1",
      "locale": "en",
      "backgroundColor": "#060A15",
      "gridColor": "rgba(30, 43, 77, 0.35)",
      "allow_symbol_change": false,
      "hide_top_toolbar": true,
      "hide_side_toolbar": $hideSide,
      "hide_legend": true,
      "hide_volume": true,
      "withdateranges": false,
      "save_image": false,
      "calendar": false,
      "overrides": {
        "scalesProperties.showCountdown": true
      },
      "support_host": "https://www.tradingview.com"
    }
    </script>
  </div>
</body>
</html>
''';

    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final iframe = html.IFrameElement()
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.border = 'none'
        ..style.backgroundColor = '#060A15'
        ..srcdoc = htmlDoc;
      return iframe;
    });
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(
      key: ValueKey(_viewType),
      viewType: _viewType,
    );
  }
}
