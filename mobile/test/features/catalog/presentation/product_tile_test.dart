import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/product_tile.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/product_preview.dart';

void main() {
  testWidgets(
    'retail tile keeps name price and real actions usable at enlarged text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      var added = 0;
      var opened = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Scaffold(
              body: SingleChildScrollView(
                child: ProductTile(
                  product: const Product(
                    id: 1,
                    name: 'Producto con nombre extenso para comprobar lectura',
                    indicativePrice: 12.5,
                    currency: 'USD',
                  ),
                  onAdd: () => added++,
                  onOpen: () => opened++,
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('12.50 USD'), findsOneWidget);
      final add = find.byKey(const ValueKey('add-to-cart-1'));
      final view = find.byKey(const ValueKey('view-product-1'));
      final photo = tester.getRect(find.byType(ProductPreview));
      expect(photo.contains(tester.getCenter(add)), isFalse);
      expect(photo.contains(tester.getCenter(view)), isFalse);
      expect(tester.getSize(add).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(add).height, greaterThanOrEqualTo(48));
      await tester.tapAt(photo.topLeft + const Offset(8, 8));
      await tester.pump();
      expect(opened, 0, reason: 'Only the eye action opens details');
      await tester.ensureVisible(add);
      await tester.pumpAndSettle();
      await tester.tap(add);
      expect(added, 1);
      expect(opened, 0);
      await tester.ensureVisible(view);
      await tester.pumpAndSettle();
      await tester.tap(view);
      expect(opened, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
