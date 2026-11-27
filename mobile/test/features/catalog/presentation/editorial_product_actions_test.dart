import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/catalog_layout_menu.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product_attribute_value.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/product_tile.dart';
import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    // Measure the bundled production face, rather than the square Ahem test font.
    await (FontLoader(
      'Manrope',
    )..addFont(rootBundle.load('assets/fonts/Manrope.ttf'))).load();
  });
  for (final scale in [1.0, 1.3]) {
    testWidgets(
      'grid actions fit one row at real column width and text scale $scale',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: appTheme(),
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: SizedBox(
                    width: 152,
                    child: ProductTile(
                      layout: CatalogLayout.grid,
                      product: const Product(
                        id: 7,
                        name: 'Alba',
                        indicativePrice: 58,
                        currency: 'USD',
                      ),
                      onAdd: () {},
                      onOpen: () {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final view = tester.getRect(
          find.byKey(const ValueKey('view-product-7')),
        );
        final add = tester.getRect(find.byKey(const ValueKey('add-to-cart-7')));
        expect(
          (view.center.dy - add.center.dy).abs(),
          lessThan(2),
          reason: 'Ver: $view; Agregar: $add',
        );
        expect(view.width, greaterThanOrEqualTo(48));
        expect(add.width, greaterThanOrEqualTo(48));
        expect(view.height, closeTo(48, 0.001));
        expect(add.height, closeTo(48, 0.001));
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final layout in CatalogLayout.values) {
    testWidgets(
      '${layout.name} editorial actions stay outside the image with a shared missing-image symbol',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: appTheme(),
            home: Scaffold(
              body: SizedBox(
                width: 360,
                child: ProductTile(
                  layout: layout,
                  product: const Product(
                    id: 7,
                    name: 'Café',
                    indicativePrice: 12,
                    currency: 'USD',
                    description: 'Cuero de acabado suave.',
                    isNew: true,
                    attributes: [
                      ProductAttributeValue(
                        attributeId: 12,
                        attribute: 'Talla',
                        valueId: 91,
                        value: '39',
                      ),
                    ],
                  ),
                  onAdd: () {},
                  onOpen: () {},
                ),
              ),
            ),
          ),
        );
        expect(find.text('Sin fotografía'), findsNothing);
        expect(find.text('Café'), findsOneWidget);
        expect(find.text('12.00 USD'), findsOneWidget);
        expect(
          find.text('Cuero de acabado suave.'),
          layout == CatalogLayout.compact ? findsNothing : findsOneWidget,
        );
        expect(find.text('Talla: 39'), findsOneWidget);
        expect(find.text('Nuevo'), findsOneWidget);
        expect(find.byIcon(Icons.image_outlined), findsOneWidget);
        final framed = tester
            .widgetList<Material>(find.byType(Material))
            .where(
              (m) =>
                  m.shape is RoundedRectangleBorder &&
                  (m.shape! as RoundedRectangleBorder).side.width > 0,
            );
        expect(framed, isEmpty);
        for (final key in ['view-product-7', 'add-to-cart-7']) {
          final control = find.byKey(ValueKey(key));
          expect(tester.getSize(control).height, greaterThanOrEqualTo(48));
          final button = tester.widget<TextButton>(
            find.descendant(of: control, matching: find.byType(TextButton)),
          );
          expect(
            button.style!.backgroundColor!.resolve({}),
            Colors.transparent,
          );
        }
        expect(find.text('Ver'), findsOneWidget);
        expect(find.text('Agregar'), findsNothing);
        final container = tester.getRect(
          find.byKey(const ValueKey('product-container-7')),
        );
        expect(container.contains(tester.getCenter(find.text('Café'))), isTrue);
        expect(
          container.contains(
            tester.getCenter(find.byKey(const ValueKey('add-to-cart-7'))),
          ),
          isTrue,
        );
        final image = tester.getRect(find.byIcon(Icons.image_outlined));
        final view = tester.getRect(
          find.byKey(const ValueKey('view-product-7')),
        );
        expect(view.overlaps(image), isFalse);
        if (layout == CatalogLayout.compact) {
          final price = tester.getCenter(find.text('12.00 USD'));
          final add = tester.getCenter(
            find.byKey(const ValueKey('add-to-cart-7')),
          );
          expect(price.dy, closeTo(view.center.dy, 1));
          expect(add.dy, closeTo(view.center.dy, 1));
          expect(price.dx, lessThan(view.center.dx));
          expect(view.center.dx, lessThan(add.dx));
        }
        expect(find.bySemanticsLabel('Sin fotografía de Café'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
