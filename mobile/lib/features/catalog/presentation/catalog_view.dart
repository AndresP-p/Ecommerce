import 'dart:async';

import 'package:flutter/material.dart';

import '../application/catalog_feed.dart';
import '../application/list_products.dart';
import '../application/list_categories.dart';
import '../domain/entities/product.dart';
import '../domain/entities/category.dart';
import 'widgets/catalog_category_tabs.dart';
import 'widgets/catalog_search_controls.dart';
import 'widgets/catalog_layout_menu.dart';

class CatalogView extends StatefulWidget {
  const CatalogView({
    super.key,
    required this.listProducts,
    this.listCategories,
    required this.itemBuilder,
    this.onOpenFavorites,
  });
  final ListProducts listProducts;
  final ListCategories? listCategories;
  final Widget Function(Product, CatalogLayout) itemBuilder;
  final VoidCallback? onOpenFavorites;
  @override
  State<CatalogView> createState() => _CatalogViewState();
}

class _CatalogViewState extends State<CatalogView> with WidgetsBindingObserver {
  late final CatalogFeed _feed;
  final _searchController = TextEditingController();
  final _scroll = ScrollController();
  CatalogLayout _layout = CatalogLayout.compact;
  String? _searchError;
  Future<List<Category>>? _categories;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _categories = widget.listCategories?.call();
    _feed = CatalogFeed(widget.listProducts, onChanged: _changed);
    _scroll.addListener(_maybeLoadMore);
    unawaited(_feed.reset());
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadMore());
  }

  void _maybeLoadMore() {
    if (!mounted ||
        !_scroll.hasClients ||
        _feed.loading ||
        !_feed.hasMore ||
        _feed.error != null) {
      return;
    }
    if (_scroll.position.extentAfter < 280) unawaited(_feed.loadNext());
  }

  void _applySearch({int? categoryId, bool changeCategory = false}) {
    try {
      final request = _feed.reset(
        search: _searchController.text,
        categoryId: changeCategory ? categoryId : _feed.filter.categoryId,
      );
      setState(() => _searchError = null);
      if (_scroll.hasClients) _scroll.jumpTo(0);
      unawaited(request);
      FocusScope.of(context).unfocus();
    } on ArgumentError {
      setState(
        () => _searchError =
            'Usa hasta 120 caracteres, sin caracteres de control.',
      );
    }
  }

  void _clearSearch() {
    _searchController.clear();
    _applySearch();
  }

  Future<void> _refresh() async {
    if (widget.listCategories != null) {
      setState(() {
        _categories = widget.listCategories!();
      });
    }
    if (_feed.loading) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    await _feed.reset(
      search: _feed.filter.search,
      categoryId: _feed.filter.categoryId,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _feed.dispose();
    _scroll.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: _layout == CatalogLayout.grid ? 1120 : 760,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: constraints.maxHeight * .55,
                ),
                child: CatalogSearchControls(
                  controller: _searchController,
                  appliedSearch: _feed.filter.search ?? '',
                  error: _searchError,
                  onSubmit: _applySearch,
                  onClearSearch: _clearSearch,
                  layout: _layout,
                  onLayoutChanged: (layout) => setState(() => _layout = layout),
                  onOpenFavorites: widget.onOpenFavorites,
                  categoryTabs: _categories == null
                      ? null
                      : CatalogCategoryTabs(
                          categories: _categories!,
                          selectedId: _feed.filter.categoryId,
                          onChanged: (id) => _applySearch(
                            categoryId: id,
                            changeCategory: true,
                          ),
                        ),
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _refresh,
                  semanticsLabel: 'Actualizar catálogo',
                  child: _feed.items.isNotEmpty
                      ? _content()
                      : LayoutBuilder(
                          builder: (context, constraints) =>
                              SingleChildScrollView(
                                key: const Key('catalog-refresh-empty'),
                                physics: const AlwaysScrollableScrollPhysics(),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight: constraints.maxHeight,
                                  ),
                                  child: _content(),
                                ),
                              ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _content() {
    if (_feed.items.isEmpty) {
      if (_feed.loading) {
        return const Center(
          child: CircularProgressIndicator(semanticsLabel: 'Cargando catálogo'),
        );
      }
      if (_feed.error != null) {
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'No pudimos cargar el catálogo.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => unawaited(_feed.loadNext()),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        );
      }
      return const Center(
        child: Text(
          'No hay productos para mostrar.',
          textAlign: TextAlign.center,
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final expandedText = MediaQuery.textScalerOf(context).scale(16) > 22;
        final columns = _layout == CatalogLayout.grid && !expandedText
            ? ((constraints.maxWidth - 40) / 160).floor().clamp(1, 4)
            : 1;
        final items = _feed.items;
        final rows = (items.length / columns).ceil();
        return ListView.builder(
          key: const Key('catalog-product-list'),
          physics: const AlwaysScrollableScrollPhysics(),
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          itemCount: rows + 1,
          itemBuilder: (context, row) {
            if (row == rows) return _footer();
            return Padding(
              padding: EdgeInsets.only(
                bottom: _layout == CatalogLayout.compact ? 16 : 28,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var column = 0; column < columns; column++) ...[
                    if (column > 0) const SizedBox(width: 16),
                    Expanded(
                      child: row * columns + column < items.length
                          ? KeyedSubtree(
                              key: ValueKey(
                                'catalog-item-${items[row * columns + column].id}',
                              ),
                              child: widget.itemBuilder(
                                items[row * columns + column],
                                _layout,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _footer() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: _feed.loading
        ? const Center(
            child: CircularProgressIndicator(
              semanticsLabel: 'Cargando más productos',
            ),
          )
        : _feed.error != null
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'No pudimos cargar más productos.',
                textAlign: TextAlign.center,
              ),
              TextButton(
                onPressed: () => unawaited(_feed.loadNext()),
                child: const Text('Reintentar carga'),
              ),
            ],
          )
        : !_feed.hasMore
        ? Center(child: Text('${_feed.items.length} productos mostrados'))
        : const SizedBox.shrink(),
  );
}
