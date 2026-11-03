import '../../data/repositories/auth_repository.dart';
import 'api_client.dart';
import 'token_store.dart';

class AuthDependencies {
  AuthDependencies._();
  static final ApiClient apiClient =
      ApiClient(_tokenStore: SecureTokenStore());
  static final AuthRepository authRepository = AuthRepository(apiClient);
}
