import '../../core/network/api_client.dart';
import '../models/call_session.dart';

class CallRepository {
  CallRepository(this._apiClient);

  final ApiClient _apiClient;

  Map<String, dynamic> _data(Map<String, dynamic> response) {
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Call API response is missing its data object.');
    }
    return data;
  }

  Future<CallSession> initiate({
    required int receiverId,
    required String callType,
  }) async {
    if (receiverId <= 0) {
      throw ArgumentError.value(receiverId, 'receiverId', 'Must be positive.');
    }
    if (!['audio', 'video'].contains(callType)) {
      throw ArgumentError.value(callType, 'callType', 'Must be audio or video.');
    }
    final data = _data(await _apiClient.post(
      'api/calls/initiate.php',
      body: {'receiver_id': receiverId, 'call_type': callType},
    ));
    final session = CallSession.fromJson(data);
    if (session.roomId.isEmpty || session.receiverId <= 0) {
      throw const FormatException('Call initiation response is incomplete.');
    }
    return session;
  }

  /// Returns the newest pending incoming call for the authenticated user.
  /// The PHP endpoint only exposes calls created in the last 45 seconds.
  Future<CallSession?> getIncomingCall() async {
    final data = _data(await _apiClient.get(
      'api/calls/status.php',
      query: {'check_incoming': '1'},
    ));
    if (data['has_incoming'] != true) return null;
    final call = data['call'];
    if (call is! Map<String, dynamic>) {
      throw const FormatException('Incoming call response is missing call details.');
    }
    final session = CallSession.fromJson(call);
    if (session.roomId.isEmpty || session.callerId <= 0) {
      throw const FormatException('Incoming call details are incomplete.');
    }
    return session;
  }

  Future<String> respond({
    required String roomId,
    required bool accept,
  }) async {
    final data = _data(await _apiClient.post(
      'api/calls/respond.php',
      body: {'room_id': roomId, 'action': accept ? 'accept' : 'reject'},
    ));
    return data['status']?.toString() ?? 'unknown';
  }

  Future<Map<String, dynamic>> getStatus(String roomId) async {
    final data = _data(await _apiClient.get(
      'api/calls/status.php',
      query: {'room_id': roomId},
    ));
    final call = data['call'];
    if (call is! Map<String, dynamic>) {
      throw const FormatException('Call status response is missing call details.');
    }
    return call;
  }

  Future<List<CallSignal>> getSignals(String roomId) async {
    final data = _data(await _apiClient.get(
      'api/calls/signal.php',
      query: {'room_id': roomId},
    ));
    final signals = data['signals'];
    if (signals is! List) {
      throw const FormatException('Call signals are missing from the API response.');
    }
    return signals
        .whereType<Map<String, dynamic>>()
        .map(CallSignal.fromJson)
        .toList();
  }

  Future<void> sendSignal({
    required String roomId,
    required int receiverId,
    required String type,
    required Map<String, dynamic> payload,
  }) async {
    if (roomId.trim().isEmpty || receiverId <= 0) {
      throw ArgumentError('A valid roomId and receiverId are required.');
    }
    if (!['offer', 'answer', 'candidate', 'hangup'].contains(type)) {
      throw ArgumentError.value(type, 'type', 'Unsupported signal type.');
    }
    await _apiClient.post(
      'api/calls/signal.php',
      body: {
        'room_id': roomId,
        'receiver_id': receiverId,
        'type': type,
        'payload': payload,
      },
    );
  }

  Future<Map<String, dynamic>> end(String roomId) async {
    final data = _data(await _apiClient.post(
      'api/calls/end.php',
      body: {'room_id': roomId},
    ));
    return data;
  }
}
