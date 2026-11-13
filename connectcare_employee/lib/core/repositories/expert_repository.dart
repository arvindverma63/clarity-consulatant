import 'package:shared_preferences/shared_preferences.dart';
import '../constants/api_endpoints.dart';
import '../models/expert_model.dart';
import '../services/api_service.dart';

class ExpertRepository {
  static Future fetchProfile() async {
    final res = await ApiService.get(ApiEndpoints.expertProfile);
    final data = (res is Map && res['user'] is Map)
        ? res['user']
        : (res is Map && res['data'] is Map ? res['data'] : res);

    final prefs = await SharedPreferences.getInstance();
    final int hourly = int.tryParse((data['hourly_rate'] ?? 600).toString()) ?? 600;
    final int perMin = (hourly / 60).ceil().clamp(5, 500);

    return ExpertModel(
      id: (data['id'] ?? '').toString(),
      name: (data['name'] ?? 'Partner').toString(),
      email: (data['email'] ?? '').toString(),
      phone: (data['phone'] ?? '+91 9876543210').toString(),
      category: (data['category'] ?? 'Healthcare & Wellness').toString(),
      specialty: (data['title'] ?? 'Verified Consultant').toString(),
      experience: '8+ Yrs Exp',
      registrationNumber: 'ID-${data['id'] ?? '101'}',
      isKycVerified: true,
      isOnline: data['is_online'] == true || data['is_online'] == 1 || data['is_online'] == '1',
      chatRate: prefs.getInt('exp_chat_rate') ?? (perMin * 0.3).ceil(),
      voiceRate: prefs.getInt('exp_voice_rate') ?? (perMin * 0.7).ceil(),
      videoRate: prefs.getInt('exp_video_rate') ?? perMin,
      earnedTokens: prefs.getInt('exp_earned_tokens') ?? 0,
    );
  }

  static Future toggleOnline(bool status) async {
    final profile = await fetchProfile();
    await ApiService.post(ApiEndpoints.toggleOnlineStatus, {
      'user_id': int.tryParse(profile.id) ?? profile.id,
      'is_online': status ? 1 : 0,
    });
    return status;
  }

  static Future updateRates({
    required int chatRate,
    required int voiceRate,
    required int videoRate,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('exp_chat_rate', chatRate);
    await prefs.setInt('exp_voice_rate', voiceRate);
    await prefs.setInt('exp_video_rate', videoRate);
  }

  static Future fetchIncomingRequests() async {
    try {
      final res = await ApiService.get(ApiEndpoints.checkIncomingCalls);
      if (res is Map && (res['incoming'] == true || res['has_incoming'] == true) && res['call'] is Map) {
        final call = res['call'];
        return [
          {
            'room_id': (call['room_id'] ?? '').toString(),
            'patient_name': (call['caller_name'] ?? 'Client #${call['caller_id']}').toString(),
            'mode': (call['call_type'] ?? 'video').toString() == 'audio' ? 'Voice' : 'Video',
            'rate': 15,
            'note': 'Incoming live consultation (Room: ${call['room_id']})',
          }
        ];
      }
    } catch (_) {}
    return [];
  }

  static Future respondToCall(String roomId, String action) async {
    if (roomId.isEmpty) return;
    await ApiService.post(ApiEndpoints.respondCall, {
      'room_id': roomId,
      'action': action,
    });
  }
}