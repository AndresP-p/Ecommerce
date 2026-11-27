import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/entities/category.dart';

class CatalogCategoryPicker extends StatelessWidget {
  const CatalogCategoryPicker({
    super.key,
    required this.categories,
    required this.selectedId,
    required this.onChanged,
    required this.onRetry,
  });
  final Future<List<Category>> categories;
  final int? selectedId;
  final ValueChanged<int?> onChanged;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => FutureBuilder<List<Category>>(
    future: categories,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return OutlinedButton(
          onPressed: onRetry,
          child: const Text('Reintentar categorías'),
        );
      }
      final items = snapshot.data;
      final selected = items?.where((c) => c.id == selectedId).firstOrNull;
      return Tooltip(
        message: selected?.name ?? 'Filtrar categorías',
        child: OutlinedButton(
          key: const Key('catalog-categories'),
          onPressed: items == null
              ? null
              : () async {
                  final choice = await showModalBottomSheet<_CategoryChoice>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    showDragHandle: false,
                    constraints: const BoxConstraints(maxWidth: 640),
                    builder: (context) =>
                        _CategorySheet(items: items, selectedId: selectedId),
                  );
                  if (context.mounted && choice != null) onChanged(choice.id);
                },
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 48),
            padding: EdgeInsets.zero,
          ),
          child: const Icon(Icons.tune, size: 20),
        ),
      );
    },
  );
}

class _CategoryChoice {
  const _CategoryChoice(this.id);
  final int? id;
}

class _CategorySheet extends StatefulWidget {
  const _CategorySheet({required this.items, required this.selectedId});
  final List<Category> items;
  final int? selectedId;
  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final available = math.max(
      0.0,
      media.size.height -
          media.viewInsets.bottom -
          media.padding.top -
          media.padding.bottom,
    );
    final searchable = widget.items.length > 8;
    final desired =
        72.0 + (searchable ? 72 : 0) + (widget.items.length + 1) * 56;
    final height = math.min(available * .65, desired);
    final items = widget.items
        .where(
          (c) => c.name.toLowerCase().contains(_query.trim().toLowerCase()),
        )
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: height,
        child: Column(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: height * .5),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Categorías',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Cerrar categorías',
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    if (searchable)
                      TextField(
                        maxLength: 120,
                        onChanged: (value) => setState(() => _query = value),
                        decoration: const InputDecoration(
                          labelText: 'Buscar categoría',
                          counterText: '',
                          prefixIcon: Icon(Icons.search),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: items.length + 1,
                itemBuilder: (context, index) {
                  final category = index == 0 ? null : items[index - 1];
                  final selected = category?.id == widget.selectedId;
                  return ListTile(
                    title: Text(category?.name ?? 'Todas las categorías'),
                    selected: selected,
                    trailing: selected ? const Icon(Icons.check) : null,
                    onTap: () =>
                        Navigator.pop(context, _CategoryChoice(category?.id)),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
