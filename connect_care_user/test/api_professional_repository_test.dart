import 'dart:convert';

import 'package:connect_care_user/data/repositories/api_professional_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _FakeClient extends http.BaseClient {
  _FakeClient(this.body, {this.statusCode = 200});

  final String body;
  final int statusCode;
  Uri? lastUri;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    lastUri = request.url;
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode(body)),
      statusCode,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}

void main() {
  group('ApiProfessionalRepository', () {
    test('loads and locally paginates the PHP consultant response', () async {
      final client = _FakeClient(jsonEncode({
        'success': true,
        'message': 'Consultants retrieved',
        'data': {
          'count': 2,
          'consultants': [
            {
              'id': 11,
              'name': 'Asha Verma',
              'title': 'General Physician',
              'category': 'Doctors',
              'bio': 'Profile one',
              'rating': 4.8,
              'is_online': 1,
            },
            {
              'id': 12,
              'name': 'Ravi Kumar',
              'title': 'Career Guide',
              'category': 'Counsellors',
              'bio': 'Profile two',
              'rating': 4.6,
              'is_online': 0,
            },
          ],
        },
      }));
      final repository = ApiProfessionalRepository(
        baseUrl: 'https://example.test/backend/',
        client: client,
      );

      final page = await repository.getProfessionals(
        page: 2,
        pageSize: 1,
      );

      expect(client.lastUri?.path, '/backend/api/consultants/index.php');
      expect(page.professionals, hasLength(1));
      expect(page.professionals.single.id, '12');
      expect(page.professionals.single.name, 'Ravi Kumar');
      expect(page.professionals.single.isAvailable, isFalse);
      expect(page.currentPage, 2);
      expect(page.hasMore, isFalse);
    });

    test('sends search text to the PHP consultant endpoint', () async {
      final client = _FakeClient(jsonEncode({
        'success': true,
        'data': {'count': 0, 'consultants': []},
      }));
      final repository = ApiProfessionalRepository(
        baseUrl: 'https://example.test/backend',
        client: client,
      );

      await repository.getProfessionals(
        searchQuery: 'Asha',
        page: 1,
        pageSize: 10,
      );

      expect(client.lastUri?.queryParameters['search'], 'Asha');
    });

    test('loads consultant details and parses returned client reviews',
        () async {
      final client = _FakeClient(jsonEncode({
        'success': true,
        'message': 'Consultant details retrieved',
        'data': {
          'consultant': {
            'id': 21,
            'name': 'Meera Singh',
            'title': 'Counsellor',
            'category': 'Counsellors',
            'bio': 'Profile details',
            'rating': 4.9,
            'is_online': 1,
            'reviews': [
              {
                'id': 7,
                'rating': 5,
                'comment': 'Very helpful consultation.',
                'client_name': 'Anita',
                'created_at': '2026-10-30 10:15:00',
              },
            ],
          },
        },
      }));
      final repository = ApiProfessionalRepository(
        baseUrl: 'https://example.test/backend/',
        client: client,
      );

      final professional = await repository.getProfessionalById('21');

      expect(client.lastUri?.path, '/backend/api/consultants/detail.php');
      expect(client.lastUri?.queryParameters['id'], '21');
      expect(professional?.name, 'Meera Singh');
      expect(professional?.isAvailable, isFalse);
      expect(professional?.reviews, hasLength(1));
      expect(professional?.reviews.single.clientName, 'Anita');
      expect(professional?.reviews.single.rating, 5);
      expect(
        professional?.reviews.single.comment,
        'Very helpful consultation.',
      );
    });

    test('returns null when the PHP detail endpoint reports not found',
        () async {
      final client = _FakeClient(
        jsonEncode({
          'success': false,
          'message': 'Consultant not found',
        }),
        statusCode: 404,
      );
      final repository = ApiProfessionalRepository(
        baseUrl: 'https://example.test/backend/',
        client: client,
      );

      expect(await repository.getProfessionalById('999'), isNull);
    });
  });
}
