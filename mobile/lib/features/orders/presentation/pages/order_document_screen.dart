import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../domain/order.dart';
import '../documents/pdf_order_document.dart';

class OrderDocumentScreen extends StatefulWidget {
  const OrderDocumentScreen({super.key, required this.detail});
  final OrderDetails detail;

  @override
  State<OrderDocumentScreen> createState() => _OrderDocumentScreenState();
}

class _OrderDocumentScreenState extends State<OrderDocumentScreen> {
  late Future<Uint8List> _document;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant OrderDocumentScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.detail, widget.detail)) _load();
  }

  void _load() => _document = const PdfOrderDocument().build(widget.detail);

  Future<void> _export({required bool share}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _document;
      if (!mounted) return;
      final filename = 'pedido-${widget.detail.header.id}.pdf';
      if (share) {
        final shared = await Printing.sharePdf(
          bytes: bytes,
          filename: filename,
        );
        if (!shared) throw StateError('Share unavailable');
      } else {
        await Printing.layoutPdf(
          onLayout: (_) async => bytes,
          name: filename,
          format: PdfPageFormat.a4,
          dynamicLayout: false,
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            share ? 'No se pudo compartir el documento. Inténtalo nuevamente.' : 'No se pudo imprimir. Revisa el servicio de impresión e inténtalo nuevamente.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Resumen del pedido')),
    body: SafeArea(
      child: PdfPreview(
        build: (_) => _document,
        initialPageFormat: PdfPageFormat.a4,
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        dynamicLayout: false,
        useActions: false,
        scrollViewDecoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
        ),
        pdfPreviewPageDecoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        maxPageWidth: 760,
        pdfFileName: 'pedido-${widget.detail.header.id}.pdf',
        onError: (context, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('No se pudo preparar la vista previa.'),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () => setState(_load),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    bottomNavigationBar: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _export(share: false),
              icon: const Icon(Icons.print_outlined),
              label: const Text('Guardar o imprimir'),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _export(share: true),
              icon: const Icon(Icons.share_outlined),
              label: const Text('Compartir'),
            ),
          ],
        ),
      ),
    ),
  );
}
