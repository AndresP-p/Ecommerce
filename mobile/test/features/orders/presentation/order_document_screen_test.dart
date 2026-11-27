import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/orders/domain/order.dart';
import 'package:ecommerce_mobile/features/orders/presentation/pages/order_document_screen.dart';
import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('net.nfet.printing');
  final calls = <String>[];
  setUp(() {
    calls.clear();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call.method);
      if (call.method == 'printingInfo') return <String, bool>{};
      if (call.method == 'sharePdf') return 0;
      return null;
    });
  });
  tearDown(
    () =>
        binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
  );

  testWidgets(
    'preview does not print automatically and reports failed sharing',
    (tester) async {
      final detail = OrderDetails(
        header: OrderSummary(
          id: 42,
          reference: 'S00042',
          state: 'sale',
          issuedAt: DateTime.utc(2026, 11, 17),
          currency: 'USD',
          total: 11.5,
          invoiceState: 'to invoice',
        ),
        untaxed: 10,
        tax: 1.5,
        lines: const [
          OrderItem(
            productId: 1,
            name: 'Café',
            quantity: 1,
            unitPrice: 10,
            discountPercent: 0,
            subtotal: 10,
            tax: 1.5,
            total: 11.5,
          ),
        ],
        transfers: [],
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: OrderDocumentScreen(detail: detail),
        ),
      );
      await tester.pump();
      expect(find.text('Guardar o imprimir'), findsOneWidget);
      expect(calls, isNot(contains('printPdf')));
      expect(calls, isNot(contains('sharePdf')));
      await tester.runAsync(() async {
        await tester.tap(find.text('Compartir'));
        await Future<void>.delayed(const Duration(milliseconds: 500));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      for (
        var attempt = 0;
        attempt < 20 && find.byType(SnackBar).evaluate().isEmpty;
        attempt++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump(const Duration(milliseconds: 25));
      }
      expect(calls.where((call) => call == 'sharePdf'), hasLength(1));
      expect(
        find.text('No se pudo compartir el documento. Inténtalo nuevamente.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
