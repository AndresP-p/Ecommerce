import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/app/widgets/shopping_frame.dart';
import 'package:ecommerce_mobile/shared/presentation/app_motion.dart';

void main() {
  testWidgets(
    'reduced motion removes authored transition time while keeping navigation usable',
    (tester) async {
      var selected = 0;
      late Duration feedback;
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              disableAnimations: true,
            ),
            child: Builder(
              builder: (context) {
                feedback = AppMotion.feedback(context);
                return ShoppingFrame(
                  body: const Text('Contenido'),
                  section: 0,
                  units: 2,
                  onSelected: (index) => selected = index,
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(feedback, Duration.zero);
      expect(
        tester
            .widget<NavigationBar>(find.byType(NavigationBar))
            .animationDuration,
        Duration.zero,
      );
      expect(
        tester.widget<AnimatedSwitcher>(find.byType(AnimatedSwitcher)).duration,
        Duration.zero,
      );
      await tester.tap(find.byTooltip('Ver carrito'));
      await tester.pumpAndSettle();
      expect(selected, 1);
      expect(find.text('Contenido'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
