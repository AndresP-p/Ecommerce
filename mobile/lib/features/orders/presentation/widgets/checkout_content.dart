import 'package:ecommerce_mobile/shared/presentation/input_rules.dart';
import 'package:flutter/material.dart';

import '../../application/checkout.dart';
import '../../domain/payment_method.dart';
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
    this.paymentMethod = PaymentMethod.bankTransfer,
    this.onPaymentMethodChanged,
    this.transferRefController,
    this.cardNumberController,
    this.cardHolderController,
    this.cardExpiryController,
    this.cardCvvController,
  }) : lines = List.unmodifiable(lines),
       names = Map.unmodifiable(names);
  final List<CheckoutLine> lines;
  final Map<int, String> names;
  final CheckoutQuote? quote;
  final CheckoutOutcome? outcome;
  final String? error;
  final bool busy;
  final PaymentMethod paymentMethod;
  final ValueChanged<PaymentMethod>? onPaymentMethodChanged;
  final TextEditingController? transferRefController;
  final TextEditingController? cardNumberController;
  final TextEditingController? cardHolderController;
  final TextEditingController? cardExpiryController;
  final TextEditingController? cardCvvController;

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
                      Row(
                        children: [
                          Icon(
                            switch (paymentMethod) {
                              PaymentMethod.bankTransfer =>
                                Icons.account_balance,
                              PaymentMethod.creditCard => Icons.credit_card,
                              PaymentMethod.cashOnDelivery =>
                                Icons.local_shipping,
                            },
                            size: 20,
                            color: const Color(0xff2e7d32),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            paymentMethod.title,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        switch (paymentMethod) {
                          PaymentMethod.bankTransfer =>
                            'Por favor realiza la transferencia a Banco Pichincha Cta. Cte. #2100876543 e incluye tu código ${receipt.reference}.',
                          PaymentMethod.creditCard => 'Pedido registrado con pago con tarjeta. La tienda te contactará para completar el cobro.',
                          PaymentMethod.cashOnDelivery => 'Pago contra entrega registrado. Ten listo el valor en efectivo al recibir tu calzado.',
                        },
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xff55524d),
                        ),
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
                title: 'Método de pago',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final method in PaymentMethod.values) ...[
                      RadioListTile<PaymentMethod>(
                        value: method,
                        groupValue: paymentMethod,
                        onChanged: onPaymentMethodChanged == null
                            ? null
                            : (val) => onPaymentMethodChanged!(val!),
                        title: Text(
                          method.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          method.subtitle,
                          style: const TextStyle(fontSize: 12),
                        ),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                      ),
                    ],
                    const SizedBox(height: 8),
                    if (paymentMethod == PaymentMethod.bankTransfer) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xfff7f6f3),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xffe6e4df)),
                        ),
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Datos de cuenta para transferencia:',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              '• Banco: Banco Pichincha\n'
                              '• Cta. Corriente #: 2100876543\n'
                              '• Titular: Calzado Artesanal UTA S.A.S.\n'
                              '• RUC: 1891234567001\n'
                              '• Correo de confirmación: pagos@calzadoartesanal.ec',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                color: Color(0xff55524d),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: transferRefController,
                        inputFormatters: InputRules.reference,
                        maxLength: 64,
                        decoration: const InputDecoration(
                          labelText:
                              'Número de comprobante / Referencia (opcional)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ] else if (paymentMethod == PaymentMethod.creditCard) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xfff7f6f3),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xffe6e4df)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.lock_outline,
                                  size: 16,
                                  color: Color(0xff2e7d32),
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Pasarela de pagos cifrada SSL 256-bit',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                    color: Color(0xff2e7d32),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: cardNumberController,
                              inputFormatters: InputRules.digits,
                              maxLength: 19,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Número de tarjeta',
                                hintText: '4000 1234 5678 9010',
                                border: OutlineInputBorder(),
                                isDense: true,
                                prefixIcon: Icon(Icons.credit_card, size: 20),
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: cardHolderController,
                              inputFormatters: InputRules.name,
                              maxLength: 120,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'Nombre del titular',
                                hintText: 'Como figura en la tarjeta',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: cardExpiryController,
                                    inputFormatters: InputRules.expiry,
                                    maxLength: 5,
                                    keyboardType: TextInputType.datetime,
                                    decoration: const InputDecoration(
                                      labelText: 'Vence (MM/AA)',
                                      hintText: '12/28',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextFormField(
                                    controller: cardCvvController,
                                    inputFormatters: InputRules.digits,
                                    maxLength: 4,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'CVV / CVC',
                                      hintText: '123',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ] else if (paymentMethod ==
                        PaymentMethod.cashOnDelivery) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xfff7f6f3),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xffe6e4df)),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 18,
                              color: Color(0xff625f59),
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Pagas en efectivo al courier al recibir tu pedido en tu domicilio. Ten listo el valor en efectivo.',
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.3,
                                  color: Color(0xff55524d),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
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
