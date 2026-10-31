import 'package:flutter/material.dart';

class AppConstants {
  // Live Hostinger API Base URL
  static const String defaultApiBaseUrl = 'https://darkorange-mink-211762.hostingersite.com/backend';
  static String apiBaseUrl = defaultApiBaseUrl;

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

  // Modern Luxury Color Palette
  static const Color primary = Color(0xFF0F766E); // Emerald Teal
  static const Color primaryLight = Color(0xFF14B8A6); // Mint Teal
  static const Color primaryDark = Color(0xFF115E59); // Deep Forest Teal
  static const Color secondary = Color(0xFF4F46E5); // Royal Indigo
  static const Color accent = Color(0xFFF59E0B); // Radiant Amber
  static const Color background = Color(0xFFF8FAFC); // Clean Canvas
  static const Color surface = Colors.white;
  static const Color cardBg = Colors.white;
  static const Color textPrimary = Color(0xFF0F172A); // Midnight Navy
  static const Color textSecondary = Color(0xFF64748B); // Slate
  static const Color textMuted = Color(0xFF94A3B8);
  static const Color callHangup = Color(0xFFEF4444); // Crimson
  static const Color callAccept = Color(0xFF10B981); // Emerald Green
  static const Color callOnline = Color(0xFF10B981);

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
