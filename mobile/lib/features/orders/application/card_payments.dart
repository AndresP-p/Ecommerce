import '../../account/application/session.dart';
import '../domain/checkout.dart';

/// Sesión de cobro en la página segura de Stripe. La app nunca ve los datos de la tarjeta.
final class CardPaymentSession {
  const CardPaymentSession(this.id, this.url);
  final String id;
  final Uri url;
}

abstract interface class CardPayments {
  /// Crea el cobro por el total que calcula Odoo para estas líneas.
  Future<CardPaymentSession> start(Session session, List<CheckoutLine> lines);

  /// Indica si Stripe ya aprobó el pago.
  Future<bool> isPaid(Session session, String sessionId);

  /// Abre la página de pago en el navegador del teléfono.
  Future<void> open(Uri url);
}

final class CardPaymentFailure implements Exception {
  const CardPaymentFailure();
}
