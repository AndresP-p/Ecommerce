import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';

import 'dart:io';
import 'dart:async';

import 'package:ecommerce_mobile/features/orders/application/order_reader.dart';
import 'package:ecommerce_mobile/features/orders/domain/order.dart';
import 'package:ecommerce_mobile/features/orders/presentation/pages/order_history_screen.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ecommerce_mobile/app/storefront_page.dart';
import 'package:ecommerce_mobile/features/cart/application/cart_session.dart';
import 'package:ecommerce_mobile/features/cart/domain/cart.dart';
import 'package:ecommerce_mobile/features/cart/infrastructure/sqlite_cart_drafts.dart';
import 'package:ecommerce_mobile/features/catalog/application/catalog_repository.dart';
import 'package:ecommerce_mobile/features/catalog/application/list_products.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/features/account/application/session.dart';

const _scope = 'https://shop.example/api/';
const _product = Product(
  id: 7,
  name: 'Café',
  indicativePrice: 12.5,
  currency: 'USD',
);
void main() {
  sqfliteFfiInit();
  late Directory directory;
  late String file;
  late SqliteCartDrafts store;
  late CartSession cart;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('cart-ui-');
    file = '${directory.path}/cart.db';
    store = await SqliteCartDrafts.open(
      file,
      databaseFactory: databaseFactoryFfi,
    );
    cart = CartSession(store, _scope);
    await cart.loadGuest();
  });
  tearDown(() async {
    await store.close();
    await File(file).delete();
    await directory.delete();
  });
  testWidgets(
    'required sign-in hides the storefront until the buyer cart is bound',
    (tester) async {
      final identified = Completer<String>();
      await tester.pumpWidget(
        MaterialApp(
          home: StorefrontPage(
            requireSignIn: true,
            listProducts: ListProducts(_Catalog()),
            cartSession: cart,
            login: (_, _) async => const Session('access', 'refresh', 3600),
            identifyBuyer: (_) => identified.future,
          ),
        ),
      );
      expect(find.byType(NavigationBar), findsNothing);
      await tester.enterText(
        find.byKey(const Key('email')),
        'buyer@example.test',
      );
      await tester.enterText(
        find.byKey(const Key('password')),
        'StrongPassword1!',
      );
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
      await tester.pump();
      expect(find.byType(NavigationBar), findsNothing);
      identified.complete('alice');
      await _settle(tester, cart);
      expect(cart.owner, 'buyer:alice');
      expect(find.byType(NavigationBar), findsOneWidget);
    },
  );
  testWidgets(
    'orders stays disabled until post-login cart ownership is ready',
    (tester) async {
      final identified = Completer<String>();
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: StorefrontPage(
            listProducts: ListProducts(_Catalog()),
            cartSession: cart,
            orders: _Orders(),
            login: (_, _) async => const Session('access', 'refresh', 3600),
            identifyBuyer: (_) => identified.future,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DrawerButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cuenta').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('email')),
        'buyer@example.test',
      );
      await tester.enterText(
        find.byKey(const Key('password')),
        'StrongPassword1!',
      );
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pedidos'));
      await tester.pump();
      expect(find.byType(OrderHistoryScreen), findsNothing);
      identified.complete('alice');
      await _settle(tester, cart);
      await tester.tap(find.text('Pedidos'));
      await tester.pumpAndSettle();
      expect(find.byType(OrderHistoryScreen), findsOneWidget);
      expect(find.text('Mis pedidos'), findsOneWidget);
    },
  );
  testWidgets(
    'rejected purchase identity hides buyer cart without deleting it',
    (tester) async {
      await tester.runAsync(() => cart.apply((c) => c.add(_product)));
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: StorefrontPage(
            listProducts: ListProducts(_Catalog()),
            cartSession: cart,
            restoreSession: () async =>
                const Session('access', 'refresh', 3600),
            identifyBuyer: (_) async => 'alice',
            preparePurchase: (_) async =>
                throw const AuthFailure(AuthFailureKind.rejected),
          ),
        ),
      );
      await _settle(tester, cart);
      await tester.tap(find.byTooltip('Ver carrito'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Revisar compra'));
      await _settle(tester, cart);
      expect(cart.owner, 'guest');
      expect(cart.cart.lines, isEmpty);
      expect(
        (await tester.runAsync(() => store.read(_scope, 'buyer:alice')))!
            .lines
            .single
            .quantity,
        1,
      );
    },
  );
  testWidgets(
    'adding and changing quantities reaches durable storage before success',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: StorefrontPage(
            listProducts: ListProducts(_Catalog()),
            cartSession: cart,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('add-to-cart-7')));
      await _settle(tester, cart);
      expect(
        (await tester.runAsync(() => store.read(_scope, 'guest')))!
            .lines
            .single
            .quantity,
        1,
      );
      await tester.tap(find.byTooltip('Ver carrito'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Aumentar cantidad de Café'));
      await _settle(tester, cart);
      expect(
        (await tester.runAsync(() => store.read(_scope, 'guest')))!
            .lines
            .single
            .quantity,
        2,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      final restored = CartSession(store, _scope);
      await tester.runAsync(restored.loadGuest);
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: StorefrontPage(
            listProducts: ListProducts(_Catalog()),
            cartSession: restored,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Ver carrito'));
      await tester.pumpAndSettle();
      expect(find.text('Subtotal: 25.00 USD'), findsOneWidget);
    },
  );
  testWidgets(
    'failed save keeps the displayed cart and does not claim product added',
    (tester) async {
      final raw = await tester.runAsync(
        () => databaseFactoryFfi.openDatabase(
          file,
          options: OpenDatabaseOptions(singleInstance: false),
        ),
      );
      try {
        await tester.runAsync(
          () => raw!.execute(
            "CREATE TRIGGER reject_ui BEFORE INSERT ON cart_lines BEGIN SELECT RAISE(ABORT,'fixture failure'); END",
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: appTheme(),
            home: StorefrontPage(
              listProducts: ListProducts(_Catalog()),
              cartSession: cart,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('add-to-cart-7')));
        await _settle(tester, cart);
        expect(cart.cart.lines, isEmpty);
        expect(find.text('Café agregado al carrito'), findsNothing);
        expect(
          find.text('No pudimos guardar tu carrito. Inténtalo de nuevo.'),
          findsOneWidget,
        );
      } finally {
        await tester.runAsync(() => raw!.close());
      }
    },
  );
  testWidgets(
    'conflicting guest and account carts require a choice without losing either early',
    (tester) async {
      await tester.runAsync(
        () => cart.apply((c) => c.add(_product, quantity: 2)),
      );
      await tester.runAsync(
        () => store.write(_scope, 'buyer:alice', 0, [
          const CartLine(_product, 999),
        ]),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: StorefrontPage(
            listProducts: ListProducts(_Catalog()),
            cartSession: cart,
            restoreSession: () async =>
                const Session('access', 'refresh', 3600),
            identifyBuyer: (_) async => 'alice',
          ),
        ),
      );
      await _settle(tester, cart);
      expect(find.text('Elige tu carrito'), findsOneWidget);
      expect(
        (await tester.runAsync(() => store.read(_scope, 'guest')))!
            .lines
            .single
            .quantity,
        2,
      );
      await tester.tap(find.text('Usar guardado'));
      await _settle(tester, cart);
      expect(cart.owner, 'buyer:alice');
      expect(cart.cart.lines.single.quantity, 999);
      expect(
        (await tester.runAsync(() => store.read(_scope, 'guest')))!.lines,
        isEmpty,
      );
    },
  );
}

Future<void> _settle(WidgetTester tester, CartSession cart) async {
  await tester.pump();
  await tester.runAsync(cart.flush);
  await tester.pumpAndSettle();
}

class _Catalog implements CatalogRepository {
  @override
  Future<List<Product>> list({
    required int offset,
    required int limit,
    int? categoryId,
    String? search,
    int? afterId,
  }) async => [_product];
}

class _Orders implements OrderReader {
  @override
  Future<OrderHistoryPage> list(
    Session session, {
    required int offset,
    required int limit,
    OrderHistoryFilter? filter,
  }) async => OrderHistoryPage([], 0);
  @override
  Future<OrderDetails?> find(Session session, int id) async => null;
}
