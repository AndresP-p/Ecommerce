import 'dart:async';

import 'package:ecommerce_mobile/app/storefront_page.dart';
import 'package:ecommerce_mobile/features/catalog/application/catalog_repository.dart';
import 'package:ecommerce_mobile/features/catalog/application/list_products.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/account/application/session.dart';
import 'package:ecommerce_mobile/features/orders/application/checkout.dart';
import 'package:ecommerce_mobile/features/orders/application/purchase_confirmation.dart';
import 'package:ecommerce_mobile/features/orders/application/purchase_intents.dart';
import 'package:ecommerce_mobile/features/cart/domain/cart.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/features/orders/presentation/pages/checkout_page.dart';
import 'package:ecommerce_mobile/features/orders/presentation/widgets/checkout_content.dart';
import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';

const _operation = '4a2b581d-3bd3-41ba-8a30-c77155701983';
const _session = Session('access', 'refresh', 3600);

void main() {
  testWidgets('card selection expands fields without replacing checkout', (
    tester,
  ) async {
    final gateway = _Gateway();
    await tester.pumpWidget(
      MaterialApp(
        home: CheckoutPage(
          confirmation: _confirmation(_Intents(), gateway),
          session: _session,
          items: _items,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final content = find.byType(CheckoutContent);
    final original = tester.element(content);
    final card = find.text('Tarjeta de Crédito / Débito');
    await tester.scrollUntilVisible(
      card,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(tester.element(content), same(original));
    expect(find.text('Número de tarjeta'), findsOneWidget);
    expect(gateway.quotes, 1);
  });
  testWidgets('empty cart recovery explicitly reports no pending purchase', (
    tester,
  ) async {
    final gateway = _Gateway();
    await tester.pumpWidget(
      MaterialApp(
        home: CheckoutPage(
          confirmation: _confirmation(_Intents(), gateway),
          session: _session,
          items: const [],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No tienes compras pendientes.'), findsOneWidget);
    expect(gateway.quotes, 0);
    expect(gateway.confirmations, 0);
  });

  testWidgets(
    'storefront authenticates, confirms and consumes purchased cart only',
    (tester) async {
      final gateway = _Gateway();
      final store = _Intents();
      var preparations = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: StorefrontPage(
            listProducts: ListProducts(_Catalog()),
            login: (email, password) async => _session,
            preparePurchase: (session) async {
              expect(session, same(_session));
              preparations++;
              return _confirmation(store, gateway);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('add-to-cart-7')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Ver carrito'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Revisar compra'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('email')),
        'buyer@example.com',
      );
      await tester.enterText(find.byKey(const Key('password')), 'Secret123!');
      await tester.pump();
      await tester.tap(find.text('Iniciar sesión'));
      await tester.pumpAndSettle();
      expect(preparations, 1);
      expect(find.text('Confirmar pedido'), findsOneWidget);
      await tester.tap(find.text('Confirmar pedido'));
      await tester.pumpAndSettle();
      expect(find.text('¿Confirmar tu pedido?'), findsOneWidget);
      await tester.tap(find.text('Confirmar y pagar'));
      await tester.pump();
      gateway.sent.complete(
        const CheckoutOutcome(
          _operation,
          CheckoutState.confirmed,
          receipt: CheckoutReceipt(42, 'S0042', 'sale'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('¡Pedido realizado!'), findsOneWidget);
      await tester.tap(find.text('Seguir comprando'));
      await tester.pumpAndSettle();
      expect(find.text('Tu carrito está vacío.'), findsOneWidget);
      expect(store.saved, isNull);
      expect(gateway.confirmations, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'review keeps confirmation reachable on a narrow screen with enlarged text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: CheckoutPage(
            confirmation: _confirmation(_Intents(), _Gateway()),
            session: _session,
            items: _items,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Confirmar pedido'), findsOneWidget);
      expect(
        tester.getBottomRight(find.byType(FilledButton)).dy,
        lessThanOrEqualTo(760),
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'review shows native amount and lost response stays pending until real recovery',
    (tester) async {
      final store = _Intents();
      final gateway = _Gateway();
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: CheckoutPage(
            confirmation: _confirmation(store, gateway),
            session: _session,
            items: _items,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('23.00 USD'), findsOneWidget);
      await tester.tap(find.text('Confirmar pedido'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmar y pagar'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(gateway.confirmations, 1);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Procesando…'),
            )
            .onPressed,
        isNull,
      );
      gateway.sent.complete(
        const CheckoutOutcome(_operation, CheckoutState.pending),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pedido pendiente'), findsOneWidget);
      expect(find.text('¡Pedido realizado!'), findsNothing);
      expect(store.saved, isNotNull);
      await tester.tap(find.text('Comprobar pedido'));
      await tester.pumpAndSettle();
      expect(find.text('S0042'), findsOneWidget);
      expect(gateway.confirmations, 1);
      expect(gateway.retries, 1);
      expect(
        store.saved,
        isNotNull,
        reason: 'Receipt must be acknowledged before clearing the intention',
      );
    },
  );
  testWidgets(
    'an existing pending operation is not quoted or submitted as a new purchase',
    (tester) async {
      final store = _Intents()
        ..saved = PurchaseIntent(
          'https://shop.example/api',
          'alice',
          _operation,
          [const CheckoutLine(7, 2)],
        );
      final gateway = _Gateway()
        ..savedOutcome = const CheckoutOutcome(
          _operation,
          CheckoutState.pending,
        );
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: CheckoutPage(
            confirmation: _confirmation(store, gateway),
            session: _session,
            items: _items,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pedido pendiente'), findsOneWidget);
      expect(gateway.quotes, 0);
      expect(gateway.confirmations, 0);
    },
  );
}

final _items = [
  const CartLine(
    Product(
      id: 7,
      name: 'Producto con descripción comercial real',
      indicativePrice: 10,
      currency: 'USD',
    ),
    2,
  ),
];
PurchaseConfirmation _confirmation(_Intents store, _Gateway gateway) =>
    PurchaseConfirmation(
      checkout: gateway,
      intents: store,
      scope: 'https://shop.example/api',
      buyerId: 'alice',
      newOperationId: () => _operation,
    );

final class _Intents implements PurchaseIntents {
  PurchaseIntent? saved;
  @override
  Future<PurchaseIntent?> read(String scope, String buyerId) async => saved;
  @override
  Future<PurchaseIntent> reserve(PurchaseIntent proposed) async =>
      saved ??= proposed;
  @override
  Future<bool> clear(PurchaseIntent intent, {bool consumeCart = false}) async {
    saved = null;
    return true;
  }
}

final class _Gateway implements Checkout {
  int quotes = 0, confirmations = 0, retries = 0;
  final sent = Completer<CheckoutOutcome>();
  CheckoutOutcome? savedOutcome;
  @override
  Future<CheckoutQuote> quote(Session session, List<CheckoutLine> lines) async {
    quotes++;
    return CheckoutQuote(
      currency: 'USD',
      precision: 2,
      untaxed: 20,
      tax: 3,
      total: 23,
      acceptanceToken: 'accepted',
      expiresAt: DateTime.utc(2030),
    );
  }

  @override
  Future<CheckoutOutcome> confirm(
    Session session,
    String operationId,
    List<CheckoutLine> lines,
    String acceptanceToken,
  ) {
    confirmations++;
    return sent.future;
  }

  @override
  Future<CheckoutOutcome?> status(Session session, String operationId) async =>
      savedOutcome;
  @override
  Future<CheckoutOutcome> retry(Session session, String operationId) async {
    retries++;
    return CheckoutOutcome(
      operationId,
      CheckoutState.confirmed,
      receipt: const CheckoutReceipt(42, 'S0042', 'sale'),
    );
  }
}

final class _Catalog implements CatalogRepository {
  @override
  Future<List<Product>> list({
    required int offset,
    required int limit,
    int? categoryId,
    String? search,
    int? afterId,
  }) async => [_items.single.product];
}
