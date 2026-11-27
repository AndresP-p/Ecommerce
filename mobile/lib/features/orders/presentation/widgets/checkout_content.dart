import 'package:flutter/material.dart';

import '../../application/checkout.dart';
import '../../../../shared/presentation/section_panel.dart';

/// Renders supplied purchase data; network and persistence stay outside this widget.
class CheckoutContent extends StatelessWidget {
  CheckoutContent({
    super.key,
    required List<CheckoutLine> lines,
    required Map<int, String> names,
    required this.quote,
    required this.outcome,
    required this.error,
    required this.busy,
  }) : lines = List.unmodifiable(lines),
       names = Map.unmodifiable(names);
  final List<CheckoutLine> lines;
  final Map<int, String> names;
  final CheckoutQuote? quote;
  final CheckoutOutcome? outcome;
  final String? error;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final quote = this.quote;
    final outcome = this.outcome;
    if (busy && quote == null && outcome == null) {
      return const Center(
        key: ValueKey('loading'),
        child: CircularProgressIndicator(semanticsLabel: 'Consultando compra'),
      );
    }
    final theme = Theme.of(context);
    return Center(
      key: ValueKey((error != null, outcome?.state, quote != null)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (!busy && error == null && outcome == null && lines.isEmpty)
              const Text('No tienes compras pendientes.'),
            if (error != null) ...[
              Semantics(
                liveRegion: true,
                child: Text(
                  error!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
              const SizedBox(height: 24),
            ],
            if (outcome != null) ...[
              if (outcome.state == CheckoutState.confirmed &&
                  outcome.receipt!.orderState != 'cancel') ...[
                Icon(
                  Icons.check_circle_rounded,
                  size: 64,
                  color: const Color(0xff2e7d32),
                  semanticLabel: 'Pedido realizado',
                ),
                const SizedBox(height: 12),
              ],
              Text(switch (outcome.state) {
                CheckoutState.pending => 'Pedido pendiente',
                CheckoutState.rejected => 'Pedido no confirmado',
                CheckoutState.confirmed =>
                  outcome.receipt!.orderState == 'cancel'
                      ? 'Pedido cancelado'
                      : '¡Pedido realizado!',
              }, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 12),
              if (outcome.receipt case final receipt?) ...[
                Text(
                  receipt.reference,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                const Text('Puedes consultar los detalles en Mis pedidos.'),
                const SizedBox(height: 16),
                SectionPanel(
                  title: 'Información de pago',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.credit_card, size: 20, color: Color(0xff2e7d32)),
                          SizedBox(width: 8),
                          Text('Tarjeta · Stripe', style: TextStyle(fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Pagado con tarjeta mediante Stripe.',
                        style: TextStyle(fontSize: 13, color: Color(0xff55524d)),
                      ),
                    ],
                  ),
                ),
              ] else
                Text(
                  outcome.state == CheckoutState.pending
                      ? 'Aún no podemos confirmar tu pedido. Comprueba su estado antes de hacer otro.'
                      : 'No se pudo confirmar el pedido. Revisa los productos antes de intentarlo de nuevo.',
                ),
              const SizedBox(height: 24),
            ],
            if (lines.isNotEmpty) ...[
              SectionPanel(
                title: 'Artículos',
                child: Column(
                  children: [
                    for (var index = 0; index < lines.length; index++) ...[
                      if (index > 0) const Divider(),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              names[lines[index].productId] ??
                                  'Producto #${lines[index].productId}',
                            ),
                          ),
                          const SizedBox(width: 16),
                          Text('× ${lines[index].quantity}'),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
            if (quote != null && outcome == null) ...[
              SectionPanel(
                title: 'Resumen del pedido',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _amount(context, 'Subtotal', quote.untaxed, quote),
                    const SizedBox(height: 12),
                    _amount(context, 'Impuestos', quote.tax, quote),
                    const Divider(),
                    _amount(
                      context,
                      'Total a pagar',
                      quote.total,
                      quote,
                      strong: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Si cambia el precio o la disponibilidad, te avisaremos antes de confirmar.',
              ),
              const SizedBox(height: 24),
              SectionPanel(
                title: 'Pago con tarjeta',
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xfff7f6f3),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xffe6e4df)),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.lock_outline, size: 16, color: Color(0xff2e7d32)),
                          SizedBox(width: 6),
                          Text(
                            'Pago seguro con Stripe',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                              color: Color(0xff2e7d32),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 10),
                      Text(
                        'Al confirmar se abrirá la página segura de Stripe para escribir los datos de tu tarjeta. '
                        'La app nunca ve ni guarda el número. Cuando termines, vuelve aquí y toca «Ya pagué».',
                        style: TextStyle(fontSize: 13, color: Color(0xff55524d)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (lines.isEmpty && outcome == null && error == null)
              const Text(
                'No tienes compras pendientes. Tu carrito está vacío.',
              ),
          ],
        ),
      ),
    );
  }

  Widget _amount(
    BuildContext context,
    String label,
    double value,
    CheckoutQuote quote, {
    bool strong = false,
  }) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    spacing: 16,
    runSpacing: 8,
    children: [
      Text(
        label,
        style: strong ? Theme.of(context).textTheme.titleMedium : null,
      ),
      Text(
        '${value.toStringAsFixed(quote.precision)} ${quote.currency}',
        style: strong
            ? Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700)
            : null,
      ),
    ],
  );
}
