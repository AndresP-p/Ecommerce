import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../../account/application/session.dart';
import '../application/card_payments.dart';
import '../domain/checkout.dart';
import '../../../shared/http/api_endpoint.dart';
import '../../../shared/http/api_transport.dart';
import '../../../shared/http/json_value.dart';

final class HttpCardPayments implements CardPayments {
  const HttpCardPayments(this.client, this.endpoint);
  final http.Client client;
  final ApiEndpoint endpoint;
  static const _browser = MethodChannel('ec.edu.ecommerce/releases');

  @override
  Future<CardPaymentSession> start(Session session, List<CheckoutLine> lines) async {
    final row = await _call(session, ['payments', 'stripe', 'session'], {
      'lines': [
        for (final line in lines)
          {'productId': line.productId, 'quantity': line.quantity},
      ],
    });
    final id = JsonValue.text(row['sessionId']);
    final url = Uri.tryParse(JsonValue.text(row['url']));
    if (url == null || url.scheme != 'https' || url.host != 'checkout.stripe.com') {
      throw const CardPaymentFailure();
    }
    return CardPaymentSession(id, url);
  }

  @override
  Future<bool> isPaid(Session session, String sessionId) async {
    final row = await _call(session, ['payments', 'stripe', 'session', sessionId], null);
    return row['paid'] == true;
  }

  @override
  Future<void> open(Uri url) async {
    try {
      await _browser.invokeMethod<void>('openPayment', url.toString());
    } on PlatformException {
      throw const CardPaymentFailure();
    }
  }

  Future<Map<String, dynamic>> _call(
    Session session,
    List<String> path,
    Map<String, Object>? body,
  ) async {
    try {
      final response = await ApiTransport(client).send(
        endpoint.route(path),
        method: body == null ? 'GET' : 'POST',
        headers: {
          'Authorization': 'Bearer ${session.accessToken}',
          'Content-Type': 'application/json',
        },
        body: body,
      );
      if (response.statusCode != 200) throw const CardPaymentFailure();
      return JsonValue.object(jsonDecode(utf8.decode(response.bodyBytes)));
    } on http.ClientException {
      throw const CardPaymentFailure();
    } on TimeoutException {
      throw const CardPaymentFailure();
    } on FormatException {
      throw const CardPaymentFailure();
    }
  }
}
