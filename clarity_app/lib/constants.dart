import 'package:flutter/material.dart';

class AppConstants {
  // Live Hostinger API Base URL
  static const String defaultApiBaseUrl = 'https://darkorange-mink-211762.hostingersite.com/backend';
  static String apiBaseUrl = defaultApiBaseUrl;

  // Phone (SMS code) sign-in is hidden until MSG91 SMS delivery (DLT) is approved.
  static const bool phoneLoginEnabled = false;

  // WebRTC STUN / TURN Ice Servers
  // Separate entries per URL — more compatible with Android libwebrtc than array syntax.
  // Port 80 is blocked on many WiFi networks; use 443 (UDP) and 443 TCP/TLS only.
  static final Map<String, dynamic> rtcConfiguration = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
      // TURN UDP on 443 — works when port 80 is blocked
      {
        'urls': 'turn:openrelay.metered.ca:443',
        'username': 'openrelayproject',
        'credential': 'openrelayproject',
      },
      // TURN over TCP 443 — works on most corporate/school WiFi
      {
        'urls': 'turn:openrelay.metered.ca:443?transport=tcp',
        'username': 'openrelayproject',
        'credential': 'openrelayproject',
      },
      // TURN over TLS (DTLS/TCP on 443) — passes through nearly every firewall
      {
        'urls': 'turns:openrelay.metered.ca:443',
        'username': 'openrelayproject',
        'credential': 'openrelayproject',
      },
    ],
  };

  // Currency
  static const String currencySymbol = '₹';
  static const String currencyCode = 'INR';

  // Brand palette: modern dark theme with teal accent.
  static const Color primary = Color(0xFF14B8A6); // vibrant teal for dark backgrounds
  static const Color primaryLight = Color(0xFF2DD4BF);
  static const Color primaryDark = Color(0xFF0F766E);
  static const Color primarySoft = Color(0xFF134E4A); // deep teal tint for selected chips/tabs
  static const Color secondary = Color(0xFF94A3B8); // slate
  static const Color accent = Color(0xFFF59E0B); // warm amber for ratings/badges
  static const Color background = Color(0xFF0B0F19); // deep dark canvas
  static const Color surface = Color(0xFF161F30); // elevated dark surface/cards
  static const Color cardBg = Color(0xFF161F30);
  static const Color border = Color(0xFF283548); // subtle dark border
  static const Color divider = Color(0xFF1E293B);
  static const Color textPrimary = Color(0xFFF8FAFC); // high-contrast white text
  static const Color textSecondary = Color(0xFF94A3B8); // muted slate text
  static const Color textMuted = Color(0xFF64748B);
  static const Color success = Color(0xFF10B981);
  static const Color callHangup = Color(0xFFEF4444);
  static const Color callAccept = Color(0xFF10B981);
  static const Color callOnline = Color(0xFF10B981);
  static const Color callBackground = Color(0xFF0A0E17); // dark backdrop for call screens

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
