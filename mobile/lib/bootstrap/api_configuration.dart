import '../shared/http/api_endpoint.dart';

ApiEndpoint configuredApiEndpoint() => ApiEndpoint(
  const String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:18083/api',
  ),
  allowDevelopmentHttp:
      !const bool.fromEnvironment('dart.vm.product') &&
      const bool.fromEnvironment(
        'ALLOW_DEVELOPMENT_HTTP',
        defaultValue: true,
      ),
);
