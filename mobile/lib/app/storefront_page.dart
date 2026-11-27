import 'dart:async';

import 'package:flutter/material.dart';

import '../features/catalog/application/list_products.dart';
import '../features/catalog/application/find_product.dart';
import '../features/catalog/application/favorites_service.dart';
import '../features/catalog/application/variant_reader.dart';
import '../features/catalog/presentation/pages/product_page.dart';
import '../features/catalog/presentation/widgets/catalog_layout_menu.dart';
import '../features/catalog/application/list_categories.dart';
import '../features/catalog/domain/entities/product.dart';
import '../features/cart/domain/cart.dart';
import '../features/cart/application/cart_session.dart';
import '../features/cart/application/cart_drafts.dart';
import '../features/cart/presentation/pages/cart_page.dart';
import '../features/cart/presentation/cart_merge_dialog.dart';
import '../features/account/presentation/pages/login_page.dart';
import '../features/account/presentation/pages/account_page.dart';
import '../features/account/application/session.dart';
import '../features/account/application/buyer_profile.dart';
import '../features/orders/application/order_reader.dart';
import '../features/orders/presentation/pages/order_history_screen.dart';
import '../features/catalog/presentation/widgets/product_tile.dart';
import '../features/catalog/presentation/widgets/product_thumbnail.dart';
import 'widgets/shopping_frame.dart';
import '../features/orders/application/purchase_confirmation.dart';
import '../features/orders/application/purchase_intents.dart';
import '../features/orders/presentation/pages/checkout_page.dart';
import '../features/catalog/presentation/catalog_view.dart';
import '../features/catalog/presentation/pages/favorites_page.dart';

class StorefrontPage extends StatefulWidget {
  const StorefrontPage({
    super.key,
    required this.listProducts,
    this.findProduct,
    this.variants,
    this.listCategories,
    this.login,
    this.register,
    this.logout,
    this.orders,
    this.preparePurchase,
    this.restoreSession,
    this.cartSession,
    this.identifyBuyer,
    this.loadProfile,
    this.saveName,
    this.onCopyDiagnostics,
    this.requireSignIn = false,
  });
  final Future<PurchaseConfirmation> Function(Session)? preparePurchase;
  final CartSession? cartSession;
  final Future<String> Function(Session)? identifyBuyer;
  final Future<BuyerProfile> Function(Session)? loadProfile;
  final Future<BuyerProfile> Function(Session, String)? saveName;
  final Future<void> Function()? onCopyDiagnostics;
  final ListProducts listProducts;
  final FindProduct? findProduct;
  final VariantReader? variants;
  final ListCategories? listCategories;
  final LoginAction? login;
  final bool requireSignIn;
  final Future<Session?> Function()? restoreSession;
  final OrderReader? orders;
  final Future<void> Function(Session)? logout;
  final Future<void> Function(String, String, String)? register;
  @override
  State<StorefrontPage> createState() => _StorefrontPageState();
}

class _StorefrontPageState extends State<StorefrontPage> {
  final _memoryCart = Cart();
  Cart get _cart => widget.cartSession?.cart ?? _memoryCart;
  bool _cartSaving = false;
  bool _cartBinding = false;
  bool _buyerReady = false;
  Session? _session;
  bool _endingSession = false;
  bool _restoringSession = false;
  bool _restoreFailed = false;
  bool _preparingPurchase = false;
  int _section = 0;
  int _primarySection = 0;
  int _ordersRevision = 0;
  bool _accountVisited = false;
  @override
  void initState() {
    super.initState();
    if (widget.restoreSession != null) _restoreSession();
  }

  Future<void> _restoreSession({bool synchronizeCart = true}) async {
    if (_restoringSession || widget.restoreSession == null) return;
    setState(() {
      _restoringSession = true;
      _restoreFailed = false;
    });
    try {
      final restored = await widget.restoreSession!();
      if (!mounted) return;
      setState(() => _session = restored);
      if (synchronizeCart || restored == null) await _syncCartOwner(restored);
    } on AuthFailure catch (error) {
      if (error.kind == AuthFailureKind.rejected) {
        await _expireSession();
      } else if (mounted) {
        setState(() => _restoreFailed = true);
      }
    } on CartStorageFailure {
      if (mounted) setState(() => _restoreFailed = true);
    } finally {
      if (mounted) setState(() => _restoringSession = false);
    }
  }

