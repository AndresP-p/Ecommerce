import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/catalog/application/catalog_repository.dart';
import 'package:ecommerce_mobile/features/catalog/application/list_products.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/catalog_view.dart';
import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';

void main() {
  Future<void> show(WidgetTester tester, _Source source) => tester.pumpWidget(
    MaterialApp(
      theme: appTheme(),
      home: Scaffold(
        body: CatalogView(
          listProducts: ListProducts(source),
          itemBuilder: (p, layout) => SizedBox(height: 80, child: Text(p.name)),
        ),
      ),
    ),
  );
  Future<void> submit(WidgetTester tester, String value) async {
    await tester.enterText(find.byKey(const Key('catalog-search')), value);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
  }

  testWidgets(
    'editing is local; explicit submission applies query and resets cursor',
    (tester) async {
      final source = _Source();
      await show(tester, source);
      source.calls.last.result.complete(_page('Inicial'));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const Key('catalog-product-list')),
        const Offset(0, -2200),
      );
      await tester.pump();
      expect(source.calls.last.afterId, 20);
      source.calls.last.result.complete(_page('Segunda', start: 21));
      await tester.pumpAndSettle();
      final callsBeforeEditing = source.calls.length;
      await tester.enterText(
        find.byKey(const Key('catalog-search')),
        '  Café  ',
      );
      expect(source.calls.length, callsBeforeEditing);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(source.calls.last.afterId, isNull);
      expect(source.calls.last.search, 'Café');
      source.calls.last.result.complete([_product('Café encontrado')]);
      await tester.pumpAndSettle();
      expect(find.text('Café encontrado'), findsOneWidget);
      expect(find.text('Búsqueda: Café'), findsOneWidget);
      expect(find.byTooltip('Página siguiente'), findsNothing);
    },
  );

  testWidgets(
    'new search remains possible while loading and ignores late response',
    (tester) async {
      final source = _Source();
      await show(tester, source);
      source.calls.last.result.complete([]);
      await tester.pumpAndSettle();
      await submit(tester, 'Viejo');
      final old = source.calls.last;
      await submit(tester, 'Nuevo');
      final current = source.calls.last;
      current.result.complete([_product('Resultado nuevo')]);
      await tester.pumpAndSettle();
      old.result.complete([_product('Resultado viejo')]);
      await tester.pumpAndSettle();
      expect(find.text('Resultado nuevo'), findsOneWidget);
      expect(find.text('Resultado viejo'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'failed query keeps its controls and can be cleared deliberately',
    (tester) async {
      final source = _Source();
      await show(tester, source);
      source.calls.last.result.complete([]);
      await tester.pumpAndSettle();
      await submit(tester, 'Café');
      source.calls.last.result.completeError(const CatalogUnavailable());
      await tester.pumpAndSettle();
      expect(find.text('No pudimos cargar el catálogo.'), findsOneWidget);
      await tester.tap(find.byTooltip('Quitar búsqueda'));
      await tester.pump();
      expect(source.calls.last.search, isNull);
      expect(source.calls.last.afterId, isNull);
      source.calls.last.result.complete([_product('Restaurado')]);
      await tester.pumpAndSettle();
      expect(find.text('Restaurado'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('catalog-search')))
            .controller!
            .text,
        isEmpty,
      );
    },
  );

  testWidgets('search stays accessible with keyboard inset and enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 200);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final source = _Source();
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: CatalogView(
            listProducts: ListProducts(source),
            itemBuilder: (p, layout) => Text(p.name),
          ),
        ),
      ),
    );
    source.calls.last.result.complete([]);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('catalog-search')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Product _product(String name) =>
    Product(id: 1, name: name, indicativePrice: 1, currency: 'USD');
List<Product> _page(String name, {int start = 1}) => List.generate(
  21,
  (i) => Product(
    id: start + i,
    name: '$name $i',
    indicativePrice: 1,
    currency: 'USD',
  ),
);

class _Call {
  _Call(this.offset, this.search, this.afterId);
  final int offset;
  final int? afterId;
  final String? search;
  final result = Completer<List<Product>>();
}

class _Source implements CatalogRepository {
  final calls = <_Call>[];
  @override
  Future<List<Product>> list({
    required int offset,
    required int limit,
    int? categoryId,
    String? search,
    int? afterId,
  }) {
    final call = _Call(offset, search, afterId);
    calls.add(call);
    return call.result.future;
  }
}
