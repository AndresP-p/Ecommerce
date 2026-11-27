import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ecommerce_mobile/features/catalog/application/catalog_repository.dart';
import 'package:ecommerce_mobile/features/catalog/infrastructure/http_catalog_repository.dart';
import 'package:ecommerce_mobile/shared/http/api_endpoint.dart';

void main() {
  test('variant and parent model keep different identities', () async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'id': 7,
          'templateId': 42,
          'name': 'Derby',
          'indicativePrice': 65.5,
          'currency': 'USD',
        }),
        200,
      ),
    );
    addTearDown(client.close);
    final product = await HttpCatalogRepository(
      client,
      ApiEndpoint('https://shop.example/api'),
    ).find(7);
    expect(product!.id, 7);
    expect(product.templateId, 42);
  });

  test('old API without model identity remains ungrouped', () async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'id': 7,
          'name': 'Derby',
          'indicativePrice': 58,
          'currency': 'USD',
        }),
        200,
      ),
    );
    addTearDown(client.close);
    final product = await HttpCatalogRepository(
      client,
      ApiEndpoint('https://shop.example/api'),
    ).find(7);
    expect(product!.templateId, isNull);
  });

  test(
    'malformed model identities fail instead of grouping unrelated items',
    () async {
      for (final value in [0, -1, '42', 42.5, true]) {
        final client = MockClient(
          (_) async => http.Response(
            jsonEncode({
              'id': 7,
              'templateId': value,
              'name': 'Derby',
              'indicativePrice': 58,
              'currency': 'USD',
            }),
            200,
          ),
        );
        addTearDown(client.close);
        await expectLater(
          HttpCatalogRepository(
            client,
            ApiEndpoint('https://shop.example/api'),
          ).find(7),
          throwsA(isA<CatalogUnavailable>()),
        );
      }
    },
  );
}
