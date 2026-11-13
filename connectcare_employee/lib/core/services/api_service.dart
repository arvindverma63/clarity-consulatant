import 'dart:convert';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  // Backend PHP APIs live hone par is flag ko false kar dein
  static const bool useMockData = true;

  static Future _getHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('expert_auth_token') ?? '';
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
    client.connectionTimeout = const Duration(seconds: 12);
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
    client.connectionTimeout = const Duration(seconds: 12);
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
    final String phone = (body['mobile'] ?? body['phone'] ?? '')
        .toString()
        .replaceAll('+91', '')
        .trim();

    if (url.contains('send_otp') || url.contains('otp')) {
      return {
        'status': 'success',
        'otp_sent': true,
        'verified': true,
        'message': 'OTP verified successfully (Demo OTP: 123456)',
      };
    }

    return {
      'status': 'success',
      'verified': true,
      'token': 'cc_partner_demo_token_$phone',
      'expert': {
        'id': 'pro_1',
        'name': prefs.getString('expert_name') ?? 'Dr. Priya Sharma',
        'phone': '+91$phone',
        'specialty': 'General Physician • MBBS, MD',
        'category': 'Medical',
        'is_verified': 1,
      },
      'user': {
        'id': 'pro_1',
        'name': prefs.getString('expert_name') ?? 'Dr. Priya Sharma',
        'phone': '+91$phone',
      },
      'message': 'Partner login successful',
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