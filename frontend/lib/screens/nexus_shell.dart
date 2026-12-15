import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../models/market_analysis.dart';
import '../services/api_service.dart';
import '../services/notification_helper.dart';
import '../services/url_opener.dart';
import '../theme/nexus_theme.dart';
import '../widgets/nexus_widgets.dart';
import 'home_screen.dart';
import 'markets_screen.dart';
import 'more_screen.dart';
import 'signals_screen.dart';
import 'watchlist_screen.dart';

class NexusShell extends StatefulWidget {
  const NexusShell({super.key});

  @override
  State<NexusShell> createState() => _NexusShellState();
}

class _NexusShellState extends State<NexusShell> {
  // 0: Home (Terminal), 1: Watchlist, 2: Center N (AI Signal Hub), 3: Markets, 4: More
  int _tabIndex = 0;
  String _selectedSymbol = 'XAUUSD';
  int _unreadNotifications = 2;

  final ApiService _apiService = ApiService();
  Timer? _alertTimer;
  String? _lastAlertSignature;
  Map<String, String>? _activePopupAlert;
  List<Map<String, String>>? _liveAlertsState;
  bool? _autoAlertPopupState;
  bool? _riskGuardEnabledState;
  double? _riskPercentState;
  bool? _phonePushEnabledState;
  String? _last15mSlot;
  int? _secondsToNext15mState;

  bool get _autoAlertPopup => _autoAlertPopupState ?? true;
  bool get _riskGuardEnabled => _riskGuardEnabledState ?? true;
  double get _riskPercent => _riskPercentState ?? 1.0;
  bool get _phonePushEnabled => _phonePushEnabledState ?? true;
  int get _secondsToNext15m =>
      _secondsToNext15mState ?? _calcSecondsToNext15m();

  String _current15mSlot([DateTime? now]) {
    final t = now ?? DateTime.now();
    final q = t.minute ~/ 15;
    return '${t.year}-${t.month}-${t.day}_${t.hour}_$q';
  }

  int _calcSecondsToNext15m([DateTime? now]) {
    final t = now ?? DateTime.now();
    final nextMin = ((t.minute ~/ 15) + 1) * 15;
    final remMin = nextMin - t.minute - 1;
    final remSec = 60 - t.second;
    final total = remMin * 60 + remSec;
    return total <= 0 ? 900 : total;
  }

