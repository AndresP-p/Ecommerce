import 'package:flutter/material.dart';

import '../../../account/application/session.dart';
import '../../../catalog/application/find_product.dart';
import '../../../catalog/presentation/widgets/product_thumbnail.dart';
import '../../application/order_reader.dart';
import '../../domain/order.dart';
import '../widgets/order_widgets.dart';
import 'order_document_screen.dart';
import '../../../../shared/presentation/section_panel.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({
    super.key,
    required this.reader,
    required this.session,
    required this.orderId,
    this.onSessionExpired,
    this.findProduct,
  });
  final OrderReader reader;
  final Session session;
  final int orderId;
  final VoidCallback? onSessionExpired;
  final FindProduct? findProduct;
  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  late Future<OrderDetails?> _detail;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant OrderDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.accessToken != widget.session.accessToken ||
        oldWidget.reader != widget.reader ||
        oldWidget.orderId != widget.orderId) {
      _load();
    }
  }

  void _load() => _detail = widget.reader.find(widget.session, widget.orderId);
  void _reload() => setState(_load);
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Detalle del pedido'),
      actions: [
        IconButton(
          tooltip: 'Actualizar pedido',
          onPressed: _reload,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: OrderContent<OrderDetails?>(
        future: _detail,
        retry: _reload,
        onSessionExpired: widget.onSessionExpired,
        builder: (context, detail) {
          if (detail == null) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Este pedido no está disponible para tu cuenta.'),
              ),
            );
          }
          final order = detail.header;
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            order.reference,
                            style: Theme.of(context).textTheme.headlineLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -1,
                                ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          orderDate(context, order.issuedAt),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 20),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Chip(
                              avatar: Icon(
                                order.state == 'sale'
                                    ? Icons.check_circle_outline
                                    : Icons.receipt_long_outlined,
                                size: 18,
                              ),
                              label: Text(
                                orderState(order.state, order.deliveryState),
                              ),
                            ),
                            Text(invoiceState(order.invoiceState)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.description_outlined),
                      label: const Text('Ver documento'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => OrderDocumentScreen(detail: detail),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SectionPanel(
                    title: 'Artículos',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (
                          var index = 0;
                          index < detail.lines.length;
                          index++
                        ) ...[
                          if (index > 0)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Divider(height: 1),
                            ),
                          _OrderItem(
                            line: detail.lines[index],
                            findProduct: widget.findProduct,
                            currency: order.currency,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SectionPanel(
                    title: 'Resumen de importes',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Amount(
                          label: 'Subtotal',
                          amount: detail.untaxed,
                          currency: order.currency,
                        ),
                        _Amount(
                          label: 'Impuestos',
                          amount: detail.tax,
                          currency: order.currency,
                        ),
                        const Divider(),
                        _Amount(
                          label: 'Total del pedido',
                          amount: order.total,
                          currency: order.currency,
                          emphasis: true,
                        ),
                      ],
                    ),
                  ),
                  if (detail.transfers.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    SectionPanel(
                      title: 'Entrega',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final transfer in detail.transfers)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                '${transfer.reference} · ${switch (transfer.state) {
                                  'assigned' => 'Reservado',
                                  'done' => 'Completado',
                                  'cancel' => 'Cancelado',
                                  'partially_available' => 'Reserva parcial',
                                  'waiting' => 'Esperando disponibilidad',
                                  'confirmed' => 'En preparación',
                                  _ => 'Estado no disponible',
                                }}',
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}

class _OrderItem extends StatelessWidget {
  const _OrderItem({
    required this.line,
    required this.currency,
    this.findProduct,
  });
  final OrderItem line;
  final FindProduct? findProduct;
  final String currency;
  @override
  Widget build(BuildContext context) {
    final finder = findProduct;
    final content = _description(context);
    if (finder == null || line.productId <= 0) return content;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ProductThumbnail(
          id: line.productId,
          name: line.name,
          findProduct: finder,
        ),
        const SizedBox(width: 12),
        Expanded(child: content),
      ],
    );
  }

  Widget _description(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(line.name, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      Text(
        '${line.quantity % 1 == 0 ? line.quantity.toInt() : line.quantity} × ${orderMoney(line.unitPrice, currency)}',
      ),
      if (line.discountPercent != 0)
        Text('Descuento: ${line.discountPercent}%'),
      const SizedBox(height: 8),
      Text('Importe: ${orderMoney(line.total, currency)}'),
    ],
  );
}

class _Amount extends StatelessWidget {
  const _Amount({
    required this.label,
    required this.amount,
    required this.currency,
    this.emphasis = false,
  });
  final String label, currency;
  final double amount;
  final bool emphasis;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 16,
      runSpacing: 8,
      children: [
        Text(
          label,
          style: emphasis ? Theme.of(context).textTheme.titleLarge : null,
        ),
        Text(
          orderMoney(amount, currency),
          style: emphasis ? Theme.of(context).textTheme.titleLarge : null,
        ),
      ],
    ),
  );
}
