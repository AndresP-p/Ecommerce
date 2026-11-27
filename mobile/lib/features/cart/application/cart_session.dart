import '../domain/cart.dart';
import 'cart_drafts.dart';

/// Publishes changes only after their durable transaction succeeds.
final class CartSession {
  CartSession(this.drafts, this.scope);
  final CartDrafts drafts;
  final String scope;
  final Cart cart = Cart();
  String _owner = 'guest';
  int _revision = 0;
  bool _ready = false;
  Future<void> _tail = Future<void>.value();
  Future<void> flush() => _tail;
  String get owner => _owner;
  bool get ready => _ready;

  Future<void> loadGuest() {
    if (_owner != 'guest') {
      cart.replaceLines(const []);
      _ready = false;
    }
    return _serial(() async {
      final saved = await drafts.read(scope, 'guest');
      _owner = 'guest';
      _publish(saved);
    });
  }

  Future<void> adoptBuyer(
    String buyerId, {
    CartMergeChoice choice = CartMergeChoice.combine,
  }) => _serial(() async {
    final target = 'buyer:$buyerId';
    if (_owner != target && _owner != 'guest') {
      cart.replaceLines(const []);
      _ready = false;
    }
    final saved = await drafts.adoptGuest(scope, buyerId, choice: choice);
    _owner = target;
    _publish(saved);
  });
  Future<void> reload() => _serial(() async {
    _publish(await drafts.read(scope, _owner));
  });
  Future<void> apply(void Function(Cart) mutation) => _serial(() async {
    if (!_ready) throw const CartStorageFailure();
    final candidate = Cart.fromLines(cart.lines);
    mutation(candidate);
    _publish(await drafts.write(scope, _owner, _revision, candidate.lines));
  });
  void _publish(CartDraft draft) {
    cart.replaceLines(draft.lines);
    _revision = draft.revision;
    _ready = true;
  }

  Future<T> _serial<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {},
    );
    return result;
  }
}
