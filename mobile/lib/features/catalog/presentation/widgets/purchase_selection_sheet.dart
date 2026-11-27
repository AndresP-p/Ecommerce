import 'package:flutter/material.dart';

import '../../../cart/domain/purchase_selection.dart';
import '../../application/variant_reader.dart';
import '../../domain/entities/product.dart';

class PurchaseSelectionSheet extends StatefulWidget {
  const PurchaseSelectionSheet({
    super.key,
    required this.product,
    required this.reader,
    required this.onAdd,
    this.header = const [],
    this.footer = const [],
    this.embedded = false,
  });

  final Product product;
  final List<Widget> header, footer;
  final bool embedded;
  final VariantReader reader;
  final Future<bool> Function(PurchaseSelection, List<Product>) onAdd;

  @override
  State<PurchaseSelectionSheet> createState() => _PurchaseSelectionSheetState();
}

class _PurchaseSelectionSheetState extends State<PurchaseSelectionSheet> {
  static const _pageSize = 50;
  final _variants = <Product>[];
  final _quantities = <int, int>{};
  PurchasePresentation _presentation = PurchasePresentation.single;
  int _count = 1;
  bool _loading = false;
  bool _loadFailed = false;
  bool _hasMore = true;
  bool _saving = false;
  bool _checkingStock = false;
  bool _saveFailed = false;

  PurchaseSelection get _selection => PurchaseSelection(
    presentation: _presentation,
    count: _presentation == PurchasePresentation.single
        ? _quantities.values
              .fold(0, (sum, quantity) => sum + quantity)
              .clamp(1, 999)
        : _count,
    quantitiesByVariant: _quantities,
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final page = await widget.reader.listVariants(
        widget.product.templateId!,
        afterId: _variants.isEmpty ? null : _variants.last.id,
        limit: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        _variants.addAll(page);
        _hasMore = page.length == _pageSize;
      });
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _changeQuantity(int id, int change) {
    setState(() {
      final quantity = (_quantities[id] ?? 0) + change;
      if (quantity == 0) {
        _quantities.remove(id);
      } else {
        _quantities[id] = quantity;
      }
    });
  }

