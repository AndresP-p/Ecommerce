import 'package:flutter/material.dart';

import '../../application/order_reader.dart';

String orderState(String state, [String? deliveryState]) =>
    switch ((state, deliveryState)) {
      ('sale', 'full') => 'Entregado',
      ('sale', 'partial') => 'Entregado parcialmente',
      ('sale', 'started') => 'En preparación',
      ('sale', _) => 'Confirmado',
      ('draft', _) => 'Pendiente de confirmación',
      ('sent', _) => 'Presupuesto enviado',
      ('cancel', _) => 'Cancelado',
      _ => 'Estado no disponible',
    };
String invoiceState(String state) => switch (state) {
  'no' => 'Sin factura',
  'to invoice' => 'Pendiente de facturar',
  'invoiced' => 'Facturado',
  'upselling' => 'Por revisar',
  _ => 'Facturación no disponible',
};
String orderMoney(double amount, String currency) =>
    '${amount.toStringAsFixed(2)} $currency';
String orderDate(BuildContext context, DateTime date) {
  final local = date.toLocal();
  return '${MaterialLocalizations.of(context).formatMediumDate(local)} · ${TimeOfDay.fromDateTime(local).format(context)} (${local.timeZoneName})';
}

class OrderContent<T> extends StatelessWidget {
  const OrderContent({
    super.key,
    required this.future,
    required this.retry,
    required this.builder,
    this.onSessionExpired,
  });
  final Future<T> future;
  final VoidCallback retry;
  final VoidCallback? onSessionExpired;
  final Widget Function(BuildContext, T) builder;
  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(
          child: CircularProgressIndicator(
            semanticsLabel: 'Consultando tus pedidos',
          ),
        );
      }
      if (snapshot.hasError) {
        final error = snapshot.error;
        final expired =
            error is OrderFailure &&
            error.kind == OrderFailureKind.unauthorized;
        final throttled =
            error is OrderFailure && error.kind == OrderFailureKind.throttled;
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  expired ? Icons.lock_outline : Icons.cloud_off_outlined,
                  size: 40,
                ),
                const SizedBox(height: 16),
                Text(
                  expired
                      ? 'Tu sesión venció. Vuelve a iniciar sesión para consultar tus pedidos.'
                      : throttled
                      ? 'Hay demasiadas consultas. Espera un momento antes de reintentar.'
                      : 'No pudimos consultar tus pedidos. Comprueba la conexión e inténtalo nuevamente.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: expired
                      ? () {
                          onSessionExpired?.call();
                          Navigator.of(context)
                              .popUntil((route) => route.isFirst);
                        }
                      : retry,
                  child: Text(expired ? 'Volver al catálogo' : 'Reintentar'),
                ),
              ],
            ),
          ),
        );
      }
      return builder(context, snapshot.data as T);
    },
  );
}
