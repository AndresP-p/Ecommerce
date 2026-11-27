import 'package:ecommerce_mobile/features/account/application/buyer_profile.dart';
import 'package:ecommerce_mobile/features/account/presentation/pages/account_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('profile edit keeps errors and actions reachable at large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: AccountPage(
          signedIn: true,
          busy: false,
          loadProfile: () async =>
              const BuyerProfile('1', 'Ana', 'ana@example.test'),
          saveName: (_) async => throw StateError('offline'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.person_outline_rounded), findsOneWidget);
    expect(find.byTooltip('Cambiar foto de perfil'), findsOneWidget);
    await tester.ensureVisible(find.text('Editar nombre'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar nombre'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Ana Torres');
    tester.view.viewInsets = const FakeViewPadding(bottom: 220);
    await tester.pumpAndSettle();
    final save = find.text('Guardar nombre');
    await tester.drag(find.byType(ListView), const Offset(0, -190));
    await tester.pumpAndSettle();
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    final error = find.text(
      'No se pudo guardar el nombre. Inténtalo de nuevo.',
    );
    await tester.ensureVisible(error);
    await tester.pumpAndSettle();
    expect(
      tester
          .getSemantics(error)
          .getSemanticsData()
          .flagsCollection
          .isLiveRegion,
      isTrue,
    );
    final cancel = find.text('Cancelar');
    await tester.drag(find.byType(ListView), const Offset(0, -150));
    await tester.pumpAndSettle();
    await tester.ensureVisible(cancel);
    await tester.pumpAndSettle();
    await tester.tap(cancel);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Hola, Ana'), -150);
    expect(find.text('Hola, Ana'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('invalid names stay local and failed saves can be retried', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AccountPage(
          signedIn: true,
          busy: false,
          loadProfile: () async =>
              const BuyerProfile('1', 'Ana', 'ana@example.test'),
          saveName: (name) async {
            expect(name, 'Ana Torres');
            if (++attempts == 1) throw StateError('offline');
            return BuyerProfile('1', name, 'ana@example.test');
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Editar nombre'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar nombre'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), ' ');
    await tester.tap(find.text('Guardar nombre'));
    await tester.pumpAndSettle();
    expect(attempts, 0);
    await tester.enterText(find.byType(TextFormField), ' Ana Torres ');
    await tester.tap(find.text('Guardar nombre'));
    await tester.pumpAndSettle();
    expect(
      find.text('No se pudo guardar el nombre. Inténtalo de nuevo.'),
      findsOneWidget,
    );
    expect(find.text(' Ana Torres '), findsOneWidget);
    await tester.tap(find.text('Guardar nombre'));
    await tester.pumpAndSettle();
    expect(find.text('Ana Torres'), findsOneWidget);
    expect(find.text('ana@example.test'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
  });
}
