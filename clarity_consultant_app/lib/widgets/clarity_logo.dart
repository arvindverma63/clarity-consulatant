import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../constants.dart';

/// Clarity brand mark: a bold open "C" with a mint focal dot in its mouth.
/// Geometry matches assets/brand/clarity_icon.svg and the Android launcher icons.
class ClarityLogo extends StatelessWidget {
  final double size;
  final bool showText;
  final bool isDark;
  final String? subtitle;

  /// Draw only the mark (white C) without the teal tile, for teal backgrounds.
  final bool onBrand;

  const ClarityLogo({
    super.key,
    this.size = 64,
    this.showText = false,
    this.isDark = false,
    this.subtitle,
    this.onBrand = false,
  });

  @override
  Widget build(BuildContext context) {
    final mark = SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: ClarityMarkPainter(withTile: !onBrand)),
    );
    if (!showText) return mark;

    final light = isDark || onBrand;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        SizedBox(height: size * 0.25),
        Text(
          'Clarity',
          style: TextStyle(
            fontSize: size * 0.4,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            color: light ? Colors.white : AppConstants.textPrimary,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: light ? Colors.white70 : AppConstants.textSecondary),
          ),
        ],
      ],
    );
  }
}

class ClarityMarkPainter extends CustomPainter {
  final bool withTile;
  const ClarityMarkPainter({this.withTile = true});

  static const _mint = Color(0xFF5EEAD4);

  // Geometry on a 1024 canvas (same numbers as the icon generator).
  static const double _ringR = 245, _stroke = 110, _gapDeg = 40, _dotR = 55;

  @override
  void paint(Canvas canvas, Size size) {
    final n = size.shortestSide;
    final c = Offset(size.width / 2, size.height / 2);

    if (withTile) {
      final rect = Rect.fromCenter(center: c, width: n, height: n);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(n * 0.225)),
        Paint()..color = AppConstants.primary,
      );
    }

    final s = n / 1024 * (withTile ? 0.92 : 1.0);
    final r = _ringR * s;
    final gap = _gapDeg * math.pi / 180;

    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      gap,
      2 * math.pi - 2 * gap,
      false,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke * s
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true,
    );
    canvas.drawCircle(c + Offset(r, 0), _dotR * s, Paint()..color = _mint);
  }

  @override
  bool shouldRepaint(ClarityMarkPainter old) => old.withTile != withTile;
}
