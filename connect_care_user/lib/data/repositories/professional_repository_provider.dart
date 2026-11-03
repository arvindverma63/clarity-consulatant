import 'package:http/http.dart' as http;

import 'professional_repository.dart';
import 'demo_professional_repository.dart';
import 'api_professional_repository.dart';

class ProfessionalRepositoryProvider {
  ProfessionalRepositoryProvider._();

  /// Use the existing PHP consultant API. Demo data remains available by
  /// setting USE_DEMO_PROFESSIONALS=true at build time.
  static const bool useDemoData = bool.fromEnvironment(
    'USE_DEMO_PROFESSIONALS',
    defaultValue: false,
  );

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://darkorange-mink-211762.hostingersite.com/backend/',
  );

  static final http.Client _httpClient = http.Client();

  static final ProfessionalRepository _repository = _createRepository();

  static ProfessionalRepository create() => _repository;

  static ProfessionalRepository _createRepository() {
    if (useDemoData) {
      return DemoProfessionalRepository();
    }

    return ApiProfessionalRepository(
      baseUrl: apiBaseUrl,
      client: _httpClient,
    );
  }
}
