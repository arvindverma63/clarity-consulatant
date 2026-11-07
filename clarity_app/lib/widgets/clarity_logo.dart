import 'package:flutter/material.dart';
import '../constants.dart';

/// Brand mark: a solid teal tile with a video glyph, optionally with wordmark.
class ClarityLogo extends StatelessWidget {
  final double size;
  final bool showText;
  final bool isDark;
  final String? subtitle;

  const ClarityLogo({
    super.key,
    this.size = 64,
    this.showText = false,
    this.isDark = false,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final mark = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppConstants.primary,
        borderRadius: BorderRadius.circular(size * 0.26),
      ),
      child: Icon(Icons.videocam_rounded, size: size * 0.5, color: Colors.white),
    );

    if (!showText) return mark;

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
            color: isDark ? Colors.white : AppConstants.textPrimary,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: isDark ? Colors.white70 : AppConstants.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}
