import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/main.dart';

void main() {
  testWidgets(
    'native app controls use the same Spanish language as the interface',
    (tester) async {
      await tester.pumpWidget(const MainApp());
      final context = tester.element(find.byType(Scaffold).first);
      expect(MaterialLocalizations.of(context).backButtonTooltip, 'Atrás');
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
