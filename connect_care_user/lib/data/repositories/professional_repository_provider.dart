import 'package:http/http.dart' as http;
import '../../core/network/api_config.dart';
import 'professional_repository.dart';
import 'demo_professional_repository.dart';
import 'api_professional_repository.dart';

class ProfessionalRepositoryProvider {
  ProfessionalRepositoryProvider._();
  static const bool useDemoData = bool.fromEnvironment(
    'USE_DEMO_PROFESSIONALS',
    defaultValue: false,
  );
  static const String apiBaseUrl = ApiConfig.baseUrl;
  static final http.Client _httpClient = http.Client();
  static final ProfessionalRepository _repository = _createRepository();
  static ProfessionalRepository create() => _repository;

  static ProfessionalRepository _createRepository() {
    if (useDemoData) return DemoProfessionalRepository();
    return ApiProfessionalRepository(baseUrl: apiBaseUrl, client: _httpClient);
  }
}
