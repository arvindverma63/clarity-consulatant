import '../../core/network/api_client.dart';
import '../models/auth_user.dart';

class ProfileRepository {
  ProfileRepository(this._apiClient);

  final ApiClient _apiClient;

  Future<AuthUser> getProfile() async {
    final response = await _apiClient.get('api/users/profile.php');
    return _parseUser(response);
  }

  Future<AuthUser> updateName(String name) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Name cannot be empty.');
    }
    final response = await _apiClient.post(
      'api/users/profile.php',
      body: {'name': normalizedName},
    );
    return _parseUser(response);
  }

  AuthUser _parseUser(Map<String, dynamic> response) {
    final data = response['data'];
    final user = data is Map<String, dynamic> ? data['user'] : null;
    if (user is! Map<String, dynamic>) {
      throw const FormatException('Profile is missing from the server response.');
    }
    return AuthUser.fromJson(user);
  }
}
