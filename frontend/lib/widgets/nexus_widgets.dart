import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/market_analysis.dart';
import '../theme/nexus_theme.dart';

String formatNumber(double value, {int decimals = 2}) {
  final isNeg = value < 0;
  final fixed = value.abs().toStringAsFixed(decimals);
  final parts = fixed.split('.');
  final intPart = parts[0];
  final buffer = StringBuffer();
  for (int i = 0; i < intPart.length; i++) {
    final reverseIdx = intPart.length - i;
    buffer.write(intPart[i]);
    if (reverseIdx > 1 && reverseIdx % 3 == 1) {
      buffer.write(',');
    }
  }
  final formatted =
      parts.length > 1 ? '${buffer.toString()}.${parts[1]}' : buffer.toString();
  return isNeg ? '-$formatted' : formatted;
}

class NexusNavIcon extends StatelessWidget {
  final int kind; // 0: Home, 1: Watchlist, 2: Markets, 3: More
  final bool active;
  final double size;

  const NexusNavIcon({
    super.key,
    required this.kind,
    required this.active,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _NexusNavIconPainter(kind: kind, active: active),
      ),
    );
  }
}

class _NexusNavIconPainter extends CustomPainter {
  final int kind;
  final bool active;

  _NexusNavIconPainter({required this.kind, required this.active});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final Paint strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = active ? 2.0 : 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final Paint fillPaint = Paint()..style = PaintingStyle.fill;

    if (active) {
      final shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Colors.white, NexusColors.cyan, Color(0xFF818CF8)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
      strokePaint.shader = shader;
      fillPaint.shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [NexusColors.cyan, Color(0xFF6366F1)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    } else {
      strokePaint.color = NexusColors.textSecondary;
      fillPaint.color = NexusColors.textSecondary.withValues(alpha: 0.25);
    }

    if (kind == 0) {
      // Modern rounded Home with glowing core
      final house = Path()
        ..moveTo(w * 0.14, h * 0.44)
        ..lineTo(w * 0.50, h * 0.14)
        ..lineTo(w * 0.86, h * 0.44)
        ..lineTo(w * 0.86, h * 0.82)
        ..quadraticBezierTo(w * 0.86, h * 0.88, w * 0.78, h * 0.88)
        ..lineTo(w * 0.22, h * 0.88)
        ..quadraticBezierTo(w * 0.14, h * 0.88, w * 0.14, h * 0.82)
        ..close();
      if (active) {
        canvas.drawPath(
          house,
          Paint()..color = NexusColors.cyan.withValues(alpha: 0.20),
        );
      }
      canvas.drawPath(house, strokePaint);
      // Center pill door
      final door = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.5, h * 0.67),
          width: w * 0.22,
          height: h * 0.26,
        ),
        const Radius.circular(3),
      );
      canvas.drawRRect(door, active ? fillPaint : strokePaint);
    } else if (kind == 1) {
      // Sleek 5-point rounded star
      final star = Path();
      final cx = w * 0.5;
      final cy = h * 0.52;
      final outerR = w * 0.42;
      final innerR = w * 0.20;
      for (int i = 0; i < 10; i++) {
        final angle = -math.pi / 2 + (i * math.pi / 5);
        final r = i.isEven ? outerR : innerR;
        final x = cx + r * math.cos(angle);
        final y = cy + r * math.sin(angle);
        if (i == 0) {
          star.moveTo(x, y);
        } else {
          star.lineTo(x, y);
        }
      }
      star.close();
      if (active) {
        canvas.drawPath(
          star,
          Paint()..color = NexusColors.cyan.withValues(alpha: 0.25),
        );
      }
      canvas.drawPath(star, strokePaint);
      if (active) {
        canvas.drawCircle(Offset(cx, cy), w * 0.08, fillPaint);
      }
    } else if (kind == 2) {
      // Pro 3-Candlestick Trading Icon
      final xs = [w * 0.22, w * 0.50, w * 0.78];
      final tops = [h * 0.34, h * 0.20, h * 0.26];
      final bots = [h * 0.72, h * 0.58, h * 0.64];
      for (int i = 0; i < 3; i++) {
        canvas.drawLine(
          Offset(xs[i], tops[i] - h * 0.10),
          Offset(xs[i], bots[i] + h * 0.10),
          strokePaint,
        );
        final body = RRect.fromRectAndRadius(
          Rect.fromLTRB(xs[i] - w * 0.08, tops[i], xs[i] + w * 0.08, bots[i]),
          const Radius.circular(2),
        );
        if (active) {
          canvas.drawRRect(body, fillPaint);
        }
        canvas.drawRRect(body, strokePaint);
      }
    } else {
      // Modern Bento Grid with rotated diamond top-right tile
      final r1 = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.14, h * 0.14, w * 0.30, h * 0.30),
        const Radius.circular(3.5),
      );
      final r2 = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.14, h * 0.56, w * 0.30, h * 0.30),
        const Radius.circular(3.5),
      );
      final r3 = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.56, h * 0.56, w * 0.30, h * 0.30),
        const Radius.circular(3.5),
      );
      for (final r in [r1, r2, r3]) {
        if (active) {
          canvas.drawRRect(
            r,
            Paint()..color = NexusColors.cyan.withValues(alpha: 0.22),
          );
        }
        canvas.drawRRect(r, strokePaint);
      }
      // Rotated diamond tile top-right
      canvas.save();
      canvas.translate(w * 0.71, h * 0.29);
      canvas.rotate(math.pi / 4);
      final dRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: w * 0.26, height: h * 0.26),
        const Radius.circular(3),
      );
      canvas.drawRRect(dRect, active ? fillPaint : strokePaint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _NexusNavIconPainter oldDelegate) {
    return oldDelegate.kind != kind || oldDelegate.active != active;
  }
}

