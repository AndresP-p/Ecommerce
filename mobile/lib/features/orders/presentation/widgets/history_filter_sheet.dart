import 'package:flutter/material.dart';

import '../../application/order_reader.dart';
import 'order_widgets.dart';

class HistoryFilterSheet extends StatefulWidget {
  const HistoryFilterSheet({super.key, required this.initial});
  final OrderHistoryFilter initial;
  @override
  State<HistoryFilterSheet> createState() => _HistoryFilterSheetState();
}

class _HistoryFilterSheetState extends State<HistoryFilterSheet> {
  DateTimeRange? _dates;
  String? _state;
  @override
  void initState() {
    super.initState();
    _state = widget.initial.state;
    final from = widget.initial.from?.toLocal();
    final before = widget.initial.before?.toLocal();
    if (from != null && before != null) {
      _dates = DateTimeRange(
        start: from,
        end: before.subtract(const Duration(microseconds: 1)),
      );
    }
  }

  Future<void> _chooseDates() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dates = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: today,
      currentDate: today,
      initialDateRange: _dates,
      helpText: 'Fechas del pedido',
      saveText: 'Usar fechas',
    );
    if (mounted && dates != null) setState(() => _dates = dates);
  }

  void _apply() {
    final end = _dates?.end;
    Navigator.pop(
      context,
      OrderHistoryFilter(
        from: _dates?.start,
        before: end == null ? null : DateTime(end.year, end.month, end.day + 1),
        state: _state,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Filtrar pedidos',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar filtros',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
              initialValue: _state,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Estado'),
              items: [
                const DropdownMenuItem<String>(
                  value: null,
                  child: Text('Todos los estados'),
                ),
                for (final state in const ['draft', 'sent', 'sale', 'cancel'])
                  DropdownMenuItem(
                    value: state,
                    child: Text(orderState(state)),
                  ),
              ],
              onChanged: (value) => setState(() => _state = value),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _chooseDates,
              icon: const Icon(Icons.date_range_outlined),
              label: Text(
                _dates == null
                    ? 'Elegir fechas'
                    : '${MaterialLocalizations.of(context).formatCompactDate(_dates!.start)} – ${MaterialLocalizations.of(context).formatCompactDate(_dates!.end)}',
              ),
            ),
            if (_dates != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => setState(() => _dates = null),
                  child: const Text('Quitar fechas'),
                ),
              ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _apply,
              child: const Text('Aplicar filtros'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () =>
                  Navigator.pop(context, const OrderHistoryFilter()),
              child: const Text('Limpiar filtros'),
            ),
          ],
        ),
      ),
    ),
  );
}
