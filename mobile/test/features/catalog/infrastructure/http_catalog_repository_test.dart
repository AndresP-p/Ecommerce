import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ecommerce_mobile/features/catalog/application/catalog_repository.dart';
import 'package:ecommerce_mobile/shared/http/api_endpoint.dart';
import 'package:ecommerce_mobile/features/catalog/infrastructure/http_catalog_repository.dart';

void main() {
  test(
    'model variants keep the deployment prefix and reject mixed models',
    () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/tienda/api/products');
        expect(request.url.queryParameters['templateId'], '32');
        final afterId = request.url.queryParameters['afterId'];
        return http.Response(
          jsonEncode([
            {
              'id': afterId == null ? 41 : 42,
              'templateId': afterId == null ? 32 : 99,
              'name': 'Variante',
              'indicativePrice': 12.5,
              'currency': 'USD',
            },
          ]),
          200,
        );
      });
      addTearDown(client.close);
      final catalog = HttpCatalogRepository(
        client,
        ApiEndpoint('https://shop.example/tienda/api'),
      );
      expect((await catalog.listVariants(32)).single.id, 41);
      await expectLater(
        catalog.listVariants(32, afterId: 41),
        throwsA(isA<CatalogUnavailable>()),
      );
    },
  );

  test('categories beyond first 100 are loaded by ascending cursor', () async {
    final cursors = <String?>[];
    final client = MockClient((request) async {
      final cursor = request.url.queryParameters['afterId'];
      cursors.add(cursor);
      expect(request.url.queryParameters['limit'], '100');
      final start = cursor == null ? 0 : int.parse(cursor);
      return http.Response(
        jsonEncode(
          List.generate(
            start == 0 ? 100 : 1,
            (i) => {'id': start + i + 1, 'name': 'Categoría ${start + i + 1}'},
          ),
        ),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    addTearDown(client.close);
    final result = await HttpCatalogRepository(
      client,
      ApiEndpoint('https://shop.example/api'),
    ).categories();
    expect(result.length, 101);
    expect(result.last.id, 101);
    expect(cursors, [null, '100']);
  });

  test(
    'repeated category IDs fail rather than looping or showing partial data',
    () async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return http.Response(
          jsonEncode(List.generate(100, (i) => {'id': i + 1, 'name': 'A'})),
          200,
        );
      });
      addTearDown(client.close);
      await expectLater(
        HttpCatalogRepository(
          client,
          ApiEndpoint('https://shop.example/api'),
        ).categories(),
        throwsA(isA<CatalogUnavailable>()),
      );
      expect(calls, 2);
    },
  );
  test('adapter preserves deployment prefix, pagination and UTF-8', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/store/api/products');
      expect(request.url.queryParameters, {'offset': '5', 'limit': '5'});
      return http.Response(
        '[{"id":7,"name":"Café","indicativePrice":12.5,"currency":"USD"}]',
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    addTearDown(client.close);
    final repository = HttpCatalogRepository(
      client,
      ApiEndpoint('https://shop.example/store/api'),
    );
    expect((await repository.list(offset: 5, limit: 5)).single.name, 'Café');
  });
  test(
    'empty catalog is valid; errors and malformed payload are failures',
    () async {
      for (final response in [
        http.Response('[]', 200),
        http.Response('{}', 200),
        http.Response('[{"id":1}]', 200),
        http.Response('private error', 503),
      ]) {
        final client = MockClient((_) async => response);
        addTearDown(client.close);
        final repository = HttpCatalogRepository(
          client,
          ApiEndpoint('https://shop.example/api'),
        );
        if (response.body == '[]') {
          expect(await repository.list(offset: 0, limit: 5), isEmpty);
        } else {
          await expectLater(
            repository.list(offset: 0, limit: 5),
            throwsA(isA<CatalogUnavailable>()),
          );
        }
      }
    },
  );
  test('detail distinguishes missing, mismatch and valid product', () async {
    for (final entry in [
      (404, ''),
      (200, '{"id":8,"name":"A","indicativePrice":1,"currency":"USD"}'),
      (200, '{"id":7,"name":"A","indicativePrice":1,"currency":"USD"}'),
    ]) {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/products/7');
        return http.Response(entry.$2, entry.$1);
      });
      addTearDown(client.close);
      final repository = HttpCatalogRepository(
        client,
        ApiEndpoint('https://shop.example/api'),
      );
      if (entry.$1 == 404) {
        expect(await repository.find(7), isNull);
      } else if (entry.$2.contains('"id":8')) {
        await expectLater(
          repository.find(7),
          throwsA(isA<CatalogUnavailable>()),
        );
      } else {
        expect((await repository.find(7))!.id, 7);
      }
    }
  });
  test('categories are mapped and selected category is sent to API', () async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/categories')) {
        return http.Response('[{"id":3,"name":"Bebidas"}]', 200);
      }
      expect(request.url.queryParameters['categoryId'], '3');
      return http.Response('[]', 200);
    });
    addTearDown(client.close);
    final repository = HttpCatalogRepository(
      client,
      ApiEndpoint('https://shop.example/api'),
    );
    expect((await repository.categories()).single.id, 3);
    expect(await repository.list(offset: 0, limit: 20, categoryId: 3), isEmpty);
  });
}
