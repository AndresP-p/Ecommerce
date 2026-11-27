import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/cart.dart';

/// A cart line owns layout only; the page owns durable mutations and feedback.
class CartLineTile extends StatelessWidget {
  const CartLineTile({
    super.key,
    required this.line,
    this.preview,
    this.onDecrease,
    this.onIncrease,
    this.onRemove,
    this.onOpen,
    this.onSetQuantity,
  });

  final CartLine line;
  final Widget? preview;
  final VoidCallback? onDecrease, onIncrease, onRemove;
  final VoidCallback? onOpen;
  final ValueChanged<int>? onSetQuantity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final imageWidth = constraints.maxWidth < 360 ? 72.0 : 88.0;
        return Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              if (preview != null)
                Positioned.directional(
                  textDirection: Directionality.of(context),
                  start: 0,
                  top: 0,
                  bottom: 0,
                  width: imageWidth,
                  child: preview!,
                ),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 112),
                child: Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    preview == null ? 12 : imageWidth + 12,
                    8,
                    8,
                    8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        line.product.name,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontSize: 20,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (line.product.attributes.isNotEmpty) ...[
                        Text(
                          line.product.attributes
                              .map(
                                (value) => '${value.attribute}: ${value.value}',
                              )
                              .join(' · '),
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 4),
                      ],
                      Text(
                        'Subtotal: ${line.indicativeSubtotal.toStringAsFixed(2)} ${line.product.currency}',
                      ),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: Wrap(
                          alignment: WrapAlignment.end,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 4,
                          children: [
                            if (onOpen != null)
                              IconButton(
                                tooltip: 'Ver ${line.product.name}',
                                onPressed: onOpen,
                                iconSize: 20,
                                icon: const Icon(Icons.visibility_outlined),
                              ),
                            Container(
                              decoration: BoxDecoration(
                                color: const Color(0xfff7f6f3),
                                border: Border.all(
                                  color: const Color(0xffd9d6ce),
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip:
                                        'Reducir cantidad de ${line.product.name}',
                                    onPressed: onDecrease,
                                    iconSize: 18,
                                    constraints: const BoxConstraints(
                                      minWidth: 36,
                                      minHeight: 36,
                                    ),
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(Icons.remove),
                                  ),
                                  InkWell(
                                    onTap: onSetQuantity == null
                                        ? null
                                        : () async {
                                            final maxAvailable =
                                                (line.product.availablePairs !=
                                                            null &&
                                                        line.product
                                                                .availablePairs! >
                                                            0)
                                                    ? line.product
                                                        .availablePairs!
                                                    : 999;
                                            final controller =
                                                TextEditingController(
                                              text: '${line.quantity}',
                                            );
                                            String? errorText;
                                            final result =
                                                await showDialog<int>(
                                              context: context,
                                              builder: (dialogContext) =>
                                                  StatefulBuilder(
                                                builder:
                                                    (context, setDialogState) =>
                                                        AlertDialog(
                                                  title: Text(
                                                    'Cantidad para ${line.product.name}',
                                                  ),
                                                  content: Column(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      TextField(
                                                        controller: controller,
                                                        autofocus: true,
                                                        keyboardType:
                                                            TextInputType
                                                                .number,
                                                        inputFormatters: [
                                                          FilteringTextInputFormatter
                                                              .digitsOnly,
                                                        ],
                                                        decoration:
                                                            InputDecoration(
                                                          labelText:
                                                              'Pares a ordenar (1–$maxAvailable)',
                                                          errorText: errorText,
                                                          helperText: line
                                                                      .product
                                                                      .availablePairs !=
                                                                  null
                                                              ? 'Disponibles en inventario: ${line.product.availablePairs}'
                                                              : null,
                                                          border:
                                                              const OutlineInputBorder(),
                                                        ),
                                                        onChanged: (val) {
                                                          final n =
                                                              int.tryParse(
                                                            val.trim(),
                                                          );
                                                          if (n != null &&
                                                              (n < 1 ||
                                                                  n >
                                                                      maxAvailable)) {
                                                            setDialogState(() {
                                                              errorText =
                                                                  'Ingresa entre 1 y $maxAvailable pares.';
                                                            });
                                                          } else if (errorText !=
                                                              null) {
                                                            setDialogState(() {
                                                              errorText = null;
                                                            });
                                                          }
                                                        },
                                                      ),
                                                    ],
                                                  ),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () =>
                                                          Navigator.of(
                                                        dialogContext,
                                                      ).pop(),
                                                      child: const Text(
                                                        'Cancelar',
                                                      ),
                                                    ),
                                                    FilledButton(
                                                      onPressed: () {
                                                        final parsed =
                                                            int.tryParse(
                                                          controller.text
                                                              .trim(),
                                                        );
                                                        if (parsed != null &&
                                                            parsed >= 1 &&
                                                            parsed <=
                                                                maxAvailable) {
                                                          Navigator.of(
                                                            dialogContext,
                                                          ).pop(parsed);
                                                        } else {
                                                          setDialogState(() {
                                                            errorText =
                                                                'Ingresa entre 1 y $maxAvailable pares.';
                                                          });
                                                        }
                                                      },
                                                      child: const Text(
                                                        'Guardar',
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                            if (result != null &&
                                                result != line.quantity) {
                                              onSetQuantity!(result);
                                            }
                                          },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      child: Semantics(
                                        label:
                                            'Cantidad de ${line.product.name}: ${line.quantity}',
                                        child: ExcludeSemantics(
                                          child: Text(
                                            '${line.quantity}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip:
                                        'Aumentar cantidad de ${line.product.name}',
                                    onPressed: onIncrease,
                                    iconSize: 18,
                                    constraints: const BoxConstraints(
                                      minWidth: 36,
                                      minHeight: 36,
                                    ),
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(Icons.add),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              tooltip: 'Quitar ${line.product.name}',
                              color: theme.colorScheme.error,
                              onPressed: onRemove,
                              iconSize: 22,
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
