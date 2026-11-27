import 'dart:io' show pid;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:ecommerce_mobile/main.dart';
import 'package:ecommerce_mobile/bootstrap/api_configuration.dart';
import 'package:ecommerce_mobile/features/catalog/infrastructure/http_catalog_repository.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/product_tile.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/product_thumbnail.dart';

import 'support/wait_for.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;
  testWidgets('same Android process renders a changed native Odoo image', (
    tester,
  ) async {
    const id = int.fromEnvironment('TEST_IMAGE_PRODUCT_ID');
    const category = String.fromEnvironment('TEST_IMAGE_CATEGORY_NAME');
    const code = String.fromEnvironment('TEST_IMAGE_CODE');
    expect(id, greaterThan(0));
    expect(code, startsWith('TEST-IMAGE-'));
    final originalPid = pid;
    await tester.pumpWidget(const MainApp());
    final categoriesButton = find.byWidgetPredicate(
      (widget) =>
          widget is OutlinedButton &&
          widget.key == const Key('catalog-categories') &&
          widget.onPressed != null,
    );
    await waitFor(tester, categoriesButton);
    await tester.tap(categoriesButton);
    await waitFor(tester, find.byType(BottomSheet));
    await tester.pumpAndSettle();
    final choice = find.widgetWithText(ListTile, category);
    await tester.scrollUntilVisible(
      choice,
      200,
      scrollable: find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    await tester.tap(choice);
    await tester.pumpAndSettle();
    final tile = find.byWidgetPredicate(
      (widget) => widget is ProductTile && widget.product.id == id,
    );
    await waitFor(tester, tile);
    final before = tester.widget<ProductTile>(tile).product.imageUri!;
    expect(before.queryParameters['v'], isNotEmpty);
    final raw = find.descendant(
      of: tile,
      matching: find.byWidgetPredicate(
        (widget) => widget is RawImage && widget.image != null,
      ),
    );
    await waitFor(tester, raw);
    Future<List<int>> pixels() async {
      final image = tester.widget<RawImage>(raw).image!;
      final bytes = await tester.runAsync(() => image.toByteData());
      expect(bytes, isNotNull);
      return [bytes!.getUint8(0), bytes.getUint8(1), bytes.getUint8(2)];
    }

    final red = await pixels();
    expect(red[0], greaterThan(200));
    expect(red[2], lessThan(50));
    await binding.convertFlutterSurfaceToImage();
    await tester.pump();
    await binding.takeScreenshot('catalog-before-change');
    // The host listens only for this unique, non-secret fixture identifier.
    // It changes Odoo through its native ORM; no test endpoint is added to the app.
    debugPrint('CATALOG_IMAGE_READY:$code');
    final client = http.Client();
    addTearDown(client.close);
    final repository = HttpCatalogRepository(client, configuredApiEndpoint());
    final deadline = DateTime.now().add(const Duration(seconds: 90));
    var changed = false;
    while (DateTime.now().isBefore(deadline)) {
      final current = await tester.runAsync(() => repository.find(id));
      if (current?.imageUri != null && current!.imageUri != before) {
        changed = true;
        break;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
    }
    expect(
      changed,
      isTrue,
      reason: 'Native Odoo image update did not reach our API',
    );
    await tester.drag(find.byKey(const Key('catalog-product-list')), const Offset(0, 350));
    await tester.pump();
    await waitFor(
      tester,
      find.byWidgetPredicate(
        (widget) =>
            widget is ProductTile &&
            widget.product.id == id &&
            widget.product.imageUri != before,
      ),
    );
    await waitFor(tester, raw);
    final blue = await pixels();
    expect(blue[0], lessThan(50));
    expect(blue[2], greaterThan(200));
    final after = tester.widget<ProductTile>(tile).product.imageUri!;
    expect(after.path, before.path);
    expect(after.origin, before.origin);
    expect(after.queryParameters['v'], isNot(before.queryParameters['v']));
    expect(pid, originalPid);
    await binding.takeScreenshot('catalog-after-change');
    final name = tester.widget<ProductTile>(tile).product.name;
    await tester.tap(find.byKey(ValueKey('add-to-cart-$id')));
    await tester.pump();
    await tester.tap(find.byTooltip('Ver carrito'));
    final thumbnail = find.byWidgetPredicate(
      (widget) => widget is ProductThumbnail && widget.id == id,
    );
    await waitFor(tester, thumbnail);
    final cartImage = find.descendant(
      of: thumbnail,
      matching: find.byWidgetPredicate(
        (widget) => widget is RawImage && widget.image != null,
      ),
    );
    await waitFor(tester, cartImage);
    final decoded = tester.widget<RawImage>(cartImage).image!;
    final cartBytes = await tester.runAsync(() => decoded.toByteData());
    expect(cartBytes, isNotNull);
    expect(cartBytes!.getUint8(0), lessThan(50));
    expect(cartBytes.getUint8(2), greaterThan(200));
    expect(tester.getSize(thumbnail).width, lessThanOrEqualTo(88));
    expect(tester.getSize(thumbnail).height, greaterThanOrEqualTo(112));
    await binding.takeScreenshot('cart-native-image');
    await tester.tap(find.byTooltip('Quitar $name'));
    await tester.pumpAndSettle();
    expect(thumbnail, findsNothing);
    binding.reportData ??= {};
    binding.reportData!['acceptance'] = {
      'real_api_catalogue': true,
      'initial_image_decoded_red': true,
      'refreshed_image_decoded_blue': true,
      'revision_changed': true,
      'same_android_process': pid == originalPid,
      'cart_thumbnail_decoded_native_image': true,
      'android_pid': pid,
      'physical_device': false,
    };
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }, timeout: const Timeout(Duration(minutes: 4)));
}
