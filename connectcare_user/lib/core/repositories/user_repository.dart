import 'package:shared_preferences/shared_preferences.dart';
import '../constants/api_endpoints.dart';
import '../services/api_service.dart';

class UserRepository {
  static Future fetchUserProfile() async {
    final prefs = await SharedPreferences.getInstance();

    try {
      final res = await ApiService.get(ApiEndpoints.userProfile);
      final data = (res is Map && res['user'] is Map)
          ? res['user']
          : (res is Map && res['data'] is Map ? res['data'] : res);

      if (data is Map && data['name'] != null) {
        await prefs.setString('user_name', data['name'].toString());
        if (data['email'] != null) {
          await prefs.setString('user_email', data['email'].toString());
        }
        return {
          'id': (data['id'] ?? '').toString(),
          'name': data['name'].toString(),
          'email': (data['email'] ?? 'client@clarity.com').toString(),
          'phone': (data['phone'] ?? prefs.getString('user_phone') ?? '+91 9876543210').toString(),
          'city': prefs.getString('user_city') ?? 'Kanpur, India',
        };
      }
    } catch (_) {}

    return {
      'id': prefs.getString('user_id') ?? '1',
      'name': prefs.getString('user_name') ?? 'Vishnu Maurya',
      'email': prefs.getString('user_email') ?? 'client@clarity.com',
      'phone': prefs.getString('user_phone') ?? '+91 9876543210',
      'city': prefs.getString('user_city') ?? 'Kanpur, India',
    };
  }

  static Future updateUserProfile({
    required String name,
    required String phone,
    required String city,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_name', name);
    await prefs.setString('user_phone', phone);
    await prefs.setString('user_city', city);
  }
}