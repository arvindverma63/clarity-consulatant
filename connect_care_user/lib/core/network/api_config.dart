class ApiConfig {
  ApiConfig._();
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://darkorange-mink-211762.hostingersite.com/backend/',
  );
}
