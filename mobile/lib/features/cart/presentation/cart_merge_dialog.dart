import 'package:flutter/material.dart';

import '../application/cart_drafts.dart';

class CartMergeDialog extends StatelessWidget {
  const CartMergeDialog({super.key});
  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Elige tu carrito'),
    content: const Text(
      'No podemos combinar ambos carritos respetando las cantidades y la moneda. Elige cuál usar.',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Volver'),
      ),
      OutlinedButton(
        onPressed: () => Navigator.pop(context, CartMergeChoice.keepSaved),
        child: const Text('Usar guardado'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, CartMergeChoice.useGuest),
        child: const Text('Usar mi selección'),
      ),
    ],
  );
}
