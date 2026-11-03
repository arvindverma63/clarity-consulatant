import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_config.dart';
import 'api_exception.dart';
import 'token_store.dart';

class ApiClient {
  ApiClient({
    required this.tokenStore,
    http.Client? httpClient,
    this.baseUrl = ApiConfig.baseUrl,
  }) : _httpClient = httpClient ?? http.Client();

  final TokenStore tokenStore;
  final http.Client _httpClient;
  final String baseUrl;

  Future<String?> get token => tokenStore.read();
  Future<void> saveToken(String token) => tokenStore.write(token);
  Future<void> clearToken() => tokenStore.clear();

  Uri _uri(String path, [Map<String, String>? query]) {
    final normalizedBase = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    final normalizedPath = path.startsWith('/') ? path.substring(1) : path;
    return Uri.parse(normalizedBase)
        .resolve(normalizedPath)
        .replace(queryParameters: query);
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
      final accessToken = await tokenStore.read();
      if (accessToken != null && accessToken.isNotEmpty) {
        headers['Authorization'] = 'Bearer $accessToken';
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
    final successful = response.statusCode >= 200 &&
        response.statusCode < 300 &&
        payload['success'] != false;
    if (!successful) {
      throw ApiException(
        payload['message']?.toString() ??
            'Request failed (${response.statusCode}).',
        response.statusCode,
      );
    }
    return payload;
  }
}
