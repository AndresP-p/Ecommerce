import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ecommerce_mobile/features/catalog/infrastructure/http_catalog_repository.dart';
import 'package:ecommerce_mobile/shared/http/api_endpoint.dart';

void main() {
  test('image revision changes cache key without changing own API origin', () async {
    var revision = 'a' * 64;
    final client = MockClient(
      (_) async => http.Response(
        '[{"id":7,"name":"Producto","indicativePrice":12.5,"currency":"USD","imageRevision":"$revision"}]',
        200,
      ),
    );
    addTearDown(client.close);
    final repository = HttpCatalogRepository(
      client,
      ApiEndpoint('https://shop.test/commerce/api/'),
    );
    final first = (await repository.list(
      offset: 0,
      limit: 20,
    )).single.imageUri!;
    expect(first.queryParameters['v'], revision);
    expect(
      (await repository.list(offset: 0, limit: 20)).single.imageUri,
      first,
    );
    revision = 'b' * 64;
    final changed = (await repository.list(
      offset: 0,
      limit: 20,
    )).single.imageUri!;
    expect(changed, isNot(first));
    expect(changed.host, 'shop.test');
    expect(changed.path, '/commerce/api/products/7/image');
  });
  test('media always uses own API host and deployment prefix', () async {
    final client = MockClient(
      (request) async => http.Response(
        '[{"id":7,"name":"Producto","indicativePrice":12.5,"currency":"USD","imageUri":"https://foreign.test/secret"}]',
        200,
      ),
    );
    addTearDown(client.close);
    final products = await HttpCatalogRepository(
      client,
      ApiEndpoint('https://shop.test/commerce/api/'),
    ).list(offset: 0, limit: 20);
    expect(
      products.single.imageUri.toString(),
      'https://shop.test/commerce/api/products/7/image',
    );
  });
}
