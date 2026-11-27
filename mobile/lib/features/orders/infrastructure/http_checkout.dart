import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import '../../account/application/session.dart';
import '../application/checkout.dart';
import '../../../shared/http/api_endpoint.dart';
import '../../../shared/http/api_transport.dart';
import '../../../shared/http/json_value.dart';
import '../domain/operation_id.dart';

final class HttpCheckout implements Checkout {
  const HttpCheckout(this.client, this.endpoint);
  final http.Client client;
  final ApiEndpoint endpoint;

  @override
  Future<CheckoutQuote> quote(Session session, List<CheckoutLine> lines) async {
    final response = await _request(
      session,
      ['checkout', 'quote'],
      body: {'lines': _lines(lines)},
    );
    _require(response, 200);
    return _parse(() {
      final row = _object(response);
      final currency = JsonValue.text(row['currency']);
      final precision = JsonValue.integer(row['precision']);
      final untaxed = JsonValue.number(row['untaxed']);
      final tax = JsonValue.number(row['tax']);
      final total = JsonValue.number(row['total']);
      final acceptance = JsonValue.text(row['acceptanceToken']);
      final expires = DateTime.tryParse(JsonValue.text(row['expiresAt']));
      if (currency.length > 10 ||
          precision < 0 ||
          precision > 6 ||
          untaxed < 0 ||
          total < 0 ||
          (untaxed + tax - total).abs() > 0.5 * math.pow(10, -precision) ||
          acceptance.length > 16384 ||
          expires == null ||
          !expires.isUtc) {
        throw const FormatException('Invalid quote');
      }
      return CheckoutQuote(
        currency: currency,
        precision: precision,
        untaxed: untaxed,
        tax: tax,
        total: total,
        acceptanceToken: acceptance,
        expiresAt: expires,
      );
    });
  }

  @override
  Future<CheckoutOutcome> confirm(
    Session session,
    String operationId,
    List<CheckoutLine> lines,
    String acceptanceToken, {
    String? stripeSessionId,
  }) {
    validateOperationId(operationId);
    if (acceptanceToken.isEmpty || acceptanceToken.length > 16384) {
      throw ArgumentError('Invalid acceptance');
    }
    return _submit(
      session,
      operationId,
      ['checkout', 'confirm'],
      {
        'operationId': operationId,
        'lines': _lines(lines),
        'acceptanceToken': acceptanceToken,
        'stripeSessionId': ?stripeSessionId,
      },
    );
  }

  @override
  Future<CheckoutOutcome> retry(Session session, String operationId) {
    validateOperationId(operationId);
    return _submit(session, operationId, [
      'checkout',
      'operations',
      operationId,
      'retry',
    ], {});
  }

  @override
  Future<CheckoutOutcome?> status(Session session, String operationId) async {
    validateOperationId(operationId);
    final response = await _request(session, [
      'checkout',
      'operations',
      operationId,
    ]);
    if (response.statusCode == 404) return null;
    _require(response, 200);
    return _parse(() {
      final row = _object(response);
      if (row['operationId'] != operationId) {
        throw const FormatException('Operation mismatch');
      }
      return switch (row['state']) {
        'Pending' => CheckoutOutcome(operationId, CheckoutState.pending),
        'Rejected' => CheckoutOutcome(operationId, CheckoutState.rejected),
        'Confirmed' => CheckoutOutcome(
          operationId,
          CheckoutState.confirmed,
          receipt: _receipt(row['order']),
        ),
        _ => throw const FormatException('Unknown outcome'),
      };
    });
  }

  Future<CheckoutOutcome> _submit(
    Session session,
    String operationId,
    List<String> path,
    Map<String, Object> body,
  ) async {
    try {
      final response = await _request(session, path, body: body);
      if (response.statusCode == 202) {
        return CheckoutOutcome(operationId, CheckoutState.pending);
      }
      if (response.statusCode == 422) {
        return CheckoutOutcome(operationId, CheckoutState.rejected);
      }
      _require(response, 200);
      return _parse<CheckoutOutcome>(
        () => CheckoutOutcome(
          operationId,
          CheckoutState.confirmed,
          receipt: _receipt(_object(response)),
        ),
      );
    } on CheckoutFailure catch (error) {
      if (error.kind != CheckoutFailureKind.unavailable) rethrow;
      // A timeout or invalid response cannot prove that Odoo rolled back.
      return CheckoutOutcome(operationId, CheckoutState.pending);
    }
  }

  Future<http.Response> _request(
    Session session,
    List<String> path, {
    Map<String, Object>? body,
  }) async {
    final headers = {
      'Authorization': 'Bearer ${session.accessToken}',
      'Content-Type': 'application/json',
    };
    try {
      final response = await ApiTransport(client).send(
        endpoint.route(path),
        method: body == null ? 'GET' : 'POST',
        headers: headers,
        body: body,
      );
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const CheckoutFailure(CheckoutFailureKind.unauthorized);
      }
      if (response.statusCode == 429) {
        throw const CheckoutFailure(CheckoutFailureKind.throttled);
      }
      if (response.statusCode == 409) {
        throw const CheckoutFailure(CheckoutFailureKind.reviewRequired);
      }
      return response;
    } on http.ClientException {
      throw const CheckoutFailure(CheckoutFailureKind.unavailable);
    } on TimeoutException {
      throw const CheckoutFailure(CheckoutFailureKind.unavailable);
    }
  }

  static void _require(http.Response response, int expected) {
    if (response.statusCode == 404) {
      throw const CheckoutFailure(CheckoutFailureKind.missing);
    }
    if (response.statusCode != expected) {
      throw const CheckoutFailure(CheckoutFailureKind.unavailable);
    }
  }

  static T _parse<T>(T Function() read) {
    try {
      return read();
    } on FormatException {
      throw const CheckoutFailure(CheckoutFailureKind.unavailable);
    }
  }

  static Map<String, dynamic> _object(http.Response response) {
    if (response.bodyBytes.length > 256 * 1024) {
      throw const FormatException('Response too large');
    }
    return JsonValue.object(jsonDecode(utf8.decode(response.bodyBytes)));
  }

  static CheckoutReceipt _receipt(Object? value) {
    final row = JsonValue.object(value);
    final id = JsonValue.integer(row['id']);
    final reference = JsonValue.text(row['reference']);
    final state = JsonValue.text(row['state']);
    if (id <= 0 || !['sale', 'cancel'].contains(state)) {
      throw const FormatException('Invalid receipt');
    }
    return CheckoutReceipt(id, reference, state);
  }

  static List<Map<String, int>> _lines(List<CheckoutLine> lines) =>
      snapshotCheckoutLines(lines)
          .map(
            (line) => {'productId': line.productId, 'quantity': line.quantity},
          )
          .toList();
}
