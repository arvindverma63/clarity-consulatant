import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../constants.dart';
import '../models/user_model.dart';
import '../models/call_session_model.dart';
import 'google_auth.dart';
import 'msg91_otp.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  String? _authToken;
  UserModel? _currentUser;

  String? get token => _authToken;
  UserModel? get currentUser => _currentUser;
  String? lastCallError;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _authToken = prefs.getString('auth_token');
    final userJson = prefs.getString('current_user');
    final savedBaseUrl = prefs.getString('api_base_url');

    if (savedBaseUrl != null && savedBaseUrl.isNotEmpty) {
      AppConstants.apiBaseUrl = savedBaseUrl;
    }

    if (userJson != null) {
      try {
        _currentUser = UserModel.fromJson(jsonDecode(userJson));
      } catch (e) {
        debugPrint('Failed to decode saved user: $e');
      }
    }
  }

  Future<void> setCustomBaseUrl(String url) async {
    AppConstants.apiBaseUrl = url.trim().replaceAll(RegExp(r'/$'), '');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('api_base_url', AppConstants.apiBaseUrl);
  }

  Map<String, String> _headers({bool needsAuth = false}) {
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (needsAuth && _authToken != null) {
      headers['Authorization'] = 'Bearer $_authToken';
    }
    return headers;
  }

  // --- Auth Endpoints ---

  Future<Map<String, dynamic>> _postAuth(String path, Map<String, dynamic> body) async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/auth/$path');
    try {
      final response = await http.post(url, headers: _headers(), body: jsonEncode(body));
      final dynamic data;
      try {
        data = jsonDecode(response.body);
      } on FormatException {
        return {
          'success': false,
          'message': response.statusCode == 404
              ? 'Server endpoint not found (404): $path is not deployed.'
              : 'Unexpected server response (HTTP ${response.statusCode}).',
        };
      }
      if (response.statusCode >= 200 && response.statusCode < 300 && data['success'] == true) {
        return {'success': true, 'data': data['data'], 'message': data['message']};
      }
      return {'success': false, 'message': data['message'] ?? 'Request failed'};
    } catch (e) {
      return {'success': false, 'message': 'Network error: $e'};
    }
  }

  Future<Map<String, dynamic>> _saveSession(Map<String, dynamic> result) async {
    if (result['success'] != true) return result;
    _authToken = result['data']['token'];
    _currentUser = UserModel.fromJson(result['data']['user']);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', _authToken!);
    await prefs.setString('current_user', jsonEncode(_currentUser!.toJson()));
    return {'success': true, 'user': _currentUser};
  }

  /// Sends an SMS OTP to a 10-digit Indian number. The server either sends it itself or
  /// tells the app to send it through MSG91's widget.
  Future<Map<String, dynamic>> sendOtp(String phone) async {
    final result = await _postAuth('send_otp.php', {'phone': phone});
    final widget = result['success'] == true && result['data'] is Map ? result['data']['widget'] : null;
    if (widget is! Map) {
      Msg91Otp.reset();
      return result;
    }
    final error = await Msg91Otp.send(phone, widget);
    return error == null ? {'success': true} : {'success': false, 'message': error};
  }

  /// Verifies the OTP and signs in, creating the account on first login.
  Future<Map<String, dynamic>> verifyOtp(String phone, String code, {String? expectedRole}) async {
    String? accessToken;
    if (Msg91Otp.active) {
      final (token, error) = await Msg91Otp.verify(phone, code);
      if (error != null) return {'success': false, 'message': error};
      accessToken = token;
    }
    final result = await _postAuth('verify_otp.php', {
      'phone': phone,
      'code': code,
      'access_token': ?accessToken,
      'expected_role': ?expectedRole,
    });
    if (result['success'] == true) Msg91Otp.reset();
    return _saveSession(result);
  }

  /// Signs in with Google, creating the client account on first sign-in.
  Future<Map<String, dynamic>> googleLogin() async {
    final (idToken, error) = await GoogleAuth.signIn();
    if (idToken == null) return {'success': false, 'cancelled': error == null, 'message': error};
    final result = await _postAuth('google_login.php', {'id_token': idToken, 'expected_role': 'client'});
    if (result['success'] != true) await GoogleAuth.signOut();
    return _saveSession(result);
  }

  /// Signs in as a guest. The same device gets the same guest account back.
  Future<Map<String, dynamic>> guestLogin() async {
    final prefs = await SharedPreferences.getInstance();
    var deviceId = prefs.getString('guest_device_id');
    if (deviceId == null) {
      final rnd = Random.secure();
      deviceId = List.generate(32, (_) => rnd.nextInt(16).toRadixString(16)).join();
      await prefs.setString('guest_device_id', deviceId);
    }
    final result = await _postAuth('guest.php', {'device_id': deviceId});
    return _saveSession(result);
  }

  Future<Map<String, dynamic>> login(String email, String password, {String? expectedRole}) async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/auth/login.php');
    try {
      final body = <String, dynamic>{
        'email': email,
        'password': password,
      };
      if (expectedRole != null && expectedRole.isNotEmpty) {
        body['expected_role'] = expectedRole;
      }

      final response = await http.post(
        url,
        headers: _headers(),
        body: jsonEncode(body),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data['success'] == true) {
        _authToken = data['data']['token'];
        _currentUser = UserModel.fromJson(data['data']['user']);

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_token', _authToken!);
        await prefs.setString('current_user', jsonEncode(_currentUser!.toJson()));

        return {'success': true, 'user': _currentUser};
      } else {
        return {'success': false, 'message': data['message'] ?? 'Login failed'};
      }
    } catch (e) {
      return {'success': false, 'message': 'Network error: $e'};
    }
  }

  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    required String avatar,
    String role = 'client',
    String? title,
    String? category,
    double hourlyRate = 50.0,
  }) async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/auth/register.php');
    try {
      final response = await http.post(
        url,
        headers: _headers(),
        body: jsonEncode({
          'name': name,
          'email': email,
          'password': password,
          'avatar': avatar,
          'role': role,
          'title': title,
          'category': category,
          'hourly_rate': hourlyRate,
        }),
      );

      final data = jsonDecode(response.body);
      if ((response.statusCode == 200 || response.statusCode == 201) && data['success'] == true) {
        _authToken = data['data']['token'];
        _currentUser = UserModel.fromJson(data['data']['user']);

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_token', _authToken!);
        await prefs.setString('current_user', jsonEncode(_currentUser!.toJson()));

        return {'success': true, 'user': _currentUser};
      } else {
        return {'success': false, 'message': data['message'] ?? 'Registration failed'};
      }
    } catch (e) {
      return {'success': false, 'message': 'Network error: $e'};
    }
  }

  Future<String?> uploadAvatarBase64(String base64Data) async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/upload/avatar.php');
    try {
      final response = await http.post(
        url,
        headers: _headers(),
        body: jsonEncode({'image_base64': base64Data}),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data['success'] == true) {
        return data['data']['url'];
      }
    } catch (e) {
      debugPrint('Error uploading avatar: $e');
    }
    return null;
  }

  Future<List<UserModel>> getUsers({String? role, String? search}) async {
    final queryParams = <String, String>{};
    if (role != null && role.isNotEmpty && role != 'all') {
      queryParams['role'] = role;
    }
    if (search != null && search.isNotEmpty) {
      queryParams['search'] = search;
    }

    final uri = Uri.parse('${AppConstants.apiBaseUrl}/api/users/index.php')
        .replace(queryParameters: queryParams.isNotEmpty ? queryParams : null);

    try {
      final response = await http.get(uri, headers: _headers(needsAuth: true));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data']['users'] != null) {
          final list = (data['data']['users'] as List)
              .map((item) => UserModel.fromJson(item))
              .toList();
          return list;
        }
      }
    } catch (e) {
      debugPrint('Error getting users: $e');
    }
    return [];
  }

  Future<Map<String, dynamic>?> getProfileWithStats() async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/users/profile.php');
    try {
      final response = await http.get(url, headers: _headers(needsAuth: true));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data'] != null) {
          if (data['data']['user'] != null) {
            _currentUser = UserModel.fromJson(data['data']['user']);
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('current_user', jsonEncode(_currentUser!.toJson()));
          }
          return data['data'];
        }
      }
    } catch (e) {
      debugPrint('Error getting profile: $e');
    }
    return null;
  }

  Future<Map<String, dynamic>> updateProfile({
    String? name,
    String? title,
    String? category,
    String? bio,
    String? avatar,
    double? hourlyRate,
    int? isOnline,
  }) async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/users/profile.php');
    try {
      final body = <String, dynamic>{};
      if (name != null) body['name'] = name;
      if (title != null) body['title'] = title;
      if (category != null) body['category'] = category;
      if (bio != null) body['bio'] = bio;
      if (avatar != null) body['avatar'] = avatar;
      if (hourlyRate != null) body['hourly_rate'] = hourlyRate;
      if (isOnline != null) body['is_online'] = isOnline;

      final response = await http.post(
        url,
        headers: _headers(needsAuth: true),
        body: jsonEncode(body),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data['success'] == true) {
        _currentUser = UserModel.fromJson(data['data']['user']);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('current_user', jsonEncode(_currentUser!.toJson()));
        return {'success': true, 'user': _currentUser};
      }
      return {'success': false, 'message': data['message'] ?? 'Update failed'};
    } catch (e) {
      return {'success': false, 'message': 'Network error: $e'};
    }
  }

  Future<bool> updateOnlineStatus(bool isOnline) async {
    final res = await updateProfile(isOnline: isOnline ? 1 : 0);
    return res['success'] == true;
  }

  Future<void> updateDeviceToken(String token) async {
    try {
      final url = Uri.parse('${AppConstants.apiBaseUrl}/api/users/profile.php');
      await http.post(
        url,
        headers: _headers(needsAuth: true),
        body: jsonEncode({'device_token': token}),
      );
    } catch (_) {}
  }

  Future<void> notifyIncomingCall({
    required int receiverId,
    required String roomId,
    String callType = 'video',
  }) async {
    try {
      final url = Uri.parse('${AppConstants.apiBaseUrl}/api/calls/notify.php');
      await http.post(
        url,
        headers: _headers(needsAuth: true),
        body: jsonEncode({
          'receiver_id': receiverId,
          'room_id': roomId,
          'call_type': callType,
        }),
      );
    } catch (_) {}
  }

  // --- Trust & Safety: Moderation & Abuse Reporting ---

  Future<Map<String, dynamic>> reportViolation({
    required String roomId,
    required int offenderId,
    required String reason,
    String type = 'video_call',
    String? screenshotBase64,
    String? contentSnippet,
  }) async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/moderation/report.php');
    try {
      final response = await http.post(
        url,
        headers: _headers(needsAuth: true),
        body: jsonEncode({
          'room_id': roomId,
          'offender_id': offenderId,
          'reason': reason,
          'type': type,
          if (screenshotBase64 != null) 'screenshot_base64': screenshotBase64,
          if (contentSnippet != null) 'content_snippet': contentSnippet,
        }),
      );
      final data = jsonDecode(response.body);
      return {
        'success': data['success'] == true,
        'message': data['message'] ?? 'Report submitted.',
      };
    } catch (e) {
      debugPrint('Error reporting violation: $e');
      return {'success': false, 'message': 'Network error while reporting.'};
    }
  }

  // --- Wallet & Call Minutes System ---

  Future<Map<String, dynamic>?> getWalletDetails() async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/wallet/index.php');
    try {
      final response = await http.get(url, headers: _headers(needsAuth: true));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          return data['data'];
        }
      }
    } catch (e) {
      debugPrint('Error getting wallet: $e');
    }
    return null;
  }

  Future<Map<String, dynamic>> _postWallet(String path, Map<String, dynamic> body) async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/wallet/$path');
    try {
      final response = await http.post(url, headers: _headers(needsAuth: true), body: jsonEncode(body));
      final data = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300 && data['success'] == true) {
        return {'success': true, 'data': data['data'], 'message': data['message']};
      }
      return {'success': false, 'message': data['message'] ?? 'Request failed'};
    } on FormatException {
      return {'success': false, 'message': 'Unexpected server response.'};
    } catch (e) {
      return {'success': false, 'message': 'Network error: $e'};
    }
  }

  /// Creates a Razorpay order on the server. Price is decided server-side.
  Future<Map<String, dynamic>> createPaymentOrder(String packageId) =>
      _postWallet('create_order.php', {'package_id': packageId});

  /// Sends Razorpay's success payload to the server, which verifies the signature and credits minutes.
  Future<Map<String, dynamic>> verifyPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  }) =>
      _postWallet('verify_payment.php', {
        'razorpay_order_id': orderId,
        'razorpay_payment_id': paymentId,
        'razorpay_signature': signature,
      });

  Future<bool> deductCallMinutes({
    required String roomId,
    required int durationSeconds,
    required int consultantId,
  }) async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/wallet/deduct.php');
    try {
      final response = await http.post(
        url,
        headers: _headers(needsAuth: true),
        body: jsonEncode({
          'room_id': roomId,
          'duration_seconds': durationSeconds,
          'consultant_id': consultantId,
        }),
      );
      final data = jsonDecode(response.body);
      return data['success'] == true;
    } catch (e) {
      debugPrint('Error deducting call minutes: $e');
      return false;
    }
  }

  /// Permanently deletes the signed-in account on the server, then signs out locally.
  /// Returns null on success, or a message to show the user.
  Future<String?> deleteAccount() async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/users/delete_account.php');
    try {
      final response = await http.post(url, headers: _headers(needsAuth: true), body: jsonEncode({'confirm': 'DELETE'}));
      final dynamic data;
      try {
        data = jsonDecode(response.body);
      } on FormatException {
        return 'Unexpected server response (HTTP ${response.statusCode}). Please try again.';
      }
      if (response.statusCode >= 200 && response.statusCode < 300 && data['success'] == true) {
        await logout();
        return null;
      }
      return data['message'] ?? 'Could not delete your account. Please try again.';
    } catch (e) {
      return 'Network error. Check your connection and try again.';
    }
  }

  Future<void> logout() async {
    _authToken = null;
    _currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('current_user');
    await GoogleAuth.signOut();
  }

  // --- Consultants Endpoints ---

  Future<List<UserModel>> getConsultants({
    String? category,
    String? search,
    bool? isOnline,
    String? sort,
  }) async {
    final queryParams = <String, String>{};
    if (category != null && category.isNotEmpty && category != 'All') {
      queryParams['category'] = category;
    }
    if (search != null && search.isNotEmpty) {
      queryParams['search'] = search;
    }
    if (isOnline != null && isOnline) {
      queryParams['is_online'] = '1';
    }
    if (sort != null && sort.isNotEmpty) {
      queryParams['sort'] = sort;
    }

    final uri = Uri.parse('${AppConstants.apiBaseUrl}/api/consultants/index.php')
        .replace(queryParameters: queryParams.isNotEmpty ? queryParams : null);

    try {
      final response = await http.get(uri, headers: _headers(needsAuth: true));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data']['consultants'] != null) {
          final list = (data['data']['consultants'] as List)
              .map((item) => UserModel.fromJson(item))
              .toList();
          return list;
        }
      }
    } catch (e) {
      debugPrint('Error getting consultants: $e');
    }
    return [];
  }

  Future<Map<String, dynamic>?> getConsultantDetail(int id) async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/consultants/detail.php?id=$id');
    try {
      final response = await http.get(url, headers: _headers());
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          return data['data']['consultant'];
        }
      }
    } catch (e) {
      debugPrint('Error getting consultant detail: $e');
    }
    return null;
  }

  // --- Video Calling Endpoints ---

  Future<CallSessionModel?> initiateCall({
    required int receiverId,
    String callType = 'video',
  }) async {
    lastCallError = null;
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/calls/initiate.php');
    try {
      final response = await http.post(
        url,
        headers: _headers(needsAuth: true),
        body: jsonEncode({
          'receiver_id': receiverId,
          'call_type': callType,
        }),
      );

      final data = jsonDecode(response.body);
      if (data['success'] == true && data['data'] != null) {
        return CallSessionModel.fromJson(data['data']);
      } else {
        lastCallError = data['message'] as String? ?? 'Could not start call.';
      }
    } catch (e) {
      debugPrint('Error initiating call: $e');
      lastCallError = 'Network error. Please check your connection.';
    }
    return null;
  }

  Future<bool> respondCall({required String roomId, required String action}) async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/calls/respond.php');
    try {
      final response = await http.post(
        url,
        headers: _headers(needsAuth: true),
        body: jsonEncode({'room_id': roomId, 'action': action}),
      );
      final data = jsonDecode(response.body);
      return data['success'] == true;
    } catch (e) {
      debugPrint('Error responding to call: $e');
      return false;
    }
  }

  Future<CallSessionModel?> checkIncomingCall() async {
    if (_authToken == null) return null;
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/calls/status.php?check_incoming=1');
    try {
      final response = await http.get(url, headers: _headers(needsAuth: true));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data']['has_incoming'] == true && data['data']['call'] != null) {
          return CallSessionModel.fromJson(data['data']['call']);
        }
      }
    } catch (e) {
      // Polling quietly
    }
    return null;
  }

  Future<CallSessionModel?> getCallStatus(String roomId) async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/calls/status.php?room_id=$roomId');
    try {
      final response = await http.get(url, headers: _headers(needsAuth: true));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data']['call'] != null) {
          return CallSessionModel.fromJson(data['data']['call']);
        }
      }
    } catch (e) {
      debugPrint('Error getting call status: $e');
    }
    return null;
  }

  Future<bool> sendSignal({
    required String roomId,
    required int receiverId,
    required String type,
    required dynamic payload,
  }) async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/calls/signal.php');
    try {
      final response = await http.post(
        url,
        headers: _headers(needsAuth: true),
        body: jsonEncode({
          'room_id': roomId,
          'receiver_id': receiverId,
          'type': type,
          'payload': payload,
        }),
      );
      final data = jsonDecode(response.body);
      return data['success'] == true;
    } catch (e) {
      debugPrint('Error sending signal: $e');
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getSignals(String roomId) async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/calls/signal.php?room_id=$roomId');
    try {
      final response = await http.get(url, headers: _headers(needsAuth: true));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data']['signals'] != null) {
          return List<Map<String, dynamic>>.from(data['data']['signals']);
        }
      }
    } catch (e) {
      debugPrint('Error getting signals: $e');
    }
    return [];
  }

  Future<bool> endCall(String roomId) async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/calls/end.php');
    try {
      final response = await http.post(
        url,
        headers: _headers(needsAuth: true),
        body: jsonEncode({'room_id': roomId}),
      );
      final data = jsonDecode(response.body);
      return data['success'] == true;
    } catch (e) {
      debugPrint('Error ending call: $e');
      return false;
    }
  }

  // --- In-Call Security Text & Audit Messages ---

  Future<bool> sendCallMessage({
    required String roomId,
    required String message,
    String callType = 'audio',
  }) async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/calls/send_message.php');
    try {
      final response = await http.post(
        url,
        headers: _headers(needsAuth: true),
        body: jsonEncode({
          'room_id': roomId,
          'message': message,
          'call_type': callType,
        }),
      );
      final data = jsonDecode(response.body);
      return data['success'] == true;
    } catch (e) {
      debugPrint('Error sending call message: $e');
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getCallMessages(String roomId) async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/calls/messages.php?room_id=$roomId');
    try {
      final response = await http.get(url, headers: _headers(needsAuth: true));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data'] != null && data['data']['messages'] != null) {
          return List<Map<String, dynamic>>.from(data['data']['messages']);
        }
      }
    } catch (e) {
      debugPrint('Error getting call messages: $e');
    }
    return [];
  }

  Future<List<CallSessionModel>> getCallHistory() async {
    final url = Uri.parse('${AppConstants.apiBaseUrl}/api/calls/history.php');
    try {
      final response = await http.get(url, headers: _headers(needsAuth: true));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data']['calls'] != null) {
          return (data['data']['calls'] as List)
              .map((c) => CallSessionModel.fromJson(c))
              .toList();
        }
      }
    } catch (e) {
      debugPrint('Error getting call history: $e');
    }
    return [];
  }

  Future<void> uploadCallScreenshot(String roomId, Uint8List bytes) async {
    try {
      await http.post(
        Uri.parse('${AppConstants.apiBaseUrl}/api/calls/screenshot.php'),
        headers: _headers(needsAuth: true),
        body: jsonEncode({'room_id': roomId, 'image_data': base64Encode(bytes)}),
      );
    } catch (e) {
      debugPrint('Screenshot upload error: $e');
    }
  }
}
