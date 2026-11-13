import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/api_endpoints.dart';
import '../services/api_service.dart';

class RecordsRepository {
  static Future fetchReports() async {
    if (!ApiService.useMockData) {
      final res = await ApiService.get('${ApiEndpoints.baseUrl}/user/reports');
      return res['data'] ?? [];
    }

    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('user_reports') ?? [];
    if (saved.isNotEmpty) {
      return saved.map((e) => jsonDecode(e)).toList();
    }

    return [
      {
        'id': 'rep_1',
        'title': 'General Health Prescription',
        'expert_name': 'Dr. Priya Sharma',
        'category': 'Prescription',
        'date': '10 Nov 2026',
        'summary': 'Vitamin D3 60K once weekly for 8 weeks. Stay hydrated and follow up in 15 days.',
      },
      {
        'id': 'rep_2',
        'title': 'Cardiac ECG & Lipid Profile',
        'expert_name': 'Dr. Rahul Verma',
        'category': 'Lab Report',
        'date': '04 Nov 2026',
        'summary': 'Normal sinus rhythm. Cholesterol within healthy range. Continue daily 30-min walk.',
      },
      {
        'id': 'rep_3',
        'title': 'Calculus & Vectors Formula Sheet',
        'expert_name': 'Prof. Amit Tiwari',
        'category': 'Study Notes',
        'date': '29 Oct 2026',
        'summary': 'Key integration shortcuts and solved previous year questions PDF notes.',
      },
    ];
  }

  static Future addReport(Map report) async {
    if (!ApiService.useMockData) {
      return await ApiService.post('${ApiEndpoints.baseUrl}/user/reports/upload', report);
    }

    final prefs = await SharedPreferences.getInstance();
    final current = await fetchReports();
    current.insert(0, report);
    final encoded = current.map((e) => jsonEncode(e)).toList();
    await prefs.setStringList('user_reports', encoded);
    return report;
  }

  static Future fetchNotifications() async {
    if (!ApiService.useMockData) {
      final res = await ApiService.get('${ApiEndpoints.baseUrl}/user/notifications');
      return res['data'] ?? [];
    }

    return [
      {
        'id': 'not_1',
        'title': 'Appointment Confirmed',
        'body': 'Your consultation with Dr. Priya Sharma is confirmed. Join 5 mins early.',
        'time': '10 mins ago',
        'type': 'booking',
        'is_read': false,
      },
      {
        'id': 'not_2',
        'title': 'Wallet Credited',
        'body': 'Welcome bonus of 1,250 Tokens is active in your ConnectCare Wallet.',
        'time': '2 hours ago',
        'type': 'wallet',
        'is_read': false,
      },
      {
        'id': 'not_3',
        'title': 'New Prescription Added',
        'body': 'Dr. Priya Sharma uploaded your digital prescription in My Reports.',
        'time': 'Yesterday',
        'type': 'report',
        'is_read': true,
      },
    ];
  }
}