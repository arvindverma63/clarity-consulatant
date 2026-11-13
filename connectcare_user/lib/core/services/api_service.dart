import 'dart:convert';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  // Backend PHP APIs live hone par isko false kar dein
  static const bool useMockData = true;

  static Future _getHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token') ?? '';
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  static Future get(String url) async {
    if (useMockData) {
      await Future.delayed(const Duration(milliseconds: 250));
      return {
        'status': 'success',
        'data': [],
      };
    }

    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse(url));
      final Map headers = await _getHeaders();
      headers.forEach((key, value) {
        request.headers.set(key.toString(), value.toString());
      });
      final response = await request.close();
      return await _processResponse(response);
    } finally {
      client.close();
    }
  }

  static Future post(String url, Map body) async {
    if (useMockData) {
      await Future.delayed(const Duration(milliseconds: 350));
      return await _handleMockPost(url, body);
    }

    final client = HttpClient();
    try {
      final request = await client.postUrl(Uri.parse(url));
      final Map headers = await _getHeaders();
      headers.forEach((key, value) {
        request.headers.set(key.toString(), value.toString());
      });
      request.write(jsonEncode(body));
      final response = await request.close();
      return await _processResponse(response);
    } finally {
      client.close();
    }
  }

  static Future _handleMockPost(String url, Map body) async {
    final prefs = await SharedPreferences.getInstance();
    final String phone = (body['mobile'] ?? body['phone'] ?? '').toString().replaceAll('+91', '').trim();

    if (url.contains('send_otp.php')) {
      return {
        'status': 'success',
        'otp_sent': true,
        'message': 'OTP sent to +91 $phone (Use 123456)',
      };
    }

    if (url.contains('verify_otp.php')) {
      final String otp = (body['otp'] ?? '').toString().trim();
      if (otp == '123456') {
        return {
          'status': 'success',
          'verified': true,
          'message': 'OTP verified successfully',
        };
      }
      return {
        'status': 'error',
        'verified': false,
        'message': 'Invalid OTP. In demo mode enter 123456.',
      };
    }

    if (url.contains('register.php')) {
      final String email = (body['email'] ?? '').toString().trim();
      final String password = (body['password'] ?? '').toString().trim();
      await prefs.setString('registered_phone', phone);
      await prefs.setString('registered_password', password);
      await prefs.setString('user_email', email);
      return {
        'status': 'success',
        'token': 'cc_live_demo_token_$phone',
        'user': {
          'id': '1',
          'name': 'ConnectCare User',
          'phone': '+91$phone',
          'email': email,
        },
      };
    }

    if (url.contains('login.php')) {
      final String password = (body['password'] ?? '').toString().trim();
      final String? regPhone = prefs.getString('registered_phone');
      final String? regPass = prefs.getString('registered_password');

      if (regPhone != null && regPhone == phone && regPass != null && regPass != password) {
        return {
          'status': 'error',
          'message': 'Incorrect password for +91 $phone',
        };
      }

      return {
        'status': 'success',
        'token': 'cc_live_demo_token_$phone',
        'user': {
          'id': '1',
          'name': prefs.getString('user_name') ?? 'ConnectCare User',
          'phone': '+91$phone',
          'email': prefs.getString('user_email') ?? 'user$phone@gmail.com',
        },
      };
    }

    if (url.contains('reset_password.php')) {
      final String otp = (body['otp'] ?? '').toString().trim();
      final String newPass = (body['new_password'] ?? '').toString().trim();
      if (otp != '123456') {
        return {
          'status': 'error',
          'message': 'Invalid OTP. Enter 123456.',
        };
      }
      await prefs.setString('registered_phone', phone);
      await prefs.setString('registered_password', newPass);
      return {
        'status': 'success',
        'message': 'Password reset successfully!',
      };
    }

    return {
      'status': 'success',
      'message': 'Action completed',
    };
  }

  static Future _processResponse(HttpClientResponse response) async {
    final responseBody = await response.transform(utf8.decoder).join();
    final decoded = responseBody.isNotEmpty ? jsonDecode(responseBody) : {};

    if (response.statusCode == 200 || response.statusCode == 201) {
      return decoded;
    } else {
      final message = (decoded is Map && decoded['message'] != null)
          ? decoded['message'].toString()
          : 'Server Error (${response.statusCode})';
      throw Exception(message);
    }
  }
}