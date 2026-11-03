import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../models/auth_user.dart';

class AuthRepository {
  AuthRepository(this._apiClient);
  final ApiClient _apiClient;

  Future<AuthUser> login({
    required String email,
    required String password,
  }) async {
    final response = await _apiClient.post(
      'api/auth/login.php',
      authenticated: false,
      body: {
        'email': email.trim(),
        'password': password,
        'expected_role': 'client',
      },
    );
    return _saveSession(response);
  }

  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final avatar = Uri.https('ui-avatars.com', '/api/', {
      'name': name.trim(),
      'background': '176B68',
      'color': 'ffffff',
      'bold': 'true',
    }).toString();
    final response = await _apiClient.post(
      'api/auth/register.php',
      authenticated: false,
      body: {
        'name': name.trim(),
        'email': email.trim(),
        'password': password,
        'role': 'client',
        'avatar': avatar,
      },
    );
    return _saveSession(response);
  }

  Future<AuthUser?> restoreSession() async {
    final accessToken = await _apiClient.token;
    if (accessToken == null || accessToken.isEmpty) return null;
    try {
      final response = await _apiClient.get('api/auth/me.php');
      final data = response['data'];
      final user = data is Map<String, dynamic> ? data['user'] : null;
      if (user is! Map<String, dynamic>) {
        throw const FormatException('User profile is missing from response.');
      }
      return AuthUser.fromJson(user);
    } on ApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        await _apiClient.clearToken();
        return null;
      }
      rethrow;
    }
  }

  Future<void> logout() => _apiClient.clearToken();

  Future<AuthUser> _saveSession(Map<String, dynamic> response) async {
    final data = response['data'];
    final token = data is Map<String, dynamic> ? data['token']?.toString() : null;
    final user = data is Map<String, dynamic> ? data['user'] : null;
    if (token == null || token.isEmpty || user is! Map<String, dynamic>) {
      throw const FormatException('Authentication response is incomplete.');
    }
    await _apiClient.saveToken(token);
    return AuthUser.fromJson(user);
  }
}
