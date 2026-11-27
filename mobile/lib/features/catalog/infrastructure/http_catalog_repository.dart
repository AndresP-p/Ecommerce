import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../application/catalog_repository.dart';
import '../domain/entities/product.dart';
import '../domain/entities/product_attribute_value.dart';
import '../../../shared/http/api_endpoint.dart';
import '../application/list_categories.dart';
import '../domain/entities/category.dart';
import '../application/find_product.dart';
import '../application/variant_reader.dart';

/// The composition root owns and closes the injected client.
final class HttpCatalogRepository
    implements CatalogRepository, ProductReader, CategoryReader, VariantReader {
  const HttpCatalogRepository(this.client, this.endpoint);
  final http.Client client;
  final ApiEndpoint endpoint;
  @override
  Future<List<Product>> list({
    required int offset,
    required int limit,
    int? categoryId,
    String? search,
    int? afterId,
    int? templateId,
  }) async {
    try {
      final response = await client
          .get(
            endpoint.route(
              ['products'],
              query: {
                'offset': '$offset',
                'limit': '$limit',
                if (categoryId != null) 'categoryId': '$categoryId',
                'search': ?search,
                'afterId': ?afterId?.toString(),
                'templateId': ?templateId?.toString(),
              },
            ),
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) throw const CatalogUnavailable();
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! List || data.length > limit) throw const FormatException();
      return List.unmodifiable(data.map(_parse));
    } on http.ClientException {
      throw const CatalogUnavailable();
    } on TimeoutException {
      throw const CatalogUnavailable();
    } on FormatException {
      throw const CatalogUnavailable();
    }
  }

  @override
  Future<List<Product>> listVariants(
    int templateId, {
    int? afterId,
    int limit = 50,
  }) async {
    if (templateId <= 0 ||
        (afterId != null && afterId <= 0) ||
        limit < 1 ||
        limit > 50) {
      throw ArgumentError('Invalid variant page');
    }
    final products = await list(
      offset: 0,
      limit: limit,
      afterId: afterId,
      templateId: templateId,
    );
    var priorId = afterId ?? 0;
    for (final product in products) {
      if (product.templateId != templateId || product.id <= priorId) {
        throw const CatalogUnavailable();
      }
      priorId = product.id;
    }
    return products;
  }

  Product _parse(dynamic row) {
    if (row is! Map<String, dynamic> ||
        row['id'] is! int ||
        row['name'] is! String ||
        row['indicativePrice'] is! num ||
        row['currency'] is! String ||
        (row['currency'] as String).trim().isEmpty) {
      throw const FormatException();
    }
    if (row['description'] != null && row['description'] is! String) {
      throw const FormatException();
    }
    final price = (row['indicativePrice'] as num).toDouble();
    final templateId = row['templateId'];
    final isNew = row['isNew'];
    if (isNew != null && isNew is! bool) throw const FormatException();
    if (templateId != null && (templateId is! int || templateId <= 0)) {
      throw const FormatException();
    }
    final availablePairs = row['availablePairs'];
    if (availablePairs != null &&
        (availablePairs is! int || availablePairs < 0)) {
      throw const FormatException();
    }
    final revision = row['imageRevision'];
    if (revision != null &&
        (revision is! String ||
            !RegExp(r'^[a-f0-9]{64}$').hasMatch(revision))) {
      throw const FormatException();
    }
    if (row['id'] <= 0 ||
        (row['name'] as String).trim().isEmpty ||
        !price.isFinite) {
      throw const FormatException();
    }
    return Product(
      id: row['id'] as int,
      templateId: templateId as int?,
      isNew: isNew as bool? ?? false,
      attributes: _attributes(row['attributes']),
      name: row['name'] as String,
      availablePairs: availablePairs as int?,
      indicativePrice: price,
      currency: row['currency'] as String,
      description: row['description'] as String? ?? '',
      galleryUris: _galleryUris(row['id'] as int, row['galleryImageIds']),
      imageUri: endpoint.route([
        'products',
        '${row['id']}',
        'image',
      ], query: revision == null ? null : {'v': revision as String}),
    );
  }

  List<Uri> _galleryUris(int productId, Object? value) {
    if (value == null) return const [];
    if (value is! List || value.length > 12) throw const FormatException();
    final ids = <int>{};
    for (final id in value) {
      if (id is! int || id <= 0 || !ids.add(id)) throw const FormatException();
    }
    return List.unmodifiable(
      ids.map(
        (id) => endpoint.route(
          ['products', '$productId', 'image'],
          query: {'photoId': '$id'},
        ),
      ),
    );
  }

  @override
  Future<Product?> find(int id) async {
    try {
      final response = await client
          .get(endpoint.route(['products', '$id']))
          .timeout(const Duration(seconds: 20));
      if (response.statusCode == 404) return null;
      if (response.statusCode != 200) throw const CatalogUnavailable();
      final product = _parse(jsonDecode(utf8.decode(response.bodyBytes)));
      if (product.id != id) throw const FormatException();
      return product;
    } on http.ClientException {
      throw const CatalogUnavailable();
    } on TimeoutException {
      throw const CatalogUnavailable();
    } on FormatException {
      throw const CatalogUnavailable();
    }
  }

  List<ProductAttributeValue> _attributes(dynamic data) {
    if (data == null) return const [];
    if (data is! List) throw const FormatException();
    final seen = <int>{};
    return List.unmodifiable(
      data.map((item) {
        if (item is! Map<String, dynamic> ||
            item['attributeId'] is! int ||
            item['valueId'] is! int ||
            item['attributeId'] <= 0 ||
            item['valueId'] <= 0 ||
            item['attribute'] is! String ||
            (item['attribute'] as String).trim().isEmpty ||
            item['value'] is! String ||
            (item['value'] as String).trim().isEmpty ||
            !seen.add(item['attributeId'] as int)) {
          throw const FormatException();
        }
        return ProductAttributeValue(
          attributeId: item['attributeId'] as int,
          attribute: item['attribute'] as String,
          valueId: item['valueId'] as int,
          value: item['value'] as String,
        );
      }),
    );
  }

  @override
  Future<List<Category>> categories() async {
    try {
      final result = <Category>[];
      int? cursor;
      while (true) {
        final response = await client
            .get(
              endpoint.route(
                ['categories'],
                query: {'limit': '100', 'afterId': ?cursor?.toString()},
              ),
            )
            .timeout(const Duration(seconds: 20));
        if (response.statusCode != 200) throw const CatalogUnavailable();
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data is! List || data.length > 100) throw const FormatException();
        for (final row in data) {
          if (row is! Map<String, dynamic> ||
              row['id'] is! int ||
              row['id'] <= (cursor ?? 0) ||
              row['name'] is! String ||
              (row['name'] as String).trim().isEmpty) {
            throw const FormatException();
          }
          cursor = row['id'] as int;
          result.add(Category(cursor, row['name'] as String));
        }
        if (data.length < 100) return List.unmodifiable(result);
      }
    } on http.ClientException {
      throw const CatalogUnavailable();
    } on TimeoutException {
      throw const CatalogUnavailable();
    } on FormatException {
      throw const CatalogUnavailable();
    }
  }
}
