import 'package:flutter/material.dart';

class AppConstants {
  // Live Hostinger API Base URL
  static const String defaultApiBaseUrl = 'https://darkorange-mink-211762.hostingersite.com/backend';
  static String apiBaseUrl = defaultApiBaseUrl;

  // Phone (SMS code) sign-in is hidden until MSG91 SMS delivery (DLT) is approved.
  static const bool phoneLoginEnabled = false;

  // WebRTC STUN / TURN Ice Servers
  static final Map<String, dynamic> rtcConfiguration = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
      {'urls': 'stun:stun2.l.google.com:19302'},
    ]
  };

  // Currency
  static const String currencySymbol = '₹';
  static const String currencyCode = 'INR';

  // Brand palette: one teal brand colour on a neutral slate scale.
  static const Color primary = Color(0xFF0F766E);
  static const Color primaryLight = Color(0xFF14B8A6);
  static const Color primaryDark = Color(0xFF115E59);
  static const Color primarySoft = Color(0xFFE6F4F2); // tinted backgrounds for selected states
  static const Color secondary = Color(0xFF334155); // slate, used sparingly
  static const Color accent = Color(0xFFB45309); // amber for ratings
  static const Color background = Color(0xFFF6F7F9);
  static const Color surface = Colors.white;
  static const Color cardBg = Colors.white;
  static const Color border = Color(0xFFE2E8F0);
  static const Color divider = Color(0xFFEEF1F4);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textMuted = Color(0xFF94A3B8);
  static const Color success = Color(0xFF059669);
  static const Color callHangup = Color(0xFFDC2626);
  static const Color callAccept = Color(0xFF059669);
  static const Color callOnline = Color(0xFF10B981);
  static const Color callBackground = Color(0xFF0F1A1C); // dark backdrop for call screens

  // Deprecated alias for backwards compatibility
  static const Color primaryColor = primary;
  static const Color secondaryColor = secondary;
  static const Color accentColor = accent;
  static const Color backgroundColor = background;
  static const Color surfaceColor = surface;
  static const Color cardColor = cardBg;
  static const Color callHangupColor = callHangup;
  static const Color callAcceptColor = callAccept;
}
