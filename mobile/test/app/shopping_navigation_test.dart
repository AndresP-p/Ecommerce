import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';

import 'dart:async';

import 'package:ecommerce_mobile/features/account/application/session.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/catalog/application/catalog_repository.dart';
import 'package:ecommerce_mobile/features/catalog/application/list_products.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/app/storefront_page.dart';
import 'package:ecommerce_mobile/features/cart/application/cart_drafts.dart';
import 'package:ecommerce_mobile/features/cart/application/cart_session.dart';
import 'package:ecommerce_mobile/features/cart/domain/cart.dart';

void main() {
  testWidgets('orders keep the bottom navigation and switch directly to the cart', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: appTheme(),
      home: StorefrontPage(listProducts: ListProducts(_Catalog())),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pedidos'));
    await tester.pumpAndSettle();
    expect(find.text('Mis pedidos'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 2);
    await tester.tap(find.byTooltip('Ver carrito'));
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 1);
  });

  testWidgets(
    'late add persistence cannot show a catalog notice over the cart',
    (tester) async {
      final store = _DelayedDrafts();
      final cart = CartSession(store, 'https://shop.test/api/');
      await cart.loadGuest();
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
      await tester.tap(find.byKey(const ValueKey('add-to-cart-1')));
      await tester.pump();
      await tester.tap(find.byTooltip('Ver carrito'));
      store.save.complete();
      await tester.pumpAndSettle();
      expect(find.text('Subtotal: 12.50 USD'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('restoration blocks sign in until server renewal is resolved', (
    tester,
  ) async {
    final restored = Completer<Session?>();
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: StorefrontPage(
          listProducts: ListProducts(_Catalog()),
          login: (_, _) async => const Session('a', 'r', 3600),
          logout: (_) async {},
          restoreSession: () => restored.future,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DrawerButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cuenta').last);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Iniciar sesión'),
          )
          .onPressed,
      isNull,
    );
    restored.complete(const Session('restored', 'renewed', 3600));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Cerrar sesión en todos los dispositivos'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(
      find.text('Cerrar sesión en todos los dispositivos'),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Iniciar sesión'), findsNothing);
  });
  testWidgets(
    'temporary restore failure offers explicit retry without fake sign in',
    (tester) async {
      var attempts = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: StorefrontPage(
            listProducts: ListProducts(_Catalog()),
            login: (_, _) async => const Session('a', 'r', 3600),
            logout: (_) async {},
            restoreSession: () async {
              attempts++;
              if (attempts == 1) {
                throw const AuthFailure(AuthFailureKind.unavailable);
              }
              return const Session('restored', 'renewed', 3600);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DrawerButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cuenta').last);
      await tester.pumpAndSettle();
      expect(
        find.text('No pudimos recuperar tu sesión. Inténtalo de nuevo.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Reintentar sesión'));
      await tester.pumpAndSettle();
      expect(attempts, 2);
      await tester.scrollUntilVisible(
        find.text('Cerrar sesión en todos los dispositivos'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(
        find.text('Cerrar sesión en todos los dispositivos'),
        findsOneWidget,
      );
    },
  );

  WidgetController.hitTestWarningShouldBeFatal = true;
  testWidgets(
    'cart is a stable bottom destination and keeps quantities across sections',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: appTheme(),
            home: StorefrontPage(listProducts: ListProducts(_Catalog())),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(NavigationBar), findsOneWidget);
        await tester.ensureVisible(find.byKey(const ValueKey('add-to-cart-1')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('add-to-cart-1')));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Ver carrito'));
        await tester.pumpAndSettle();
        expect(find.text('Subtotal: 12.50 USD'), findsOneWidget);
        expect(find.byType(NavigationBar), findsOneWidget);
        await tester.tap(find.byTooltip('Aumentar cantidad de Café'));
        await tester.pumpAndSettle();
        expect(
          find.bySemanticsLabel(RegExp('2 unidades en el carrito')),
          findsOneWidget,
        );
        await tester.tap(find.text('Catálogo').last);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Ver carrito'));
        await tester.pumpAndSettle();
        expect(find.text('Subtotal: 25.00 USD'), findsOneWidget);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await tester.tap(find.byTooltip('Quitar Café'));
        await tester.pumpAndSettle();
        expect(find.text('Tu carrito está vacío.'), findsOneWidget);
        expect(
          find.bySemanticsLabel(RegExp('0 unidades en el carrito')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    },
  );
  testWidgets(
    'wide layout uses a navigation rail instead of stretching phone controls',
    (tester) async {
      tester.view.physicalSize = const Size(1100, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: StorefrontPage(listProducts: ListProducts(_Catalog())),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'hidden catalogue loading does not keep animations ticking in the cart',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: StorefrontPage(listProducts: ListProducts(_PendingCatalog())),
        ),
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Ver carrito'));
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 1),
      );
      expect(find.text('Tu carrito está vacío.'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );
}

class _DelayedDrafts implements CartDrafts {
  final save = Completer<void>();
  CartDraft draft = CartDraft(0, []);
  @override
  Future<CartDraft> read(String scope, String owner) async => draft;
  @override
  Future<CartDraft> write(
    String scope,
    String owner,
    int expectedRevision,
    List<CartLine> lines,
  ) async {
    await save.future;
    return draft = CartDraft(expectedRevision + 1, lines);
  }

  @override
  Future<CartDraft> adoptGuest(
    String scope,
    String buyerId, {
    CartMergeChoice choice = CartMergeChoice.combine,
  }) => throw UnimplementedError();
}

class _Catalog implements CatalogRepository {
  @override
  Future<List<Product>> list({
    required int offset,
    required int limit,
    int? categoryId,
    String? search,
    int? afterId,
  }) async => [
    const Product(id: 1, name: 'Café', indicativePrice: 12.5, currency: 'USD'),
  ];
}

class _PendingCatalog implements CatalogRepository {
  final pending = Completer<List<Product>>();
  @override
  Future<List<Product>> list({
    required int offset,
    required int limit,
    int? categoryId,
    String? search,
    int? afterId,
  }) => pending.future;
}
