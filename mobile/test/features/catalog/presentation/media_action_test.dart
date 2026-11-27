import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/media_action.dart';

void main() {
  for (final reduced in [false, true]) {
    testWidgets(
      'media action keeps target stable and respects reduced motion $reduced',
      (tester) async {
        var added = 0;
        const target = ValueKey('action');
        await tester.pumpWidget(
          MaterialApp(
            theme: appTheme(),
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: Scaffold(
                body: Center(
                  child: MediaAction(
                    key: target,
                    icon: Icons.add_shopping_cart_outlined,
                    label: 'Agregar Café al carrito',
                    caption: 'Agregar',
                    onPressed: () => added++,
                  ),
                ),
              ),
            ),
          ),
        );
        final before = tester.getSize(find.byKey(target));
        final gesture = await tester.startGesture(
          tester.getCenter(find.byKey(target)),
        );
        await tester.pump(const Duration(milliseconds: 100));
        final scale = tester.widget<AnimatedScale>(find.byType(AnimatedScale));
        expect(scale.scale, reduced ? 1 : 0.88);
        expect(tester.getSize(find.byKey(target)), before);
        expect(before.width, greaterThanOrEqualTo(48));
        await gesture.cancel();
        await tester.pumpAndSettle();
        expect(added, 0);
        expect(
          tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
          1,
        );
        await tester.tap(find.byKey(target));
        await tester.pumpAndSettle();
        expect(added, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
