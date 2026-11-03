import 'dart:convert';

import 'package:connect_care_user/core/network/api_client.dart';
import 'package:connect_care_user/core/network/token_store.dart';
import 'package:connect_care_user/data/repositories/call_history_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _MemoryTokenStore implements TokenStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String token) async => value = token;

  @override
  Future<void> clear() async => value = null;
}

class _FakeClient extends http.BaseClient {
  _FakeClient(this.payload);

  final Map<String, dynamic> payload;
  Uri? lastUri;
  Map<String, String>? lastHeaders;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    lastUri = request.url;
    lastHeaders = request.headers;
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode(jsonEncode(payload))),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}

void main() {
  test('loads authenticated call history and maps peer details', () async {
    final tokenStore = _MemoryTokenStore()..value = 'client-jwt';
    final client = _FakeClient({
      'success': true,
      'data': {
        'calls': [
          {
            'id': 42,
            'room_id': 'room-42',
            'call_type': 'video',
            'status': 'ended',
            'peer_name': 'Dr. Asha Verma',
            'peer_title': 'General Physician',
            'duration_seconds': 185,
            'total_cost': 154.25,
            'created_at': '2026-10-31T10:30:00Z',
          },
        ],
      },
    });
    final repository = CallHistoryRepository(
      ApiClient(
        tokenStore: tokenStore,
        httpClient: client,
        baseUrl: 'https://example.test/backend/',
      ),
    );

    final history = await repository.getHistory();

    expect(client.lastUri?.path, '/backend/api/calls/history.php');
    expect(client.lastHeaders?['Authorization'], 'Bearer client-jwt');
    expect(history, hasLength(1));
    expect(history.single.id, 42);
    expect(history.single.peerName, 'Dr. Asha Verma');
    expect(history.single.durationSeconds, 185);
    expect(history.single.totalCost, 154.25);
    expect(history.single.status, 'ended');
  });

  test('returns an empty list when there is no call history', () async {
    final client = _FakeClient({
      'success': true,
      'data': {'calls': []},
    });
    final repository = CallHistoryRepository(
      ApiClient(
        tokenStore: _MemoryTokenStore(),
        httpClient: client,
        baseUrl: 'https://example.test/backend/',
      ),
    );

    expect(await repository.getHistory(), isEmpty);
  });
}