  Widget _tile(Product product, CatalogLayout layout) => ProductTile(
    layout: layout,
    product: product,
    onOpen: widget.findProduct == null ? null : () => _openProduct(product),
    onAdd: () => _addToCart(product),
  );

  void _openProduct(Product product) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProductPage(
          id: product.id,
          findProduct: widget.findProduct!,
          preview: product,
          onAdd: _addToCart,
          variants: widget.variants,
          onAddSelection: (templateId, selection, variants) => _mutateCart(
            (cart) => cart.addSelection(
              templateId: templateId,
              selection: selection,
              variants: variants,
            ),
          ),
        ),
      ),
    );
  }

  void _openFavorites() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FavoritesPage(
          findProduct: widget.findProduct,
          onOpenProduct: widget.findProduct == null ? null : _openProduct,
        ),
      ),
    );
  }

  Future<bool> _mutateCart(void Function(Cart) mutation) async {
    if (_cartSaving || _cartBinding || _restoringSession || _endingSession) {
      return false;
    }
    setState(() => _cartSaving = true);
    try {
      final persistent = widget.cartSession;
      if (persistent == null) {
        mutation(_cart);
      } else {
        await persistent.apply(mutation);
      }
      return true;
    } on CartCapacityExceeded {
      if (mounted) {
        _purchaseError(
          'Puedes agregar hasta 100 productos distintos. Quita uno para continuar.',
        );
      }
    } on CartDraftConflict {
      if (widget.cartSession != null) {
        try {
          await widget.cartSession!.reload();
        } on CartStorageFailure {
          /* Keep last committed projection. */
        }
      }
      if (mounted) {
        _purchaseError(
          'Tu carrito cambió. Revisa su contenido antes de continuar.',
        );
      }
    } on CartStorageFailure {
      if (mounted) {
        _purchaseError('No pudimos guardar tu carrito. Inténtalo de nuevo.');
      }
    } on ArgumentError {
      if (mounted) {
        _purchaseError('Revisa la cantidad y la moneda de los productos.');
      }
    } finally {
      if (mounted) setState(() => _cartSaving = false);
    }
    return false;
  }

  Future<void> _addToCart(Product product) async {
    if (await _mutateCart((cart) => cart.add(product)) &&
        mounted &&
        _section == 0) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${product.name} agregado al carrito'),
          action: SnackBarAction(
            label: 'Ver carrito',
            onPressed: () => _selectSection(1),
          ),
        ),
      );
    }
  }

  Future<bool> _syncCartOwner(Session? session) async {
    final ready = await _bindCartOwner(session);
    if (widget.requireSignIn && mounted) {
      final cart = widget.cartSession;
      final owner = ready && session != null ? cart?.owner : null;
      unawaited(
        FavoritesService.instance.bindBuyer(
          owner?.startsWith('buyer:') == true ? owner!.substring(6) : null,
          scope: cart?.scope ?? '',
        ),
      );
    }
    if (mounted) setState(() => _buyerReady = session != null && ready);
    return ready;
  }

  Future<bool> _bindCartOwner(Session? session) async {
    final cart = widget.cartSession;
    if (cart == null) return true;
    setState(() => _cartBinding = true);
    try {
      if (session == null) {
        await cart.loadGuest();
        return true;
      }
      final identify = widget.identifyBuyer;
      if (identify == null) throw const CartStorageFailure();
      final buyer = await identify(session);
      if (cart.owner == 'buyer:$buyer' && cart.ready) return true;
      try {
        await cart.adoptBuyer(buyer);
      } on CartMergeConflict {
        if (!mounted) return false;
        final choice = await showDialog<CartMergeChoice>(
          context: context,
          builder: (context) => const CartMergeDialog(),
        );
        if (choice == null) {
          await cart.loadGuest();
          return false;
        }
        await cart.adoptBuyer(buyer, choice: choice);
      }
      return true;
    } finally {
      if (mounted) setState(() => _cartBinding = false);
    }
  }

  Future<void> _expireSession() async {
    if (!mounted) return;
    setState(_clearSession);
    try {
      await _syncCartOwner(null);
    } on CartStorageFailure {
      if (mounted) {
        _purchaseError('No pudimos abrir tu carrito. Inténtalo de nuevo.');
      }
    }
  }

  Future<void> _retryCart() async {
    try {
      await _syncCartOwner(_session);
    } on CartStorageFailure {
      if (mounted) {
        _purchaseError('No pudimos abrir tu carrito. Inténtalo de nuevo.');
      }
    } on AuthFailure {
      _expireSession();
    }
  }

  Future<void> _manageAccount() async {
    if (_restoringSession || _endingSession || _cartSaving || _cartBinding) {
      return;
    }
    if (_session != null) {
      setState(() {
        _endingSession = true;
      });
      try {
        if (widget.restoreSession != null) {
          await _restoreSession(synchronizeCart: false);
          if (_restoreFailed || _session == null) {
            throw const AuthFailure(AuthFailureKind.rejected);
          }
        }
        await widget.logout?.call(_session!);
        if (mounted) {
          setState(_clearSession);
          await _syncCartOwner(null);
        }
      } on CartStorageFailure {
        if (mounted) {
          _purchaseError('No pudimos abrir tu carrito. Inténtalo de nuevo.');
        }
      } on AuthFailure catch (error) {
        if (error.kind == AuthFailureKind.rejected) await _expireSession();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'No se pudo confirmar el cierre. Inténtalo nuevamente.',
              ),
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _endingSession = false;
          });
        }
      }
      return;
    }
    final session = await Navigator.of(context).push<Session>(
      MaterialPageRoute(
        builder: (_) =>
            LoginPage(login: widget.login!, register: widget.register),
      ),
    );
    if (mounted && session != null) await _acceptSession(session);
  }

  Future<void> _acceptSession(Session session) async {
    setState(() {
      _session = session;
      _buyerReady = false;
      _restoreFailed = false;
    });
    await _retryCart();
  }

  void _clearSession() {
    _session = null;
    _buyerReady = false;
    _ordersRevision = 0;
    _accountVisited = false;
    if (widget.requireSignIn) {
      _section = 0;
      _primarySection = 0;
    }
  }

  Future<void> _checkout() async {
    final prepare = widget.preparePurchase;
    if (prepare == null ||
        _preparingPurchase ||
        _restoringSession ||
        _cartSaving ||
        _cartBinding) {
      return;
    }
    setState(() => _preparingPurchase = true);
    try {
      if (widget.restoreSession != null) {
        await _restoreSession();
        if (!mounted || _restoreFailed) return;
      }
      if (_session == null) {
        if (widget.login == null) return;
        await _manageAccount();
      }
      final session = _session;
      if (!mounted || session == null) return;
      if (!await _syncCartOwner(session) || !mounted) return;
      final confirmation = await prepare(session);
      if (!mounted) return;
      final result = await Navigator.of(context).push<CheckoutCompletion>(
        MaterialPageRoute(
          builder: (_) => CheckoutPage(
            confirmation: confirmation,
            session: session,
            items: _cart.lines,
            onSessionExpired: _expireSession,
          ),
        ),
      );
      if (mounted) {
        if (result != null) _ordersRevision++;
        if (widget.cartSession != null) {
          await widget.cartSession!.reload();
          if (mounted) setState(() {});
        } else if (result != null) {
          setState(
            () => _cart.consumePurchased({
              for (final line in result.lines) line.productId: line.quantity,
            }),
          );
        }
      }
    } on CartStorageFailure {
      if (mounted) {
        _purchaseError('No pudimos abrir tu carrito. Inténtalo de nuevo.');
      }
    } on AuthFailure catch (error) {
      if (mounted) {
        if (error.kind == AuthFailureKind.rejected) {
          await _expireSession();
        }
        _purchaseError(
          error.kind == AuthFailureKind.rejected
              ? 'Tu sesión venció. Inicia sesión de nuevo.'
              : 'No pudimos preparar la compra. Inténtalo de nuevo.',
        );
      }
    } on PurchaseStorageFailure {
      if (mounted) {
        _purchaseError(
          'No pudimos abrir la compra guardada. Inténtalo de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _preparingPurchase = false);
    }
  }

  void _purchaseError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.requireSignIn) {
      if (_restoringSession || _cartBinding || _endingSession) {
        return const Scaffold(
          body: Center(
            child: CircularProgressIndicator(
              semanticsLabel: 'Cargando tu cuenta',
            ),
          ),
        );
      }
      if (_session == null && !_restoreFailed) {
        return LoginPage(
          login: widget.login!,
          register: widget.register,
          onAuthenticated: _acceptSession,
        );
      }
      if (!_buyerReady || _restoreFailed) {
        return Scaffold(
          appBar: AppBar(title: const Text('Ecommerce')),
          body: Center(
            child: FilledButton(
              onPressed: _restoreFailed ? _restoreSession : _retryCart,
              child: const Text('Reintentar acceso a tu cuenta'),
            ),
          ),
        );
      }
    }
    final units = _cart.lines.fold<int>(
      0,
      (count, line) => count + line.quantity,
    );
    return ShoppingFrame(
      appBar: AppBar(
        title: Text(['Catálogo', 'Carrito', 'Mis pedidos', 'Cuenta'][_section]),
      ),
      onAccount: () => _selectSection(3),
      onHelp: null,
      body: IndexedStack(
        index: _section,
        children: [
          _pane(
            0,
            CatalogView(
              listProducts: widget.listProducts,
              listCategories: widget.listCategories,
              itemBuilder: _tile,
              onOpenFavorites: _openFavorites,
            ),
          ),
          _pane(
            1,
            CartPage(
              showAppBar: false,
              onOpenProduct: widget.findProduct == null ? null : _openProduct,
              cart: _cart,
              productPreviewBuilder: widget.findProduct == null
                  ? null
                  : (product) => ProductThumbnail(
                      key: ValueKey('cart-photo-${product.id}'),
                      id: product.id,
                      name: product.name,
                      findProduct: widget.findProduct!,
                      active: _section == 1,
                      fitContainer: true,
                    ),
              onMutate: _mutateCart,
              busy:
                  _cartSaving ||
                  _cartBinding ||
                  _endingSession ||
                  _restoringSession,
              loading: _cartBinding || _restoringSession,
              unavailable:
                  widget.cartSession != null && !widget.cartSession!.ready,
              onRetry: _retryCart,
              onCheckout: widget.preparePurchase == null ? null : _checkout,
              checkoutBusy:
                  _preparingPurchase ||
                  _restoringSession ||
                  _cartSaving ||
                  _cartBinding,
            ),
          ),
          _pane(2, switch ((_session, widget.orders)) {
            (final session?, final reader?)
                when !_cartBinding &&
                    (!widget.requireSignIn || _ordersRevision > 0) =>
              OrderHistoryScreen(
                key: ValueKey('${session.accessToken}-$_ordersRevision'),
                reader: reader,
                session: session,
                findProduct: widget.findProduct,
                onSessionExpired: _expireSession,
                showAppBar: false,
              ),
            _ => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: _restoringSession
                    ? const CircularProgressIndicator(
                        semanticsLabel: 'Comprobando sesión',
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _session == null
                                ? 'Inicia sesión para ver tus pedidos.'
                                : 'Tus pedidos no están disponibles en este momento.',
                            textAlign: TextAlign.center,
                          ),
                          if (_session == null && widget.login != null) ...[
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: _manageAccount,
                              child: const Text('Iniciar sesión'),
                            ),
                          ],
                        ],
                      ),
              ),
            ),
          }),
          _pane(
            3,
            AccountPage(
              key: ObjectKey(_session),
              loadProfile:
                  _accountVisited &&
                      _session != null &&
                      widget.loadProfile != null
                  ? () => widget.loadProfile!(_session!)
                  : null,
              showAppBar: false,
              saveName: switch ((_session, widget.saveName)) {
                (final session?, final save?) => (name) => save(session, name),
                _ => null,
              },
              signedIn: _session != null,
              busy:
                  _endingSession ||
                  _restoringSession ||
                  _cartBinding ||
                  _cartSaving,
              restoring: _restoringSession,
              sessionNotice: _restoreFailed
                  ? 'No pudimos recuperar tu sesión. Inténtalo de nuevo.'
                  : null,
              onRetrySession: _restoreFailed ? _restoreSession : null,
              onSignIn: widget.login == null ? null : _manageAccount,
              onSignOut: widget.logout == null ? null : _manageAccount,
              onViewOrders: () => _selectSection(2),
              onViewFavorites: _openFavorites,
            ),
          ),
        ],
      ),
      units: units,
      section: _primarySection,
      onSelected: _selectSection,
    );
  }

  void _selectSection(int index) {
    if (index == _section) return;
    if (_section == 0) ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() {
      _section = index;
      if (index < 3) _primarySection = index;
      if (index == 3) _accountVisited = true;
      if (index == 2 && _ordersRevision == 0) _ordersRevision++;
    });
  }

  Widget _pane(int index, Widget child) => TickerMode(
    enabled: _section == index,
    child: ExcludeFocus(excluding: _section != index, child: child),
  );
}
