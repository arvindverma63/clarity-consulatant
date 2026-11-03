import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_config.dart';
import 'api_exception.dart';
import 'token_store.dart';

class ApiClient {
  ApiClient({
    required TokenStore tokenStore,
    http.Client? httpClient,
    String baseUrl = ApiConfig.baseUrl,
  })  : _tokenStore = tokenStore,
        _httpClient = httpClient ?? http.Client(),
        _baseUrl = baseUrl;

  final TokenStore _tokenStore;
  final http.Client _httpClient;
  final String _baseUrl;
  Future<String?> get token => _tokenStore.read();
  Future<void> saveToken(String token) => _tokenStore.write(token);
  Future<void> clearToken() => _tokenStore.clear();

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = _baseUrl.endsWith('/') ? _baseUrl : '$_baseUrl/';
    final normalized = path.startsWith('/') ? path.substring(1) : path;
    return Uri.parse(base).resolve(normalized).replace(queryParameters: query);
  }

  Future<Map<String, dynamic>> get(String path,
      {Map<String, String>? query, bool authenticated = true}) async {
    final response = await _httpClient.get(
      _uri(path, query),
      headers: await _headers(authenticated),
    );
    return _decodeResponse(response);
  }

  Future<Map<String, dynamic>> post(String path,
      {required Map<String, dynamic> body,
      bool authenticated = true}) async {
    final response = await _httpClient.post(
      _uri(path),
      headers: await _headers(authenticated),
      body: jsonEncode(body),
    );
    return _decodeResponse(response);
  }

  Future<Map<String, String>> _headers(bool authenticated) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    if (authenticated) {
      final value = await _tokenStore.read();
      if (value != null && value.isNotEmpty) {
        headers['Authorization'] = 'Bearer $value';
      }
    }
    return headers;
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    Map<String, dynamic> payload;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException();
      }
      payload = decoded;
    } on FormatException {
      throw ApiException(
        'The server returned an invalid response. Please try again later.',
        response.statusCode,
      );
    }
    final ok = response.statusCode >= 200 &&
        response.statusCode < 300 &&
        payload['success'] != false;
    if (!ok) {
      throw ApiException(
        payload['message']?.toString() ??
            'Request failed (${response.statusCode}).',
        response.statusCode,
      );
    }
    return payload;
  }
}
