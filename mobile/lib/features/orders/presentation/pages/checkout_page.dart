import 'package:flutter/material.dart';

import '../../../account/application/session.dart';
import '../../application/card_payments.dart';
import '../../application/checkout.dart';
import '../../application/purchase_confirmation.dart';
import '../../application/purchase_intents.dart';
import '../../../cart/domain/cart.dart';
import '../widgets/checkout_content.dart';
import '../../../../shared/presentation/app_motion.dart';
import '../../../../shared/presentation/confirm_dialog.dart';

final class CheckoutCompletion {
  CheckoutCompletion(this.receipt, List<CheckoutLine> lines)
    : lines = List.unmodifiable(lines);
  final CheckoutReceipt receipt;
  final List<CheckoutLine> lines;
}

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({
    super.key,
    required this.confirmation,
    required this.session,
    required this.items,
    this.onSessionExpired,
  });
  final PurchaseConfirmation confirmation;
  final Session session;
  final List<CartLine> items;
  final VoidCallback? onSessionExpired;
  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  late List<CheckoutLine> _lines;
  late Map<int, String> _names;
  CheckoutQuote? _quote;
  CheckoutOutcome? _outcome;
  PurchaseIntent? _intent;
  CardPaymentSession? _cardSession;
  String? _error;
  bool _busy = false, _submitting = false;

  @override
  void dispose() {
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _lines = widget.items
        .map((item) => CheckoutLine(item.product.id, item.quantity))
        .toList();
    _names = {
      for (final item in widget.items) item.product.id: item.product.name,
    };
    _load();
  }

  Future<void> _load() => _run(() async {
    _quote = null;
    _outcome = null;
    final recovery = await widget.confirmation.recover(widget.session);
    if (!mounted) return;
    if (recovery != null) {
      _intent = recovery.intent;
      _lines = recovery.intent.lines;
      _outcome = recovery.outcome;
    }
    if (_outcome == null && _lines.isNotEmpty) {
      _quote = await widget.confirmation.checkout.quote(widget.session, _lines);
    }
  });

  Future<void> _confirm() async {
    final quote = _quote;
    if (quote == null || _busy || !await _askToPay(quote)) return;
    if (_paysWithCard) return _startCardPayment();
    await _submit();
  }

  bool get _paysWithCard => widget.confirmation.cardPayments != null;

  /// Abre la página segura de Stripe con el total calculado por Odoo.
  Future<void> _startCardPayment() => _run(() async {
    final payments = widget.confirmation.cardPayments!;
    final card = await payments.start(widget.session, _lines);
    _cardSession = card;
    await payments.open(card.url);
  });

  /// Crea el pedido solo si Stripe confirma que el pago se completó.
  Future<void> _finishCardPayment() async {
    final card = _cardSession;
    if (card == null) return;
    var paid = false;
    await _run(() async {
      paid = await widget.confirmation.cardPayments!.isPaid(widget.session, card.id);
    });
    if (!mounted) return;
    if (!paid) {
      if (_error == null) _showPaymentPending(card);
      return;
    }
    await _submit(stripeSessionId: card.id);
  }

  void _showPaymentPending(CardPaymentSession card) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Stripe aún no confirma el pago. Termina el pago y vuelve a tocar «Ya pagué».'),
        action: SnackBarAction(
          label: 'Abrir pago',
          onPressed: () => widget.confirmation.cardPayments!.open(card.url),
        ),
      ),
    );
  }

  Future<bool> _askToPay(CheckoutQuote quote) {
    final units = _lines.fold<int>(0, (sum, line) => sum + line.quantity);
    final total = '${quote.total.toStringAsFixed(quote.precision)} ${quote.currency}';
    return confirmAction(
      context,
      title: '¿Confirmar tu pedido?',
      message: 'Al confirmar, el pedido se registra y no podrás cambiarlo desde la app.',
      details: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$units ${units == 1 ? 'unidad' : 'unidades'} · Tarjeta (Stripe)'),
          const SizedBox(height: 8),
          Text(
            'Total: $total',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      cancelLabel: 'Seguir revisando',
      confirmLabel: 'Confirmar y pagar',
    );
  }

  Future<void> _submit({String? stripeSessionId}) => _run(() async {
    final quote = _quote;
    if (quote == null) return;
    _outcome = await widget.confirmation.confirm(
      widget.session,
      _lines,
      quote,
      stripeSessionId: stripeSessionId,
    );
    _cardSession = null;
    if (mounted) _intent = await widget.confirmation.pending();
  }, submitting: true);

  Future<void> _retry() => _run(() async {
    final recovery = await widget.confirmation.retry(widget.session);
    if (!mounted) return;
    if (recovery == null) {
      throw const CheckoutFailure(CheckoutFailureKind.unavailable);
    }
    _intent = recovery.intent;
    _lines = recovery.intent.lines;
    _outcome = recovery.outcome;
    if (_outcome == null) {
      _quote = await widget.confirmation.checkout.quote(widget.session, _lines);
    }
  }, submitting: true);

  Future<void> _finish() => _run(() async {
    final outcome = _outcome;
    final intent = _intent;
    if (outcome == null ||
        intent == null ||
        !await widget.confirmation.acknowledge(intent, outcome)) {
      throw const PurchaseStorageFailure();
    }
    if (!mounted) return;
    Navigator.of(context).pop(
      outcome.state == CheckoutState.confirmed
          ? CheckoutCompletion(outcome.receipt!, intent.lines)
          : null,
    );
  });

  Future<void> _run(
    Future<void> Function() action, {
    bool submitting = false,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _submitting = submitting;
      _error = null;
    });
    try {
      await action();
    } on CheckoutFailure catch (error) {
      if (error.kind == CheckoutFailureKind.reviewRequired) _quote = null;
      if (error.kind == CheckoutFailureKind.unauthorized) {
        widget.onSessionExpired?.call();
      }
      _error = switch (error.kind) {
        CheckoutFailureKind.unauthorized =>
          'Tu sesión venció. Inicia sesión de nuevo para consultar tu pedido.',
        CheckoutFailureKind.throttled =>
          'Espera un momento antes de volver a intentarlo.',
        CheckoutFailureKind.reviewRequired =>
          'Actualiza el resumen para comprobar los precios.',
        CheckoutFailureKind.missing =>
          'Aún no encontramos tu pedido. Comprueba su estado de nuevo.',
        CheckoutFailureKind.unavailable =>
          'No pudimos comprobar tu pedido. Inténtalo de nuevo.',
      };
    } on PurchaseInProgress catch (error) {
      _intent = error.intent;
      _lines = error.intent.lines;
      _quote = null;
      _outcome = CheckoutOutcome(
        error.intent.operationId,
        CheckoutState.pending,
      );
      _error = 'Tienes un pedido pendiente. Comprueba su estado antes de hacer otro.';
    } on CardPaymentFailure {
      _cardSession = null;
      _error = 'No pudimos abrir el pago con tarjeta. Inténtalo de nuevo o elige otro método.';
    } on PurchaseStorageFailure {
      _error = 'No pudimos abrir la compra guardada. Inténtalo de nuevo.';
    } on PurchaseBusy {
      _error = 'Estamos comprobando tu pedido. Espera un momento.';
    } on ArgumentError {
      _error = 'Revisa los productos y las cantidades en tu carrito.';
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _submitting = false;
        });
      }
    }
  }

  (String, Future<void> Function()) get _action {
    if (_error != null) return ('Volver a comprobar', _load);
    if (_outcome?.state == CheckoutState.confirmed) {
      return ('Seguir comprando', _finish);
    }
    if (_outcome?.state == CheckoutState.rejected) {
      return ('Revisar carrito', _finish);
    }
    if (_outcome?.state == CheckoutState.pending) {
      return ('Comprobar pedido', _retry);
    }
    if (_cardSession != null) return ('Ya pagué · Finalizar pedido', _finishCardPayment);
    if (_quote != null) return ('Confirmar pedido', _confirm);
    return (
      'Volver al carrito',
      () async {
        Navigator.of(context).pop();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final action = _action;
    return PopScope(
      canPop: !_submitting,
      child: Scaffold(
        appBar: AppBar(title: const Text('Revisar compra')),
        body: SafeArea(
          child: AnimatedSwitcher(
            duration: AppMotion.stateChange(context),
            child: CheckoutContent(
              key: ValueKey((
                _error != null,
                _outcome?.state,
                _quote != null,
                _busy && _quote == null && _outcome == null,
              )),
              lines: _lines,
              names: _names,
              quote: _quote,
              outcome: _outcome,
              error: _error,
              busy: _busy,
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: FilledButton(
              onPressed: _busy ? null : action.$2,
              child: Text(
                _busy ? 'Procesando…' : action.$1,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
