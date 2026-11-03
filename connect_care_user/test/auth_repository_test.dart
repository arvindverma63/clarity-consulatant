import 'dart:convert';

import 'package:connect_care_user/core/network/api_client.dart';
import 'package:connect_care_user/core/network/api_exception.dart';
import 'package:connect_care_user/core/network/token_store.dart';
import 'package:connect_care_user/data/repositories/auth_repository.dart';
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
  _FakeClient(this.payload, {this.statusCode = 200});

  final Map<String, dynamic> payload;
  final int statusCode;
  Uri? lastUri;
  String? lastMethod;
  Map<String, String>? lastHeaders;
  String? lastBody;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    lastUri = request.url;
    lastMethod = request.method;
    lastHeaders = request.headers;
    lastBody = await request.finalize().bytesToString();
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode(jsonEncode(payload))),
      statusCode,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}

void main() {
  group('AuthRepository', () {
    test('logs in as a client and stores the JWT securely', () async {
      final store = _MemoryTokenStore();
      final client = _FakeClient({
        'success': true,
        'data': {
          'token': 'jwt-client-token',
          'user': {
            'id': 7,
            'name': 'Asha Verma',
            'email': 'asha@example.com',
            'role': 'client',
          },
        },
      });
      final repository = AuthRepository(
        ApiClient(
          tokenStore: store,
          httpClient: client,
          baseUrl: 'https://example.test/backend/',
        ),
      );

      final user = await repository.login(
        email: 'asha@example.com',
        password: 'secret123',
      );

      final body = jsonDecode(client.lastBody!) as Map<String, dynamic>;
      expect(client.lastMethod, 'POST');
      expect(client.lastUri?.path, '/backend/api/auth/login.php');
      expect(body['expected_role'], 'client');
      expect(body['email'], 'asha@example.com');
      expect(user.id, 7);
      expect(user.role, 'client');
      expect(store.value, 'jwt-client-token');
    });

    test('registers a client with required generated avatar and stores JWT',
        () async {
      final store = _MemoryTokenStore();
      final client = _FakeClient({
        'success': true,
        'data': {
          'token': 'new-client-token',
          'user': {
            'id': 8,
            'name': 'Ravi Kumar',
            'email': 'ravi@example.com',
            'role': 'client',
          },
        },
      });
      final repository = AuthRepository(
        ApiClient(
          tokenStore: store,
          httpClient: client,
          baseUrl: 'https://example.test/backend/',
        ),
      );

      final user = await repository.register(
        name: 'Ravi Kumar',
        email: 'ravi@example.com',
        password: 'secret123',
      );

      final body = jsonDecode(client.lastBody!) as Map<String, dynamic>;
      expect(client.lastUri?.path, '/backend/api/auth/register.php');
      expect(body['role'], 'client');
      expect(body['avatar'], startsWith('https://ui-avatars.com/api/'));
      expect(user.name, 'Ravi Kumar');
      expect(store.value, 'new-client-token');
    });

    test('restores the current user using the stored Bearer token', () async {
      final store = _MemoryTokenStore()..value = 'saved-jwt';
      final client = _FakeClient({
        'success': true,
        'data': {
          'user': {
            'id': 9,
            'name': 'Meera Singh',
            'email': 'meera@example.com',
            'role': 'client',
          },
        },
      });
      final repository = AuthRepository(
        ApiClient(
          tokenStore: store,
          httpClient: client,
          baseUrl: 'https://example.test/backend/',
        ),
      );

      final user = await repository.restoreSession();

      expect(client.lastMethod, 'GET');
      expect(client.lastUri?.path, '/backend/api/auth/me.php');
      expect(client.lastHeaders?['Authorization'], 'Bearer saved-jwt');
      expect(user?.email, 'meera@example.com');
      expect(store.value, 'saved-jwt');
    });

    test('clears an expired JWT when the profile endpoint returns 401',
        () async {
      final store = _MemoryTokenStore()..value = 'expired-jwt';
      final client = _FakeClient(
        {'success': false, 'message': 'Invalid token'},
        statusCode: 401,
      );
      final repository = AuthRepository(
        ApiClient(
          tokenStore: store,
          httpClient: client,
          baseUrl: 'https://example.test/backend/',
        ),
      );

      expect(await repository.restoreSession(), isNull);
      expect(store.value, isNull);
    });

    test('returns null when no saved JWT exists without making a request',
        () async {
      final store = _MemoryTokenStore();
      final client = _FakeClient({'success': true, 'data': {}});
      final repository = AuthRepository(
        ApiClient(
          tokenStore: store,
          httpClient: client,
          baseUrl: 'https://example.test/backend/',
        ),
      );

      expect(await repository.restoreSession(), isNull);
      expect(client.lastUri, isNull);
    });
  });

  test('ApiClient exposes backend error messages with status codes', () async {
    final store = _MemoryTokenStore();
    final client = _FakeClient(
      {'success': false, 'message': 'Invalid email or password.'},
      statusCode: 401,
    );
    final api = ApiClient(
      tokenStore: store,
      httpClient: client,
      baseUrl: 'https://example.test/backend/',
    );

    expect(
      () => api.post(
        'api/auth/login.php',
        body: {'email': 'bad@example.com', 'password': 'wrong'},
        authenticated: false,
      ),
      throwsA(
        isA<ApiException>()
            .having((error) => error.statusCode, 'statusCode', 401)
            .having((error) => error.message, 'message',
                'Invalid email or password.'),
      ),
    );
  });
}
