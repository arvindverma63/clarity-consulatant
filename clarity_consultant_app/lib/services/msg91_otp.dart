import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:sendotp_flutter_sdk/sendotp_flutter_sdk.dart';

/// Sends and checks sign-in codes with MSG91's OTP widget, when the server says it is set up.
/// The server then confirms the widget's access token before signing the user in.
class Msg91Otp {
  static String? _reqId;
  static String? _phone;

  /// True after a code was sent through the widget for the current sign-in.
  static bool get active => _reqId != null;

  static void reset() {
    _reqId = null;
    _phone = null;
  }

  /// [phone] is the 10-digit number; [widget] is `{widget_id, token_auth}` from send_otp.php.
  /// Returns an error text, or null when the code was sent.
  static Future<String?> send(String phone, Map widget) async {
    OTPWidget.initializeWidget('${widget['widget_id']}', '${widget['token_auth']}');
    try {
      // Same number again ("Resend code"): ask MSG91 to resend on the existing request.
      if (_reqId != null && _phone == phone) {
        final retry = await OTPWidget.retryOTP({'reqId': _reqId});
        if (_ok(retry)) return null;
      }
      final res = await OTPWidget.sendOTP({'identifier': '91$phone'});
      if (!_ok(res)) return _message(res, 'Could not send the code. Please try again.');
      final reqId = '${res!['reqId'] ?? res['message'] ?? ''}';
      if (reqId.isEmpty) return 'Could not send the code. Please try again.';
      _reqId = reqId;
      _phone = phone;
      return null;
    } catch (e) {
      debugPrint('MSG91 send error: $e');
      return _errorText(e, 'Could not send the code. Check your connection.');
    }
  }

  /// Checks [code] with MSG91. Returns the access token for the server, or an error text.
  static Future<(String?, String?)> verify(String phone, String code) async {
    if (_reqId == null || _phone != phone) return (null, 'Please request a new code.');
    try {
      final res = await OTPWidget.verifyOTP({'reqId': _reqId, 'otp': code});
      if (!_ok(res)) return (null, _message(res, 'Incorrect code. Please try again.'));
      final token = '${res!['access-token'] ?? res['accessToken'] ?? res['message'] ?? ''}';
      if (token.isEmpty) return (null, 'Verification failed. Please try again.');
      return (token, null);
    } catch (e) {
      debugPrint('MSG91 verify error: $e');
      return (null, _errorText(e, 'Incorrect code. Please try again.'));
    }
  }

  static bool _ok(Map<String, dynamic>? res) => res != null && res['type'] == 'success';

  static String _message(Map<String, dynamic>? res, String fallback) {
    final msg = '${res?['message'] ?? ''}'.trim();
    return _friendly(msg) ?? (msg.isEmpty ? fallback : msg);
  }

  /// The SDK throws with the HTTP body inside the text; pull MSG91's message out of it.
  static String _errorText(Object e, String fallback) {
    final text = '$e';
    final start = text.indexOf('{');
    if (start >= 0) {
      try {
        final body = jsonDecode(text.substring(start, text.lastIndexOf('}') + 1));
        if (body is Map && body['message'] != null) return _message(Map<String, dynamic>.from(body), fallback);
      } catch (_) {}
    }
    return fallback;
  }

  static String? _friendly(String msg) {
    final m = msg.toLowerCase();
    if (m.contains('expire')) return 'This code has expired. Please request a new one.';
    if (m.contains('not match') || m.contains('invalid otp')) return 'Incorrect code. Please try again.';
    if (m.contains('limit')) return 'Too many attempts. Please wait a few minutes and try again.';
    return null;
  }
}
