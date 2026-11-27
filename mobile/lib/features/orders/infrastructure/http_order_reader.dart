import 'package:http/http.dart' as http;

import 'dart:async';
import 'dart:convert';

import '../../account/application/session.dart';
import '../application/order_reader.dart';
import '../domain/order.dart';
import '../../../shared/http/api_endpoint.dart';
import '../../../shared/http/json_value.dart';

final class HttpOrderReader implements OrderReader {
  const HttpOrderReader(this.client, this.endpoint);
  final http.Client client;
  final ApiEndpoint endpoint;
  @override
  Future<OrderHistoryPage> list(
    Session session, {
    required int offset,
    required int limit,
    OrderHistoryFilter? filter,
  }) async {
    if (offset < 0 || offset > 10000 || limit < 1 || limit > 50) {
      throw ArgumentError('Invalid pagination');
    }
    final response = await _get(
      session,
      endpoint.route(
        ['orders'],
        query: {'offset': '$offset', 'limit': '$limit', ...?filter?.toQuery()},
      ),
    );
    return _parse(response, (value) {
      final root = JsonValue.object(value);
      final items = JsonValue.array(root['items']).map(_summary).toList();
      final total = JsonValue.integer(root['totalCount']);
      if (total < items.length ||
          items.length > limit ||
          items.map((item) => item.id).toSet().length != items.length) {
        throw const FormatException('Invalid history');
      }
      return OrderHistoryPage(items, total);
    });
  }

  @override
  Future<OrderDetails?> find(Session session, int id) async {
    if (id <= 0) throw ArgumentError('Invalid order');
    final response = await _get(
      session,
      endpoint.route(['orders', '$id']),
      allowMissing: true,
    );
    if (response.statusCode == 404) return null;
    return _parse(response, (value) {
      final root = JsonValue.object(value);
      final header = _summary(root['header']);
      if (header.id != id) throw const FormatException('Order mismatch');
      final lines = JsonValue.array(root['lines']).map((value) {
        final row = JsonValue.object(value);
        final product = JsonValue.integer(row['productId']);
        final quantity = JsonValue.number(row['quantity']);
        if (product <= 0 || quantity <= 0) {
          throw const FormatException('Invalid line');
        }
        return OrderItem(
          productId: product,
          name: JsonValue.text(row['name']),
          quantity: quantity,
          unitPrice: JsonValue.number(row['unitPrice']),
          discountPercent: JsonValue.number(row['discountPercent']),
          subtotal: JsonValue.number(row['subtotal']),
          tax: JsonValue.number(row['tax']),
          total: JsonValue.number(row['total']),
        );
      }).toList();
      final transfers = JsonValue.array(root['transfers']).map((value) {
        final row = JsonValue.object(value);
        return OrderTransfer(
          JsonValue.text(row['reference']),
          JsonValue.text(row['state']),
        );
      }).toList();
      return OrderDetails(
        header: header,
        untaxed: JsonValue.number(root['untaxed']),
        tax: JsonValue.number(root['tax']),
        lines: lines,
        transfers: transfers,
      );
    });
  }

  Future<http.Response> _get(
    Session session,
    Uri uri, {
    bool allowMissing = false,
  }) async {
    try {
      final response = await client
          .get(uri, headers: {'Authorization': 'Bearer ${session.accessToken}'})
          .timeout(const Duration(seconds: 20));
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const OrderFailure(OrderFailureKind.unauthorized);
      }
      if (response.statusCode == 429) {
        throw const OrderFailure(OrderFailureKind.throttled);
      }
      if (response.statusCode != 200 &&
          !(allowMissing && response.statusCode == 404)) {
        throw const OrderFailure(OrderFailureKind.unavailable);
      }
      return response;
    } on http.ClientException {
      throw const OrderFailure(OrderFailureKind.unavailable);
    } on TimeoutException {
      throw const OrderFailure(OrderFailureKind.unavailable);
    }
  }

  T _parse<T>(http.Response response, T Function(Object?) convert) {
    try {
      return convert(jsonDecode(utf8.decode(response.bodyBytes)));
    } on FormatException {
      throw const OrderFailure(OrderFailureKind.unavailable);
    }
  }

  static OrderSummary _summary(Object? value) {
    final row = JsonValue.object(value);
    final id = JsonValue.integer(row['id']);
    final date = JsonValue.text(row['issuedAt']);
    final issued = DateTime.tryParse(date);
    if (id <= 0 || issued == null || !issued.isUtc) {
      throw const FormatException('Invalid summary');
    }
    return OrderSummary(
      id: id,
      reference: JsonValue.text(row['reference']),
      state: JsonValue.text(row['state']),
      deliveryState: row['deliveryState'] == null
          ? null
          : JsonValue.text(row['deliveryState']),
      previewProductId: row['previewProductId'] == null
          ? null
          : JsonValue.integer(row['previewProductId']),
      issuedAt: issued,
      currency: JsonValue.text(row['currency']),
      total: JsonValue.number(row['total']),
      invoiceState: JsonValue.text(row['invoiceState']),
    );
  }
}
