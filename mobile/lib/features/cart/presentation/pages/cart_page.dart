import 'package:ecommerce_mobile/shared/presentation/input_rules.dart';
import 'package:flutter/material.dart';

import '../../domain/cart.dart';
import '../../../catalog/domain/entities/product.dart';
import '../widgets/cart_line_tile.dart';
import '../../../../shared/presentation/app_motion.dart';

class CartPage extends StatefulWidget {
  const CartPage({
    super.key,
    this.showAppBar = true,
    required this.cart,
    this.onChanged,
    this.onCheckout,
    this.checkoutBusy = false,
    this.onMutate,
    this.busy = false,
    this.loading = false,
    this.unavailable = false,
    this.onRetry,
    this.productPreviewBuilder,
    this.onOpenProduct,
  });
  final Future<bool> Function(void Function(Cart))? onMutate;
  final bool busy, loading, unavailable;
  final Widget Function(Product)? productPreviewBuilder;
  final void Function(Product)? onOpenProduct;
  final VoidCallback? onRetry;
  final VoidCallback? onCheckout;
  final bool checkoutBusy;
  final Cart cart;
  final VoidCallback? onChanged;
  final bool showAppBar;
  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  String? _appliedCoupon;
  double _couponDiscountPercent = 0.0;
  final _couponController = TextEditingController();

  @override
  void dispose() {
    _couponController.dispose();
    super.dispose();
  }

