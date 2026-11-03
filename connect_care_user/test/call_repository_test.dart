import 'dart:convert';

import 'package:connect_care_user/core/network/api_client.dart';
import 'package:connect_care_user/core/network/token_store.dart';
import 'package:connect_care_user/data/repositories/call_repository.dart';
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
  _FakeClient(this.responses);

  final List<Map<String, dynamic>> responses;
  final requests = <http.Request>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = await request.finalize().bytesToString();
    requests.add(http.Request(request.method, request.url)
      ..headers.addAll(request.headers)
      ..body = body);
    final payload = responses.removeAt(0);
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode(jsonEncode(payload))),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}

void main() {
  test('initiates a video call with receiver ID and returns room details',
      () async {
    final client = _FakeClient([
      {
        'success': true,
        'data': {
          'session_id': 12,
          'room_id': 'room_123',
          'caller_id': 4,
          'receiver_id': 9,
          'call_type': 'video',
          'status': 'ringing',
          'receiver': {'id': 9, 'name': 'Dr Asha', 'avatar': 'avatar.png'},
        },
      },
    ]);
    final repository = CallRepository(ApiClient(
      tokenStore: _MemoryTokenStore()..value = 'jwt',
      httpClient: client,
      baseUrl: 'https://example.test/backend/',
    ));

    final call = await repository.initiate(receiverId: 9, callType: 'video');

    expect(client.requests.single.url.path, '/backend/api/calls/initiate.php');
    expect(client.requests.single.headers['Authorization'], 'Bearer jwt');
    expect(jsonDecode(client.requests.single.body), {
      'receiver_id': 9,
      'call_type': 'video',
    });
    expect(call.roomId, 'room_123');
    expect(call.peerName, 'Dr Asha');
  });

  test('finds an incoming call and maps the caller details', () async {
    final client = _FakeClient([
      {
        'success': true,
        'data': {
          'has_incoming': true,
          'call': {
            'id': 14,
            'room_id': 'room_incoming',
            'caller_id': 9,
            'receiver_id': 4,
            'call_type': 'audio',
            'status': 'ringing',
            'caller_name': 'Dr Asha',
            'caller_avatar': 'caller.png',
          },
        },
      },
    ]);
    final repository = CallRepository(ApiClient(
      tokenStore: _MemoryTokenStore()..value = 'jwt',
      httpClient: client,
      baseUrl: 'https://example.test/backend/',
    ));

    final incoming = await repository.getIncomingCall();

    expect(client.requests.single.url.queryParameters, {'check_incoming': '1'});
    expect(client.requests.single.headers['Authorization'], 'Bearer jwt');
    expect(incoming?.roomId, 'room_incoming');
    expect(incoming?.peerName, 'Dr Asha');
    expect(incoming?.peerAvatar, 'caller.png');
  });

  test('returns null when there is no incoming call', () async {
    final client = _FakeClient([
      {
        'success': true,
        'data': {'has_incoming': false, 'call': null},
      },
    ]);
    final repository = CallRepository(ApiClient(
      tokenStore: _MemoryTokenStore(),
      httpClient: client,
      baseUrl: 'https://example.test/backend/',
    ));

    expect(await repository.getIncomingCall(), isNull);
  });

  test('responds to an incoming call and reads the new status', () async {
    final client = _FakeClient([
      {'success': true, 'data': {'room_id': 'room_123', 'status': 'accepted'}},
    ]);
    final repository = CallRepository(ApiClient(
      tokenStore: _MemoryTokenStore(),
      httpClient: client,
      baseUrl: 'https://example.test/backend/',
    ));

    expect(await repository.respond(roomId: 'room_123', accept: true), 'accepted');
    expect(jsonDecode(client.requests.single.body), {
      'room_id': 'room_123',
      'action': 'accept',
    });
  });

  test('polls and maps unconsumed WebRTC signals', () async {
    final client = _FakeClient([
      {
        'success': true,
        'data': {
          'signals': [
            {
              'id': 2,
              'sender_id': 9,
              'receiver_id': 4,
              'type': 'offer',
              'payload': {'sdp': 'offer-sdp', 'type': 'offer'},
            },
          ],
        },
      },
    ]);
    final repository = CallRepository(ApiClient(
      tokenStore: _MemoryTokenStore(),
      httpClient: client,
      baseUrl: 'https://example.test/backend/',
    ));

    final signals = await repository.getSignals('room_123');

    expect(client.requests.single.url.queryParameters['room_id'], 'room_123');
    expect(signals.single.type, 'offer');
    expect(signals.single.payload['sdp'], 'offer-sdp');
  });

  test('rejects invalid receiver IDs before making a request', () async {
    final client = _FakeClient([]);
    final repository = CallRepository(ApiClient(
      tokenStore: _MemoryTokenStore(),
      httpClient: client,
      baseUrl: 'https://example.test/backend/',
    ));

    expect(
      () => repository.initiate(receiverId: 0, callType: 'audio'),
      throwsArgumentError,
    );
    expect(client.requests, isEmpty);
  });
}
