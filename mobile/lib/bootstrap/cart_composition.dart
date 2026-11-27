import '../features/cart/application/cart_drafts.dart';
import '../features/cart/application/cart_session.dart';
import '../features/cart/infrastructure/sqlite_cart_drafts.dart';
import '../shared/http/api_endpoint.dart';
import 'local_shopping_path.dart';

final class CartComposition {
  CartComposition(this.endpoint);
  final ApiEndpoint endpoint;
  Future<SqliteCartDrafts>? _opening;
  bool _closed = false;
  Future<CartSession> openSession() async {
    if (_closed) throw const CartStorageFailure();
    final store = await (_opening ??= _open());
    if (_closed) throw const CartStorageFailure();
    final session = CartSession(
      store,
      endpoint.route(['products']).resolve('.').toString(),
    );
    await session.loadGuest();
    return session;
  }

  Future<SqliteCartDrafts> _open() async {
    try {
      return await SqliteCartDrafts.open(await localShoppingPath());
    } catch (_) {
      _opening = null;
      throw const CartStorageFailure();
    }
  }

  Future<void> close() async {
    _closed = true;
    final opening = _opening;
    if (opening == null) return;
    try {
      await (await opening).close();
    } on CartStorageFailure {
      /* No opened handle. */
    }
  }
}
