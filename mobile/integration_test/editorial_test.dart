import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ecommerce_mobile/main.dart';
import 'package:ecommerce_mobile/features/account/presentation/pages/account_page.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/product_tile.dart';
import 'package:ecommerce_mobile/features/cart/presentation/cart_merge_dialog.dart';

import 'support/wait_for.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;
  testWidgets(
    'editorial identity across real account product cart and quote routes',
    (tester) async {
      const email = String.fromEnvironment('TEST_EMAIL');
      const password = String.fromEnvironment('TEST_PASSWORD');
      expect(email, isNotEmpty);
      expect(password, isNotEmpty);
      await tester.pumpWidget(const MainApp());
      await waitFor(tester, find.byType(ProductTile));
      await tester.pumpAndSettle();
      await binding.convertFlutterSurfaceToImage();
      await tester.pump();
      await binding.takeScreenshot('editorial-catalog');
      await tester.tap(find.byType(DrawerButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cuenta').last);
      await waitFor(
        tester,
        find.byWidgetPredicate(
          (widget) =>
              widget is AccountPage && !widget.busy && !widget.restoring,
        ),
      );
      if (tester.widget<AccountPage>(find.byType(AccountPage)).signedIn) {
        await tester.tap(find.text('Cerrar sesión en todos los dispositivos'));
        await waitFor(
          tester,
          find.widgetWithText(FilledButton, 'Iniciar sesión'),
        );
      }
      await tester.pumpAndSettle();
      await binding.takeScreenshot('editorial-account');
      await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
      await waitFor(tester, find.byKey(const Key('email')));
      await tester.pumpAndSettle();
      await binding.takeScreenshot('editorial-login');
      await tester.tap(find.widgetWithText(TextButton, 'Crear cuenta'));
      await tester.pumpAndSettle();
      await binding.takeScreenshot('editorial-register');
      await tester.tap(find.text('Ya tengo una cuenta'));
      await tester.enterText(find.byKey(const Key('email')), email);
      await tester.enterText(find.byKey(const Key('password')), password);
      final submit = find.widgetWithText(FilledButton, 'Iniciar sesión');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await waitFor(
        tester,
        find.byWidgetPredicate(
          (widget) =>
              widget is CartMergeDialog ||
              widget is TextButton &&
                  widget.child is Text && (widget.child as Text).data == 'Cerrar sesión en todos los dispositivos' &&
                  widget.onPressed != null,
        ),
      );
      if (find.byType(CartMergeDialog).evaluate().isNotEmpty) {
        await tester.pumpAndSettle();
        await binding.takeScreenshot('editorial-cart-choice');
        await tester.tap(find.text('Usar guardado'));
      }
      await waitFor(
        tester,
        find.byWidgetPredicate(
          (widget) =>
              widget is TextButton &&
              widget.child is Text && (widget.child as Text).data == 'Cerrar sesión en todos los dispositivos' &&
              widget.onPressed != null,
        ),
      );
      await tester.pumpAndSettle();
      await binding.takeScreenshot('editorial-account-signed-in');
      await tester.tap(find.text('Catálogo').last);
      await waitFor(tester, find.byType(ProductTile));
      final product = tester
          .widget<ProductTile>(find.byType(ProductTile).first)
          .product;
      final eye = find.byKey(ValueKey('view-product-${product.id}'));
      await tester.ensureVisible(eye);
      await tester.pumpAndSettle();
      await tester.tap(eye);
      await waitFor(tester, find.text('Producto'));
      await tester.pumpAndSettle();
      await binding.takeScreenshot('editorial-product');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
      await waitFor(tester, find.byKey(ValueKey('add-to-cart-${product.id}')));
      await tester.tap(find.byKey(ValueKey('add-to-cart-${product.id}')));
      await tester.pump();
      await tester.tap(find.byTooltip('Ver carrito'));
      await waitFor(tester, find.byKey(ValueKey('cart-line-${product.id}')));
      final review = find.byWidgetPredicate(
        (widget) =>
            widget is FilledButton &&
            widget.onPressed != null &&
            widget.child is Text &&
            (widget.child as Text).data == 'Revisar compra',
      );
      await waitFor(tester, review);
      await tester.pumpAndSettle();
      await binding.takeScreenshot('editorial-cart');
      await tester.tap(review);
      await waitFor(
        tester,
        find.widgetWithText(FilledButton, 'Confirmar pedido'),
      );
      await waitFor(tester, find.text('Total a pagar'));
      await tester.pumpAndSettle();
      await binding.takeScreenshot('editorial-checkout');
      binding.reportData ??= {};
      binding.reportData!['acceptance'] = {
        'real_account_login': true,
        'account_and_registration_views': true,
        'real_product_detail': true,
        'real_persistent_cart': true,
        'real_odoo_quote_displayed': true,
        'order_confirmation_executed': false,
        'physical_device': false,
      };
    await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
