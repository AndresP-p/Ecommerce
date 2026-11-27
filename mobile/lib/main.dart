import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_localizations/flutter_localizations.dart';

import 'features/catalog/application/list_products.dart';
import 'features/catalog/application/variant_reader.dart';
import 'features/catalog/application/find_product.dart';
import 'features/catalog/application/list_categories.dart';
import 'bootstrap/api_configuration.dart';
import 'bootstrap/purchase_composition.dart';
import 'bootstrap/cart_composition.dart';
import 'bootstrap/flutter_diagnostic_hooks.dart';
import 'features/cart/application/cart_session.dart';
import 'features/catalog/infrastructure/http_catalog_repository.dart';
import 'features/account/infrastructure/http_accounts.dart';
import 'features/account/application/account_sessions.dart';
import 'features/account/infrastructure/secure_refresh_tokens.dart';
import 'features/orders/infrastructure/http_order_reader.dart';
import 'app/storefront_page.dart';
import 'shared/presentation/app_theme.dart';
import 'features/diagnostics/domain/diagnostic_journal.dart';
import 'features/diagnostics/infrastructure/diagnostic_http_client.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  PaintingBinding.instance.imageCache.maximumSizeBytes = 32 * 1024 * 1024;
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Cormorant Garamond',
    ], await rootBundle.loadString('assets/fonts/OFL-CormorantGaramond.txt'));
  });
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Manrope',
    ], await rootBundle.loadString('assets/fonts/OFL-Manrope.txt'));
  });
  runApp(const MainApp());
}

class MainApp extends StatefulWidget {
  const MainApp({super.key});
  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  final _diagnostics = DiagnosticJournal();
  late final FlutterDiagnosticHooks _diagnosticHooks;
  late final _client = DiagnosticHttpClient(http.Client(), _diagnostics);
  ListProducts? _catalog;
  FindProduct? _findProduct;
  VariantReader? _variants;
  ListCategories? _categories;
  HttpAccounts? _accounts;
  AccountSessions? _sessions;
  HttpOrderReader? _orders;
  PurchaseComposition? _purchases;
  CartComposition? _cartComposition;
  Future<CartSession>? _cartOpening;
  @override
  void initState() {
    super.initState();
    _diagnosticHooks = FlutterDiagnosticHooks.install(_diagnostics);
    try {
      final endpoint = configuredApiEndpoint();
      final repository = HttpCatalogRepository(_client, endpoint);
      _variants = repository;
      _accounts = HttpAccounts(_client, endpoint);
      _sessions = AccountSessions(
        scope: endpoint.route(['auth']).resolve('.').toString(),
        tokens: SecureRefreshTokens(),
        authenticate: _accounts!.login,
        renew: _accounts!.refresh,
        revoke: _accounts!.logout,
      );
      _purchases = PurchaseComposition(_client, endpoint, _accounts!);
      _cartComposition = CartComposition(endpoint);
      _cartOpening = _cartComposition!.openSession();
      _orders = HttpOrderReader(_client, endpoint);
      _catalog = ListProducts(repository);
      _findProduct = FindProduct(repository);
      _categories = ListCategories(repository);
    } on ArgumentError {
      _catalog = null;
    } on FormatException {
      _catalog = null;
    }
  }

  @override
  void dispose() {
    _diagnosticHooks.dispose();
    unawaited(_purchases?.close());
    unawaited(_cartComposition?.close());
    _client.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Ecommerce',
    locale: const Locale('es', 'EC'),
    supportedLocales: const [Locale('es', 'EC')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: appTheme(),
    home: _catalog == null
        ? const Scaffold(
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'La tienda no está disponible. Contacta con atención al cliente.',
                  ),
                ),
              ),
            ),
          )
        : FutureBuilder<CartSession>(
            future: _cartOpening,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Scaffold(
                  body: Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: 'Abriendo carrito',
                    ),
                  ),
                );
              }
              if (snapshot.hasError) {
                return Scaffold(
                  body: SafeArea(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('No pudimos abrir tu carrito.'),
                          FilledButton(
                            onPressed: () => setState(
                              () => _cartOpening = _cartComposition!
                                  .openSession(),
                            ),
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Scaffold(
                  body: Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: 'Abriendo carrito',
                    ),
                  ),
                );
              }
              return StorefrontPage(
                requireSignIn: true,
                onCopyDiagnostics: () => Clipboard.setData(
                  ClipboardData(text: _diagnostics.export(at: DateTime.now())),
                ),
                listProducts: _catalog!,
                findProduct: _findProduct,
                variants: _variants,
                listCategories: _categories,
                login: _sessions?.login,
                restoreSession: _sessions?.restore,
                register: _accounts?.register,
                logout: _sessions?.logout,
                orders: _orders,
                preparePurchase: _purchases?.forSession,
                cartSession: snapshot.data!,
                identifyBuyer: _accounts?.identify,
                loadProfile: _accounts?.profile,
                saveName: _accounts?.saveName,
              );
            },
          ),
  );
}
