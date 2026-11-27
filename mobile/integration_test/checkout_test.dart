import 'dart:io' show pid, Directory, File;

import 'package:http/http.dart' as http;
import 'package:ecommerce_mobile/features/account/infrastructure/secure_refresh_tokens.dart';
import 'package:ecommerce_mobile/features/account/infrastructure/http_accounts.dart';
import 'package:ecommerce_mobile/features/account/application/session.dart';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:ecommerce_mobile/bootstrap/api_configuration.dart';
import 'package:ecommerce_mobile/features/orders/infrastructure/sqlite_purchase_intents.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ecommerce_mobile/main.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/product_tile.dart';

import 'support/wait_for.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;
  testWidgets(
    'real Android purchase recovers lost confirmation without duplication',
    (tester) async {
      binding.testTextInput.register();
      addTearDown(binding.testTextInput.unregister);
      const productId = int.fromEnvironment('TEST_PRODUCT_ID');
      const email = String.fromEnvironment('TEST_EMAIL');
      const password = String.fromEnvironment('TEST_PASSWORD');
      const expectedTotal = String.fromEnvironment('TEST_ORDER_AMOUNT');
      const restart = bool.fromEnvironment('TEST_RESTART_RECOVERY');
      const buyer = String.fromEnvironment('TEST_BUYER_ID');
      final scope = configuredApiEndpoint()
          .route(['checkout'])
          .resolve('.')
          .toString();
      Future<String?> savedOperation() async {
        final store = await SqlitePurchaseIntents.open(
          path.join(await getDatabasesPath(), 'purchase-intents.db'),
        );
        try {
          return (await store.read(scope, buyer))?.operationId;
        } finally {
          await store.close();
        }
      }

      Future<String> encryptedRefresh() async {
        final token = await SecureRefreshTokens().read(scope);
        expect(token != null && token.isNotEmpty, isTrue);
        final preferences = Directory(
          path.join(path.dirname(await getDatabasesPath()), 'shared_prefs'),
        );
        final files = await preferences
            .list()
            .where((entry) => entry is File)
            .cast<File>()
            .toList();
        expect(files.isNotEmpty, isTrue);
        for (final file in files) {
          expect(
            (await file.readAsString()).contains(token!),
            isFalse,
            reason: 'Renewal token must not be plaintext in native preferences',
          );
        }
        return token!;
      }

      final previous = restart ? await savedOperation() : null;
      final previousRefresh = restart && previous != null
          ? await encryptedRefresh()
          : null;
      await tester.pumpWidget(const MainApp());
      if (restart && previous != null) {
        await waitFor(tester, find.byType(ProductTile));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DrawerButton));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DrawerButton));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cuenta').last);
        await waitFor(
          tester,
          find.text('Cerrar sesión en todos los dispositivos'),
        );
        await tester.pumpAndSettle();
        expect(await encryptedRefresh() != previousRefresh, isTrue);
        await tester.tap(find.byTooltip('Ver carrito'));
        await tester.pumpAndSettle();
        await waitFor(
          tester,
          find.byKey(const ValueKey('cart-line-$productId')),
        );
        await tester.tap(find.text('Revisar compra'));
        await waitFor(tester, find.text('Pedido confirmado'));
        await tester.pumpAndSettle();
        expect(find.text('Confirmar pedido'), findsNothing);
        expect(await savedOperation(), previous);
        await binding.convertFlutterSurfaceToImage();
        await tester.pump();
        await binding.takeScreenshot('checkout-restarted-confirmed');
        await tester.tap(find.text('Volver al carrito'));
        await waitFor(tester, find.text('Tu carrito está vacío.'));
        expect(await savedOperation(), isNull);
        final tokenBeforeLogout = await encryptedRefresh();
        await tester.tap(find.byType(DrawerButton));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DrawerButton));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cuenta').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cerrar sesión en todos los dispositivos'));
        await waitFor(
          tester,
          find.widgetWithText(FilledButton, 'Iniciar sesión'),
        );
        await tester.pumpAndSettle();
        expect(await SecureRefreshTokens().read(scope) == null, isTrue);
        final client = http.Client();
        try {
          await expectLater(
            HttpAccounts(
              client,
              configuredApiEndpoint(),
            ).refresh(tokenBeforeLogout),
            throwsA(
              isA<AuthFailure>().having(
                (e) => e.kind,
                'kind',
                AuthFailureKind.rejected,
              ),
            ),
          );
        } finally {
          client.close();
        }
        binding.reportData ??= {};
        binding.reportData!['acceptance'] = {
          'restart_phase': 'recovered',
          'secure_session_restored': true,
          'persisted_cart_restored': true,
          'durable_quantity_swipe_and_undo': true,
          'refresh_not_plaintext_in_preferences': true,
          'logout_cleared_secure_token': true,
          'global_logout_revoked_renewal': true,
          'android_pid': pid,
          'operation_id': previous,
          'persisted_intent_recovered': true,
          'reauthentication_required': false,
          'new_confirmation_not_requested': true,
          'physical_device': false,
        };
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        return;
      }
      final add = find.byKey(const ValueKey('add-to-cart-$productId'));
      await waitFor(tester, find.byType(ProductTile));
      await tester.enterText(
        find.byKey(const Key('catalog-search')),
        '[TEST ANDROID CHECKOUT] Service',
      );
      await tester.tap(find.byTooltip('Buscar productos'));
      await tester.pump();
      await waitFor(tester, add);
      await tester.scrollUntilVisible(add, 300, maxScrolls: 30);
      await tester.ensureVisible(add);
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Ver carrito'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byTooltip('Aumentar cantidad de [TEST ANDROID CHECKOUT] Service'),
      );
      await tester.pump();
      await waitFor(tester, find.text('2'));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const ValueKey('cart-line-$productId')),
        const Offset(-500, 0),
      );
      await waitFor(tester, find.text('Tu carrito está vacío.'));
      await tester.pumpAndSettle();
      await waitFor(tester, find.text('Deshacer').hitTestable());
      await tester.tap(find.text('Deshacer').hitTestable());
      await waitFor(tester, find.byKey(const ValueKey('cart-line-$productId')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byTooltip('Reducir cantidad de [TEST ANDROID CHECKOUT] Service'),
      );
      await waitFor(tester, find.text('1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Revisar compra'));
      await waitFor(tester, find.byKey(const Key('email')));
      await tester.enterText(find.byKey(const Key('email')), email);
      await tester.enterText(find.byKey(const Key('password')), password);
      await tester.tap(find.text('Iniciar sesión'));
      await waitFor(tester, find.text('Confirmar pedido'));
      await tester.pumpAndSettle();
      expect(find.text(expectedTotal), findsWidgets);
      await binding.convertFlutterSurfaceToImage();
      await tester.pump();
      await binding.takeScreenshot('checkout-review');
      await tester.tap(find.text('Confirmar pedido'));
      await waitFor(tester, find.text('Pedido pendiente'));
      await tester.pumpAndSettle();
      await binding.takeScreenshot('checkout-pending');
      if (restart) {
        await encryptedRefresh();
        final operation = await savedOperation();
        expect(operation, isNotNull);
        binding.reportData ??= {};
        binding.reportData!['acceptance'] = {
          'restart_phase': 'pending_saved',
          'android_pid': pid,
          'operation_id': operation,
          'physical_device': false,
        };
        // Leave the production widget/database open for host-side process stop.
        return;
      }
      await tester.tap(find.text('Comprobar pedido'));
      await waitFor(tester, find.text('Pedido confirmado'));
      await tester.pumpAndSettle();
      await binding.takeScreenshot('checkout-confirmed');
      await tester.tap(find.text('Volver al carrito'));
      await waitFor(tester, find.text('Tu carrito está vacío.'));
      binding.reportData ??= {};
      binding.reportData!['acceptance'] = {
        'real_api_catalogue': true,
        'authenticated_checkout': true,
        'native_quote_reviewed': true,
        'lost_confirmation_recovered': true,
        'cart_consumed_after_confirmation': true,
        'physical_device': false,
      };
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
