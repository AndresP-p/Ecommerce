import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ecommerce_mobile/main.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/product_tile.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/catalog_layout_menu.dart';

import 'support/wait_for.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;
  testWidgets(
    'real catalogue supports three layouts, search and compact category panel',
    (tester) async {
      // Flutter documents that injected text can conflict with a live IME.
      // This flow verifies native rendering/API with a deterministic test keyboard;
      // real Android keyboard coverage is recorded separately, never implied.
      binding.testTextInput.register();
      addTearDown(binding.testTextInput.unregister);
      await tester.pumpWidget(const MainApp());
      await waitFor(tester, find.byType(ProductTile));
      final product = tester
          .widget<ProductTile>(find.byType(ProductTile).first)
          .product;
      await binding.convertFlutterSurfaceToImage();
      await tester.pump();
      for (final layout in CatalogLayout.values) {
        await tester.tap(find.byKey(const Key('catalog-layout')));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(MenuItemButton, layout.label));
        await tester.pumpAndSettle();
        expect(
          tester.widget<ProductTile>(find.byType(ProductTile).first).layout,
          layout,
        );
        expect(
          find.byKey(ValueKey('view-product-${product.id}')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('add-to-cart-${product.id}')),
          findsOneWidget,
        );
        await binding.takeScreenshot('catalog-layout-${layout.name}');
      }
      final field = find.byKey(const Key('catalog-search'));
      await tester.enterText(
        field,
        'no-match-${DateTime.now().microsecondsSinceEpoch}',
      );
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      await waitFor(tester, find.text('No hay productos para mostrar.'));
      expect(find.byType(ProductTile), findsNothing);
      await tester.tap(find.byTooltip('Quitar búsqueda'));
      await tester.pump();
      await waitFor(tester, find.byType(ProductTile));
      await tester.pumpAndSettle();
      await tester.enterText(field, product.name);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, product.name);
      await tester.tap(find.byTooltip('Buscar productos'));
      await tester.pump();
      await waitFor(tester, find.text('Búsqueda: ${product.name}'));
      await waitFor(tester, find.byKey(ValueKey('view-product-${product.id}')));
      await tester.tap(find.byKey(const Key('catalog-categories')));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(BottomSheet)).height,
        lessThanOrEqualTo(
          MediaQuery.sizeOf(tester.element(find.byType(BottomSheet))).height *
              .65,
        ),
      );
      await binding.takeScreenshot('catalog-category-panel');
      await tester.tap(find.widgetWithText(ListTile, 'Todas las categorías'));
      await tester.pumpAndSettle();
      await waitFor(tester, find.byKey(ValueKey('view-product-${product.id}')));
      expect(find.text('Búsqueda: ${product.name}'), findsOneWidget);
      expect(find.byTooltip('Página siguiente'), findsNothing);
      await tester.tap(find.byTooltip('Quitar búsqueda'));
      await tester.pump();
      await waitFor(tester, find.byType(ProductTile));
      await tester.tap(find.byKey(const Key('catalog-layout')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(MenuItemButton, 'Lista compacta'));
      await tester.pumpAndSettle();
      binding.reportData ??= {};
      binding.reportData!['acceptance'] = {
        'real_api_catalogue': true,
        'three_layouts': true,
        'real_empty_search': true,
        'real_name_search': true,
        'category_preserves_search': true,
        'bounded_category_panel': true,
        'no_pagination_controls': true,
        'order_confirmation_executed': false,
        'physical_device': false,
        'volume_test_is_separate': true,
        'real_ime_input': false,
      };
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
