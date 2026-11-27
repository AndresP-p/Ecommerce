import 'package:ecommerce_mobile/features/cart/domain/purchase_selection.dart';
import 'package:ecommerce_mobile/features/catalog/application/variant_reader.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product_attribute_value.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/purchase_selection_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const first = Product(
  id: 1,
  templateId: 9,
  name: 'Talla 38',
  indicativePrice: 12,
  currency: 'USD',
  availablePairs: 8,
);
const second = Product(
  id: 2,
  templateId: 9,
  name: 'Talla 39',
  indicativePrice: 15,
  currency: 'USD',
  availablePairs: 8,
);

class Variants implements VariantReader {
  Variants([this.items = const [first, second]]);
  final List<Product> items;
  @override
  Future<List<Product>> listVariants(
    int templateId, {
    int? afterId,
    int limit = 50,
  }) async {
    expect(templateId, 9);
    return items.where((item) => item.id > (afterId ?? 0)).take(limit).toList();
  }
}

void main() {
  testWidgets('sold out size stays visible with its add control disabled', (
    tester,
  ) async {
    const soldOut = Product(
      id: 3,
      templateId: 9,
      name: 'Talla 40',
      indicativePrice: 15,
      availablePairs: 0,
      attributes: [
        ProductAttributeValue(
          attributeId: 1,
          attribute: 'Talla',
          valueId: 3,
          value: '40',
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PurchaseSelectionSheet(
            product: first,
            reader: Variants([first, soldOut]),
            onAdd: (_, _) async => true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Agotada'), findsNothing);
    expect(find.text('40'), findsOneWidget);
    final chip = tester.widget<FilterChip>(
      find.byKey(const ValueKey('size-3')),
    );
    expect(chip.onSelected, isNull);
  });
  testWidgets(
    'selector controls remain scrollable in a short viewport with large text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 225);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: PurchaseSelectionSheet(
              product: first,
              reader: Variants(),
              onAdd: (_, _) async => true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final addPair = find.byKey(const ValueKey('size-2'));
      await tester.scrollUntilVisible(addPair, 65);
      await tester.pumpAndSettle();
      await tester.ensureVisible(addPair);
      await tester.pumpAndSettle();
      await tester.tap(addPair.hitTestable());
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Agregar al carrito'),
            )
            .onPressed,
        isNotNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('half dozen can only be added after allocating every pair', (
    tester,
  ) async {
    PurchaseSelection? saved;
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PurchaseSelectionSheet(
            product: first,
            reader: Variants(),
            onAdd: (selection, variants) async {
              saved = selection;
              expect(variants.map((variant) => variant.id), [1, 2]);
              return ++attempts == 2;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Media docena'));
    await tester.pumpAndSettle();
    final add = find.widgetWithText(FilledButton, 'Agregar al carrito');
    expect(tester.widget<FilledButton>(add).onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('size-2')));
    await tester.pumpAndSettle();
    for (var index = 1; index < 6; index++) {
      await tester.tap(find.byTooltip('Sumar un par a Talla 39'));
      await tester.pumpAndSettle();
    }
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.text('6 pares asignados'), findsOneWidget);
    expect(find.textContaining('No se pudo agregar'), findsOneWidget);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(saved?.quantitiesByVariant, {2: 6});
  });
}
