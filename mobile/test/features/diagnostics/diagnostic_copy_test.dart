import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/account/presentation/pages/help_page.dart';

void main() {
  for (final fail in [false, true]) {
    testWidgets('clipboard result is truthful when failure=$fail', (tester) async {
      var calls = 0;
      await tester.pumpWidget(MaterialApp(home: HelpPage(
        onCopyDiagnostics: () async {
          calls++;
          if (fail) throw StateError('clipboard unavailable');
        },
      )));
      await tester.tap(find.text('Copiar diagnóstico'));
      await tester.pump();
      expect(calls, 1);
      expect(find.text(fail
          ? 'No pudimos copiar el diagnóstico. Inténtalo de nuevo.'
          : 'Diagnóstico copiado. Puedes pegarlo al pedir ayuda.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
