import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/api_endpoints.dart';
import '../services/api_service.dart';

class AppointmentRepository {
  static Future fetchAppointments() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('user_appointments') ?? [];
    final List combined = saved.map((e) => Map.from(jsonDecode(e))).toList();

    try {
      final res = await ApiService.get(ApiEndpoints.callHistory);
      final List calls = (res is List)
          ? res
          : List.from(res['calls'] ?? res['history'] ?? res['data'] ?? []);

      for (final c in calls) {
        combined.add({
          'id': (c['room_id'] ?? c['id'] ?? '').toString(),
          'professional_name': (c['consultant_name'] ?? c['receiver_name'] ?? 'Consultant #${c['receiver_id'] ?? ''}').toString(),
          'specialty': (c['call_type'] ?? 'Video').toString().toUpperCase(),
          'date': (c['created_at'] ?? 'Completed Session').toString(),
          'slot': '${c['duration_seconds'] ?? 0} sec',
          'mode': (c['call_type'] ?? 'video').toString() == 'audio' ? 'Voice' : 'Video',
          'status': 'Completed',
        });
      }
    } catch (_) {}

    if (combined.isNotEmpty) {
      return combined;
    }

    return [
      {
        'id': 'apt_101',
        'professional_name': 'Dr. Sarah Jenkins',
        'specialty': 'Healthcare & Wellness',
        'date': '15 Nov 2026',
        'slot': '10:30 AM',
        'mode': 'Video',
        'status': 'Upcoming',
      },
    ];
  }

  static Future bookAppointment({
    required String professionalId,
    required String professionalName,
    required String specialty,
    required String date,
    required String slot,
    required String mode,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('user_appointments') ?? [];
    final List list = saved.map((e) => Map.from(jsonDecode(e))).toList();

    list.insert(0, {
      'id': 'apt_${DateTime.now().millisecondsSinceEpoch}',
      'professional_id': professionalId,
      'professional_name': professionalName,
      'specialty': specialty,
      'date': date,
      'slot': slot,
      'mode': mode,
      'status': 'Upcoming',
    });

    await prefs.setStringList(
      'user_appointments',
      list.map((e) => jsonEncode(e)).toList(),
    );
  }
}