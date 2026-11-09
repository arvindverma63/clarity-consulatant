import 'package:flutter/material.dart';
import '../constants.dart';

/// Ank Talks brand mark: two overlapping speech bubbles representing conversation.
class ClarityLogo extends StatelessWidget {
  final double size;
  final bool showText;
  final bool isDark;
  final String? subtitle;

  /// Draw only the mark (white) without the teal tile, for teal backgrounds.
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
      child: CustomPaint(painter: _AnkTalksMarkPainter(withTile: !onBrand)),
    );
    if (!showText) return mark;

    final light = isDark || onBrand;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        SizedBox(height: size * 0.25),
        Text(
          'Ank Talks',
          style: TextStyle(
            fontSize: size * 0.35,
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

class _AnkTalksMarkPainter extends CustomPainter {
  final bool withTile;
  const _AnkTalksMarkPainter({this.withTile = true});

  static const _mint = Color(0xFF5EEAD4);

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
    final white = Paint()..color = Colors.white;
    final mintPaint = Paint()..color = _mint;

    // Back bubble (slightly offset left-up, smaller)
    final backW = 340 * s, backH = 260 * s;
    final backC = c + Offset(-80 * s, -30 * s);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: backC, width: backW, height: backH),
        Radius.circular(80 * s),
      ),
      mintPaint,
    );
    // Back bubble tail
    final tailBack = Path()
      ..moveTo(backC.dx - 80 * s, backC.dy + backH / 2 - 20 * s)
      ..lineTo(backC.dx - 140 * s, backC.dy + backH / 2 + 50 * s)
      ..lineTo(backC.dx - 20 * s, backC.dy + backH / 2 - 5 * s)
      ..close();
    canvas.drawPath(tailBack, mintPaint);

    // Front bubble (slightly offset right-down, larger)
    final frontW = 380 * s, frontH = 290 * s;
    final frontC = c + Offset(60 * s, 30 * s);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: frontC, width: frontW, height: frontH),
        Radius.circular(90 * s),
      ),
      white,
    );
    // Front bubble tail
    final tailFront = Path()
      ..moveTo(frontC.dx + 80 * s, frontC.dy + frontH / 2 - 20 * s)
      ..lineTo(frontC.dx + 150 * s, frontC.dy + frontH / 2 + 60 * s)
      ..lineTo(frontC.dx + 20 * s, frontC.dy + frontH / 2 - 5 * s)
      ..close();
    canvas.drawPath(tailFront, white);

    // Three dots in front bubble (conversation indicator)
    final dotR = 28 * s;
    final dotY = frontC.dy;
    for (var i = -1; i <= 1; i++) {
      canvas.drawCircle(
        Offset(frontC.dx + i * 70 * s, dotY),
        dotR,
        Paint()..color = AppConstants.primary,
      );
    }
  }

  @override
  bool shouldRepaint(_AnkTalksMarkPainter old) => old.withTile != withTile;
}
