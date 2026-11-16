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

        // Recent statuses from other consultants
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

  /// Create a new 24-hour status
  Future<({bool success, String? error, StatusItem? status})> createStatus({
    String? imageBase64,
    String? caption,
    String? bgColor,
    String? fontStyle,
  }) async {
    try {
      final body = <String, dynamic>{
        if (imageBase64 != null && imageBase64.isNotEmpty) 'image_base64': imageBase64,
        if (caption != null && caption.isNotEmpty) 'caption': caption,
        if (bgColor != null && bgColor.isNotEmpty) 'bg_color': bgColor,
        if (fontStyle != null && fontStyle.isNotEmpty) 'font_style': fontStyle,
      };

      final res = await http
          .post(_uri('create.php'), headers: _headers, body: jsonEncode(body))
          .timeout(const Duration(seconds: 40));
      final json = _decode(res);

      if (json['success'] == true && json['data'] is Map) {
        final statusMap = json['data']['status'] as Map<String, dynamic>?;
        final item = statusMap != null ? StatusItem.fromJson(statusMap) : null;
        await loadStatuses();
        return (success: true, error: null, status: item);
      }
      return (success: false, error: json['message'] as String? ?? 'Failed to upload status', status: null);
    } catch (e) {
      debugPrint('StatusService.createStatus error: $e');
      return (success: false, error: 'Network error. Please try again.', status: null);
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

  /// Delete a status (before 24h expiration)
  Future<bool> deleteStatus(int statusId) async {
    try {
      final res = await http
          .post(_uri('delete.php'), headers: _headers, body: jsonEncode({'status_id': statusId}))
          .timeout(const Duration(seconds: 15));
      final json = _decode(res);
      if (json['success'] == true) {
        await loadStatuses();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('StatusService.deleteStatus error: $e');
      return false;
    }
  }

  /// Get viewers for a consultant's own status
  Future<List<StatusViewer>> getStatusViewers(int statusId) async {
    try {
      final res = await http
          .get(_uri('views.php', {'status_id': statusId.toString()}), headers: _headers)
          .timeout(const Duration(seconds: 15));
      final json = _decode(res);

      if (json['success'] == true && json['data'] is Map) {
        final list = json['data']['viewers'] as List? ?? [];
        return list.map((v) => StatusViewer.fromJson(v as Map<String, dynamic>)).toList();
      }
      return [];
    } catch (e) {
      debugPrint('StatusService.getStatusViewers error: $e');
      return [];
    }
  }
}
