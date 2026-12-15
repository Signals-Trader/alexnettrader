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

class _MoreScreenState extends State<MoreScreen> {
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

  @override
  void initState() {
    super.initState();
    _checkBackend();
  }

  @override
  void dispose() {
    _capitalCtrl.dispose();
    _riskCtrl.dispose();
    _slPipsCtrlState?.dispose();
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
    // For XAU/USD: 1.00 lot = $10 per pip (0.10 price move)
    final lotSize = slPips > 0 ? (maxLoss / (slPips * 10.0)) : 0.0;
    final target2R = maxLoss * 2;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
      children: [
        const Text(
          'ឧបករណ៍ និង ការកំណត់',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          'គណនា Lot មាស គ្រប់គ្រងហានិភ័យ និងស្ថានភាពប្រព័ន្ធ',
          style: TextStyle(color: NexusColors.textMuted, fontSize: 12),
        ),
        const SizedBox(height: 14),
        NexusCard(
          padding: const EdgeInsets.all(14),
          borderColor: NexusColors.cyan.withValues(alpha: 0.3),
          child: Row(
            children: [
              const Icon(Icons.dns_rounded, color: NexusColors.cyan, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ម៉ាស៊ីនវិភាគ Python FastAPI',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      _backendOnline == null
                          ? 'កំពុងពិនិត្យការតភ្ជាប់...'
                          : (_backendOnline!
                              ? 'បានតភ្ជាប់ (${ApiService.baseUrl})'
                              : 'បិទ — កំពុងប្រើទិន្នន័យគំរូ'),
                      style: TextStyle(
                        color: _backendOnline == true
                            ? NexusColors.green
                            : NexusColors.amber,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _checkBackend,
                icon: const Icon(Icons.refresh, color: NexusColors.cyan),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        NexusCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          borderColor: NexusColors.amber.withValues(alpha: 0.3),
          child: Row(
            children: [
              const Icon(Icons.schedule_rounded, color: NexusColors.amber, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ម៉ោងជួញដូរមាស (XAU/USD)',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      _cambodiaSessionStatus(),
                      style: const TextStyle(
                        color: NexusColors.amber,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        NexusCard(
          padding: const EdgeInsets.all(14),
          borderColor: NexusColors.purple.withValues(alpha: 0.35),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.calculate_outlined, color: NexusColors.purple, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'គណនា Lot Size & ហានិភ័យមាស (XAU/USD)',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _numField('ដើមទុន (\$)', _capitalCtrl)),
                  const SizedBox(width: 8),
                  Expanded(child: _numField('ហានិភ័យ (%)', _riskCtrl)),
                  const SizedBox(width: 8),
                  Expanded(child: _numField('SL (Pips)', _slPipsCtrl)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text(
                    'ជ្រើសរើស SL រហ័ស:',
                    style: TextStyle(color: NexusColors.textMuted, fontSize: 11),
                  ),
                  const SizedBox(width: 8),
                  ...['30', '50', '100'].map(
                    (p) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: GestureDetector(
                        onTap: () => setState(() => _slPipsCtrl.text = p),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: _slPipsCtrl.text == p
                                ? NexusColors.purple.withValues(alpha: 0.28)
                                : Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: _slPipsCtrl.text == p
                                  ? NexusColors.purple
                                  : NexusColors.cardBorder,
                            ),
                          ),
                          child: Text(
                            '${p}p',
                            style: const TextStyle(
                                color: Colors.white, fontSize: 10.5),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: NexusColors.bgDark,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: NexusColors.cardBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'ទំហំ Lot សមស្រប',
                          style: TextStyle(color: NexusColors.textMuted, fontSize: 10.5),
                        ),
                        Text(
                          '${lotSize.toStringAsFixed(2)} Lots',
                          style: const TextStyle(
                            color: NexusColors.cyan,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Text(
                          'គោលដៅ 2R',
                          style: TextStyle(color: NexusColors.textMuted, fontSize: 10.5),
                        ),
                        Text(
                          '+\$${formatNumber(target2R)}',
                          style: const TextStyle(
                            color: NexusColors.green,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'ខាតអតិបរមា',
                          style: TextStyle(color: NexusColors.textMuted, fontSize: 10.5),
                        ),
                        Text(
                          '\$${formatNumber(maxLoss)}',
                          style: const TextStyle(
                            color: NexusColors.red,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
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
        const SizedBox(height: 14),
        NexusCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'កម្រិតទំនុកចិត្ត AI អប្បបរមា',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                  ),
                  Text(
                    '${_minConfidence.round()}%',
                    style: const TextStyle(
                      color: NexusColors.green,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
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
              _toggleRow(
                'សារជូនដំណឹង AI ភ្លាមៗ',
                'លោតសារពេលមាន Signal មាសច្បាស់',
                _pushAlerts,
                (v) => setState(() => _pushAlertsState = v),
              ),
              _toggleRow(
                'ទាញតម្លៃមាសស្វ័យប្រវត្តិ',
                'អាប់ដេតតម្លៃ TVC:GOLD រៀងរាល់ ២ វិនាទី',
                _autoRefresh,
                (v) => setState(() => _autoRefreshState = v),
              ),
              _toggleRow(
                'ច្រោះយកតែសញ្ញាមាននិន្នាការច្បាស់',
                'លាក់សញ្ញាពេលទីផ្សារគ្មានទិសដៅ',
                _strictFilter,
                (v) => setState(() => _strictFilterState = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const NexusCard(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'NEXUS Gold Intelligence',
                style: TextStyle(color: NexusColors.textSecondary, fontSize: 12.5),
              ),
              Text(
                'v1.0.0 • Pro',
                style: TextStyle(
                  color: NexusColors.cyan,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _toggleRow(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(color: NexusColors.textMuted, fontSize: 11),
                ),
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

  Widget _numField(String label, TextEditingController controller) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      onChanged: (_) => setState(() {}),
      style: const TextStyle(color: Colors.white, fontSize: 13),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: NexusColors.textMuted, fontSize: 11),
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }
}
