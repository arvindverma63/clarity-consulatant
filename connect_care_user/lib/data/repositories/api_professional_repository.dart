import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/professional.dart';
import 'professional_repository.dart';

/// Adapter for the existing PHP consultant endpoints.
///
/// The PHP API currently returns the complete consultant list (without
/// server-side pagination), so pagination is applied locally in this adapter.
class ApiProfessionalRepository implements ProfessionalRepository {
  final String baseUrl;
  final http.Client client;

  ApiProfessionalRepository({
    required this.baseUrl,
    required this.client,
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

  Professional _toProfessional(Map<String, dynamic> json) {
    final rawReviews = json['reviews'];
    return Professional(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Professional',
      category: json['category']?.toString() ?? 'Other',
      speciality: json['title']?.toString() ??
          json['category']?.toString() ??
          'Professional',
      experienceYears: 0,
      rating: (json['rating'] as num?)?.toDouble(),
      bio: json['bio']?.toString(),
      qualifications: const [],
      languages: const [],
      consultationModes: const ['Online'],
      isVerified: false,
      // Online presence is not the same as appointment availability.
      // Keep availability false until the backend exposes a booking status.
      isAvailable: false,
      reviews: rawReviews is List
          ? rawReviews
              .whereType<Map<String, dynamic>>()
              .map(ProfessionalReview.fromJson)
              .toList()
          : const [],
    );
  }

  bool _matchesCategory(Professional professional, String? selected) {
    if (selected == null || selected == 'All') return true;

    String normalize(String value) {
      final normalized = value.trim().toLowerCase();
      return normalized.endsWith('s')
          ? normalized.substring(0, normalized.length - 1)
          : normalized;
    }

    return normalize(professional.category) == normalize(selected) ||
        normalize(professional.speciality) == normalize(selected);
  }

  @override
  Future<ProfessionalPage> getProfessionals({
    String? category,
    String? searchQuery,
    required int page,
    required int pageSize,
  }) async {
    final queryParameters = <String, String>{};
    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      queryParameters['search'] = searchQuery.trim();
    }

    final uri = _buildUri(
      'api/consultants/index.php',
      queryParameters: queryParameters.isEmpty ? null : queryParameters,
    );

    try {
      final response = await client.get(uri);
      if (response.statusCode != 200) {
        throw Exception(
          'Unable to load professionals. Status: ${response.statusCode}',
        );
      }

      final json = _decodeObject(response.body);
      final data = json['data'];
      final rawConsultants =
          data is Map<String, dynamic> ? data['consultants'] : null;

      if (json['success'] != true || rawConsultants is! List) {
        throw FormatException(
          json['message']?.toString() ??
              'Consultant list is missing from API response.',
        );
      }

      final professionals = rawConsultants
          .whereType<Map<String, dynamic>>()
          .map(_toProfessional)
          .where((item) => _matchesCategory(item, category))
          .toList();

      final safePage = page < 1 ? 1 : page;
      final safePageSize = pageSize < 1 ? 10 : pageSize;
      final start = (safePage - 1) * safePageSize;
      final end = (start + safePageSize).clamp(0, professionals.length).toInt();
      final results = start >= professionals.length
          ? <Professional>[]
          : professionals.sublist(start, end);

      return ProfessionalPage(
        professionals: results,
        currentPage: safePage,
        pageSize: safePageSize,
        hasMore: end < professionals.length,
      );
    } on FormatException {
      rethrow;
    } catch (error) {
      throw Exception('Professional API request failed: $error');
    }
  }

  @override
  Future<Professional?> getProfessionalById(String id) async {
    final uri = _buildUri(
      'api/consultants/detail.php',
      queryParameters: {'id': id},
    );

    try {
      final response = await client.get(uri);
      if (response.statusCode == 404) return null;
      if (response.statusCode != 200) {
        throw Exception(
          'Unable to load professional. Status: ${response.statusCode}',
        );
      }

      final json = _decodeObject(response.body);
      final data = json['data'];
      final consultant =
          data is Map<String, dynamic> ? data['consultant'] : null;

      if (json['success'] != true || consultant is! Map<String, dynamic>) {
        if (json['success'] == false &&
            json['message']?.toString().toLowerCase().contains('not found') ==
                true) {
          return null;
        }
        throw FormatException(
          json['message']?.toString() ??
              'Invalid professional details response.',
        );
      }

      return _toProfessional(consultant);
    } on FormatException {
      rethrow;
    } catch (error) {
      throw Exception('Professional details request failed: $error');
    }
  }
}
