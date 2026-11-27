import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/order.dart';

/// Exports the owned ERP snapshot; never invents fiscal invoice data or totals.
class PdfOrderDocument {
  const PdfOrderDocument();

  Future<Uint8List> build(
    OrderDetails detail, {
    PdfPageFormat format = PdfPageFormat.a4,
  }) async {
    final font = pw.Font.ttf(await rootBundle.load('assets/fonts/Manrope.ttf'));
    final heading = pw.Font.ttf(
      await rootBundle.load('assets/fonts/CormorantGaramond.ttf'),
    );
    final document = pw.Document(title: 'Resumen del pedido', author: '');
    final order = detail.header;
    String money(double value) =>
        '${value.toStringAsFixed(2)} ${order.currency}';
    final date = order.issuedAt.toUtc().toIso8601String();
    document.addPage(
      pw.MultiPage(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(36),
        maxPages: 2000,
        theme: pw.ThemeData.withFont(base: font, bold: font),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'Resumen del pedido',
              style: pw.TextStyle(font: heading, fontSize: 26),
            ),
            pw.Text('${order.reference}\nFecha UTC: $date'),
            pw.SizedBox(height: 12),
            pw.Divider(color: PdfColors.grey400),
          ],
        ),
        footer: (context) => pw.Column(
          children: [
            pw.Divider(color: PdfColors.grey400),
            pw.Text(
              'Documento informativo del pedido. No es una factura fiscal.',
              style: const pw.TextStyle(fontSize: 9),
            ),
            pw.Text(
              'Página ${context.pageNumber} de ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 9),
            ),
          ],
        ),
        build: (context) => [
          for (final line in detail.lines) ...[
            pw.SizedBox(height: 7),
            // Text itself spans pages; wrapping it in Padding/Column prevents that.
            pw.Text(line.name, overflow: pw.TextOverflow.span),
            pw.Text(
              '${line.quantity} × ${money(line.unitPrice)}',
              style: const pw.TextStyle(fontSize: 10),
            ),
            if (line.discountPercent != 0)
              pw.Text(
                'Descuento: ${line.discountPercent}%',
                style: const pw.TextStyle(fontSize: 10),
              ),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Text('Importe: ${money(line.total)}'),
            ),
            pw.SizedBox(height: 7),
          ],
          pw.Divider(),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text('Subtotal: ${money(detail.untaxed)}'),
                pw.Text('Impuestos: ${money(detail.tax)}'),
                pw.SizedBox(height: 8),
                pw.Text(
                  'Total del pedido: ${money(order.total)}',
                  style: pw.TextStyle(font: heading, fontSize: 22),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return document.save();
  }
}
