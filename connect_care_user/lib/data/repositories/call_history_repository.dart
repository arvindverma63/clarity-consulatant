import '../../core/network/api_client.dart';
import '../models/call_history_item.dart';

class CallHistoryRepository {
  CallHistoryRepository(this._apiClient);

  final ApiClient _apiClient;

  Future<List<CallHistoryItem>> getHistory() async {
    final response = await _apiClient.get('api/calls/history.php');
    final data = response['data'];
    final calls = data is Map<String, dynamic> ? data['calls'] : null;
    if (calls is! List) {
      throw const FormatException('Call history is missing from the API response.');
    }
    return calls
        .whereType<Map<String, dynamic>>()
        .map(CallHistoryItem.fromJson)
        .toList();
  }
}
