import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/catalog/application/find_product.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/product_thumbnail.dart';
import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';

const _product = Product(
  id: 7,
  name: 'Café',
  indicativePrice: 12,
  currency: 'USD',
);

void main() {
  testWidgets(
    'thumbnail is lazy and reuses recent metadata on returning to cart',
    (tester) async {
      final reader = _Reader();
      final useCase = FindProduct(reader);
      Future<void> show(bool active) => tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: ProductThumbnail(
              id: 7,
              name: 'Café',
              findProduct: useCase,
              active: active,
            ),
          ),
        ),
      );
      await show(false);
      expect(reader.calls, 0);
      await show(true);
      await tester.pumpAndSettle();
      expect(reader.calls, 1);
      expect(find.bySemanticsLabel('Sin fotografía de Café'), findsOneWidget);
      expect(tester.getSize(find.byType(ProductThumbnail)), const Size(64, 64));
      await show(true);
      await tester.pumpAndSettle();
      expect(
        reader.calls,
        1,
        reason: 'Quantity/price rebuilds must not repeat media metadata reads',
      );
      await show(false);
      await show(true);
      await tester.pumpAndSettle();
      expect(reader.calls, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'metadata failure is recoverable instead of being misreported as missing photo',
    (tester) async {
      final reader = _Reader()..fail = true;
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: ProductThumbnail(
              id: 7,
              name: 'Café',
              findProduct: FindProduct(reader),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Sin fotografía de Café'), findsNothing);
      final retry = find.byTooltip('Reintentar fotografía de Café');
      expect(retry, findsOneWidget);
      reader.fail = false;
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(reader.calls, 2);
      expect(find.bySemanticsLabel('Sin fotografía de Café'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

class _Reader implements ProductReader {
  int calls = 0;
  bool fail = false;
  @override
  Future<Product?> find(int id) async {
    expect(id, 7);
    calls++;
    if (fail) throw StateError('Test metadata outage');
    return _product;
  }
}
