import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/cart/domain/cart.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/features/cart/presentation/pages/cart_page.dart';

void main() {
  testWidgets('swipe removal can restore the exact product quantity', (
    tester,
  ) async {
    final cart = Cart()
      ..add(
        const Product(
          id: 1,
          name: 'Café',
          indicativePrice: 10,
          currency: 'USD',
        ),
        quantity: 2,
      );
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: CartPage(cart: cart),
      ),
    );
    await tester.drag(find.byType(Dismissible), const Offset(-800, 0));
    await tester.pumpAndSettle();
    expect(cart.lines, isEmpty);
    expect(find.text('Tu carrito está vacío.'), findsOneWidget);
    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();
    expect(cart.lines.single.quantity, 2);
    expect(find.text('Subtotal: 20.00 USD'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
