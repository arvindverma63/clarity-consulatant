class ApiEndpoints {
  static const String baseUrl = 'https://darkorange-mink-211762.hostingersite.com';

  // Auth
  static const String login = '$baseUrl/api/auth/login.php';
  static const String register = '$baseUrl/api/auth/register.php';
  static const String userProfile = '$baseUrl/api/auth/me.php';

  static const String sendOtp = '$baseUrl/api/auth/send_otp.php';
  static const String verifyOtp = '$baseUrl/api/auth/verify_otp.php';
  static const String resetPassword = '$baseUrl/api/auth/reset_password.php';

  // Consultants
  static const String professionals = '$baseUrl/api/consultants/index.php';
  static const String professionalDetail = '$baseUrl/api/consultants/detail.php';

  // Audio / Video Calling & WebRTC Signaling
  static const String initiateCall = '$baseUrl/api/calls/initiate.php';
  static const String respondCall = '$baseUrl/api/calls/respond.php';
  static const String callStatus = '$baseUrl/api/calls/status.php';
  static const String callSignal = '$baseUrl/api/calls/signal.php';
  static const String endCall = '$baseUrl/api/calls/end.php';
  static const String callHistory = '$baseUrl/api/calls/history.php';

  // In-Call Security Text & Audit Transcripts
  static const String sendMessage = '$baseUrl/api/calls/send_message.php';
  static const String getMessages = '$baseUrl/api/calls/messages.php';
}