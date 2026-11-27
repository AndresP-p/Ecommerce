import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ecommerce_mobile/main.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/product_tile.dart';

import 'support/wait_for.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;
  testWidgets('real catalogue cart navigation quantity swipe and recovery', (
    tester,
  ) async {
    await tester.pumpWidget(const MainApp());
    await waitFor(tester, find.byType(ProductTile));
    await tester.pumpAndSettle();
    final product = tester
        .widget<ProductTile>(find.byType(ProductTile).first)
        .product;
    final add = find.descendant(
      of: find.byType(ProductTile).first,
      matching: find.byKey(ValueKey('add-to-cart-${product.id}')),
    );
    await binding.convertFlutterSurfaceToImage();
    await tester.pump();
    await binding.takeScreenshot('shopping-catalog');
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ver carrito'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    final increase = find.byWidgetPredicate(
      (widget) =>
          widget is IconButton &&
          widget.tooltip == 'Aumentar cantidad de ${product.name}' &&
          widget.onPressed != null,
    );
    await waitFor(tester, increase);
    await tester.tap(increase);
    await tester.pump();
    final expected =
        'Subtotal: ${(product.indicativePrice * 2).toStringAsFixed(2)} ${product.currency}';
    await waitFor(tester, find.text(expected));
    await binding.takeScreenshot('shopping-cart');
    await tester.drag(
      find.byKey(ValueKey('cart-line-${product.id}')),
      const Offset(-500, 0),
    );
    await waitFor(tester, find.text('Tu carrito está vacío.'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deshacer'));
    await waitFor(tester, find.text(expected));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DrawerButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cuenta').last);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Iniciar sesión'), findsOneWidget);
    await tester.tap(find.byTooltip('Ver carrito'));
    await tester.pumpAndSettle();
    expect(find.text(expected), findsOneWidget);
    await binding.takeScreenshot('shopping-undo');
    binding.reportData ??= {};
    binding.reportData!['acceptance'] = {
      'real_api_catalogue': true,
      'persistent_cart_navigation': true,
      'quantity_change': true,
      'swipe_and_undo': true,
      'complete_checkout': false,
      'physical_device': false,
    };
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }, timeout: const Timeout(Duration(minutes: 4)));
}
