import 'package:ecommerce_mobile/shared/http/api_endpoint.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('changing domain preserves deployment prefix and escapes query data', () {
    for (final address in [
      'https://shop.example/api',
      'https://other.example/store/api/',
    ]) {
      final endpoint = ApiEndpoint(address);
      final result = endpoint.route(
        ['products', '42'],
        query: {'search': 'café & té'},
      );
      expect(result.host, Uri.parse(address).host);
      expect(
        result.path,
        '${Uri.parse(address).path.replaceFirst(RegExp(r'/$'), '')}/products/42',
      );
      expect(result.queryParameters['search'], 'café & té');
    }
  });

  test('production rejects insecure or credential-bearing configuration', () {
    for (final address in [
      'http://shop.example/api',
      '/api',
      'https://user:secret@shop.example/api',
      'https://shop.example/api?key=x',
      'https://shop.example/api#fragment',
    ]) {
      expect(() => ApiEndpoint(address), throwsArgumentError);
    }
  });

  test('development HTTP requires an explicit opt-in', () {
    expect(
      ApiEndpoint(
        'http://127.0.0.1:5080/api',
        allowDevelopmentHttp: true,
      ).route(['products']).scheme,
      'http',
    );
  });

  test('routes cannot replace the configured host or escape the prefix', () {
    final endpoint = ApiEndpoint('https://shop.example/store/api');
    for (final segments in <List<String>>[
      [],
      ['..'],
      ['/orders'],
      ['https://other.example'],
      ['a\\b'],
    ]) {
      expect(() => endpoint.route(segments), throwsArgumentError);
    }
    expect(
      endpoint.route(['products', 'a b']).toString(),
      'https://shop.example/store/api/products/a%20b',
    );
  });
}
