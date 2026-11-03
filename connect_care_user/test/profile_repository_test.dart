import 'dart:convert';

import 'package:connect_care_user/core/network/api_client.dart';
import 'package:connect_care_user/core/network/token_store.dart';
import 'package:connect_care_user/data/repositories/profile_repository.dart';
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

class _ProfileClient extends http.BaseClient {
  _ProfileClient(this.payload);

  final Map<String, dynamic> payload;
  Uri? lastUri;
  String? lastMethod;
  String? lastBody;
  Map<String, String>? lastHeaders;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    lastUri = request.url;
    lastMethod = request.method;
    lastBody = await request.finalize().bytesToString();
    lastHeaders = request.headers;
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode(jsonEncode(payload))),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}

Map<String, dynamic> _profileResponse({
  String name = 'Asha Verma',
}) =>
    {
      'success': true,
      'data': {
        'user': {
          'id': 42,
          'name': name,
          'email': 'asha@example.com',
          'role': 'client',
          'avatar': 'https://example.test/avatar.jpg',
        },
        // Server-computed stats are intentionally not used by the profile UI.
        'stats': {'total_calls': 999, 'wallet_balance': 999999},
      },
    };

void main() {
  test('loads the authenticated profile and parses server user fields', () async {
    final store = _MemoryTokenStore()..value = 'profile-jwt';
    final client = _ProfileClient(_profileResponse());
    final repository = ProfileRepository(
      ApiClient(
        tokenStore: store,
        httpClient: client,
        baseUrl: 'https://example.test/backend/',
      ),
    );

    final profile = await repository.getProfile();

    expect(client.lastMethod, 'GET');
    expect(client.lastUri?.path, '/backend/api/users/profile.php');
    expect(client.lastHeaders?['Authorization'], 'Bearer profile-jwt');
    expect(profile.id, 42);
    expect(profile.name, 'Asha Verma');
    expect(profile.email, 'asha@example.com');
    expect(profile.role, 'client');
    expect(profile.avatar, 'https://example.test/avatar.jpg');
  });

  test('updates only the authenticated user name', () async {
    final client = _ProfileClient(_profileResponse(name: 'Asha Sharma'));
    final repository = ProfileRepository(
      ApiClient(
        tokenStore: _MemoryTokenStore()..value = 'profile-jwt',
        httpClient: client,
        baseUrl: 'https://example.test/backend/',
      ),
    );

    final profile = await repository.updateName('  Asha Sharma  ');
    final body = jsonDecode(client.lastBody!) as Map<String, dynamic>;

    expect(client.lastMethod, 'POST');
    expect(client.lastUri?.path, '/backend/api/users/profile.php');
    expect(client.lastHeaders?['Authorization'], 'Bearer profile-jwt');
    expect(body, {'name': 'Asha Sharma'});
    expect(profile.name, 'Asha Sharma');
  });

  test('rejects an empty name before making a request', () async {
    final client = _ProfileClient(_profileResponse());
    final repository = ProfileRepository(
      ApiClient(
        tokenStore: _MemoryTokenStore()..value = 'profile-jwt',
        httpClient: client,
        baseUrl: 'https://example.test/backend/',
      ),
    );

    expect(repository.updateName('  '), throwsArgumentError);
    expect(client.lastUri, isNull);
  });

  test('rejects a successful response that does not contain a user', () async {
    final repository = ProfileRepository(
      ApiClient(
        tokenStore: _MemoryTokenStore()..value = 'profile-jwt',
        httpClient: _ProfileClient({'success': true, 'data': {'stats': {}}}),
        baseUrl: 'https://example.test/backend/',
      ),
    );

    expect(repository.getProfile(), throwsA(isA<FormatException>()));
  });
}
