class ApiEndpoints {
  static const String baseUrl = 'https://darkorange-mink-211762.hostingersite.com';

  // Auth & Profile
  static const String expertLogin = '$baseUrl/api/auth/login.php';
  static const String expertRegister = '$baseUrl/api/auth/register.php';
  static const String expertProfile = '$baseUrl/api/auth/me.php';

  // Presence Toggle (Admin/Operations API)
  static const String toggleOnlineStatus = '$baseUrl/admin/api.php?action=toggle_online';

  // Incoming Calls & WebRTC Signaling
  static const String checkIncomingCalls = '$baseUrl/api/calls/status.php?check_incoming=1';
  static const String respondCall = '$baseUrl/api/calls/respond.php';
  static const String callSignal = '$baseUrl/api/calls/signal.php';
  static const String endCall = '$baseUrl/api/calls/end.php';
  static const String callHistory = '$baseUrl/api/calls/history.php';

  // In-Call Transcripts & Notes
  static const String sendMessage = '$baseUrl/api/calls/send_message.php';
  static const String getMessages = '$baseUrl/api/calls/messages.php';
}