import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/orders/domain/order.dart';
import 'package:ecommerce_mobile/features/orders/presentation/documents/pdf_order_document.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'a long ERP line name spans pages without losing the document',
    () async {
      final detail = OrderDetails(
        header: OrderSummary(
          id: 9,
          reference: 'S9',
          state: 'sale',
          issuedAt: DateTime.utc(2026),
          currency: 'USD',
          total: 10,
          invoiceState: 'no',
        ),
        untaxed: 10,
        tax: 0,
        lines: [
          OrderItem(
            productId: 9,
            name: List.filled(1200, 'Descripción extensa').join(' '),
            quantity: 1,
            unitPrice: 10,
            discountPercent: 0,
            subtotal: 10,
            tax: 0,
            total: 10,
          ),
        ],
        transfers: [],
      );
      final bytes = await const PdfOrderDocument().build(detail);
      expect(latin1.decode(bytes), startsWith('%PDF-'));
    },
  );

  test(
    'creates an offline PDF from real order totals and many lines',
    () async {
      final detail = OrderDetails(
        header: OrderSummary(
          id: 42,
          reference: 'S00042',
          state: 'sale',
          issuedAt: DateTime.utc(2026, 11, 17),
          currency: 'USD',
          total: 1380,
          invoiceState: 'to invoice',
        ),
        untaxed: 1200,
        tax: 180,
        lines: List.generate(
          120,
          (index) => OrderItem(
            productId: index + 1,
            name: 'Artículo número $index con descripción y talla amplia',
            quantity: 1,
            unitPrice: 10,
            discountPercent: 0,
            subtotal: 10,
            tax: 1.5,
            total: 11.5,
          ),
        ),
        transfers: [],
      );
      final bytes = await const PdfOrderDocument().build(detail);
      final content = latin1.decode(bytes);
      expect(content, startsWith('%PDF-'));
      expect(
        RegExp(r'/Type\s*/Page\b').allMatches(content).length,
        greaterThan(1),
      );
      expect(bytes.length, lessThan(2 * 1024 * 1024));
      const output = String.fromEnvironment('PDF_ACCEPTANCE_OUTPUT');
      if (output.isNotEmpty) await File(output).writeAsBytes(bytes);
    },
  );
}