class GoldSignalLogo extends StatelessWidget {
  final double size;
  final bool showBorder;
  const GoldSignalLogo({super.key, this.size = 34, this.showBorder = true});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(showBorder ? 1.6 : 0),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: showBorder
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFFFF3B0),
                  Color(0xFFFFD700),
                  Color(0xFFD97706),
                ],
              )
            : null,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFD700).withValues(alpha: 0.35),
            blurRadius: 12,
          ),
        ],
      ),
      child: ClipOval(
        child: Image.asset(
          'assets/images/gold_signal_logo.jpg',
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}

class NexusRibbonLogo extends StatelessWidget {
  final double size;
  const NexusRibbonLogo({super.key, this.size = 30});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _NexusRibbonLogoPainter(),
      ),
    );
  }
}

class _NexusRibbonLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Soft ambient neon glow behind the N
    final glowPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [NexusColors.cyan, NexusColors.purple, NexusColors.magenta],
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);

    final fullGlow = Path()
      ..moveTo(w * 0.14, h * 0.86)
      ..lineTo(w * 0.14, h * 0.14)
      ..lineTo(w * 0.34, h * 0.14)
      ..lineTo(w * 0.66, h * 0.62)
      ..lineTo(w * 0.66, h * 0.14)
      ..lineTo(w * 0.86, h * 0.14)
      ..lineTo(w * 0.86, h * 0.86)
      ..lineTo(w * 0.66, h * 0.86)
      ..lineTo(w * 0.34, h * 0.38)
      ..lineTo(w * 0.34, h * 0.86)
      ..close();
    canvas.drawPath(fullGlow, glowPaint);

    // Left vertical pillar (bright cyan)
    final leftPillar = Path()
      ..moveTo(w * 0.14, h * 0.86)
      ..lineTo(w * 0.14, h * 0.16)
      ..lineTo(w * 0.33, h * 0.14)
      ..lineTo(w * 0.33, h * 0.86)
      ..close();
    canvas.drawPath(
      leftPillar,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF00F5FF), Color(0xFF0EA5E9)],
        ).createShader(Rect.fromLTWH(0, 0, w * 0.4, h)),
    );

    // Right vertical pillar (purple to magenta)
    final rightPillar = Path()
      ..moveTo(w * 0.67, h * 0.14)
      ..lineTo(w * 0.86, h * 0.14)
      ..lineTo(w * 0.86, h * 0.84)
      ..lineTo(w * 0.67, h * 0.86)
      ..close();
    canvas.drawPath(
      rightPillar,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF8B5CF6), Color(0xFFE879F9)],
        ).createShader(Rect.fromLTWH(w * 0.6, 0, w * 0.4, h)),
    );

    // Diagonal folded ribbon (cyan -> blue -> purple)
    final diagonal = Path()
      ..moveTo(w * 0.14, h * 0.14)
      ..lineTo(w * 0.34, h * 0.14)
      ..lineTo(w * 0.86, h * 0.86)
      ..lineTo(w * 0.66, h * 0.86)
      ..close();
    canvas.drawPath(
      diagonal,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF38BDF8),
            Color(0xFF6366F1),
            Color(0xFFD946EF),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // Subtle crisp highlight edge on top-left
    canvas.drawLine(
      Offset(w * 0.15, h * 0.15),
      Offset(w * 0.33, h * 0.15),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class NexusCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final List<Color>? gradientColors;
  final double borderRadius;

  const NexusCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderColor,
    this.gradientColors,
    this.borderRadius = 16,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors ??
              const [
                Color(0xFF101933),
                Color(0xFF0A1022),
              ],
        ),
        border: Border.all(
          color: borderColor ?? NexusColors.cardBorder.withValues(alpha: 0.9),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: (borderColor ?? NexusColors.cyan).withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

class AiOrb extends StatelessWidget {
  final double size;
  const AiOrb({super.key, this.size = 58});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          colors: [
            Color(0xFF3B1D7A),
            Color(0xFF130B2E),
          ],
        ),
        border: Border.all(
          color: NexusColors.purple.withValues(alpha: 0.85),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: NexusColors.purple.withValues(alpha: 0.55),
            blurRadius: 18,
            spreadRadius: 1,
          ),
          BoxShadow(
            color: NexusColors.cyan.withValues(alpha: 0.35),
            blurRadius: 12,
          ),
        ],
      ),
      child: Center(
        child: Container(
          width: size * 0.72,
          height: size * 0.72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: NexusColors.cyan.withValues(alpha: 0.65),
              width: 1.5,
            ),
          ),
          child: Center(
            child: Text(
              'AI',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: size * 0.28,
                letterSpacing: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SparklineWidget extends StatelessWidget {
  final List<double> data;
  final Color color;
  final double height;

  const SparklineWidget({
    super.key,
    required this.data,
    required this.color,
    this.height = 28,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _SparklinePainter(data: data, color: color),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> data;
  final Color color;

  _SparklinePainter({required this.data, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (data.length < 2) return;
    final minVal = data.reduce(math.min);
    final maxVal = data.reduce(math.max);
    final range = (maxVal - minVal).abs() < 1e-9 ? 1.0 : (maxVal - minVal);

    final path = Path();
    final fillPath = Path();

    for (int i = 0; i < data.length; i++) {
      final x = (i / (data.length - 1)) * size.width;
      final y = size.height - ((data[i] - minVal) / range) * (size.height * 0.85) - size.height * 0.08;
      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }
    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: 0.30),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) {
    return oldDelegate.data != data || oldDelegate.color != color;
  }
}

class CoinBadge extends StatelessWidget {
  final String symbol;
  final double size;

  const CoinBadge({super.key, required this.symbol, this.size = 28});

  @override
  Widget build(BuildContext context) {
    final s = symbol.toUpperCase();
    Color bg;
    String label;
    if (s.startsWith('XAU') || s == 'GC=F') {
      bg = const Color(0xFFEAB308);
      label = 'Au';
    } else if (s.startsWith('XAG') || s == 'SI=F') {
      bg = const Color(0xFF94A3B8);
      label = 'Ag';
    } else if (s.startsWith('DX')) {
      bg = const Color(0xFF10B981);
      label = '\$';
    } else if (s.startsWith('BTC')) {
      bg = const Color(0xFFF7931A);
      label = '₿';
    } else if (s.startsWith('ETH')) {
      bg = const Color(0xFF627EEA);
      label = 'Ξ';
    } else if (s.startsWith('SOL')) {
      bg = const Color(0xFF14F195);
      label = 'S';
    } else {
      bg = const Color(0xFF1E293B);
      label = s.substring(0, 1);
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: bg,
        boxShadow: [
          BoxShadow(
            color: bg.withValues(alpha: 0.4),
            blurRadius: 8,
          ),
        ],
      ),
      child: Center(
        child: Text(
          label,
          style: TextStyle(
            color: (s.startsWith('SOL') || s.startsWith('XAU') || s == 'GC=F')
                ? Colors.black
                : Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: label.length > 1 ? size * 0.4 : size * 0.5,
          ),
        ),
      ),
    );
  }
}

class OpportunityRing extends StatelessWidget {
  final int score;
  final Color color;

  const OpportunityRing({super.key, required this.score, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 34,
      height: 34,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: score / 100.0,
            strokeWidth: 2.8,
            backgroundColor: Colors.white12,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
          Text(
            '$score',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class CandlestickVolumeChart extends StatefulWidget {
  final List<CandlePoint> candles;
  final double currentPrice;
  final bool showLineMode;
  final bool showSma;
  final bool showScalper;
  final List<ScalperMarker> scalperMarkers;
  final bool showIctZones;
  final List<ChartZone> ictZones;
  final String? countdownText;

  const CandlestickVolumeChart({
    super.key,
    required this.candles,
    required this.currentPrice,
    this.showLineMode = false,
    this.showSma = true,
    this.showScalper = true,
    this.scalperMarkers = const [],
    this.showIctZones = true,
    this.ictZones = const [],
    this.countdownText,
  });

  @override
  State<CandlestickVolumeChart> createState() => _CandlestickVolumeChartState();
}

class _CandlestickVolumeChartState extends State<CandlestickVolumeChart> {
  int? _hoverIndex;

  void _updateHover(Offset localPos, double totalWidth) {
    if (widget.candles.isEmpty) return;
    const rightAxisWidth = 64.0;
    final chartWidth = totalWidth - rightAxisWidth;
    if (chartWidth <= 0) return;
    final idx = ((localPos.dx / chartWidth) * widget.candles.length)
        .floor()
        .clamp(0, widget.candles.length - 1);
    setState(() => _hoverIndex = idx);
  }

  @override
  Widget build(BuildContext context) {
    final hovered = (_hoverIndex != null &&
            _hoverIndex! >= 0 &&
            _hoverIndex! < widget.candles.length)
        ? widget.candles[_hoverIndex!]
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hovered != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  hovered.timestamp.isEmpty ? 'Candle' : hovered.timestamp,
                  style: const TextStyle(
                    color: NexusColors.cyan,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'O ${formatNumber(hovered.open)}  H ${formatNumber(hovered.high)}  L ${formatNumber(hovered.low)}  C ${formatNumber(hovered.close)}',
                  style: const TextStyle(
                    color: NexusColors.textSecondary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        LayoutBuilder(
          builder: (context, constraints) => GestureDetector(
            onTapDown: (d) => _updateHover(d.localPosition, constraints.maxWidth),
            onHorizontalDragUpdate: (d) =>
                _updateHover(d.localPosition, constraints.maxWidth),
            onHorizontalDragEnd: (_) => setState(() => _hoverIndex = null),
            onTapUp: (_) => Future.delayed(
              const Duration(seconds: 3),
              () {
                if (mounted) setState(() => _hoverIndex = null);
              },
            ),
            child: SizedBox(
              height: 226,
              width: double.infinity,
              child: CustomPaint(
                painter: _CandlestickPainter(
                  candles: widget.candles,
                  currentPrice: widget.currentPrice,
                  showLineMode: widget.showLineMode,
                  showSma: widget.showSma,
                  showScalper: widget.showScalper,
                  scalperMarkers: widget.scalperMarkers,
                  showIctZones: widget.showIctZones,
                  ictZones: widget.ictZones,
                  countdownText: widget.countdownText,
                  hoverIndex: _hoverIndex,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CandlestickPainter extends CustomPainter {
  final List<CandlePoint> candles;
  final double currentPrice;
  final bool showLineMode;
  final bool showSma;
  final bool showScalper;
  final List<ScalperMarker> scalperMarkers;
  final bool showIctZones;
  final List<ChartZone> ictZones;
  final String? countdownText;
  final int? hoverIndex;

  _CandlestickPainter({
    required this.candles,
    required this.currentPrice,
    required this.showLineMode,
    required this.showSma,
    required this.showScalper,
    required this.scalperMarkers,
    required this.showIctZones,
    required this.ictZones,
    this.countdownText,
    this.hoverIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (candles.isEmpty) return;

    const rightAxisWidth = 62.0;
    const bottomAxisHeight = 20.0;
    final chartWidth = size.width - rightAxisWidth;
    final chartHeight = size.height - bottomAxisHeight;
    final priceHeight = chartHeight * 0.78;
    final volTop = chartHeight * 0.80;
    final volHeight = chartHeight * 0.18;

    double minLow = candles.map((c) => c.low).reduce(math.min);
    double maxHigh = candles.map((c) => c.high).reduce(math.max);
    final pad = (maxHigh - minLow) * 0.08;
    minLow -= pad;
    maxHigh += pad;
    final priceRange = (maxHigh - minLow).abs() < 1e-9 ? 1.0 : (maxHigh - minLow);
    final maxVol = candles.map((c) => c.volume).reduce(math.max);

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = 1;

    // Horizontal grid & Y-axis labels
    const steps = 4;
    for (int i = 0; i <= steps; i++) {
      final y = (i / steps) * priceHeight;
      canvas.drawLine(Offset(0, y), Offset(chartWidth, y), gridPaint);
      final priceVal = maxHigh - (i / steps) * priceRange;
      final tp = TextPainter(
        text: TextSpan(
          text: formatNumber(priceVal, decimals: priceVal > 100 ? 2 : 4),
          style: const TextStyle(color: NexusColors.textMuted, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(chartWidth + 6, y - tp.height / 2));
    }

    final slotWidth = chartWidth / candles.length;
    final bodyWidth = math.max(2.5, slotWidth * 0.56);

    int peakIdx = 0;
    for (int i = 1; i < candles.length; i++) {
      if (candles[i].high > candles[peakIdx].high) peakIdx = i;
    }

    for (int i = 0; i < candles.length; i++) {
      final c = candles[i];
      final isBull = c.close >= c.open;
      final color = isBull ? NexusColors.green : NexusColors.red;
      final xCenter = i * slotWidth + slotWidth / 2;

      double toY(double p) =>
          priceHeight - ((p - minLow) / priceRange) * priceHeight;

      final yHigh = toY(c.high);
      final yLow = toY(c.low);
      final yOpen = toY(c.open);
      final yClose = toY(c.close);

      // Candlestick or Line mode
      if (!showLineMode) {
        canvas.drawLine(
          Offset(xCenter, yHigh),
          Offset(xCenter, yLow),
          Paint()
            ..color = color.withValues(alpha: 0.85)
            ..strokeWidth = 1.2,
        );

        final top = math.min(yOpen, yClose);
        final bottom = math.max(yOpen, yClose);
        final rect = Rect.fromLTWH(
          xCenter - bodyWidth / 2,
          top,
          bodyWidth,
          math.max(2.0, bottom - top),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(1)),
          Paint()..color = color,
        );
      }

      // Volume bar
      if (maxVol > 0) {
        final vH = (c.volume / maxVol) * volHeight;
        final vRect = Rect.fromLTWH(
          xCenter - bodyWidth / 2,
          volTop + (volHeight - vH),
          bodyWidth,
          vH,
        );
        canvas.drawRect(
          vRect,
          Paint()..color = color.withValues(alpha: 0.42),
        );
      }

      // X-axis labels
      if (c.timestamp.isNotEmpty && i % 7 == 0) {
        final xTp = TextPainter(
          text: TextSpan(
            text: c.timestamp,
            style: const TextStyle(color: NexusColors.textMuted, fontSize: 10),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        xTp.paint(
          canvas,
          Offset(math.max(0, xCenter - xTp.width / 2), chartHeight + 4),
        );
      }
    }

    // Optional Line Chart Mode
    if (showLineMode && candles.length >= 2) {
      final linePath = Path();
      final areaPath = Path();
      for (int i = 0; i < candles.length; i++) {
        final x = i * slotWidth + slotWidth / 2;
        final y = priceHeight - ((candles[i].close - minLow) / priceRange) * priceHeight;
        if (i == 0) {
          linePath.moveTo(x, y);
          areaPath.moveTo(x, priceHeight);
          areaPath.lineTo(x, y);
        } else {
          linePath.lineTo(x, y);
          areaPath.lineTo(x, y);
        }
      }
      areaPath.lineTo((candles.length - 1) * slotWidth + slotWidth / 2, priceHeight);
      areaPath.close();

      canvas.drawPath(
        areaPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              NexusColors.cyan.withValues(alpha: 0.28),
              NexusColors.cyan.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromLTWH(0, 0, chartWidth, priceHeight)),
      );
      canvas.drawPath(
        linePath,
        Paint()
          ..color = NexusColors.cyan
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }

    // Optional SMA(7) smooth trend overlay
    if (showSma && candles.length >= 7) {
      final smaPath = Path();
      bool started = false;
      for (int i = 6; i < candles.length; i++) {
        final avg = candles
                .sublist(i - 6, i + 1)
                .map((e) => e.close)
                .reduce((a, b) => a + b) /
            7.0;
        final x = i * slotWidth + slotWidth / 2;
        final y = priceHeight - ((avg - minLow) / priceRange) * priceHeight;
        if (!started) {
          smaPath.moveTo(x, y);
          started = true;
        } else {
          smaPath.lineTo(x, y);
        }
      }
      canvas.drawPath(
        smaPath,
        Paint()
          ..color = NexusColors.amber.withValues(alpha: 0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3,
      );
    }

    // Pro Scalper Dynamic Red Upper & Green Lower Clouds + BUY/SELL/TP Markers
    if (showScalper && candles.length >= 10) {
      final upperOuter = Path();
      final upperInner = Path();
      final lowerInner = Path();
      final lowerOuter = Path();
      final bandPts = <Offset>[];
      final lowerPts = <Offset>[];

      for (int i = 0; i < candles.length; i++) {
        final start = math.max(0, i - 10);
        final win = candles.sublist(start, i + 1);
        final mean = win.map((e) => e.close).reduce((a, b) => a + b) / win.length;
        final avgRange =
            win.map((e) => e.high - e.low).reduce((a, b) => a + b) / win.length;
        final upOut = mean + avgRange * 2.1;
        final upIn = mean + avgRange * 1.4;
        final loIn = mean - avgRange * 1.4;
        final loOut = mean - avgRange * 2.1;

        final x = i * slotWidth + slotWidth / 2;
        double yOf(double p) =>
            (priceHeight - ((p - minLow) / priceRange) * priceHeight)
                .clamp(2.0, priceHeight - 2.0);

        if (i == 0) {
          upperOuter.moveTo(x, yOf(upOut));
          lowerOuter.moveTo(x, yOf(loOut));
        } else {
          upperOuter.lineTo(x, yOf(upOut));
          lowerOuter.lineTo(x, yOf(loOut));
        }
        bandPts.add(Offset(x, yOf(upIn)));
        lowerPts.add(Offset(x, yOf(loIn)));
      }

      for (int i = bandPts.length - 1; i >= 0; i--) {
        upperOuter.lineTo(bandPts[i].dx, bandPts[i].dy);
        lowerOuter.lineTo(lowerPts[i].dx, lowerPts[i].dy);
      }
      upperOuter.close();
      lowerOuter.close();
      upperInner.addPath(upperOuter, Offset.zero);
      lowerInner.addPath(lowerOuter, Offset.zero);

      canvas.drawPath(
        upperInner,
        Paint()..color = NexusColors.red.withValues(alpha: 0.16),
      );
      canvas.drawPath(
        lowerInner,
        Paint()..color = NexusColors.green.withValues(alpha: 0.15),
      );

      for (final m in scalperMarkers) {
        if (m.index < 0 || m.index >= candles.length) continue;
        final c = candles[m.index];
        final x = m.index * slotWidth + slotWidth / 2;
        if (m.type == 'TP') {
          final y = (priceHeight - ((c.low - minLow) / priceRange) * priceHeight) + 8;
          final tp = TextPainter(
            text: const TextSpan(
              text: 'TP',
              style: TextStyle(
                color: NexusColors.green,
                fontSize: 8.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(canvas, Offset(x - tp.width / 2, y.clamp(4.0, priceHeight - 12)));
        } else {
          final isBuy = m.type == 'BUY';
          final bg = isBuy ? NexusColors.green : NexusColors.red;
          final rawY = isBuy
              ? (priceHeight - ((c.low - minLow) / priceRange) * priceHeight) + 12
              : (priceHeight - ((c.high - minLow) / priceRange) * priceHeight) - 12;
          final y = rawY.clamp(10.0, priceHeight - 10.0);
          final tp = TextPainter(
            text: TextSpan(
              text: m.type,
              style: TextStyle(
                color: isBuy ? Colors.black : Colors.white,
                fontSize: 8,
                fontWeight: FontWeight.bold,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          final pill = RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x, y), width: tp.width + 8, height: 13),
            const Radius.circular(3),
          );
          canvas.drawRRect(pill, Paint()..color = bg);
          tp.paint(canvas, Offset(pill.left + 4, pill.top + 1.5));
        }
      }
    }

    // ICT Concepts [SB]: Order Blocks (+OB/-OB), FVG, and Volume Imbalance (VI)
    if (showIctZones && ictZones.isNotEmpty) {
      final usedLabelYs = <double>[];
      for (final z in ictZones) {
        final startX = (z.startIndex.clamp(0, candles.length - 1)) * slotWidth;
        final yTop = (priceHeight - ((z.top - minLow) / priceRange) * priceHeight)
            .clamp(2.0, priceHeight - 4.0);
        final yBot = (priceHeight - ((z.bot - minLow) / priceRange) * priceHeight)
            .clamp(2.0, priceHeight - 2.0);
        final rect = Rect.fromLTRB(
          startX,
          math.min(yTop, yBot),
          chartWidth - 6,
          math.max(yTop, yBot) + (z.kind == 'VI' ? 2.0 : 0.0),
        );
        final zoneColor = z.kind == 'VI'
            ? NexusColors.cyan
            : (z.isBull ? NexusColors.green : NexusColors.red);
        canvas.drawRect(
          rect,
          Paint()..color = zoneColor.withValues(alpha: z.kind == 'OB' ? 0.13 : 0.09),
        );
        canvas.drawRect(
          rect,
          Paint()
            ..color = zoneColor.withValues(alpha: 0.42)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8,
        );
        // Place label cleanly on the left side of the zone (never colliding with right price badge)
        final labelY = (rect.top + 2.0).clamp(2.0, priceHeight - 13.0);
        final overlaps = usedLabelYs.any((y) => (y - labelY).abs() < 11.0);
        if (!overlaps) {
          usedLabelYs.add(labelY);
          final zTp = TextPainter(
            text: TextSpan(
              text: z.label,
              style: TextStyle(
                color: zoneColor.withValues(alpha: 0.95),
                fontSize: 7.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          final lx = (startX + 4.0).clamp(2.0, chartWidth - zTp.width - 14.0);
          final bgRect = RRect.fromRectAndRadius(
            Rect.fromLTWH(lx - 2, labelY - 1, zTp.width + 4, zTp.height + 2),
            const Radius.circular(3),
          );
          canvas.drawRRect(
            bgRect,
            Paint()..color = const Color(0xCC060A15),
          );
          zTp.paint(canvas, Offset(lx, labelY));
        }
      }
    }

    // Touch crosshair
    if (hoverIndex != null && hoverIndex! >= 0 && hoverIndex! < candles.length) {
      final hx = hoverIndex! * slotWidth + slotWidth / 2;
      final hc = candles[hoverIndex!];
      final hy = (priceHeight - ((hc.close - minLow) / priceRange) * priceHeight)
          .clamp(4.0, priceHeight - 4.0);
      final crossPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.45)
        ..strokeWidth = 0.9;
      canvas.drawLine(Offset(hx, 0), Offset(hx, chartHeight), crossPaint);
      canvas.drawLine(Offset(0, hy), Offset(chartWidth, hy), crossPaint);
      canvas.drawCircle(Offset(hx, hy), 3.5, Paint()..color = NexusColors.cyan);
    }

    // Peak callout pill
    final peakCandle = candles[peakIdx];
    final peakX = peakIdx * slotWidth + slotWidth / 2;
    final peakY = priceHeight - ((peakCandle.high - minLow) / priceRange) * priceHeight;
    final peakLabel = formatNumber(peakCandle.high, decimals: peakCandle.high > 100 ? 2 : 4);
    final peakTp = TextPainter(
      text: TextSpan(
        text: peakLabel,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final pillRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(
          peakX.clamp(peakTp.width / 2 + 6, chartWidth - peakTp.width / 2 - 6),
          math.max(10, peakY - 12),
        ),
        width: peakTp.width + 10,
        height: 16,
      ),
      const Radius.circular(5),
    );
    canvas.drawRRect(
      pillRect,
      Paint()..color = const Color(0xFF1A2542),
    );
    canvas.drawRRect(
      pillRect,
      Paint()
        ..color = Colors.white24
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
    peakTp.paint(
      canvas,
      Offset(pillRect.left + 5, pillRect.top + 2),
    );

    // Current price dashed line & green pill on right axis
    final curY = (priceHeight - ((currentPrice - minLow) / priceRange) * priceHeight)
        .clamp(8.0, priceHeight - 8.0);
    const dash = 4.0;
    for (double x = 0; x < chartWidth; x += dash * 2) {
      canvas.drawLine(
        Offset(x, curY),
        Offset(math.min(x + dash, chartWidth), curY),
        Paint()
          ..color = NexusColors.green.withValues(alpha: 0.55)
          ..strokeWidth = 1,
      );
    }

    final priceStr = formatNumber(currentPrice, decimals: currentPrice > 100 ? 2 : 4);
    final badgeText = (countdownText != null && countdownText!.isNotEmpty)
        ? '$priceStr\n$countdownText'
        : priceStr;
    final curTp = TextPainter(
      text: TextSpan(
        text: badgeText,
        style: const TextStyle(
          color: Colors.black,
          fontSize: 9.2,
          height: 1.15,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final pillH = (countdownText != null && countdownText!.isNotEmpty) ? 26.0 : 18.0;
    final curPill = RRect.fromRectAndRadius(
      Rect.fromLTWH(chartWidth + 2, curY - pillH / 2, rightAxisWidth - 4, pillH),
      const Radius.circular(4),
    );
    canvas.drawRRect(curPill, Paint()..color = NexusColors.green);
    curTp.paint(canvas, Offset(curPill.left + 4, curPill.top + 3));
  }

  @override
  bool shouldRepaint(covariant _CandlestickPainter oldDelegate) {
    return oldDelegate.candles != candles ||
        oldDelegate.currentPrice != currentPrice ||
        oldDelegate.showLineMode != showLineMode ||
        oldDelegate.showSma != showSma ||
        oldDelegate.showScalper != showScalper ||
        oldDelegate.scalperMarkers != scalperMarkers ||
        oldDelegate.showIctZones != showIctZones ||
        oldDelegate.ictZones != ictZones ||
        oldDelegate.countdownText != countdownText ||
        oldDelegate.hoverIndex != hoverIndex;
  }
}
