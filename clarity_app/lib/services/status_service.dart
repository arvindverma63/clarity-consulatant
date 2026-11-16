import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../constants.dart';
import '../models/status_model.dart';
import 'api_service.dart';

class StatusService {
  static final StatusService _instance = StatusService._internal();
  factory StatusService() => _instance;
  StatusService._internal();

  final ValueNotifier<List<StatusItem>> myStatuses = ValueNotifier<List<StatusItem>>([]);
  final ValueNotifier<List<ConsultantStatusGroup>> recentStatuses = ValueNotifier<List<ConsultantStatusGroup>>([]);
  final ValueNotifier<int> unseenCount = ValueNotifier<int>(0);
  final ValueNotifier<bool> isLoading = ValueNotifier<bool>(false);

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (ApiService().token != null) 'Authorization': 'Bearer ${ApiService().token}',
      };

  Uri _uri(String endpoint, [Map<String, String>? query]) {
    final base = AppConstants.apiBaseUrl.replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$base/api/statuses/$endpoint').replace(queryParameters: query);
  }

  Map<String, dynamic> _decode(http.Response r) {
    try {
      final data = jsonDecode(r.body);
      if (data is Map<String, dynamic>) return data;
    } catch (_) {}
    return {'success': false, 'message': 'Unexpected server response (HTTP ${r.statusCode}).'};
  }

  /// Load all active statuses (within 24 hours)
  Future<bool> loadStatuses() async {
    isLoading.value = true;
    try {
      final res = await http.get(_uri('index.php'), headers: _headers).timeout(const Duration(seconds: 20));
      final json = _decode(res);

      if (json['success'] == true && json['data'] is Map) {
        final data = json['data'] as Map<String, dynamic>;

        // My statuses
        final myList = (data['my_statuses'] as List? ?? [])
            .map((s) => StatusItem.fromJson(s as Map<String, dynamic>))
            .toList();
        myStatuses.value = myList;

        // Recent statuses from consultants
        final recentList = (data['recent_statuses'] as List? ?? [])
            .map((g) => ConsultantStatusGroup.fromJson(g as Map<String, dynamic>))
            .toList();
        recentStatuses.value = recentList;

        // Unseen count
        int unseen = 0;
        for (final group in recentList) {
          if (group.hasUnseen) unseen++;
        }
        unseenCount.value = unseen;

        return true;
      }
      return false;
    } catch (e) {
      debugPrint('StatusService.loadStatuses error: $e');
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Mark a status as viewed
  Future<bool> markViewed(int statusId) async {
    try {
      final res = await http
          .post(_uri('view.php'), headers: _headers, body: jsonEncode({'status_id': statusId}))
          .timeout(const Duration(seconds: 15));
      final json = _decode(res);
      return json['success'] == true;
    } catch (e) {
      debugPrint('StatusService.markViewed error: $e');
      return false;
    }
  }
}

