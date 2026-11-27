import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ecommerce_mobile/main.dart';
import 'package:ecommerce_mobile/features/catalog/application/catalog_repository.dart';
import 'package:ecommerce_mobile/features/catalog/application/list_products.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/catalog_view.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/product_tile.dart';
import 'package:ecommerce_mobile/features/cart/domain/cart.dart';
import 'package:ecommerce_mobile/features/cart/presentation/pages/cart_page.dart';
import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';

import 'support/wait_for.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;
  testWidgets(
    'physical profile: real catalogue and isolated bounded-volume rendering',
    (tester) async {
      expect(
        kProfileMode,
        isTrue,
        reason: 'Physical timing must use a profile build',
      );
      await tester.pumpWidget(const MainApp());
      await waitFor(tester, find.byType(ProductTile));
      expect(tester.takeException(), isNull);
      await binding.convertFlutterSurfaceToImage();
      await tester.pump();
      await binding.takeScreenshot('physical-real-catalog');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      // This source exists only in this integration target, never in lib/main.dart.
      // It measures UI scaling independently of the ERP and network.
      final source = _VolumeSource();
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: CatalogView(
              listProducts: ListProducts(source),
              itemBuilder: (p, layout) => ProductTile(
                product: p,
                layout: layout,
                onAdd: () {},
                onOpen: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await binding.watchPerformance(() async {
        for (var i = 0; i < 8; i++) {
          await tester.fling(
            find
                .descendant(
                  of: find.byType(ListView).first,
                  matching: find.byType(Scrollable),
                )
                .first,
            const Offset(0, -1000),
            1200,
          );
          await tester.pumpAndSettle();
          expect(find.byType(ProductTile).evaluate().length, lessThan(20));
          expect(tester.takeException(), isNull);
        }
      }, reportKey: 'catalogue_volume_frames');
      expect(source.calls, greaterThan(1));
      expect(source.starts.first, 0);
      for (var i = 1; i < source.starts.length; i++) {
        expect(source.starts[i], source.starts[i - 1] + 20);
      }
      await binding.takeScreenshot('physical-volume-catalog');

      final cart = Cart();
      for (var id = 1; id <= Cart.maxLines; id++) {
        cart.add(
          Product(
            id: id,
            name: 'Artículo de carga $id',
            indicativePrice: 1,
            currency: 'USD',
          ),
        );
      }
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: CartPage(
            cart: cart,
            onCheckout: () {},
            productPreviewBuilder: (_) =>
                const ColoredBox(color: Color(0xFFE6E3DC)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await binding.watchPerformance(() async {
        for (var i = 0; i < 8; i++) {
          await tester.fling(
            find
                .descendant(
                  of: find.byType(ListView).first,
                  matching: find.byType(Scrollable),
                )
                .first,
            Offset(0, i.isEven ? -1000 : 1000),
            1200,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      }, reportKey: 'cart_capacity_frames');
      expect(find.text('Revisar compra').hitTestable(), findsOneWidget);
      await binding.takeScreenshot('physical-capacity-cart');
      binding.reportData ??= {};
      binding.reportData!['acceptance'] = {
        'physical_device': true,
        'profile_mode': kProfileMode,
        'real_api_catalogue': true,
        'isolated_catalogue_entries': 10000,
        'catalogue_page_limit': 20,
        'isolated_cart_lines': Cart.maxLines,
        'no_layout_exception': true,
        'order_confirmation_executed': false,
        'volume_source': 'integration-only in-memory; not ERP throughput',
      };
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}

class _VolumeSource implements CatalogRepository {
  int calls = 0;
  final starts = <int>[];
  @override
  Future<List<Product>> list({
    required int offset,
    required int limit,
    int? categoryId,
    String? search,
    int? afterId,
  }) async {
    calls++;
    final start = afterId ?? offset;
    starts.add(start);
    return List.generate(
      (10000 - start).clamp(0, limit),
      (i) => Product(
        id: start + i + 1,
        name: 'Artículo de carga ${start + i + 1}',
        indicativePrice: 12,
        currency: 'USD',
      ),
    );
  }
}