  Future<void> _increment(Product variant) async {
    if (_checkingStock || _saving) return;
    setState(() => _checkingStock = true);
    try {
      final page = await widget.reader.listVariants(
        widget.product.templateId!,
        afterId: variant.id > 1 ? variant.id - 1 : null,
        limit: 1,
      );
      if (!mounted) return;
      final current = page.where((item) => item.id == variant.id).firstOrNull;
      if (current != null) {
        setState(() {
          _variants[_variants.indexWhere((item) => item.id == variant.id)] =
              current;
        });
      }
      if ((current?.availablePairs ?? 0) <= (_quantities[variant.id] ?? 0)) {
        _stockNotice('Stock insuficiente para esta talla.');
        return;
      }
      _changeQuantity(variant.id, 1);
    } catch (_) {
      if (mounted)
        _stockNotice('No pudimos consultar el stock. Inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _checkingStock = false);
    }
  }

  void _stockNotice(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _incrementBundle() async {
    if (_checkingStock || _saving) return;
    setState(() => _checkingStock = true);
    try {
      final needed = (_count + 1) * _presentation.units;
      var available = 0;
      int? cursor;
      while (available < needed) {
        final page = await widget.reader.listVariants(
          widget.product.templateId!,
          afterId: cursor,
          limit: _pageSize,
        );
        if (!mounted) return;
        available += page.fold<int>(
          0,
          (sum, item) => sum + (item.availablePairs ?? 0),
        );
        if (page.length < _pageSize) break;
        cursor = page.last.id;
      }
      if (available < needed) {
        _stockNotice('Stock insuficiente para sumar otra presentación.');
      } else {
        setState(() => _count++);
      }
    } catch (_) {
      if (mounted)
        _stockNotice('No pudimos consultar el stock. Inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _checkingStock = false);
    }
  }

  Future<void> _add() async {
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    try {
      final saved = await widget.onAdd(
        _selection,
        List.unmodifiable(_variants),
      );
      if (!mounted) return;
      if (saved && widget.embedded) {
        setState(() => _quantities.clear());
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Agregado al carrito')));
      } else if (saved) {
        await Navigator.of(context).maybePop();
      } else {
        setState(() => _saveFailed = true);
      }
    } catch (_) {
      if (mounted) setState(() => _saveFailed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  double get _indicativeTotal {
    if (_presentation == PurchasePresentation.single && _quantities.isEmpty)
      return 0;
    if (_variants.isEmpty) {
      return widget.product.indicativePrice * _selection.totalUnits;
    }
    var total = 0.0;
    var assigned = 0;
    for (final entry in _quantities.entries) {
      final v = _variants.where((item) => item.id == entry.key).firstOrNull;
      final price = v?.indicativePrice ?? widget.product.indicativePrice;
      total += price * entry.value;
      assigned += entry.value;
    }
    final remaining = _selection.totalUnits - assigned;
    if (remaining > 0) {
      total += widget.product.indicativePrice * remaining;
    }
    return total;
  }

  String _sizeLabel(Product variant) => variant.attributes.isEmpty
      ? (variant.templateId == widget.product.templateId &&
                variant.name == widget.product.name
            ? 'Sin talla'
            : variant.name)
      : variant.attributes.map((value) => value.value).join(' · ');

  Widget _sizeChip(Product variant, int remaining) {
    final name = _sizeLabel(variant);
    final colors = Theme.of(context).colorScheme;
    final quantity = _quantities[variant.id] ?? 0;
    final soldOut = (variant.availablePairs ?? 0) <= 0;
    return FilterChip(
      key: ValueKey('size-${variant.id}'),
      label: Text(name),
      selected: quantity > 0,
      selectedColor: colors.primaryContainer,
      checkmarkColor: colors.onPrimaryContainer,
      labelStyle: quantity > 0
          ? TextStyle(color: colors.onPrimaryContainer)
          : null,
      onSelected:
          _saving ||
              _checkingStock ||
              (quantity == 0 && (soldOut || remaining == 0))
          ? null
          : (selected) => selected
                ? _increment(variant)
                : _changeQuantity(variant.id, -quantity),
    );
  }

  Widget _sizeQuantity(Product variant, int remaining) {
    final name = _sizeLabel(variant);
    final quantity = _quantities[variant.id]!;
    final stock = variant.availablePairs;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name == 'Sin talla'
                  ? name
                  : 'Talla $name'.replaceFirst('Talla Talla ', 'Talla '),
            ),
          ),
          IconButton(
            tooltip: 'Quitar un par a $name',
            onPressed: _saving ? null : () => _changeQuantity(variant.id, -1),
            icon: const Icon(Icons.remove, size: 18),
          ),
          Text('$quantity'),
          IconButton(
            tooltip: 'Sumar un par a $name',
            onPressed:
                _saving ||
                    _checkingStock ||
                    remaining == 0 ||
                    quantity >= (stock ?? 0)
                ? null
                : () => _increment(variant),
            icon: const Icon(Icons.add, size: 18),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selection = _selection;
    final remaining = selection.remainingUnits;
    final byPair = _presentation == PurchasePresentation.single;
    final knownStock = _variants.fold<int>(
      0,
      (total, variant) => total + (variant.availablePairs ?? 0),
    );
    final sizes = [..._variants]
      ..sort((left, right) {
        final a = _sizeLabel(left);
        final b = _sizeLabel(right);
        final numberA = num.tryParse(a);
        final numberB = num.tryParse(b);
        if (numberA != null && numberB != null) {
          return numberA.compareTo(numberB);
        }
        if (numberA != null) return -1;
        if (numberB != null) return 1;
        return a.compareTo(b);
      });
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverList.list(
                    children: [
                      ...widget.header,
                      Text(
                        'Presentación',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final option in PurchasePresentation.values)
                            ChoiceChip(
                              label: Text(
                                switch (option) {
                                  PurchasePresentation.single => 'Pares',
                                  PurchasePresentation.halfDozen =>
                                    'Media docena',
                                  PurchasePresentation.dozen => 'Docena',
                                },
                                style: TextStyle(
                                  fontWeight: _presentation == option
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                              selected: _presentation == option,
                              selectedColor: const Color(0xffe6e3dc),
                              backgroundColor: const Color(0xfff1efea),
                              side: BorderSide(
                                color: _presentation == option
                                    ? const Color(0xff817d75)
                                    : const Color(0xffd9d6ce),
                              ),
                              onSelected: _saving || _checkingStock
                                  ? null
                                  : (selected) {
                                      if (!selected) return;
                                      setState(() {
                                        _presentation = option;
                                        _count = 1;
                                        _quantities.clear();
                                      });
                                    },
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        switch (_presentation) {
                          PurchasePresentation.single => 'Selecciona las tallas y ajusta los pares de cada una.',
                          PurchasePresentation.halfDozen =>
                            '1 media docena = 6 pares',
                          PurchasePresentation.dozen => '1 docena = 12 pares',
                        },
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: const Color(0xff625f59)),
                      ),
                      const SizedBox(height: 12),
                      if (_presentation != PurchasePresentation.single)
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text(
                              switch (_presentation) {
                                PurchasePresentation.single =>
                                  'Cantidad de pares',
                                PurchasePresentation.halfDozen =>
                                  'Cantidad de medias docenas',
                                PurchasePresentation.dozen =>
                                  'Cantidad de docenas',
                              },
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Container(
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.surface,
                                border: Border.all(
                                  color: const Color(0xffd9d6ce),
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Quitar una presentación',
                                    iconSize: 18,
                                    constraints: const BoxConstraints(
                                      minWidth: 36,
                                      minHeight: 36,
                                    ),
                                    padding: EdgeInsets.zero,
                                    onPressed:
                                        !_saving &&
                                            !_checkingStock &&
                                            _count > 1 &&
                                            selection.assignedUnits <=
                                                selection.totalUnits -
                                                    _presentation.units
                                        ? () => setState(() => _count--)
                                        : null,
                                    icon: const Icon(Icons.remove),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    child: Text(
                                      '$_count',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Sumar una presentación',
                                    iconSize: 18,
                                    constraints: const BoxConstraints(
                                      minWidth: 36,
                                      minHeight: 36,
                                    ),
                                    padding: EdgeInsets.zero,
                                    onPressed:
                                        !_saving &&
                                            !_checkingStock &&
                                            (_count + 1) *
                                                    _presentation.units <=
                                                knownStock.clamp(0, 999)
                                        ? _incrementBundle
                                        : null,
                                    icon: const Icon(Icons.add),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      const SizedBox(height: 8),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Total de pares',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: const Color(0xff625f59)),
                          ),
                          Text(
                            '${selection.totalUnits}',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (!byPair)
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            remaining == 0
                                ? '${selection.totalUnits} pares asignados'
                                : 'Pares por asignar: $remaining de ${selection.totalUnits}',
                          ),
                        ),
                      const SizedBox(height: 12),
                      const Divider(),
                      const SizedBox(height: 6),
                      Text(
                        'Tallas',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                  ),
                  SliverToBoxAdapter(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final variant in sizes)
                          _sizeChip(
                            variant,
                            byPair ? 999 - selection.assignedUnits : remaining,
                          ),
                      ],
                    ),
                  ),
                  if (_loading || _loadFailed || _hasMore || _variants.isEmpty)
                    SliverToBoxAdapter(
                      child: _loading
                          ? const LinearProgressIndicator(
                              semanticsLabel: 'Cargando tallas',
                            )
                          : _loadFailed || _hasMore
                          ? TextButton(
                              onPressed: _saving ? null : _load,
                              child: Text(
                                _loadFailed ? 'Reintentar carga' : 'Más tallas',
                              ),
                            )
                          : const Text('Este modelo no está disponible.'),
                    ),
                  SliverList.list(
                    children: [
                      for (final variant in sizes)
                        if (_quantities.containsKey(variant.id))
                          _sizeQuantity(
                            variant,
                            byPair ? 999 - selection.assignedUnits : remaining,
                          ),
                    ],
                  ),
                  if (widget.footer.isNotEmpty)
                    SliverList.list(children: widget.footer),
                  if (_saveFailed)
                    SliverToBoxAdapter(
                      child: Semantics(
                        liveRegion: true,
                        child: const Text(
                          'No se pudo agregar la selección. Revisa las cantidades o vuelve a intentarlo.',
                        ),
                      ),
                    ),
                ],
              ),
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                final isCompactOrZoomed =
                    constraints.maxWidth < 300 ||
                    MediaQuery.textScalerOf(context).scale(14) > 18;
                if (isCompactOrZoomed) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: FilledButton(
                      onPressed:
                          !_saving && !_checkingStock && selection.isComplete
                          ? _add
                          : null,
                      child: Text(
                        _saving ? 'Agregando…' : 'Agregar al carrito',
                      ),
                    ),
                  );
                }
                return Container(
                  padding: const EdgeInsets.only(top: 12),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Color(0xffd9d6ce))),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${_indicativeTotal.toStringAsFixed(2)} ${widget.product.currency}',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 22,
                                    color: const Color(0xff202223),
                                  ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      FilledButton(
                        key: const Key('add-selection-button'),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xff202223),
                          foregroundColor: const Color(0xfffaf9f6),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 14,
                          ),
                        ),
                        onPressed:
                            !_saving && !_checkingStock && selection.isComplete
                            ? _add
                            : null,
                        child: Text(
                          _saving ? 'Agregando…' : 'Agregar al carrito',
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
