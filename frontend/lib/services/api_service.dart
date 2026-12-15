import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/market_analysis.dart';
import 'local_cache.dart';

class ApiService {
  static final Map<String, HomeDashboardData> _dashboardCache = {};
  static final Map<String, SignalsHubData> _signalsCache = {};
  static final Map<String, Map<String, dynamic>> _analyzeCache = {};
  static List<Map<String, String>>? _newsCache;

  HomeDashboardData? getCachedDashboard(String symbol, String timeframe) {
    final key = '${symbol.toUpperCase()}:$timeframe';
    final mem = _dashboardCache[key];
    if (mem != null) return mem;
    final raw = readLocalCache('nexus_dash_v2_$key');
    if (raw != null && raw.isNotEmpty) {
      try {
        final parsed = HomeDashboardData.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
        _dashboardCache[key] = parsed;
        return parsed;
      } catch (_) {}
    }
    return null;
  }

  HomeDashboardData instantDashboard(String symbol, String timeframe) =>
      getCachedDashboard(symbol, timeframe) ??
      (_dashboardCache.values.isNotEmpty
          ? _dashboardCache.values.first
          : _fallbackHomeDashboard(symbol));

  SignalsHubData? getCachedSignalsHub({
    String timeframe = '5M',
    String sensitivity = 'Standard',
  }) {
    final key = '$timeframe:$sensitivity';
    final mem = _signalsCache[key];
    if (mem != null) return mem;
    final raw = readLocalCache('nexus_sig_v2_$key');
    if (raw != null && raw.isNotEmpty) {
      try {
        final parsed = SignalsHubData.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
        _signalsCache[key] = parsed;
        return parsed;
      } catch (_) {}
    }
    return null;
  }

  SignalsHubData instantSignalsHub({
    String timeframe = '5M',
    String sensitivity = 'Standard',
  }) =>
      getCachedSignalsHub(timeframe: timeframe, sensitivity: sensitivity) ??
      (_signalsCache.values.isNotEmpty
          ? _signalsCache.values.first
          : _fallbackSignalsHub(timeframe: timeframe));

  static String get baseUrl {
    if (kIsWeb) {
      final host = Uri.base.host;
      if (host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) {
        return Uri.base.origin;
      }
      return 'http://127.0.0.1:8000';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://127.0.0.1:8000';
  }

  Future<HomeDashboardData> fetchHomeDashboard({
    String symbol = 'XAUUSD',
    String timeframe = '1D',
  }) async {
    final key = '${symbol.toUpperCase()}:$timeframe';
    try {
      final uri = Uri.parse(
        '$baseUrl/api/dashboard?symbol=${Uri.encodeComponent(symbol)}&timeframe=$timeframe',
      );
      final response =
          await http.get(uri).timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final data = HomeDashboardData.fromJson(
          jsonDecode(response.body) as Map<String, dynamic>,
        );
        _dashboardCache[key] = data;
        writeLocalCache('nexus_dash_v2_$key', response.body);
        return data;
      }
    } catch (_) {
      // Fallback to cached live data on slow/weak internet
    }
    return getCachedDashboard(symbol, timeframe) ??
        (_dashboardCache.values.isNotEmpty
            ? _dashboardCache.values.first
            : _fallbackHomeDashboard(symbol));
  }

