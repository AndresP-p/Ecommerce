import '../domain/operation_id.dart';
import 'checkout.dart';
export 'checkout.dart' show CheckoutLine;

final class PurchaseIntent {
  PurchaseIntent(
    this.scope,
    this.buyerId,
    this.operationId,
    List<CheckoutLine> lines,
  ) : lines = snapshotCheckoutLines(lines) {
    validateOperationId(operationId);
    final address = Uri.tryParse(scope);
    if (address == null ||
        !address.hasAuthority ||
        !['https', 'http'].contains(address.scheme) ||
        address.userInfo.isNotEmpty ||
        address.hasQuery ||
        address.hasFragment ||
        scope.length > 2048 ||
        buyerId.isEmpty ||
        buyerId.length > 128 ||
        buyerId.trim() != buyerId) {
      throw ArgumentError('Invalid purchase scope');
    }
  }
  final String scope, buyerId, operationId;
  final List<CheckoutLine> lines;
}

abstract interface class PurchaseIntents {
  Future<PurchaseIntent?> read(String scope, String buyerId);

  /// Atomically preserves any existing intent; never overwrites an uncertain purchase.
  Future<PurchaseIntent> reserve(PurchaseIntent proposed);

  /// Deletes only the exact acknowledged intent, including its operation identifier.
  Future<bool> clear(PurchaseIntent acknowledged, {bool consumeCart = false});
}

final class PurchaseStorageFailure implements Exception {
  const PurchaseStorageFailure();
}
