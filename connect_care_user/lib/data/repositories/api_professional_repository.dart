import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/professional.dart';
import 'professional_repository.dart';

class ApiProfessionalRepository implements ProfessionalRepository {
  final String baseUrl;
  final http.Client client;
  final String professionalsPath;

  ApiProfessionalRepository({
    required this.baseUrl,
    required this.client,
    this.professionalsPath = '/professionals',
  });

  Uri _buildUri(String path, {Map<String, String>? queryParameters}) {
    final normalizedBase = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';

    final normalizedPath = path.startsWith('/') ? path.substring(1) : path;

    return Uri.parse(normalizedBase)
        .resolve(normalizedPath)
        .replace(queryParameters: queryParameters);
  }

  Map<String, dynamic> _decodeObject(String body) {
    final decoded = jsonDecode(body);

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid API response format.');
    }

    return decoded;
  }

  @override
  Future<ProfessionalPage> getProfessionals({
    String? category,
    String? searchQuery,
    required int page,
    required int pageSize,
  }) async {
    final queryParameters = <String, String>{
      'page': page.toString(),
      'pageSize': pageSize.toString(),
    };

    if (category != null && category != 'All') {
      queryParameters['category'] = category;
    }

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      queryParameters['search'] = searchQuery.trim();
    }

    final uri = _buildUri(professionalsPath, queryParameters: queryParameters);

    try {
      final response = await client.get(uri);

      if (response.statusCode != 200) {
        throw Exception(
          'Unable to load professionals. '
          'Status: ${response.statusCode}',
        );
      }

      final json = _decodeObject(response.body);
      final data = json['data'];

      if (data is! List) {
        throw const FormatException(
          'Professional list is missing from API response.',
        );
      }

      final professionals = data.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Invalid professional item.');
        }

        return Professional.fromJson(item);
      }).toList();

      final meta = json['meta'] is Map<String, dynamic>
          ? json['meta'] as Map<String, dynamic>
          : <String, dynamic>{};

      return ProfessionalPage(
        professionals: professionals,
        currentPage: (meta['page'] as num?)?.toInt() ?? page,
        pageSize: (meta['pageSize'] as num?)?.toInt() ?? pageSize,
        hasMore: meta['hasMore'] == true,
      );
    } on FormatException {
      rethrow;
    } catch (error) {
      throw Exception('Professional API request failed: $error');
    }
  }

  @override
  Future<Professional?> getProfessionalById(String id) async {
    final uri = _buildUri('$professionalsPath/${Uri.encodeComponent(id)}');

    try {
      final response = await client.get(uri);

      if (response.statusCode == 404) {
        return null;
      }

      if (response.statusCode != 200) {
        throw Exception(
          'Unable to load professional. '
          'Status: ${response.statusCode}',
        );
      }

      final json = _decodeObject(response.body);
      final data = json['data'] ?? json;

      if (data is! Map<String, dynamic>) {
        throw const FormatException('Invalid professional details response.');
      }

      return Professional.fromJson(data);
    } on FormatException {
      rethrow;
    } catch (error) {
      throw Exception('Professional details request failed: $error');
    }
  }
}
