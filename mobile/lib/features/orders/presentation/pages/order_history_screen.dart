import 'package:ecommerce_mobile/shared/presentation/input_rules.dart';
import 'package:flutter/material.dart';

import '../../../account/application/session.dart';
import '../../../catalog/application/find_product.dart';
import '../../../catalog/presentation/widgets/product_thumbnail.dart';
import '../../application/order_reader.dart';
import '../../domain/order.dart';
import 'order_detail_screen.dart';
import '../widgets/order_widgets.dart';
import '../widgets/history_filter_sheet.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({
    super.key,
    required this.reader,
    required this.session,
    this.onSessionExpired,
    this.findProduct,
    this.showAppBar = true,
  });
  final OrderReader reader;
  final Session session;
  final VoidCallback? onSessionExpired;
  final FindProduct? findProduct;
  final bool showAppBar;
  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  late Future<OrderHistoryPage> _page;
  final _reference = TextEditingController();
  final _searchForm = GlobalKey<FormState>();
  final _additional = <OrderSummary>[];
  int? _nextOffset;
  bool _loadingMore = false;
  bool _appendFailed = false;
  OrderHistoryFilter _filter = const OrderHistoryFilter();
  static const _limit = 10;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant OrderHistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.accessToken != widget.session.accessToken ||
        oldWidget.reader != widget.reader) {
      _load();
    }
  }

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  void _search() {
    if (!_searchForm.currentState!.validate()) return;
    final reference = _reference.text.trim();
    if (reference == (_filter.reference ?? '')) return;
    _applyFilter(
      OrderHistoryFilter(
        from: _filter.from,
        before: _filter.before,
        state: _filter.state,
        reference: reference,
      ),
    );
  }

  void _applyFilter(OrderHistoryFilter filter) => setState(() {
    _filter = filter;
    _load();
  });

  void _load() {
    _additional.clear();
    _nextOffset = null;
    _loadingMore = false;
    _appendFailed = false;
    _page = widget.reader.list(
      widget.session,
      offset: 0,
      limit: _limit,
      filter: _filter,
    );
  }

  Future<void> _loadMore(OrderHistoryPage page) async {
    final offset = _nextOffset ?? page.items.length;
    if (_loadingMore || offset >= page.totalCount) return;
    final base = _page;
    setState(() {
      _loadingMore = true;
      _appendFailed = false;
    });
    try {
      final next = await widget.reader.list(
        widget.session,
        offset: offset,
        limit: _limit,
        filter: _filter,
      );
      if (!mounted || !identical(base, _page)) return;
      final known = {
        ...page.items.map((item) => item.id),
        ..._additional.map((item) => item.id),
      };
      setState(() {
        _additional.addAll(next.items.where((item) => known.add(item.id)));
        _nextOffset = next.items.isEmpty
            ? page.totalCount
            : offset + next.items.length;
      });
    } catch (_) {
      if (mounted && identical(base, _page))
        setState(() => _appendFailed = true);
    } finally {
      if (mounted && identical(base, _page))
        setState(() => _loadingMore = false);
    }
  }

  Future<void> _chooseFilters() async {
    final selected = await showModalBottomSheet<OrderHistoryFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => HistoryFilterSheet(initial: _filter),
    );
    if (!mounted || selected == null) return;
    _applyFilter(
      OrderHistoryFilter(
        from: selected.from,
        before: selected.before,
        state: selected.state,
        reference: _filter.reference,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: widget.showAppBar
        ? AppBar(
            title: const Text('Mis pedidos'),
            actions: [
              IconButton(
                tooltip: 'Actualizar pedidos',
                onPressed: () => setState(_load),
                icon: const Icon(Icons.refresh),
              ),
            ],
          )
        : null,
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Form(
                        key: _searchForm,
                        child: TextFormField(
                          key: const Key('history-reference'),
                          controller: _reference,
                          inputFormatters: InputRules.reference,
                          maxLength: 64,
                          decoration: InputDecoration(
                            labelText: 'Buscar por referencia',
                            counterText: '',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _filter.reference?.isNotEmpty == true
                                ? IconButton(
                                    tooltip: 'Quitar búsqueda',
                                    icon: const Icon(Icons.close),
                                    onPressed: () {
                                      _reference.clear();
                                      _search();
                                    },
                                  )
                                : null,
                          ),
                          textInputAction: TextInputAction.search,
                          onFieldSubmitted: (_) => _search(),
                          validator: (value) =>
                              RegExp(r'[\x00-\x1f\x7f-\x9f]')
                                  .hasMatch(value ?? '')
                              ? 'Revisa el número de pedido.'
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      tooltip: 'Filtrar pedidos',
                      onPressed: _chooseFilters,
                      icon: Icon(
                        Icons.tune,
                        fill: _filter.from != null || _filter.state != null
                            ? 1
                            : 0,
                      ),
                    ),
                  ],
                ),
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxHeight < 300 ||
                      MediaQuery.textScalerOf(context).scale(14) > 18) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String?>(
                          value: _filter.state,
                          isDense: true,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: const Color(0xff202223),
                              ),
                          icon: const Icon(Icons.keyboard_arrow_down, size: 20),
                          items: const [
                            DropdownMenuItem(
                              value: null,
                              child: Text('Todos los pedidos'),
                            ),
                            DropdownMenuItem(
                              value: 'sale',
                              child: Text('Confirmados'),
                            ),
                            DropdownMenuItem(
                              value: 'done',
                              child: Text('Entregados'),
                            ),
                            DropdownMenuItem(
                              value: 'draft',
                              child: Text('Cotizaciones'),
                            ),
                          ],
                          onChanged: (newState) {
                            _applyFilter(
                              OrderHistoryFilter(
                                from: _filter.from,
                                before: _filter.before,
                                state: newState,
                                reference: _filter.reference,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  );
                },
              ),
              Expanded(
                child: OrderContent<OrderHistoryPage>(
                  future: _page,
                  retry: () => setState(_load),
                  onSessionExpired: widget.onSessionExpired,
                  builder: (context, page) {
                    final orders = [...page.items, ..._additional];
                    final more =
                        (_nextOffset ?? page.items.length) < page.totalCount;
                    return NotificationListener<ScrollNotification>(
                      onNotification: (event) {
                        if (event is ScrollUpdateNotification &&
                            event.metrics.extentAfter < 200 &&
                            !_appendFailed) {
                          _loadMore(page);
                        }
                        return false;
                      },
                      child: Column(
                        children: [
                          Expanded(
                            child: RefreshIndicator(
                              onRefresh: () async {
                                setState(_load);
                                try {
                                  await _page;
                                } catch (_) {}
                              },
                              child: page.items.isEmpty
                                  ? ListView(
                                      physics:
                                          const AlwaysScrollableScrollPhysics(),
                                      children: [
                                        SizedBox(
                                          height:
                                              MediaQuery.sizeOf(context)
                                                  .height *
                                              0.4,
                                          child: Center(
                                            child: Padding(
                                              padding: const EdgeInsets.all(24),
                                              child: Text(
                                                _filter.isEmpty
                                                    ? 'Todavía no tienes pedidos en esta página.'
                                                    : 'No hay pedidos que coincidan con estos filtros.',
                                                textAlign: TextAlign.center,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    )
                                  : ListView.separated(
                                      physics:
                                          const AlwaysScrollableScrollPhysics(),
                                      padding: const EdgeInsets.all(16),
                                      itemCount: orders.length + (more ? 1 : 0),
                                      separatorBuilder: (_, _) =>
                                          const SizedBox(height: 8),
                                      itemBuilder: (context, index) {
                                        if (index == orders.length) {
                                          return Center(
                                            child: _loadingMore
                                                ? const CircularProgressIndicator(
                                                    semanticsLabel:
                                                        'Cargando pedidos',
                                                  )
                                                : TextButton(
                                                    onPressed: () =>
                                                        _loadMore(page),
                                                    child: Text(
                                                      _appendFailed
                                                          ? 'Reintentar más pedidos'
                                                          : 'Cargar más pedidos',
                                                    ),
                                                  ),
                                          );
                                        }
                                        final order = orders[index];
                                        return Card(
                                          clipBehavior: Clip.antiAlias,
                                          child: InkWell(
                                            onTap: () => Navigator.of(context)
                                                .push(
                                                  MaterialPageRoute<void>(
                                                    builder: (_) =>
                                                        OrderDetailScreen(
                                                          reader: widget.reader,
                                                          session:
                                                              widget.session,
                                                          orderId: order.id,
                                                          findProduct: widget
                                                              .findProduct,
                                                          onSessionExpired: widget
                                                              .onSessionExpired,
                                                        ),
                                                  ),
                                                ),
                                            child: Padding(
                                              padding: const EdgeInsets.all(20),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Wrap(
                                                    spacing: 12,
                                                    runSpacing: 4,
                                                    crossAxisAlignment:
                                                        WrapCrossAlignment
                                                            .center,
                                                    children: [
                                                      Text(
                                                        order.reference,
                                                        style: Theme.of(context)
                                                            .textTheme
                                                            .titleLarge,
                                                      ),
                                                      Chip(
                                                        label: Text(
                                                          orderState(
                                                            order.state,
                                                            order.deliveryState,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  Text(
                                                    orderDate(
                                                      context,
                                                      order.issuedAt,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 8),
                                                  const Divider(),
                                                  Row(
                                                    children: [
                                                      if (widget.findProduct !=
                                                              null &&
                                                          (order.previewProductId ??
                                                                  0) >
                                                              0) ...[
                                                        ProductThumbnail(
                                                          key: ValueKey(
                                                            order
                                                                .previewProductId,
                                                          ),
                                                          id: order
                                                              .previewProductId!,
                                                          name:
                                                              'pedido ${order.reference}',
                                                          findProduct: widget
                                                              .findProduct!,
                                                        ),
                                                        const SizedBox(
                                                          width: 16,
                                                        ),
                                                      ],
                                                      Expanded(
                                                        child: Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            Text(
                                                              'Total',
                                                              style:
                                                                  Theme.of(
                                                                        context,
                                                                      )
                                                                      .textTheme
                                                                      .bodySmall,
                                                            ),
                                                            Text(
                                                              orderMoney(
                                                                order.total,
                                                                order.currency,
                                                              ),
                                                              style:
                                                                  Theme.of(
                                                                        context,
                                                                      )
                                                                      .textTheme
                                                                      .titleLarge,
                                                            ),
                                                            Text(
                                                              'Ver detalle',
                                                              style:
                                                                  Theme.of(
                                                                        context,
                                                                      )
                                                                      .textTheme
                                                                      .bodySmall
                                                                      ?.copyWith(
                                                                        decoration:
                                                                            TextDecoration.underline,
                                                                      ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
