import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/cart/domain/cart.dart';
import 'package:ecommerce_mobile/features/cart/presentation/widgets/cart_line_tile.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';

void main() {
  const product = Product(id: 7, name: 'Café de origen', indicativePrice: 12.5);
  testWidgets('cart exposes one deliberate product-detail action', (
    tester,
  ) async {
    var opens = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CartLineTile(
            line: const CartLine(product, 1),
            onOpen: () => opens++,
          ),
        ),
      ),
    );
    expect(find.byTooltip('Ver Café de origen'), findsOneWidget);
    await tester.tap(find.byTooltip('Ver Café de origen'));
    expect(opens, 1);
    expect(tester.takeException(), isNull);
  });
  testWidgets('compact row places full-height image left and actions right', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 380,
              child: CartLineTile(
                line: const CartLine(product, 2),
                preview: const ColoredBox(
                  key: Key('photo'),
                  color: Colors.brown,
                ),
                onDecrease: () {},
                onIncrease: () {},
                onRemove: () {},
              ),
            ),
          ),
        ),
      ),
    );
    final row = tester.getRect(find.byType(CartLineTile));
    final photo = tester.getRect(find.byKey(const Key('photo')));
    final remove = tester.getRect(find.byTooltip('Quitar Café de origen'));
    expect(photo.left - row.left, lessThanOrEqualTo(2));
    expect(photo.height, closeTo(row.height, 2));
    expect(row.height, lessThanOrEqualTo(144));
    expect(remove.right, greaterThan(row.right - 20));
    expect(tester.takeException(), isNull);
  });

  testWidgets('long names and enlarged text remain usable on narrow screen', (
    tester,
  ) async {
    tester.view.resetPhysicalSize();
    tester.view.physicalSize = const Size(320, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final long = Product(
      id: 9,
      name: List.filled(12, 'Café de origen').join(' '),
      indicativePrice: 999999.99,
    );
    var increases = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: CartLineTile(
              line: CartLine(long, 999),
              preview: const ColoredBox(color: Colors.brown),
              onDecrease: () {},
              onIncrease: () {
                increases++;
              },
              onRemove: () {},
            ),
          ),
        ),
      ),
    );
    final add = find.byTooltip('Aumentar cantidad de ${long.name}');
    await tester.ensureVisible(add);
    await tester.tap(add);
    expect(increases, 1);
    expect(tester.takeException(), isNull);
  });
}
