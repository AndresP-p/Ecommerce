import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/catalog_layout_menu.dart';
import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';

void main() {
  testWidgets(
    'one compact control exposes three named layouts and current selection',
    (tester) async {
      var layout = CatalogLayout.compact;
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Align(
                alignment: Alignment.topRight,
                child: CatalogLayoutMenu(
                  layout: layout,
                  onChanged: (value) => setState(() => layout = value),
                ),
              ),
            ),
          ),
        ),
      );
      final control = find.byKey(const Key('catalog-layout'));
      expect(tester.getSize(control).width, lessThanOrEqualTo(48));
      expect(tester.getSize(control).height, greaterThanOrEqualTo(48));
      await tester.tap(control);
      await tester.pumpAndSettle();
      for (final label in ['Lista compacta', 'Cuadrícula', 'Colección']) {
        expect(find.text(label), findsOneWidget);
      }
      await tester.tap(find.text('Colección'));
      await tester.pumpAndSettle();
      expect(layout, CatalogLayout.collection);
      expect(find.byTooltip('Cambiar vista: Colección'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
