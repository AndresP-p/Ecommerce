import '../../account/application/session.dart';
import 'card_payments.dart';
import 'checkout.dart';
import 'purchase_intents.dart';

final class PurchaseBusy implements Exception {
  const PurchaseBusy();
}

final class PurchaseInProgress implements Exception {
  const PurchaseInProgress(this.intent);
  final PurchaseIntent intent;
}

final class PurchaseRecovery {
  const PurchaseRecovery(this.intent, this.outcome);
  final PurchaseIntent intent;

  /// Null means that this server has not reported a registered operation.
  /// It never authorizes replacing its key with a new purchase.
  final CheckoutOutcome? outcome;
}

final class PurchaseConfirmation {
  PurchaseConfirmation({
    required this.checkout,
    required this.intents,
    required this.scope,
    required this.buyerId,
    required this.newOperationId,
    this.cardPayments,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;
  final Checkout checkout;

  /// Null cuando el pago con tarjeta no está disponible.
  final CardPayments? cardPayments;
  final PurchaseIntents intents;
  final String scope, buyerId;
  final String Function() newOperationId;
  final DateTime Function() _now;
  bool _busy = false;

  Future<CheckoutOutcome> confirm(
    Session session,
    List<CheckoutLine> lines,
    CheckoutQuote quote, {
    String? stripeSessionId,
  }) async {
    return _exclusive(() async {
      if (!quote.expiresAt.isAfter(_now().toUtc())) {
        throw const CheckoutFailure(CheckoutFailureKind.reviewRequired);
      }
      final candidate = PurchaseIntent(scope, buyerId, newOperationId(), lines);
      final reserved = await intents.reserve(candidate);
      _checkScope(reserved);
      if (!_sameLines(candidate.lines, reserved.lines)) {
        throw PurchaseInProgress(reserved);
      }
      // This await is deliberately before the first HTTP confirmation.
      // Reuse the reserved key even when another caller reserved it first.
      return await checkout.confirm(
        session,
        reserved.operationId,
        reserved.lines,
        quote.acceptanceToken,
        stripeSessionId: stripeSessionId,
      );
    });
  }

  Future<PurchaseIntent?> pending() async {
    final intent = await intents.read(scope, buyerId);
    if (intent != null) _checkScope(intent);
    return intent;
  }

  Future<PurchaseRecovery?> recover(Session session) => _exclusive(() async {
    final intent = await pending();
    if (intent == null) return null;
    return PurchaseRecovery(
      intent,
      await checkout.status(session, intent.operationId),
    );
  });

  Future<PurchaseRecovery?> retry(Session session) => _exclusive(() async {
    final intent = await pending();
    if (intent == null) return null;
    try {
      return PurchaseRecovery(
        intent,
        await checkout.retry(session, intent.operationId),
      );
    } on CheckoutFailure catch (error) {
      if (error.kind != CheckoutFailureKind.missing) rethrow;
      return PurchaseRecovery(intent, null);
    }
  });

  Future<bool> acknowledge(
    PurchaseIntent intent,
    CheckoutOutcome outcome,
  ) async {
    _checkScope(intent);
    if (_busy ||
        outcome.operationId != intent.operationId ||
        outcome.state == CheckoutState.pending ||
        (outcome.state == CheckoutState.confirmed && outcome.receipt == null)) {
      throw ArgumentError(
        'Only the exact terminal purchase may be acknowledged',
      );
    }
    return intents.clear(
      intent,
      consumeCart: outcome.state == CheckoutState.confirmed,
    );
  }

  Future<T> _exclusive<T>(Future<T> Function() action) async {
    if (_busy) throw const PurchaseBusy();
    _busy = true;
    try {
      return await action();
    } finally {
      _busy = false;
    }
  }

  void _checkScope(PurchaseIntent intent) {
    if (intent.scope != scope || intent.buyerId != buyerId) {
      throw const PurchaseStorageFailure();
    }
  }

  static bool _sameLines(List<CheckoutLine> left, List<CheckoutLine> right) {
    final a = [...left]..sort((x, y) => x.productId.compareTo(y.productId));
    final b = [...right]..sort((x, y) => x.productId.compareTo(y.productId));
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (a[index].productId != b[index].productId ||
          a[index].quantity != b[index].quantity) {
        return false;
      }
    }
    return true;
  }
}
