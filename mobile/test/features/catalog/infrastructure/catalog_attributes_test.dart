import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ecommerce_mobile/features/catalog/infrastructure/http_catalog_repository.dart';
import 'package:ecommerce_mobile/features/catalog/application/catalog_repository.dart';
import 'package:ecommerce_mobile/shared/http/api_endpoint.dart';

void main() {
  Future<dynamic> read(dynamic attributes) async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'id': 7,
          'name': 'Alba',
          'indicativePrice': 58,
          'currency': 'USD',
          'attributes': attributes,
        }),
        200,
      ),
    );
    try {
      return await HttpCatalogRepository(
        client,
        ApiEndpoint('https://shop.example/api'),
      ).find(7);
    } finally {
      client.close();
    }
  }

  test(
    'catalog preserves attribute and value identities, labels and immutability',
    () async {
      final product = await read([
        {'attributeId': 12, 'attribute': 'Talla', 'valueId': 91, 'value': '39'},
      ]);
      expect(product.attributes.single.attributeId, 12);
      expect(product.attributes.single.attribute, 'Talla');
      expect(product.attributes.single.valueId, 91);
      expect(product.attributes.single.value, '39');
      expect(() => product.attributes.clear(), throwsUnsupportedError);
    },
  );
  test(
    'missing attributes are empty rather than inferred from the product name',
    () async {
      expect((await read(null)).attributes, isEmpty);
    },
  );
  test('malformed or duplicated variant attributes fail closed', () async {
    final valid = {
      'attributeId': 12,
      'attribute': 'Talla',
      'valueId': 91,
      'value': '39',
    };
    for (final values in [
      false,
      [valid, valid],
      [
        {...valid, 'attributeId': 0},
      ],
      [
        {...valid, 'valueId': '91'},
      ],
      [
        {...valid, 'value': ' '},
      ],
      [null],
    ]) {
      await expectLater(read(values), throwsA(isA<CatalogUnavailable>()));
    }
  });
}
