import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/account/presentation/pages/login_page.dart';
import 'package:ecommerce_mobile/features/account/application/session.dart';

void main() {
  testWidgets(
    'missing password is explained at its own field without marking valid email',
    (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: LoginPage(
            login: (email, password) async {
              calls++;
              return const Session('access', 'refresh', 3600);
            },
          ),
        ),
      );
      await tester.enterText(
        find.byKey(const Key('email')),
        'buyer@example.com',
      );
      await tester.pump();
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
        reason: 'Sin contraseña el botón debe estar deshabilitado.',
      );
      expect(calls, 0);
    },
  );
  testWidgets(
    'invalid input never calls login; pending login prevents double submission',
    (tester) async {
      int calls = 0;
      final response = Completer<Session>();
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: LoginPage(
            login: (email, password) {
              calls++;
              return response.future;
            },
          ),
        ),
      );
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(calls, 0);
      await tester.enterText(
        find.byKey(const Key('email')),
        'buyer@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('password')),
        'RealPassword!42',
      );
      await tester.pump();
      await tester.tap(find.text('Iniciar sesión'));
      await tester.pump();
      expect(calls, 1);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      response.completeError(const AuthFailure(AuthFailureKind.rejected));
      await tester.pumpAndSettle();
      expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byKey(const Key('password'))).obscureText,
        isTrue,
      );
    },
  );
  testWidgets('account creation waits for server and then returns to login', (
    tester,
  ) async {
    final registered = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: LoginPage(
          login: (email, password) async =>
              const Session('access', 'refresh', 3600),
          register: (email, password, name) {
            expect(email, 'buyer@example.com');
            expect(name, 'Ana Torres');
            return registered.future;
          },
        ),
      ),
    );
    await tester.tap(find.text('Crear cuenta'));
    await tester.pump();
    await tester.enterText(find.widgetWithText(TextField, 'Nombre'), 'Ana');
    await tester.enterText(
      find.widgetWithText(TextField, 'Apellido'),
      'Torres',
    );
    await tester.enterText(find.byKey(const Key('email')), 'buyer@example.com');
    await tester.enterText(
      find.byKey(const Key('password')),
      'RealPassword!42',
    );
    final submit = find.widgetWithText(FilledButton, 'Crear cuenta');
    await tester.ensureVisible(submit);
    await tester.pump();
    expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
    await tester.tap(submit);
    await tester.pump();
    expect(find.text('Cuenta creada. Ya puedes iniciar sesión.'), findsNothing);
    registered.complete();
    await tester.pumpAndSettle();
    expect(
      find.text('Cuenta creada. Ya puedes iniciar sesión.'),
      findsOneWidget,
    );
  });
}
