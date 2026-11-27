import 'package:flutter/material.dart';

import '../../domain/entities/category.dart';

/// A lazy horizontal view of the same categories used by the filter sheet.
class CatalogCategoryTabs extends StatelessWidget {
  const CatalogCategoryTabs({
    super.key,
    required this.categories,
    required this.selectedId,
    required this.onChanged,
  });
  final Future<List<Category>> categories;
  final int? selectedId;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Category>>(
    future: categories,
    builder: (context, snapshot) {
      if (!snapshot.hasData || snapshot.hasError) {
        return const SizedBox.shrink();
      }
      final items = snapshot.data!;
      return SizedBox(
        height:
            48 + (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(0, 40),
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          itemCount: items.length + 1,
          itemBuilder: (context, index) {
            final item = index == 0 ? null : items[index - 1];
            final selected = selectedId == item?.id;
            final colors = Theme.of(context).colorScheme;
            return Semantics(
              selected: selected,
              child: TextButton(
                key: ValueKey('category-tab-${item?.id ?? 'all'}'),
                onPressed: () => onChanged(item?.id),
                style: TextButton.styleFrom(
                  foregroundColor: selected
                      ? colors.onSurface
                      : colors.onSurfaceVariant,
                  shape: const RoundedRectangleBorder(),
                  side: BorderSide.none,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: selected ? colors.onSurface : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    item?.name ?? 'Todos',
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
    },
  );
}
