import 'package:flutter/material.dart';
import '../constants.dart';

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
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF0F766E), // Deep Teal
                Color(0xFF14B8A6), // Mint Teal
                Color(0xFF4F46E5), // Royal Indigo accent
              ],
            ),
            borderRadius: BorderRadius.circular(size * 0.28),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F766E).withValues(alpha: 0.35),
                blurRadius: size * 0.3,
                offset: Offset(0, size * 0.12),
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Subtle inner geometric ring
              Container(
                width: size * 0.76,
                height: size * 0.76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25),
                    width: 1.5,
                  ),
                ),
              ),
              // Video / Crystal emblem
              Icon(
                Icons.videocam_rounded,
                size: size * 0.52,
                color: Colors.white,
              ),
              // Glowing accent spark
              Positioned(
                top: size * 0.2,
                right: size * 0.22,
                child: Container(
                  width: size * 0.14,
                  height: size * 0.14,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF59E0B), // Radiant Amber
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (showText) ...[
          SizedBox(height: size * 0.2),
          Text(
            'CLARITY',
            style: TextStyle(
              fontSize: size * 0.36,
              fontWeight: FontWeight.w900,
              letterSpacing: 3.5,
              color: isDark ? Colors.white : AppConstants.textPrimary,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              style: TextStyle(
                fontSize: size * 0.18,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.8,
                color: isDark ? Colors.white.withValues(alpha: 0.75) : AppConstants.textSecondary,
              ),
            ),
          ],
        ],
      ],
    );
  }
}
