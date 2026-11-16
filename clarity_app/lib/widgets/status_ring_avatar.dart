import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../constants.dart';

class StatusRingAvatar extends StatelessWidget {
  final String? url;
  final String name;
  final double radius;
  final int statusCount;
  final bool hasUnseen;

  const StatusRingAvatar({
    super.key,
    this.url,
    required this.name,
    this.radius = 28,
    this.statusCount = 0,
    this.hasUnseen = true,
  });

  @override
  Widget build(BuildContext context) {
    final ringColor = hasUnseen ? const Color(0xFF25D366) : const Color(0xFFB0BEC5);
    final innerRadius = radius - (statusCount > 0 ? 3.5 : 0);
    final diameter = innerRadius * 2;
    final fallback = Container(
      width: diameter,
      height: diameter,
      color: AppConstants.primarySoft,
      alignment: Alignment.center,
      child: Text(
        name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?',
        style: TextStyle(
          fontSize: innerRadius * 0.75,
          fontWeight: FontWeight.w700,
          color: AppConstants.primaryDark,
        ),
      ),
    );

    return CustomPaint(
      painter: _StatusRingPainter(
        statusCount: statusCount,
        ringColor: ringColor,
        strokeWidth: 2.5,
      ),
      child: Container(
        padding: EdgeInsets.all(statusCount > 0 ? 3.5 : 0),
        child: ClipOval(
          child: SizedBox(
            width: diameter,
            height: diameter,
            child: (url != null && url!.trim().isNotEmpty)
                ? CachedNetworkImage(
                    imageUrl: url!.trim(),
                    fit: BoxFit.cover,
                    placeholder: (_, _) => fallback,
                    errorWidget: (_, _, _) => fallback,
                  )
                : fallback,
          ),
        ),
      ),
    );
  }
}

class _StatusRingPainter extends CustomPainter {
  final int statusCount;
  final Color ringColor;
  final double strokeWidth;

  _StatusRingPainter({
    required this.statusCount,
    required this.ringColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (statusCount <= 0) return;

    final paint = Paint()
      ..color = ringColor
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    if (statusCount == 1) {
      canvas.drawCircle(center, radius, paint);
      return;
    }

    final gapAngle = (statusCount > 15 ? 0.04 : 0.08); // radians gap
    final totalGapAngle = gapAngle * statusCount;
    final arcAngle = (2 * pi - totalGapAngle) / statusCount;

    double startAngle = -pi / 2; // start at top

    for (int i = 0; i < statusCount; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle + (gapAngle / 2),
        arcAngle,
        false,
        paint,
      );
      startAngle += arcAngle + gapAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _StatusRingPainter oldDelegate) {
    return oldDelegate.statusCount != statusCount ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