  void _openCouponDialog() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cupón de descuento'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ingresa tu código promocional para aplicar un descuento exclusivo:',
              style: TextStyle(fontSize: 13, color: Color(0xff625f59)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _couponController,
              inputFormatters: InputRules.code,
              maxLength: 64,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Código de cupón',
                hintText: 'Ej. UTA2026',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '💡 Cupones disponibles: UTA2026 (-10%), CALZADO10 (-10%)',
              style: TextStyle(
                fontSize: 12,
                color: Color(0xff2e7d32),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final code = _couponController.text.trim().toUpperCase();
              if (code == 'UTA2026' ||
                  code == 'CALZADO10' ||
                  code == 'BIENVENIDA') {
                setState(() {
                  _appliedCoupon = code;
                  _couponDiscountPercent = 0.10;
                });
                Navigator.of(dialogContext).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('¡Cupón $code aplicado! 10% de descuento.'),
                  ),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Cupón no válido o vencido.')),
                );
              }
            },
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );
  }

  Future<bool> _mutate(void Function(Cart) mutation) async {
    if (widget.busy) return false;
    if (widget.onMutate != null) return widget.onMutate!(mutation);
    setState(() => mutation(widget.cart));
    widget.onChanged?.call();
    return true;
  }

  Future<void> _remove(int productId) async {
    final removed = widget.cart.lines
        .where((line) => line.product.id == productId)
        .firstOrNull;
    if (removed == null ||
        !await _mutate((cart) => cart.remove(productId)) ||
        !mounted) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text('${removed.product.name} quitado del carrito'),
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () async {
            if (!mounted) return;
            try {
              await _mutate(
                (cart) => cart.add(removed.product, quantity: removed.quantity),
              );
            } on ArgumentError {
              messenger.showSnackBar(
                const SnackBar(
                  content: Text(
                    'No se pudo restaurar porque el carrito cambió. Revisa su contenido.',
                  ),
                ),
              );
            }
          },
        ),
      ),
    );
  }

  Future<void> _changeQuantity(int productId, int delta) async {
    await _mutate((cart) {
      final line = cart.lines
          .where((line) => line.product.id == productId)
          .firstOrNull;
      if (line != null) cart.setQuantity(productId, line.quantity + delta);
    });
  }

  Future<void> _setQuantity(int productId, int quantity) async {
    await _mutate((cart) {
      cart.setQuantity(productId, quantity);
    });
  }

  @override
  Widget build(BuildContext context) {
    final lines = widget.cart.lines;
    return Scaffold(
      appBar: widget.showAppBar ? AppBar(title: const Text('Carrito')) : null,
      body: SafeArea(
        child: widget.loading
            ? const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Abriendo carrito',
                ),
              )
            : widget.unavailable
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('No pudimos abrir tu carrito.'),
                    if (widget.onRetry != null)
                      FilledButton(
                        onPressed: widget.onRetry,
                        child: const Text('Reintentar'),
                      ),
                  ],
                ),
              )
            : lines.isEmpty
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Tu carrito está vacío.'),
                    if (widget.onCheckout != null)
                      TextButton(
                        onPressed: widget.checkoutBusy
                            ? null
                            : widget.onCheckout,
                        child: Text(
                          widget.checkoutBusy
                              ? 'Comprobando…'
                              : 'Comprobar compra pendiente',
                        ),
                      ),
                  ],
                ),
              )
            : Column(
                children: [
                  Expanded(
                    child: ListView.separated(
                      itemCount: lines.length,
                      separatorBuilder: (_, _) => const SizedBox.shrink(),
                      itemBuilder: (context, index) {
                        final line = lines[index];
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          child: Dismissible(
                            key: ValueKey('cart-line-${line.product.id}'),
                            direction: widget.busy
                                ? DismissDirection.none
                                : DismissDirection.endToStart,
                            movementDuration: AppMotion.stateChange(context),
                            resizeDuration: AppMotion.feedback(context),
                            confirmDismiss: (_) async {
                              // The transaction owns removal; failure keeps this row.
                              await _remove(line.product.id);
                              return false;
                            },
                            background: Container(
                              alignment: AlignmentDirectional.centerEnd,
                              padding: const EdgeInsets.all(24),
                              color: Theme.of(context)
                                  .colorScheme
                                  .errorContainer,
                              child: Text(
                                'Quitar',
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onErrorContainer,
                                ),
                              ),
                            ),
                            child: CartLineTile(
                              onOpen: widget.onOpenProduct == null
                                  ? null
                                  : () => widget.onOpenProduct!(line.product),
                              line: line,
                              preview: widget.productPreviewBuilder?.call(
                                line.product,
                              ),
                              onDecrease: widget.busy || line.quantity <= 1
                                  ? null
                                  : () => _changeQuantity(line.product.id, -1),
                              onIncrease: widget.busy || line.quantity >= 999
                                  ? null
                                  : () => _changeQuantity(line.product.id, 1),
                              onSetQuantity: widget.busy
                                  ? null
                                  : (qty) => _setQuantity(line.product.id, qty),
                              onRemove: widget.busy
                                  ? null
                                  : () => _remove(line.product.id),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Builder(
                          builder: (context) {
                            final totalPairs = lines.fold<int>(
                              0,
                              (sum, l) => sum + l.quantity,
                            );
                            return Text(
                              '$totalPairs ${totalPairs == 1 ? "par" : "pares"} en total',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                  ),
                            );
                          },
                        ),
                        const SizedBox(height: 6),
                        if (_appliedCoupon != null) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Subtotal original',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              Text(
                                '${widget.cart.indicativeTotal.toStringAsFixed(2)} ${lines.first.product.currency}',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.discount,
                                    size: 16,
                                    color: Color(0xff2e7d32),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Cupón $_appliedCoupon (-10%)',
                                    style: const TextStyle(
                                      color: Color(0xff2e7d32),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.close, size: 16),
                                    tooltip: 'Quitar cupón',
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 24,
                                      minHeight: 24,
                                    ),
                                    onPressed: () => setState(() {
                                      _appliedCoupon = null;
                                      _couponDiscountPercent = 0.0;
                                    }),
                                  ),
                                ],
                              ),
                              Text(
                                '-${(widget.cart.indicativeTotal * _couponDiscountPercent).toStringAsFixed(2)} ${lines.first.product.currency}',
                                style: const TextStyle(
                                  color: Color(0xff2e7d32),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 16,
                            runSpacing: 8,
                            children: [
                              Text(
                                'Total con descuento',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                '${(widget.cart.indicativeTotal * (1 - _couponDiscountPercent)).toStringAsFixed(2)} ${lines.first.product.currency}',
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xff2e7d32),
                                    ),
                              ),
                            ],
                          ),
                        ] else ...[
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 16,
                            runSpacing: 8,
                            children: [
                              Text(
                                'Subtotal',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                '${widget.cart.indicativeTotal.toStringAsFixed(2)} ${lines.first.product.currency}',
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton.icon(
                              onPressed: _openCouponDialog,
                              icon: const Icon(
                                Icons.discount_outlined,
                                size: 16,
                              ),
                              label: const Text(
                                '¿Tienes un cupón de descuento?',
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xfff7f6f3),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xffe8e6df)),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.local_shipping_outlined,
                                size: 16,
                                color: Color(0xff2e7d32),
                              ),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Envío asegurado a todo el Ecuador incluido',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xff2e7d32),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Disponibilidad y total se verifican al confirmar.',
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xff625f59),
                          ),
                        ),
                        if (widget.onCheckout != null) ...[
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: widget.checkoutBusy
                                ? null
                                : widget.onCheckout,
                            child: Text(
                              widget.checkoutBusy
                                  ? 'Preparando…'
                                  : 'Revisar compra',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
