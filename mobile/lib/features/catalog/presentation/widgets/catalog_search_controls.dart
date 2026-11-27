import 'package:ecommerce_mobile/shared/presentation/input_rules.dart';
import 'package:flutter/material.dart';

import '../../application/favorites_service.dart';
import 'catalog_layout_menu.dart';

/// Keeps the draft separate from the applied query; fetching belongs to the page.
class CatalogSearchControls extends StatelessWidget {
  const CatalogSearchControls({
    super.key,
    required this.controller,
    required this.appliedSearch,
    required this.onSubmit,
    required this.onClearSearch,
    required this.layout,
    required this.onLayoutChanged,
    this.error,
    this.categoryTabs,
    this.onOpenFavorites,
  });
  final TextEditingController controller;
  final String appliedSearch;
  final VoidCallback onSubmit, onClearSearch;
  final CatalogLayout layout;
  final ValueChanged<CatalogLayout> onLayoutChanged;
  final String? error;
  final Widget? categoryTabs;
  final VoidCallback? onOpenFavorites;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    primary: false,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('catalog-search'),
                controller: controller,
                inputFormatters: InputRules.search,
                maxLength: 120,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => onSubmit(),
                decoration: InputDecoration(
                  labelText: 'Buscar productos',
                  hintText: 'Nombre o código',
                  counterText: '',
                  errorText: error,
                  suffixIcon: IconButton(
                    tooltip: 'Buscar productos',
                    onPressed: onSubmit,
                    icon: const Icon(Icons.search),
                  ),
                ),
              ),
            ),
            if (onOpenFavorites != null) ...[
              const SizedBox(width: 4),
              ValueListenableBuilder<Set<int>>(
                valueListenable: FavoritesService.instance.favoritesNotifier,
                builder: (context, favs, _) => IconButton(
                  key: const Key('catalog-favorites-button'),
                  tooltip: 'Mis favoritos',
                  icon: Badge(
                    isLabelVisible: favs.isNotEmpty,
                    label: Text('${favs.length}'),
                    child: const Icon(Icons.favorite_border),
                  ),
                  onPressed: onOpenFavorites,
                ),
              ),
            ],
            const SizedBox(width: 4),
            CatalogLayoutMenu(layout: layout, onChanged: onLayoutChanged),
          ],
        ),
        const SizedBox(height: 8),
        ?categoryTabs,
        Text(
          'Precios orientativos',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (appliedSearch.isNotEmpty) ...[
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: InputChip(
              label: Text(
                'Búsqueda: $appliedSearch',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              tooltip: appliedSearch,
              onDeleted: onClearSearch,
              deleteButtonTooltipMessage: 'Quitar búsqueda',
            ),
          ),
        ],
      ],
    ),
  );
}