  Future<List<Map<String, String>>> fetchNews() async {
    try {
      final uri = Uri.parse('$baseUrl/api/news');
      final response =
          await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final list = jsonDecode(response.body) as List<dynamic>;
        final parsed = list
            .map((e) => (e as Map<String, dynamic>).map(
                  (k, v) => MapEntry(k, v.toString()),
                ))
            .toList();
        _newsCache = parsed;
        return parsed;
      }
    } catch (_) {
      // Fallback
    }
    return _newsCache ??
        const [
          {
            'title': 'Gold Holds Key Levels Ahead of Macro Catalysts',
            'meta': 'Alex Netz Wire • Live',
            'sentiment': 'Macro',
          },
        ];
  }

  Future<Map<String, dynamic>?> fetchFullAnalysis(
    String symbol,
    String timeframe,
  ) async {
    final key = '${symbol.toUpperCase()}:$timeframe';
    try {
      final uri = Uri.parse(
        '$baseUrl/api/analyze/${Uri.encodeComponent(symbol)}?timeframe=$timeframe',
      );
      final response =
          await http.get(uri).timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        _analyzeCache[key] = decoded;
        return decoded;
      }
    } catch (_) {
      // Fallback to cached analysis on weak internet
    }
    return _analyzeCache[key];
  }

  Future<Map<String, dynamic>?> fetchLiveTick() async {
    try {
      final uri = Uri.parse('$baseUrl/api/tick');
      final response = await http.get(uri).timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        if (decoded['ok'] == true) return decoded;
      }
    } catch (_) {
      // Ignore transient tick errors
    }
    return null;
  }

  Future<SignalsHubData?> fetchLiveSignalsHubOnly({
    String timeframe = '15M',
    String sensitivity = 'Standard',
  }) async {
    final key = '$timeframe:$sensitivity';
    try {
      final uri = Uri.parse(
        '$baseUrl/api/signals?timeframe=$timeframe&sensitivity=$sensitivity',
      );
      final response =
          await http.get(uri).timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final data = SignalsHubData.fromJson(
          jsonDecode(response.body) as Map<String, dynamic>,
        );
        _signalsCache[key] = data;
        writeLocalCache('nexus_sig_v2_$key', response.body);
        return data;
      }
    } catch (_) {
      // Never emit fake fallback signals into live alerts
    }
    return null;
  }

  Future<SignalsHubData> fetchSignalsHub({
    String timeframe = '5M',
    String sensitivity = 'Standard',
  }) async {
    final key = '$timeframe:$sensitivity';
    try {
      final uri = Uri.parse(
        '$baseUrl/api/signals?timeframe=$timeframe&sensitivity=$sensitivity',
      );
      final response =
          await http.get(uri).timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final data = SignalsHubData.fromJson(
          jsonDecode(response.body) as Map<String, dynamic>,
        );
        _signalsCache[key] = data;
        writeLocalCache('nexus_sig_v2_$key', response.body);
        return data;
      }
    } catch (_) {
      // Fallback to cached live signals on slow/weak internet
    }
    return getCachedSignalsHub(
          timeframe: timeframe,
          sensitivity: sensitivity,
        ) ??
        (_signalsCache.values.isNotEmpty
            ? _signalsCache.values.first
            : _fallbackSignalsHub(timeframe: timeframe));
  }

  HomeDashboardData _fallbackHomeDashboard(String symbol) {
    final candles = List<CandlePoint>.generate(34, (i) {
      final base = 3660.0 + math.sin(i * 0.36) * 20 + i * 1.1;
      final open = base;
      final close = base + math.cos(i * 0.7) * 9 + (i % 3 == 0 ? -4 : 5);
      final high = math.max(open, close) + 6;
      final low = math.min(open, close) - 5;
      final vol = 90000 + (math.sin(i * 0.9).abs() * 220000);
      final dates = ['Nov 16', 'Nov 23', 'Nov 30', 'Dec 07', 'Dec 14'];
      final label = i % 7 == 0 && (i ~/ 7) < dates.length ? dates[i ~/ 7] : '';
      return CandlePoint(
        timestamp: label,
        open: open,
        high: high,
        low: low,
        close: close,
        volume: vol,
      );
    });

    return HomeDashboardData(
      portfolioValue: 125430.68,
      dailyPnl: 2458.24,
      dailyPnlPercent: 2.00,
      portfolioSparkline: const [118, 120, 119.5, 121.4, 122.0, 123.1, 124.2, 125.4],
      categories: const [
        CategoryMetric(
          title: 'Gold 5M',
          value: 3694.50,
          changePercent: 0.25,
          sparkline: [3688, 3690, 3689, 3692, 3693, 3694.5],
        ),
        CategoryMetric(
          title: 'Gold 15M',
          value: 3694.50,
          changePercent: 0.42,
          sparkline: [3680, 3685, 3684, 3689, 3692, 3694.5],
        ),
        CategoryMetric(
          title: 'Gold 1H',
          value: 3694.50,
          changePercent: 0.78,
          sparkline: [3665, 3672, 3670, 3681, 3688, 3694.5],
        ),
        CategoryMetric(
          title: 'Gold 4H',
          value: 3694.50,
          changePercent: 1.15,
          sparkline: [3650, 3660, 3658, 3675, 3686, 3694.5],
        ),
      ],
      featuredSymbol: symbol.toUpperCase() == 'XAUUSD'
          ? 'XAU/USD'
          : symbol.replaceAll('-USD', '/USDT'),
      featuredName: 'Gold Spot / USD',
      currentPrice: 2664.50,
      priceChange: 31.10,
      priceChangePercent: 1.18,
      candles: candles,
      aiInsight: const AiInsight(
        summary:
            'XAU/USD shows strong bullish momentum as DXY softens. Potential upside towards 2,685.00 - 2,710.00 in the short term.',
        tags: ['Bullish', 'Gold Focus', 'High Confidence'],
        updatedAt: 'Just now',
      ),
    );
  }

  SignalsHubData _fallbackSignalsHub({String timeframe = '5M'}) {
    return SignalsHubData(
      signalsToday: 18,
      hitRate: 86,
      avgReturn: 1.94,
      hubSparkline: const [2610, 2618, 2615, 2628, 2635, 2632, 2649, 2658, 2664],
      topSignals: const [
        SignalCardItem(
          symbol: 'XAU/USD',
          direction: '5M Long',
          action: 'BUY',
          price: 3694.50,
          changePercent: 0.25,
          confidence: 88,
          sparkline: [3688, 3690, 3689, 3692, 3693, 3694.5],
        ),
        SignalCardItem(
          symbol: 'XAU/USD',
          direction: '15M Long',
          action: 'BUY',
          price: 3694.50,
          changePercent: 0.42,
          confidence: 84,
          sparkline: [3680, 3685, 3684, 3689, 3692, 3694.5],
        ),
        SignalCardItem(
          symbol: 'XAU/USD',
          direction: '1H Long',
          action: 'BUY',
          price: 3694.50,
          changePercent: 0.78,
          confidence: 81,
          sparkline: [3665, 3672, 3670, 3681, 3688, 3694.5],
        ),
      ],
      watchlist: [
        WatchlistItem(
          symbol: 'XAU/USD • 5M',
          name: 'Gold Scalping',
          price: 3694.50,
          changePercent: 0.25,
          opportunity: 88,
          starred: true,
          sparkline: [3688, 3690, 3689, 3692, 3693, 3694.5],
        ),
        WatchlistItem(
          symbol: 'XAU/USD • 15M',
          name: 'Gold Intraday',
          price: 3694.50,
          changePercent: 0.42,
          opportunity: 84,
          starred: true,
          sparkline: [3680, 3685, 3684, 3689, 3692, 3694.5],
        ),
        WatchlistItem(
          symbol: 'XAU/USD • 1H',
          name: 'Gold Swing',
          price: 3694.50,
          changePercent: 0.78,
          opportunity: 81,
          starred: true,
          sparkline: [3665, 3672, 3670, 3681, 3688, 3694.5],
        ),
        WatchlistItem(
          symbol: 'XAU/USD • 4H',
          name: 'Gold HTF Bias',
          price: 3694.50,
          changePercent: 1.15,
          opportunity: 78,
          starred: false,
          sparkline: [3650, 3660, 3658, 3675, 3686, 3694.5],
        ),
      ],
      smartAlerts: [
        SmartAlertItem(
          id: 'xau_high',
          title: 'XAU/USD Breakout',
          subtitle: 'Above \$2,680',
          enabled: true,
          accent: 'green',
        ),
        SmartAlertItem(
          id: 'xau_support',
          title: 'Gold Key Support',
          subtitle: 'Below \$2,640',
          enabled: true,
          accent: 'purple',
        ),
        SmartAlertItem(
          id: 'dxy_drop',
          title: 'DXY Weakness',
          subtitle: 'Below 105.20',
          enabled: true,
          accent: 'purple',
        ),
      ],
      overallConfidence: 0,
      confidenceLabel: 'Connecting to Live Engine...',
      riskWarning: 'មិនទាន់ដល់ពេលល្អទេ • កំពុងរង់ចាំទិន្នន័យផ្ទាល់ពី Server',
      smc: SmcAnalysis(
        timeframe: timeframe,
        signal: 'NONE',
        grade: 'C',
        score: 0,
        htfBias: 'NEUT',
        structure: '----',
        zone: 'EQUIL',
        bullScore: 0,
        bearScore: 0,
        session: 'OFF',
        sweep: '-',
        obTouch: 'NO',
        fvgTouch: 'NO',
        pdh: 3770.50,
        pdl: 3675.80,
        atr14: 0.0,
        wins: 0,
        losses: 0,
        winRate: 0.0,
      ),
    );
  }

  Future<Map<String, dynamic>?> fetchCrtAiAgent(
    String timeframe, {
    double balance = 1000.0,
    double riskPct = 1.0,
  }) async {
    try {
      final res = await http
          .get(
            Uri.parse(
              '$baseUrl/api/ai-agent?timeframe=${Uri.encodeComponent(timeframe)}&balance=$balance&risk_pct=$riskPct',
            ),
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }
}
