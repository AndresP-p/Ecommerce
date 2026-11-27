import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ecommerce_mobile/main.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/product_tile.dart';
import 'package:printing/printing.dart';

import 'support/wait_for.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;
  testWidgets('real Android login and owned Odoo history', (tester) async {
    const email = String.fromEnvironment('TEST_EMAIL');
    const password = String.fromEnvironment('TEST_PASSWORD');
    const reference = String.fromEnvironment('TEST_ORDER_REFERENCE');
    const amount = String.fromEnvironment('TEST_ORDER_AMOUNT');
    if ([email, password, reference, amount].any((value) => value.isEmpty)) {
      throw StateError(
        'Run through deployment/run_android_integration.py with a real acceptance fixture.',
      );
    }
    await tester.pumpWidget(const MainApp());
    await waitFor(tester, find.byType(DrawerButton));
    await waitFor(tester, find.byType(ProductTile));
    await tester.pumpAndSettle();
    await binding.convertFlutterSurfaceToImage();
    await tester.pump();
    await binding.takeScreenshot('catalog-real');
    await tester.tap(find.byType(DrawerButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cuenta'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
    await waitFor(tester, find.byKey(const Key('email')));
    await tester.enterText(find.byKey(const Key('email')), email);
    await tester.enterText(find.byKey(const Key('password')), password);
    final submit = find.widgetWithText(FilledButton, 'Iniciar sesión');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await waitFor(tester, find.text('Cerrar sesión en todos los dispositivos'));
    await tester.tap(find.text('Pedidos'));
    await waitFor(tester, find.text(reference));
    await tester.pumpAndSettle();
    expect(find.text('Mis pedidos'), findsOneWidget);
    await tester.pump();
    await binding.takeScreenshot('history-real');
    await tester.tap(find.byTooltip('Filtrar pedidos'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('history-filters');
    await tester.enterText(
      find.byKey(const Key('history-reference')),
      reference,
    );
    await tester.tap(find.text('Aplicar filtros'));
    await waitFor(tester, find.text(reference));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Filtrar pedidos'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('history-reference')),
      'no-match-acceptance-000',
    );
    await tester.tap(find.text('Aplicar filtros'));
    await waitFor(
      tester,
      find.text('No hay pedidos que coincidan con estos filtros.'),
    );
    await tester.tap(find.byTooltip('Filtrar pedidos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Limpiar filtros'));
    await waitFor(tester, find.text(reference));
    await tester.pumpAndSettle();
    await tester.tap(find.text(reference));
    await waitFor(tester, find.text('Detalle del pedido'));
    await waitFor(tester, find.textContaining(amount));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Total del pedido'), 200);
    await tester.pump();
    expect(find.textContaining(amount), findsWidgets);
    expect(find.text('Total del pedido'), findsOneWidget);
    await binding.takeScreenshot('detail-real');
    await tester.scrollUntilVisible(find.text('Ver documento'), -200);
    await tester.tap(find.text('Ver documento'));
    await waitFor(tester, find.text('Resumen del pedido'));
    await waitFor(
      tester,
      find.descendant(
        of: find.byType(PdfPreview),
        matching: find.byType(Image),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Guardar o imprimir'), findsOneWidget);
    expect(find.text('Compartir'), findsOneWidget);
    expect(find.text('No se pudo preparar la vista previa.'), findsNothing);
    final pageFinder = find
        .descendant(of: find.byType(PdfPreview), matching: find.byType(Image))
        .first;
    final provider = tester.widget<Image>(pageFinder).image;
    final stream = provider.resolve(const ImageConfiguration());
    final decoded = Completer<ImageInfo>();
    final listener = ImageStreamListener((info, _) {
      if (!decoded.isCompleted) decoded.complete(info);
    });
    stream.addListener(listener);
    ImageInfo? info;
    try {
      info = await decoded.future.timeout(const Duration(seconds: 30));
      final pixels = await info.image.toByteData();
      expect(pixels, isNotNull);
      final bytes = pixels!.buffer.asUint8List();
      var ink = 0;
      for (var index = 0; index + 3 < bytes.length; index += 4) {
        if (bytes[index] < 180 &&
            bytes[index + 1] < 180 &&
            bytes[index + 2] < 180 &&
            bytes[index + 3] > 0) {
          ink++;
        }
      }
      expect(
        ink,
        greaterThan(100),
        reason: 'Native PDF raster must contain text, not a blank page.',
      );
    } finally {
      stream.removeListener(listener);
      info?.dispose();
    }
    await tester.pump();
    await tester.pumpAndSettle();
    await binding.takeScreenshot('order-document-real');
    binding.reportData!['acceptance'] = {
      'real_api_login': true,
      'owned_odoo_history': true,
      'real_history_reference_filter': true,
      'empty_filtered_result': true,
      'clear_filters_restores_history': true,
      'real_detail_amount': true,
      'owned_order_pdf_rasterized': true,
      'owned_order_pdf_nonblank': true,
      'native_print_dialog_checked': false,
      'complete_checkout': false,
      'network_failure_checked': false,
    };
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }, timeout: const Timeout(Duration(minutes: 4)));
}
