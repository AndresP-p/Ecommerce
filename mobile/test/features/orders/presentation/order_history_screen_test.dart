import 'package:ecommerce_mobile/features/orders/presentation/widgets/order_widgets.dart';
import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';
import 'package:flutter/material.dart';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/account/application/session.dart';
import 'package:ecommerce_mobile/features/orders/application/order_reader.dart';
import 'package:ecommerce_mobile/features/orders/domain/order.dart';
import 'package:ecommerce_mobile/features/orders/presentation/pages/order_history_screen.dart';

const session = Session('access', 'refresh', 3600);
final order = OrderSummary(
  id: 42,
  reference: 'S0042',
  state: 'sale',
  issuedAt: DateTime.utc(2026, 11, 12),
  currency: 'USD',
  total: 11.5,
  invoiceState: 'to invoice',
);

void main() {
  test('delivery labels follow the confirmed order and cancellation takes precedence', () {
    expect(orderState('draft'), 'Pendiente de confirmación');
    expect(orderState('sale', 'pending'), 'Confirmado');
    expect(orderState('sale', 'started'), 'En preparación');
    expect(orderState('sale', 'partial'), 'Entregado parcialmente');
    expect(orderState('sale', 'full'), 'Entregado');
    expect(orderState('cancel', 'full'), 'Cancelado');
  });
  testWidgets('searches by reference from history and resets independently', (
    tester,
  ) async {
    final reader = Reader()..paginated = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: OrderHistoryScreen(reader: reader, session: session),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('S11'),
      350,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('history-reference')), ' S42 ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(reader.offsets.last, 0);
    expect(reader.filters.last?.reference, 'S42');
    await tester.tap(find.byTooltip('Filtrar pedidos'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('history-reference')), findsOneWidget);
    await tester.tap(find.text('Limpiar filtros'));
    await tester.pumpAndSettle();
    expect(reader.filters.last?.reference, 'S42');
    await tester.tap(find.byTooltip('Quitar búsqueda'));
    await tester.pumpAndSettle();
    expect(reader.filters.last?.toQuery(), isEmpty);
  });
  testWidgets(
    'date picker blocks future days and cancelling filters does not reload',
    (tester) async {
      final reader = Reader();
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: OrderHistoryScreen(reader: reader, session: session),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Filtrar pedidos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elegir fechas'));
      await tester.pumpAndSettle();
      final picker = tester.widget<DateRangePickerDialog>(
        find.byType(DateRangePickerDialog),
      );
      final now = DateTime.now();
      expect(picker.lastDate, DateTime(now.year, now.month, now.day));
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Cerrar filtros'));
      await tester.pumpAndSettle();
      expect(reader.offsets, [0]);
    },
  );
  testWidgets(
    'filter controls remain reachable with large text and keyboard inset',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.8),
              viewInsets: const EdgeInsets.only(bottom: 220),
            ),
            child: child!,
          ),
          home: OrderHistoryScreen(reader: Reader(), session: session),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Filtrar pedidos'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Aplicar filtros'));
      await tester.tap(find.text('Aplicar filtros'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('older orders append at the end of the order list', (
    tester,
  ) async {
    final reader = Reader()..paginated = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: OrderHistoryScreen(reader: reader, session: session),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('S11'),
      100,
      maxScrolls: 40,
      scrollable: find.byType(Scrollable).last,
    );
    expect(reader.offsets.length, greaterThanOrEqualTo(2));
    expect(
      reader.offsets,
      List.generate(reader.offsets.length, (index) => index * 10),
    );
    expect(find.text('S11'), findsOneWidget);
  });
  testWidgets(
    'late response from previous session cannot replace current history',
    (tester) async {
      final reader = DelayedReader();
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: OrderHistoryScreen(reader: reader, session: session),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: OrderHistoryScreen(
            reader: reader,
            session: const Session('other', 'refresh', 3600),
          ),
        ),
      );
      reader.current.complete(OrderHistoryPage([], 0));
      await tester.pumpAndSettle();
      reader.previous.complete(OrderHistoryPage([order], 1));
      await tester.pumpAndSettle();
      expect(find.text('S0042'), findsNothing);
      expect(find.textContaining('Todavía no tienes pedidos'), findsOneWidget);
    },
  );
  testWidgets('detail remains usable on narrow screen with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: OrderHistoryScreen(reader: Reader(), session: session),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('S0042'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Total del pedido'), 200);
    await tester.pumpAndSettle();
    expect(find.text('Total del pedido').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'opens real detail with server amounts and preserves pagination outside list',
    (tester) async {
      final reader = Reader();
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: OrderHistoryScreen(reader: reader, session: session),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('S0042'), findsOneWidget);
      expect(find.text('Cargar más pedidos'), findsNothing);
      await tester.tap(find.text('S0042'));
      await tester.pumpAndSettle();
      expect(reader.lastId, 42);
      expect(find.text('Café'), findsOneWidget);
      expect(find.textContaining('11.50 USD'), findsWidgets);
      expect(find.text('Pendiente de facturar'), findsOneWidget);
    },
  );
  testWidgets(
    'expired session hides orders and offers a deliberate return action',
    (tester) async {
      final reader = Reader()..expired = true;
      var expired = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: OrderHistoryScreen(
            reader: reader,
            session: session,
            onSessionExpired: () => expired = true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('sesión venció'), findsOneWidget);
      expect(find.text('S0042'), findsNothing);
      await tester.tap(find.text('Volver al catálogo'));
      await tester.pumpAndSettle();
      expect(expired, isTrue);
    },
  );
}

class Reader implements OrderReader {
  bool expired = false;
  bool paginated = false;
  final offsets = <int>[];
  final filters = <OrderHistoryFilter?>[];
  int? lastId;
  @override
  Future<OrderHistoryPage> list(
    Session session, {
    required int offset,
    required int limit,
    OrderHistoryFilter? filter,
  }) async {
    if (expired) throw const OrderFailure(OrderFailureKind.unauthorized);
    offsets.add(offset);
    filters.add(filter);
    if (paginated) {
      return OrderHistoryPage(
        List.generate(
          limit,
          (index) => OrderSummary(
            id: offset + index + 1,
            reference: 'S${offset + index + 1}',
            state: 'sale',
            issuedAt: order.issuedAt,
            currency: 'USD',
            total: 11.5,
            invoiceState: 'no',
          ),
        ),
        25,
      );
    }
    return OrderHistoryPage([order], 1);
  }

  @override
  Future<OrderDetails?> find(Session session, int id) async {
    lastId = id;
    return OrderDetails(
      header: order,
      untaxed: 10,
      tax: 1.5,
      lines: [
        const OrderItem(
          productId: 1,
          name: 'Café',
          quantity: 2,
          unitPrice: 5,
          discountPercent: 0,
          subtotal: 10,
          tax: 1.5,
          total: 11.5,
        ),
      ],
      transfers: [],
    );
  }
}

class DelayedReader implements OrderReader {
  final previous = Completer<OrderHistoryPage>();
  final current = Completer<OrderHistoryPage>();
  @override
  Future<OrderHistoryPage> list(
    Session session, {
    required int offset,
    required int limit,
    OrderHistoryFilter? filter,
  }) => session.accessToken == 'access' ? previous.future : current.future;
  @override
  Future<OrderDetails?> find(Session session, int id) async => null;
}
