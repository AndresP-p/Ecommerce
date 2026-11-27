import '../domain/cart.dart';

final class CartDraft {
  CartDraft(this.revision, List<CartLine> lines)
    : lines = List.unmodifiable(lines);
  final int revision;
  final List<CartLine> lines;
}

enum CartMergeChoice { combine, keepSaved, useGuest }

final class CartMergeConflict implements Exception {
  const CartMergeConflict();
}

List<CartLine> mergeCartLines(
  List<CartLine> saved,
  List<CartLine> guest,
  CartMergeChoice choice,
) {
  if (choice == CartMergeChoice.keepSaved) return snapshotCartDraft(saved);
  if (choice == CartMergeChoice.useGuest) return snapshotCartDraft(guest);
  try {
    final combined = Cart.fromLines(saved);
    for (final line in guest) {
      combined.add(line.product, quantity: line.quantity);
    }
    return snapshotCartDraft(combined.lines);
  } on ArgumentError {
    throw const CartMergeConflict();
  }
}

abstract interface class CartDrafts {
  Future<CartDraft> adoptGuest(
    String scope,
    String buyerId, {
    CartMergeChoice choice = CartMergeChoice.combine,
  });
  Future<CartDraft> read(String scope, String owner);
  Future<CartDraft> write(
    String scope,
    String owner,
    int expectedRevision,
    List<CartLine> lines,
  );
}

final class CartStorageFailure implements Exception {
  const CartStorageFailure();
}

final class CartDraftConflict implements Exception {
  const CartDraftConflict();
}

void validateCartBinding(String scope, String owner) {
  final uri = Uri.tryParse(scope);
  if (uri == null ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      !['https', 'http'].contains(uri.scheme) ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      scope.length > 2048 ||
      scope.trim() != scope ||
      owner.length > 134 ||
      owner.trim() != owner ||
      (owner != 'guest' &&
          (!owner.startsWith('buyer:') || owner.length <= 6))) {
    throw ArgumentError('Invalid cart binding');
  }
}

List<CartLine> snapshotCartDraft(List<CartLine> lines) {
  if (lines.length > Cart.maxLines) {
    throw ArgumentError('At most 100 cart lines');
  }
  final ids = <int>{};
  final validated = Cart();
  for (final line in lines) {
    final product = line.product;
    if (product.id <= 0 ||
        !ids.add(product.id) ||
        product.name.trim().isEmpty ||
        product.name.length > 2048 ||
        !product.indicativePrice.isFinite ||
        product.indicativePrice < 0 ||
        product.currency.isEmpty ||
        product.currency.length > 10 ||
        product.currency.trim() != product.currency) {
      throw ArgumentError('Invalid cached cart product');
    }
    validated.add(product, quantity: line.quantity);
  }
  return validated.lines;
}
