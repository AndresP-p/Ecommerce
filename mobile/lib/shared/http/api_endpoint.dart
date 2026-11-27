/// Centralizes the API origin and deployment prefix. Never contains credentials.
final class ApiEndpoint {
  ApiEndpoint(String address, {bool allowDevelopmentHttp = false})
    : base = Uri.parse(address) {
    if (!base.hasAuthority ||
        base.host.isEmpty ||
        (base.scheme != 'https' &&
            !(allowDevelopmentHttp && base.scheme == 'http')) ||
        base.userInfo.isNotEmpty ||
        base.hasQuery ||
        base.hasFragment) {
      throw ArgumentError(
        'API URL must be an absolute HTTPS URL without credentials, query or fragment.',
      );
    }
  }

  final Uri base;

  Uri route(List<String> segments, {Map<String, String>? query}) {
    if (segments.isEmpty ||
        segments.any(
          (segment) =>
              segment.isEmpty ||
              segment == '.' ||
              segment == '..' ||
              segment.contains('/') ||
              segment.contains('\\'),
        )) {
      throw ArgumentError(
        'Routes must contain non-empty individual path segments.',
      );
    }
    return base.replace(
      pathSegments: [
        ...base.pathSegments.where((part) => part.isNotEmpty),
        ...segments,
      ],
      queryParameters: query,
    );
  }
}
