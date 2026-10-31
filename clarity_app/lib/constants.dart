import 'package:flutter/material.dart';

class AppConstants {
  // Base URL for the PHP Backend API
  // Change to your server URL or Hostinger domain when deployed (e.g. https://yourdomain.com/backend)
  // For local Android emulator: http://10.0.2.2/clarity/backend
  // For local desktop / physical device on same WiFi: http://YOUR_LOCAL_IP/clarity/backend
  static const String defaultApiBaseUrl = 'https://srv2109.hstgr.io/api';
  static const String fallbackLocalApiUrl = 'http://10.0.2.2/clarity/backend';

  static String apiBaseUrl = 'http://10.0.2.2/clarity/backend';

  // WebRTC STUN / TURN Ice Servers
  static final Map<String, dynamic> rtcConfiguration = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
      {'urls': 'stun:stun2.l.google.com:19302'},
    ]
  };

  // Color Palette
  static const Color primaryColor = Color(0xFF0F766E); // Deep Teal
  static const Color primaryLight = Color(0xFF14B8A6);
  static const Color primaryDark = Color(0xFF115E59);
  static const Color secondaryColor = Color(0xFF4F46E5); // Indigo
  static const Color accentColor = Color(0xFFF59E0B); // Amber
  static const Color backgroundColor = Color(0xFFF8FAFC);
  static const Color surfaceColor = Colors.white;
  static const Color cardColor = Colors.white;
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color callHangupColor = Color(0xFFEF4444);
  static const Color callAcceptColor = Color(0xFF10B981);
}
