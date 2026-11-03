import 'package:http/http.dart' as http;

import 'professional_repository.dart';
import 'demo_professional_repository.dart';
import 'api_professional_repository.dart';

class ProfessionalRepositoryProvider {
  ProfessionalRepositoryProvider._();

  static const bool useDemoData = true;

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.example.com',
  );

  static final http.Client _httpClient = http.Client();

  static final ProfessionalRepository _repository = _createRepository();

  static ProfessionalRepository create() {
    return _repository;
  }

  static ProfessionalRepository _createRepository() {
    if (useDemoData) {
      return DemoProfessionalRepository();
    }

    return ApiProfessionalRepository(baseUrl: apiBaseUrl, client: _httpClient);
  }
}
