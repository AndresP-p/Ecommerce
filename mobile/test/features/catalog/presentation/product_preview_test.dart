import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/product_preview.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/product_media.dart';

void main() {
  testWidgets(
    'pointer emphasis ends on exit without adding a second navigation action',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: SizedBox(
              width: 240,
              child: ProductPreview(
                product: const Product(
                  id: 1,
                  name: 'Café',
                  indicativePrice: 10,
                ),
              ),
            ),
          ),
        ),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(700, 500));
      await mouse.moveTo(tester.getCenter(find.byType(ProductPreview)));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ProductMedia>(find.byType(ProductMedia)).emphasized,
        isTrue,
      );
      await tester.tap(find.byType(ProductPreview));
      await tester.pumpAndSettle();
      expect(find.byType(InkWell), findsNothing);
      await mouse.moveTo(const Offset(700, 500));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ProductMedia>(find.byType(ProductMedia)).emphasized,
        isFalse,
      );
      await mouse.removePointer();
      expect(tester.takeException(), isNull);
    },
  );
}
