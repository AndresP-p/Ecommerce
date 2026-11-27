import 'package:ecommerce_mobile/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/wait_for.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;

  testWidgets('adds two real Odoo variants from a half dozen', (tester) async {
    const product = int.fromEnvironment('TEST_ASSORTMENT_FIRST_ID');
    const alternate = int.fromEnvironment('TEST_ASSORTMENT_SECOND_ID');
    const code = String.fromEnvironment('TEST_ASSORTMENT_SEARCH_CODE');
    expect(product, greaterThan(0));
    expect(alternate, greaterThan(0));
    expect(product, isNot(alternate));
    expect(code, isNotEmpty);

    await tester.pumpWidget(const MainApp());
    final search = find.byKey(const Key('catalog-search'));
    await waitFor(tester, search);
    await tester.enterText(search, code);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    final detail = find.byKey(const ValueKey('view-product-$product'));
    await waitFor(tester, detail);
    await tester.ensureVisible(detail);
    await tester.tap(detail);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Media docena'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Media docena'));
    await tester.pumpAndSettle();

    for (final (size, count) in [(38, 2), (39, 4)]) {
      final addPair = find.byTooltip('Sumar un par a Talla: $size');
      await tester.scrollUntilVisible(
        addPair,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      for (var index = 0; index < count; index++) {
        await tester.tap(addPair);
        await tester.pump();
      }
    }
    await tester.tap(find.text('Agregar al carrito'));
    await tester.pumpAndSettle();
    expect(find.text('Detalle del producto'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ver carrito'));

    for (final (id, subtotal) in [(product, '25.00'), (alternate, '60.00')]) {
      final line = find.byKey(ValueKey('cart-line-$id'));
      await waitFor(tester, line);
      expect(
        find.descendant(
          of: line,
          matching: find.text('Subtotal: $subtotal USD'),
        ),
        findsOneWidget,
      );
    }
    expect(find.text('85.00 USD'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  }, timeout: const Timeout(Duration(minutes: 4)));
}