  String _formatCountdown(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  List<Map<String, String>> get _liveAlerts => _liveAlertsState ??= [
        {
          'type': 'WAIT',
          'title': 'កំពុងវិភាគ XAU/USD 15M ផ្ទាល់...',
          'body': 'ប្រព័ន្ធកំពុងភ្ជាប់ទៅ TradingView (TVC:GOLD) និង ICT SMC PRO',
          'risk': 'មិនទាន់ដល់ពេលល្អទេ • រង់ចាំទិន្នន័យផ្ទាល់',
          'time': 'Connecting',
          'symbol': 'XAUUSD',
        },
      ];

  @override
  void initState() {
    super.initState();
    _last15mSlot = _current15mSlot();
    _secondsToNext15mState = _calcSecondsToNext15m();
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) _pollGoldAlerts(isScheduled15m: true);
    });
    _alertTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        final now = DateTime.now();
        final slot = _current15mSlot(now);
        final rem = _calcSecondsToNext15m(now);
        if (mounted) {
          setState(() {
            _secondsToNext15mState = rem;
          });
        }
        if (_last15mSlot != slot) {
          _last15mSlot = slot;
          _pollGoldAlerts(isScheduled15m: true);
        }
      },
    );
  }

  @override
  void dispose() {
    _alertTimer?.cancel();
    super.dispose();
  }

  Future<void> _pollGoldAlerts({
    bool isScheduled15m = false,
    bool forceNotify = false,
  }) async {
    final hub = await _apiService.fetchLiveSignalsHubOnly(timeframe: '15M');
    if (!mounted) return;
    if (hub == null) {
      // Retry once after 6s if backend was waking up; never show fake $2,682 signal
      if (isScheduled15m && _lastAlertSignature == null) {
        Future.delayed(const Duration(seconds: 6), () {
          if (mounted && _lastAlertSignature == null) {
            _pollGoldAlerts(isScheduled15m: true);
          }
        });
      }
      return;
    }
    final smc = hub.smc;
    final scalp = hub.scalper;
    final tf15 = hub.topSignals.where((s) => s.direction.startsWith('15M'));
    final price = tf15.isNotEmpty
        ? tf15.first.price
        : (hub.topSignals.isNotEmpty ? hub.topSignals.first.price : 0.0);

    // Strict Confluence: require ICT GOLD SMC PRO v3 signal + Risk Guard pass + no Scalper conflict
    final riskBlocked = _riskGuardEnabled &&
        (hub.riskWarning.contains('មិនទាន់ដល់ពេលល្អទេ') ||
            smc.session == 'OFF' ||
            smc.signal == 'NONE');

    String sigType = 'WAIT';
    if (!riskBlocked) {
      if (smc.signal.startsWith('BUY') &&
          smc.zone != 'PREMIUM' &&
          scalp?.signal != 'SELL') {
        sigType = 'BUY';
      } else if (smc.signal.startsWith('SELL') &&
          smc.zone != 'DISCOUNT' &&
          scalp?.signal != 'BUY') {
        sigType = 'SELL';
      }
    }

    final slot = _current15mSlot();
    final sigKey = '${slot}_${sigType}_${smc.grade}_${smc.session}';
    final atr = smc.atr14 > 0 ? smc.atr14 : 4.0;
    final entryVal = smc.entry ?? price;
    final slVal = smc.sl ??
        (sigType == 'BUY'
            ? entryVal - atr * 1.0
            : (sigType == 'SELL' ? entryVal + atr * 1.0 : 0.0));
    final tp1Val = smc.tp1 ??
        (sigType == 'BUY'
            ? entryVal + atr * 1.0
            : (sigType == 'SELL' ? entryVal - atr * 1.0 : 0.0));
    final tp2Val = smc.tp2 ??
        (sigType == 'BUY'
            ? entryVal + atr * 2.0
            : (sigType == 'SELL' ? entryVal - atr * 2.0 : 0.0));
    final tp3Val = smc.tp3 ??
        (sigType == 'BUY'
            ? entryVal + atr * 3.0
            : (sigType == 'SELL' ? entryVal - atr * 3.0 : 0.0));

    // Expiration time in Cambodia local time (UTC+7)
    final nowUtc = DateTime.now().toUtc();
    final nowKh = nowUtc.add(const Duration(hours: 7));
    final next15Min = ((nowKh.minute ~/ 15) + 1) * 15;
    final expKh = DateTime(nowKh.year, nowKh.month, nowKh.day, nowKh.hour)
        .add(Duration(minutes: next15Min));
    final expStr =
        '${expKh.hour.toString().padLeft(2, '0')}:${expKh.minute.toString().padLeft(2, '0')}';

    final stopTimeTxt = switch (smc.session) {
      'LDN KZ' => 'ម៉ោងគួរឈប់: 16:00 (ចប់ London KZ)',
      'NY KZ' => 'ម៉ោងគួរឈប់: 21:00 (ចប់ NY KZ)',
      'LONDON' => 'ម៉ោងគួរឈប់: 16:00 • ប្រយ័ត្នមុន NY Open',
      'NEW YORK' => 'ម៉ោងគួរឈប់: 04:00 ទៀបភ្លឺ (ចប់ NY)',
      _ => 'គួរឈប់ជួញដូរឥឡូវ (ក្រៅម៉ោង London/NY • Liquidity ទាប)',
    };

    final slTxt = sigType == 'WAIT'
        ? 'PDH \$${formatNumber(smc.pdh)} • PDL \$${formatNumber(smc.pdl)}'
        : 'Entry \$${formatNumber(entryVal)} • SL \$${formatNumber(slVal)} • TP1 \$${formatNumber(tp1Val)} • TP2 \$${formatNumber(tp2Val)} • TP3 \$${formatNumber(tp3Val)}';

    final consensusTxt = sigType == 'BUY'
        ? 'SMC ${smc.grade} (${smc.score}/100) • HTF ${smc.htfBias} • ${smc.zone}'
        : (sigType == 'SELL'
            ? 'SMC ${smc.grade} (${smc.score}/100) • HTF ${smc.htfBias} • ${smc.zone}'
            : 'SMC ${smc.signal} (${smc.score}/100) • Scalper ${scalp?.signal ?? "HOLD"} • ${smc.zone}');

    final title = sigType == 'BUY'
        ? 'គួរទិញ (BUY 15M) XAU/USD @ \$${formatNumber(entryVal)}'
        : (sigType == 'SELL'
            ? 'គួរលក់ (SELL 15M) XAU/USD @ \$${formatNumber(entryVal)}'
            : 'មិនទាន់ដល់ពេលល្អទេ • រង់ចាំ 15M បន្ទាប់');

    final body = 'តម្លៃ \$${formatNumber(price)} • $consensusTxt • $slTxt';

    final riskTxt = hub.riskWarning.isNotEmpty
        ? hub.riskWarning
        : 'ATR ${smc.atr14.toStringAsFixed(2)} pts • ${smc.session}';

    final adviceTxt = sigType == 'WAIT'
        ? 'កុំទាន់ចូល Order! រង់ចាំ Sweep + BOS ច្បាស់លាស់ និងតម្លៃចូលតំបន់ OB/FVG ដើម្បីការពារដើមទុន។'
        : 'ដល់ TP1 បិទ 50% រួចរំកិល SL មកចំណុចចូល (Break-Even) • ហានិភ័យណែនាំ ${_riskPercent.toStringAsFixed(1)}%។';

    final newAlert = <String, String>{
      'type': sigType,
      'title': title,
      'body': body,
      'risk': riskTxt,
      'time': '15M • ${hub.analyzedAt.isNotEmpty ? hub.analyzedAt : 'Live'}',
      'slot': slot,
      'symbol': 'XAUUSD',
      'entry': '\$${formatNumber(entryVal)}',
      'sl': sigType == 'WAIT' ? '-' : '\$${formatNumber(slVal)}',
      'tp1': sigType == 'WAIT' ? '-' : '\$${formatNumber(tp1Val)}',
      'tp2': sigType == 'WAIT' ? '-' : '\$${formatNumber(tp2Val)}',
      'tp3': sigType == 'WAIT' ? '-' : '\$${formatNumber(tp3Val)}',
      'expiry': 'អស់សុពលភាពម៉ោង $expStr (ម៉ោងកម្ពុជា)',
      'stopTime': stopTimeTxt,
      'advice': adviceTxt,
      'pdh': '\$${formatNumber(smc.pdh)}',
      'pdl': '\$${formatNumber(smc.pdl)}',
      'atr': '${atr.toStringAsFixed(2)} pts',
    };

    final isNewSlotOrForced =
        forceNotify || (_lastAlertSignature != sigKey && isScheduled15m);

    setState(() {
      if (isNewSlotOrForced || _liveAlerts.any((e) => e['time'] == 'Connecting')) {
        // Keep ONLY 1 latest Signal card (new signal replaces the old one)
        _liveAlertsState = [newAlert];
      }

      if (isNewSlotOrForced && (_lastAlertSignature != null || forceNotify)) {
        _unreadNotifications = 1;
        if (_autoAlertPopup) {
          _activePopupAlert = newAlert;
          Future.delayed(const Duration(seconds: 8), () {
            if (mounted && _activePopupAlert == newAlert) {
              setState(() => _activePopupAlert = null);
            }
          });
        }
      }
      _lastAlertSignature = sigKey;
    });

    if (isNewSlotOrForced && _phonePushEnabled) {
      await sendPhoneNotification(
        title,
        '$slTxt\n⏰ អស់សុពលភាពម៉ោង $expStr • $stopTimeTxt\n💡 $adviceTxt',
      );
    }
  }

  void _openAssetOnTerminal(String symbol) {
    setState(() {
      _selectedSymbol = symbol;
      _tabIndex = 0;
    });
  }

  void _showSearchModal() {
    final controller = TextEditingController();
    final allAssets = [
      ('XAUUSD', 'Gold Spot (TVC:GOLD)', 'Gold Only'),
    ];

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: NexusColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        String query = '';
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final filtered = allAssets
                .where((a) =>
                    a.$1.toLowerCase().contains(query.toLowerCase()) ||
                    a.$2.toLowerCase().contains(query.toLowerCase()))
                .toList();

            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Search Markets',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close, color: NexusColors.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    onChanged: (v) => setModalState(() => query = v),
                    textInputAction: TextInputAction.search,
                    onSubmitted: (val) {
                      if (val.trim().isNotEmpty) {
                        Navigator.pop(ctx);
                        _openAssetOnTerminal(val.trim().toUpperCase());
                      }
                    },
                    decoration: InputDecoration(
                      hintText: 'Type symbol (BTC-USD, AAPL, GC=F...)',
                      prefixIcon: const Icon(Icons.search, color: NexusColors.cyan),
                      filled: true,
                      fillColor: NexusColors.bgDark,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: NexusColors.cardBorder),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 240,
                    child: ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) =>
                          const Divider(color: NexusColors.cardBorder, height: 1),
                      itemBuilder: (context, i) {
                        final item = filtered[i];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CoinBadge(symbol: item.$1, size: 32),
                          title: Text(
                            item.$1,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${item.$2} • ${item.$3}',
                            style: const TextStyle(
                              color: NexusColors.textMuted,
                              fontSize: 12,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.arrow_forward_ios,
                            size: 14,
                            color: NexusColors.cyan,
                          ),
                          onTap: () {
                            Navigator.pop(ctx);
                            _openAssetOnTerminal(item.$1);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _triggerTestPopup() {
    final sample = _liveAlerts.isNotEmpty
        ? _liveAlerts.first
        : {
            'type': 'BUY',
            'title': 'BUY XAU/USD @ \$3,697.92',
            'body': 'SMC B+ (78/100) • SL \$3,691.40 • TP1 \$3,704.40',
            'risk': 'ATR 3.44 pts • Respect 1-2% max risk',
            'time': 'Now',
            'symbol': 'XAUUSD',
          };
    setState(() => _activePopupAlert = sample);
    Future.delayed(const Duration(seconds: 6), () {
      if (mounted && _activePopupAlert == sample) {
        setState(() => _activePopupAlert = null);
      }
    });
  }

  void _showNotificationsModal() {
    setState(() => _unreadNotifications = 0);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: NexusColors.bgSecondary,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final alerts = _liveAlerts;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: NexusColors.cyan.withValues(alpha: 0.14),
                      border: Border.all(
                        color: NexusColors.cyan.withValues(alpha: 0.45),
                      ),
                    ),
                    child: const Icon(
                      Icons.notifications_active_rounded,
                      color: NexusColors.cyan,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'សារ Signal 15M • XAU/USD',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'បោះ Signal បន្ទាប់ក្នុង ${_formatCountdown(_secondsToNext15m)} (15 នាទីម្តង)',
                          style: const TextStyle(
                            color: NexusColors.cyan,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final ok = await requestPhoneNotificationPermission();
                      if (ok) {
                        setState(() => _phonePushEnabledState = true);
                        await sendPhoneNotification(
                          'NEXUS Gold 15M • បានបើកសារជូនដំណឹង',
                          'ប្រព័ន្ធនឹងផ្ញើ Signal XAU/USD ចូលទូរស័ព្ទរៀងរាល់ 15 នាទីម្តង!',
                        );
                      }
                      if (!ctx.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'បានបើកការផ្ញើសារចូលទូរស័ព្ទរៀងរាល់ 15 នាទីម្តង!'
                                : 'សូមអនុញ្ញាត Notification នៅលើ Browser/ទូរស័ព្ទ',
                          ),
                          backgroundColor: const Color(0xFF101935),
                        ),
                      );
                    },
                    child: const Text(
                      'បើក Push',
                      style: TextStyle(
                        color: NexusColors.green,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await _pollGoldAlerts(forceNotify: true);
                    },
                    child: const Text(
                      'វិភាគឥឡូវ',
                      style: TextStyle(
                        color: NexusColors.cyan,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 370),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: alerts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final n = alerts[i];
                    final type = n['type'] ?? 'WAIT';
                    final color = type == 'BUY'
                        ? NexusColors.green
                        : (type == 'SELL'
                            ? NexusColors.red
                            : (type == 'RISK'
                                ? NexusColors.amber
                                : NexusColors.cyan));
                    return GestureDetector(
                      onTap: () {
                        Navigator.pop(ctx);
                        setState(() => _tabIndex = 2);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(15),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              color.withValues(alpha: 0.12),
                              NexusColors.cardBg,
                            ],
                          ),
                          border: Border.all(
                            color: color.withValues(alpha: 0.35),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const CoinBadge(symbol: 'XAUUSD', size: 28),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: color.withValues(alpha: 0.5),
                                    ),
                                  ),
                                  child: Text(
                                    type,
                                    style: TextStyle(
                                      color: color,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    n['title'] ?? '',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Text(
                                  n['time'] ?? '',
                                  style: const TextStyle(
                                    color: NexusColors.textMuted,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              n['body'] ?? '',
                              style: const TextStyle(
                                color: NexusColors.textSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                            if (type == 'BUY' || type == 'SELL') ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  _sigLevelChip(
                                      'ENTRY', n['entry'] ?? '-', NexusColors.cyan),
                                  _sigLevelChip(
                                      'SL', n['sl'] ?? '-', NexusColors.red),
                                  _sigLevelChip(
                                      'TP1', n['tp1'] ?? '-', NexusColors.green),
                                  _sigLevelChip(
                                      'TP2', n['tp2'] ?? '-', NexusColors.green),
                                  _sigLevelChip(
                                      'TP3', n['tp3'] ?? '-', NexusColors.green),
                                ],
                              ),
                            ],
                            if ((n['expiry'] ?? '').isNotEmpty ||
                                (n['stopTime'] ?? '').isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 6),
                                decoration: BoxDecoration(
                                  color: NexusColors.cyan.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: NexusColors.cyan.withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if ((n['expiry'] ?? '').isNotEmpty)
                                      Text(
                                        '⏰ ${n['expiry']} • នៅសល់ ${_formatCountdown(_secondsToNext15m)}',
                                        style: const TextStyle(
                                          color: NexusColors.cyan,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    if ((n['stopTime'] ?? '').isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        '🛑 ${n['stopTime']}',
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 10.5,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                            if ((n['advice'] ?? '').isNotEmpty) ...[
                              const SizedBox(height: 7),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 6),
                                decoration: BoxDecoration(
                                  color: NexusColors.green.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: NexusColors.green.withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Text(
                                  '💡 ${n['advice']}',
                                  style: const TextStyle(
                                    color: NexusColors.green,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                            if ((n['risk'] ?? '').isNotEmpty) ...[
                              const SizedBox(height: 7),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 5),
                                decoration: BoxDecoration(
                                  color: NexusColors.amber.withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: NexusColors.amber.withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.warning_amber_rounded,
                                      size: 13,
                                      color: NexusColors.amber,
                                    ),
                                    const SizedBox(width: 5),
                                    Expanded(
                                      child: Text(
                                        n['risk'] ?? '',
                                        style: const TextStyle(
                                          color: NexusColors.amber,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _sigLevelChip(String label, String val, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        '$label: $val',
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Future<void> _showProfileModal() async {
    Future<(bool, int)> checkHealth() async {
      final sw = Stopwatch()..start();
      try {
        final res = await http
            .get(Uri.parse('${ApiService.baseUrl}/health'))
            .timeout(const Duration(seconds: 2));
        sw.stop();
        return (res.statusCode == 200, sw.elapsedMilliseconds);
      } catch (_) {
        sw.stop();
        return (false, 0);
      }
    }

    var (backendOnline, latencyMs) = await checkHealth();
    bool checkingHealth = false;
    bool testingSignal = false;
    String? modalFeedback;
    Color modalFeedbackColor = NexusColors.cyan;

    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            void showFeedback(String msg, [Color color = NexusColors.cyan]) {
              setModalState(() {
                modalFeedback = msg;
                modalFeedbackColor = color;
              });
              Future.delayed(const Duration(seconds: 2), () {
                if (ctx.mounted && modalFeedback == msg) {
                  setModalState(() => modalFeedback = null);
                }
              });
            }

            void copyText(String label, String value) {
              Clipboard.setData(ClipboardData(text: value));
              showFeedback('បានចម្លង $label: $value', NexusColors.green);
            }

            Future<void> launchContact(
              String label,
              String url,
              String fallbackCopy,
            ) async {
              final opened = await openExternalUrl(url);
              if (!ctx.mounted) return;
              if (opened) {
                showFeedback('កំពុងបើក $label...', NexusColors.cyan);
              } else {
                showFeedback(
                  'បានចម្លង $label: $fallbackCopy',
                  NexusColors.green,
                );
              }
            }

            Widget buildSettingToggle({
              required IconData icon,
              required Color iconColor,
              required String title,
              required String subtitle,
              required bool value,
              required ValueChanged<bool> onChanged,
            }) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            iconColor.withValues(alpha: 0.22),
                            iconColor.withValues(alpha: 0.06),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: iconColor.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Icon(icon, color: iconColor, size: 18),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              color: NexusColors.textMuted,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: value,
                      activeColor: NexusColors.cyan,
                      activeTrackColor: NexusColors.cyan.withValues(alpha: 0.35),
                      onChanged: onChanged,
                    ),
                  ],
                ),
              );
            }

            Widget buildContactRow({
              required IconData icon,
              required Color color,
              required String label,
              required String value,
              required String launchUrl,
              String? copyValue,
            }) {
              final targetCopy = copyValue ?? value;
              return InkWell(
                onTap: () => launchContact(label, launchUrl, targetCopy),
                borderRadius: BorderRadius.circular(13),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        color.withValues(alpha: 0.10),
                        NexusColors.bgDark.withValues(alpha: 0.65),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: color.withValues(alpha: 0.30),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(icon, color: color, size: 18),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              style: const TextStyle(
                                color: NexusColors.textMuted,
                                fontSize: 10,
                              ),
                            ),
                            Text(
                              value,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () => copyText(label, targetCopy),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.copy_rounded,
                            color: NexusColors.textSecondary,
                            size: 14,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.open_in_new_rounded,
                              color: color,
                              size: 12,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'បើក',
                              style: TextStyle(
                                color: color,
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.90,
              ),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF101936),
                    NexusColors.cardBg,
                  ],
                ),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                border: Border(
                  top: BorderSide(
                    color: NexusColors.cyan.withValues(alpha: 0.45),
                    width: 1.4,
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: NexusColors.cyan.withValues(alpha: 0.14),
                    blurRadius: 24,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Drag handle
                    Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: NexusColors.cyan.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // In-modal live toast feedback
                    if (modalFeedback != null) ...[
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: modalFeedbackColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: modalFeedbackColor.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.check_circle_rounded,
                              color: modalFeedbackColor,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                modalFeedback!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Profile Hero Banner
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            NexusColors.cyan.withValues(alpha: 0.16),
                            NexusColors.purple.withValues(alpha: 0.18),
                            const Color(0xFF0A1022),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: NexusColors.cyan.withValues(alpha: 0.30),
                        ),
                      ),
                      child: Row(
                        children: [
                          Stack(
                            alignment: Alignment.bottomRight,
                            children: [
                              Container(
                                width: 62,
                                height: 62,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    colors: [
                                      NexusColors.cyan,
                                      NexusColors.purple,
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: NexusColors.cyan.withValues(
                                        alpha: 0.35,
                                      ),
                                      blurRadius: 14,
                                    ),
                                  ],
                                ),
                                child: const Center(
                                  child: CircleAvatar(
                                    radius: 27,
                                    backgroundColor: NexusColors.bgDark,
                                    child: Icon(
                                      Icons.person_rounded,
                                      color: NexusColors.cyan,
                                      size: 28,
                                    ),
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFFFFD700),
                                      Color(0xFFFF9500),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: NexusColors.bgDark,
                                    width: 1.5,
                                  ),
                                ),
                                child: const Text(
                                  'PRO',
                                  style: TextStyle(
                                    color: Colors.black,
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'គណនី NEXUS Trader',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                const Text(
                                  'XAU/USD Gold Terminal • v1.0.0',
                                  style: TextStyle(
                                    color: NexusColors.cyan,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 7),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFD700)
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: const Color(0xFFFFD700)
                                              .withValues(alpha: 0.4),
                                        ),
                                      ),
                                      child: const Text(
                                        'TVC:GOLD Live',
                                        style: TextStyle(
                                          color: Color(0xFFFFD700),
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: NexusColors.green.withValues(
                                          alpha: 0.14,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'Risk ${_riskPercent.toStringAsFixed(1)}%',
                                        style: const TextStyle(
                                          color: NexusColors.green,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Section 1: App Management & Settings
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'គ្រប់គ្រងកម្មវិធី និង ការកំណត់ (App Settings)',
                        style: TextStyle(
                          color: NexusColors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    NexusCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: (backendOnline
                                              ? NexusColors.green
                                              : NexusColors.amber)
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: (backendOnline
                                                ? NexusColors.green
                                                : NexusColors.amber)
                                            .withValues(alpha: 0.35),
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.dns_rounded,
                                      color: backendOnline
                                          ? NexusColors.green
                                          : NexusColors.amber,
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Python FastAPI Engine',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Row(
                                        children: [
                                          Container(
                                            width: 7,
                                            height: 7,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: backendOnline
                                                  ? NexusColors.green
                                                  : NexusColors.amber,
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            checkingHealth
                                                ? 'កំពុងពិនិត្យ...'
                                                : (backendOnline
                                                    ? 'បានតភ្ជាប់ • ${latencyMs}ms'
                                                    : 'បិទ (Offline)'),
                                            style: TextStyle(
                                              color: backendOnline
                                                  ? NexusColors.green
                                                  : NexusColors.amber,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              InkWell(
                                onTap: checkingHealth
                                    ? null
                                    : () async {
                                        setModalState(
                                            () => checkingHealth = true);
                                        final (ok, ms) = await checkHealth();
                                        if (!ctx.mounted) return;
                                        setModalState(() {
                                          backendOnline = ok;
                                          latencyMs = ms;
                                          checkingHealth = false;
                                        });
                                        showFeedback(
                                          ok
                                              ? 'Engine ដំណើរការល្អ (${ms}ms)'
                                              : 'មិនអាចតភ្ជាប់ទៅ Backend បានទេ',
                                          ok
                                              ? NexusColors.green
                                              : NexusColors.amber,
                                        );
                                      },
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: NexusColors.cyan.withValues(
                                      alpha: 0.14,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: NexusColors.cyan.withValues(
                                        alpha: 0.35,
                                      ),
                                    ),
                                  ),
                                  child: const Row(
                                    children: [
                                      Icon(
                                        Icons.refresh_rounded,
                                        size: 14,
                                        color: NexusColors.cyan,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'ពិនិត្យ',
                                        style: TextStyle(
                                          color: NexusColors.cyan,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Divider(
                            color: NexusColors.cardBorder,
                            height: 18,
                          ),
                          buildSettingToggle(
                            icon: Icons.notifications_active_rounded,
                            iconColor: NexusColors.cyan,
                            title: 'សារជូនដំណឹង Signal ផ្ទាល់ (15M)',
                            subtitle: 'បោះ Signal និងផ្ទាំងលោតរៀងរាល់ 15 នាទីម្តង',
                            value: _autoAlertPopup,
                            onChanged: (v) {
                              setState(() => _autoAlertPopupState = v);
                              setModalState(() {});
                              showFeedback(
                                v
                                    ? 'បានបើកការជូនដំណឹង Signal 15 នាទីម្តង'
                                    : 'បានបិទផ្ទាំងលោត Signal ផ្ទាល់',
                              );
                            },
                          ),
                          buildSettingToggle(
                            icon: Icons.phonelink_ring_rounded,
                            iconColor: NexusColors.green,
                            title: 'ផ្ញើសារចូលទូរស័ព្ទ (Push 15 នាទី)',
                            subtitle: 'ផ្ញើ Notification ចូលទូរស័ព្ទ/Browser រៀងរាល់ 15 នាទី',
                            value: _phonePushEnabled,
                            onChanged: (v) async {
                              if (v) {
                                final ok =
                                    await requestPhoneNotificationPermission();
                                setState(() => _phonePushEnabledState = ok);
                                if (!ctx.mounted) return;
                                setModalState(() {});
                                if (ok) {
                                  await sendPhoneNotification(
                                    'NEXUS Gold 15M • បានបើកសារជូនដំណឹង',
                                    'ប្រព័ន្ធនឹងផ្ញើ Signal XAU/USD ចូលទូរស័ព្ទរៀងរាល់ 15 នាទីម្តង!',
                                  );
                                  showFeedback(
                                    'បានបើកការផ្ញើសារចូលទូរស័ព្ទ 15 នាទីម្តង!',
                                    NexusColors.green,
                                  );
                                } else {
                                  showFeedback(
                                    'សូមអនុញ្ញាត Notification លើ Browser/ទូរស័ព្ទ',
                                    NexusColors.amber,
                                  );
                                }
                              } else {
                                setState(() => _phonePushEnabledState = false);
                                setModalState(() {});
                                showFeedback(
                                  'បានបិទការផ្ញើសារចូលទូរស័ព្ទ',
                                  NexusColors.amber,
                                );
                              }
                            },
                          ),
                          buildSettingToggle(
                            icon: Icons.shield_rounded,
                            iconColor: NexusColors.amber,
                            title: 'ប្រព័ន្ធការពារហានិភ័យ (Risk Guard)',
                            subtitle: 'រំលឹក SL/TP និងមិនបោះ Signal ពេលមានហានិភ័យ',
                            value: _riskGuardEnabled,
                            onChanged: (v) {
                              setState(() => _riskGuardEnabledState = v);
                              setModalState(() {});
                              showFeedback(
                                v
                                    ? 'បានបើក Risk Guard (${_riskPercent.toStringAsFixed(1)}%)'
                                    : 'បានបិទ Risk Guard',
                                NexusColors.amber,
                              );
                            },
                          ),
                          if (_riskGuardEnabled) ...[
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'កម្រិតហានិភ័យ / ១ ដង:',
                                  style: TextStyle(
                                    color: NexusColors.textSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                                Row(
                                  children: [1.0, 1.5, 2.0].map((pct) {
                                    final selected = _riskPercent == pct;
                                    return GestureDetector(
                                      onTap: () {
                                        setState(() => _riskPercentState = pct);
                                        setModalState(() {});
                                      },
                                      child: Container(
                                        margin: const EdgeInsets.only(left: 6),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: selected
                                              ? NexusColors.amber.withValues(
                                                  alpha: 0.22,
                                                )
                                              : NexusColors.bgDark.withValues(
                                                  alpha: 0.6,
                                                ),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(
                                            color: selected
                                                ? NexusColors.amber
                                                : NexusColors.cardBorder,
                                          ),
                                        ),
                                        child: Text(
                                          '${pct.toStringAsFixed(1)}%',
                                          style: TextStyle(
                                            color: selected
                                                ? NexusColors.amber
                                                : NexusColors.textSecondary,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: testingSignal
                                      ? null
                                      : () async {
                                          setModalState(
                                              () => testingSignal = true);
                                          await _pollGoldAlerts(forceNotify: true);
                                          if (!ctx.mounted) return;
                                          setModalState(
                                              () => testingSignal = false);
                                          showFeedback(
                                            'បានទាញ Signal XAU/USD ថ្មីបំផុតរួចរាល់!',
                                            NexusColors.green,
                                          );
                                        },
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(
                                      color: NexusColors.green.withValues(
                                        alpha: 0.45,
                                      ),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                  ),
                                  icon: Icon(
                                    testingSignal
                                        ? Icons.hourglass_top_rounded
                                        : Icons.bolt_rounded,
                                    color: NexusColors.green,
                                    size: 16,
                                  ),
                                  label: Text(
                                    testingSignal
                                        ? 'កំពុងទាញ...'
                                        : 'ទាញ Signal ឥឡូវ',
                                    style: const TextStyle(
                                      color: NexusColors.green,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    setState(() => _tabIndex = 4);
                                  },
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(
                                      color: NexusColors.cyan.withValues(
                                        alpha: 0.45,
                                      ),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.tune_rounded,
                                    color: NexusColors.cyan,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'ម៉ាស៊ីនគណនា Lot',
                                    style: TextStyle(
                                      color: NexusColors.cyan,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Section 2: Contact Admin
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'ទំនាក់ទំនង Admin (ជំនួយ និង ការគាំទ្រ)',
                        style: TextStyle(
                          color: NexusColors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    NexusCard(
                      padding: const EdgeInsets.all(14),
                      borderColor: NexusColors.purple.withValues(alpha: 0.45),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    colors: [
                                      NexusColors.purple,
                                      NexusColors.cyan,
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: NexusColors.purple.withValues(
                                        alpha: 0.35,
                                      ),
                                      blurRadius: 10,
                                    ),
                                  ],
                                ),
                                child: const Center(
                                  child: Text(
                                    'AN',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Alex Netź • (ណែត) Netź. </',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      'Admin & Developer • ចុច "បើក" ឬ "ចម្លង"',
                                      style: TextStyle(
                                        color: NexusColors.cyan,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: NexusColors.green.withValues(
                                    alpha: 0.16,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: NexusColors.green.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                                ),
                                child: const Text(
                                  'Online',
                                  style: TextStyle(
                                    color: NexusColors.green,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          buildContactRow(
                            icon: Icons.send_rounded,
                            color: const Color(0xFF2AABEE),
                            label: 'Telegram',
                            value: '@alexnet123 (t.me/alexnet123)',
                            launchUrl: 'https://t.me/alexnet123',
                            copyValue: 'https://t.me/alexnet123',
                          ),
                          const SizedBox(height: 8),
                          buildContactRow(
                            icon: Icons.phone_in_talk_rounded,
                            color: NexusColors.green,
                            label: 'ទូរស័ព្ទ / Telegram',
                            value: '+855 71 450 4547',
                            launchUrl: 'tel:+855714504547',
                            copyValue: '+855 71 450 4547',
                          ),
                          const SizedBox(height: 8),
                          buildContactRow(
                            icon: Icons.language_rounded,
                            color: NexusColors.cyan,
                            label: 'Portfolio / Website',
                            value: 'https://netz-xd6e.onrender.com/',
                            launchUrl: 'https://netz-xd6e.onrender.com/',
                          ),
                          const SizedBox(height: 8),
                          buildContactRow(
                            icon: Icons.facebook_rounded,
                            color: const Color(0xFF1877F2),
                            label: 'Facebook',
                            value: 'Alex Netź',
                            launchUrl:
                                'https://www.facebook.com/search/top?q=Alex%20Net%C5%BA',
                            copyValue: 'Alex Netź',
                          ),
                          const SizedBox(height: 8),
                          buildContactRow(
                            icon: Icons.music_note_rounded,
                            color: NexusColors.purple,
                            label: 'TikTok',
                            value: '@netz131125',
                            launchUrl: 'https://www.tiktok.com/@netz131125',
                            copyValue: 'https://www.tiktok.com/@netz131125',
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: InkWell(
                              onTap: () => launchContact(
                                'Telegram Admin',
                                'https://t.me/alexnet123',
                                'https://t.me/alexnet123',
                              ),
                              borderRadius: BorderRadius.circular(13),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      NexusColors.cyan,
                                      NexusColors.purple,
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(13),
                                  boxShadow: [
                                    BoxShadow(
                                      color: NexusColors.cyan.withValues(
                                        alpha: 0.28,
                                      ),
                                      blurRadius: 12,
                                    ),
                                  ],
                                ),
                                child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.send_rounded,
                                      color: Colors.white,
                                      size: 16,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'ផ្ញើសារទៅ Admin តាម Telegram (@alexnet123)',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget body = switch (_tabIndex) {
      0 => HomeScreen(
          selectedSymbol: _selectedSymbol,
          onOpenSignals: () => setState(() => _tabIndex = 2),
        ),
      1 => WatchlistScreen(onSelectAsset: _openAssetOnTerminal),
      2 => SignalsScreen(onSelectAsset: _openAssetOnTerminal),
      3 => MarketsScreen(onSelectAsset: _openAssetOnTerminal),
      _ => const MoreScreen(),
    };

    return Scaffold(
      backgroundColor: NexusColors.bgDark,
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(-0.8, -0.9),
                radius: 1.4,
                colors: [
                  Color(0xFF131D3B),
                  NexusColors.bgDark,
                ],
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _buildTopBar(),
                  if (_activePopupAlert != null)
                    _buildPopupAlertBanner(_activePopupAlert!),
                  Expanded(child: body),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _buildBottomNav(),
          ),
        ],
      ),
    );
  }

  Widget _buildPopupAlertBanner(Map<String, String> alert) {
    final type = alert['type'] ?? 'WAIT';
    final color = type == 'BUY'
        ? NexusColors.green
        : (type == 'SELL' ? NexusColors.red : NexusColors.amber);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: GestureDetector(
        onTap: () {
          setState(() {
            _activePopupAlert = null;
            _tabIndex = 2;
          });
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 11, 8, 11),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    color.withValues(alpha: 0.24),
                    const Color(0xFF0D1428).withValues(alpha: 0.94),
                  ],
                ),
                border: Border.all(
                  color: color.withValues(alpha: 0.65),
                  width: 1.1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.25),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 4,
                    height: 44,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const CoinBadge(symbol: 'XAUUSD', size: 32),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 1.5),
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                type,
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                alert['title'] ?? '',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          alert['body'] ?? '',
                          style: const TextStyle(
                            color: NexusColors.textSecondary,
                            fontSize: 11,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Risk: ${alert['risk'] ?? ''}',
                          style: const TextStyle(
                            color: NexusColors.amber,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _activePopupAlert = null),
                    icon: const Icon(Icons.close, size: 17, color: Colors.white70),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => setState(() => _tabIndex = 0),
            child: Row(
              children: [
                const GoldSignalLogo(size: 36),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ShaderMask(
                      shaderCallback: (bounds) => const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFFFFF8DC),
                          Color(0xFFFFD700),
                          Color(0xFFF59E0B),
                          Colors.white,
                        ],
                      ).createShader(bounds),
                      child: const Text(
                        'Alex Netz',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          fontStyle: FontStyle.italic,
                          letterSpacing: 1.2,
                          height: 1.05,
                          shadows: [
                            Shadow(
                              color: Color(0x66FFD700),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Text(
                      'GOLD SIGNAL • PRO',
                      style: TextStyle(
                        color: NexusColors.cyan,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.8,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Spacer(),
          Stack(
            clipBehavior: Clip.none,
            children: [
              _headerIconButton(
                icon: Icons.notifications_active_outlined,
                accent: const Color(0xFFFFD700),
                onTap: _showNotificationsModal,
              ),
              if (_unreadNotifications > 0)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4.5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFFD700), Color(0xFFFF5E3A)],
                      ),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: NexusColors.bgDark,
                        width: 1.4,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFFD700).withValues(alpha: 0.65),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: Text(
                      _unreadNotifications > 9
                          ? '9+'
                          : '$_unreadNotifications',
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 9),
          GestureDetector(
            onTap: _showProfileModal,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFFFD700),
                        NexusColors.cyan,
                        NexusColors.purple,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: NexusColors.cyan.withValues(alpha: 0.35),
                        blurRadius: 12,
                      ),
                      BoxShadow(
                        color: const Color(0xFFFFD700).withValues(alpha: 0.22),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: Container(
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          Color(0xFF1A254B),
                          Color(0xFF0A1024),
                        ],
                      ),
                    ),
                    child: const Icon(
                      Icons.person_rounded,
                      size: 19,
                      color: Color(0xFFFFD700),
                    ),
                  ),
                ),
                Positioned(
                  right: -1,
                  bottom: -1,
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: NexusColors.green,
                      border: Border.all(
                        color: NexusColors.bgDark,
                        width: 1.6,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _headerIconButton({
    required IconData icon,
    required VoidCallback onTap,
    Color accent = NexusColors.cyan,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF182447).withValues(alpha: 0.92),
              const Color(0xFF0B1124).withValues(alpha: 0.95),
            ],
          ),
          border: Border.all(
            color: accent.withValues(alpha: 0.35),
            width: 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.14),
              blurRadius: 10,
            ),
          ],
        ),
        child: Icon(icon, color: Colors.white.withValues(alpha: 0.9), size: 18),
      ),
    );
  }

  Widget _buildBottomNav() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 14, 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(34),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: Container(
                  height: 60,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(34),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        const Color(0xFF152042).withValues(alpha: 0.92),
                        const Color(0xFF0A1024).withValues(alpha: 0.95),
                      ],
                    ),
                    border: Border.all(
                      color: NexusColors.cyan.withValues(alpha: 0.25),
                      width: 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.55),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _navItem(0, 0, 'ទំព័រដើម'),
                      const SizedBox(width: 8),
                      _navItem(1, 1, 'តាមដាន'),
                      const SizedBox(width: 8),
                      _navItem(3, 2, 'ទីផ្សារមាស'),
                      const SizedBox(width: 8),
                      _navItem(4, 3, 'ឧបករណ៍'),
                    ],
                  ),
                ),
              ),
            ),
            GestureDetector(
              onTap: () => setState(() => _tabIndex = 2),
              child: Container(
                width: 60,
                height: 60,
                padding: const EdgeInsets.all(2.2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      NexusColors.cyan,
                      Color(0xFF6366F1),
                      NexusColors.magenta,
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: NexusColors.cyan.withValues(
                        alpha: _tabIndex == 2 ? 0.65 : 0.30,
                      ),
                      blurRadius: _tabIndex == 2 ? 18 : 10,
                    ),
                    BoxShadow(
                      color: NexusColors.purple.withValues(
                        alpha: _tabIndex == 2 ? 0.65 : 0.30,
                      ),
                      blurRadius: _tabIndex == 2 ? 18 : 10,
                    ),
                  ],
                ),
                child: Container(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        Color(0xFF172247),
                        Color(0xFF080D1D),
                      ],
                    ),
                  ),
                  child: const Center(
                    child: GoldSignalLogo(size: 54, showBorder: false),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _navItem(
    int index,
    int iconKind,
    String label,
  ) {
    final active = _tabIndex == index;
    return Tooltip(
      message: label,
      child: GestureDetector(
        onTap: () => setState(() => _tabIndex = index),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active
                ? const Color(0xFF080E20)
                : const Color(0xFF0B1228).withValues(alpha: 0.85),
            border: Border.all(
              color: active
                  ? NexusColors.cyan
                  : Colors.white.withValues(alpha: 0.10),
              width: active ? 1.6 : 0.8,
            ),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: NexusColors.cyan.withValues(alpha: 0.35),
                      blurRadius: 10,
                    ),
                  ]
                : null,
          ),
          child: Center(
            child: NexusNavIcon(
              kind: iconKind,
              active: active,
              size: active ? 23 : 21,
            ),
          ),
        ),
      ),
    );
  }
}
