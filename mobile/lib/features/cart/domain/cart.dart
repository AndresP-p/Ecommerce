import '../../catalog/domain/entities/product.dart';
import 'purchase_selection.dart';

final class CartLine {
  const CartLine(this.product, this.quantity);
  final Product product;
  final int quantity;
  double get indicativeSubtotal => product.indicativePrice * quantity;
}

final class CartCapacityExceeded extends ArgumentError {
  CartCapacityExceeded() : super('At most 100 distinct cart products');
}

final class Cart {
  Cart();
  Cart.fromLines(Iterable<CartLine> lines) {
    for (final line in lines) {
      add(line.product, quantity: line.quantity);
    }
  }
  static const maxLines = 100;

  void replaceLines(Iterable<CartLine> lines) =>
      _replaceWith(Cart.fromLines(lines));

  void _replaceWith(Cart replacement) {
    _lines
      ..clear()
      ..addAll(replacement._lines);
  }

  void addSelection({
    required int templateId,
    required PurchaseSelection selection,
    required Iterable<Product> variants,
  }) {
    final quantities = selection.requireCompleteAllocation();
    if (templateId <= 0) throw ArgumentError('Invalid template ID');
    final byId = <int, Product>{};
    for (final variant in variants) {
      if (variant.templateId != templateId || byId.containsKey(variant.id)) {
        throw ArgumentError('Expected distinct variants of the same model');
      }
      byId[variant.id] = variant;
    }
    final candidate = Cart.fromLines(_lines.values);
    for (final entry in quantities.entries) {
      final variant = byId[entry.key];
      if (variant == null) throw ArgumentError('Selected variant is missing');
      candidate.add(variant, quantity: entry.value);
    }
    _replaceWith(candidate);
  }

  final Map<int, CartLine> _lines = {};
  List<CartLine> get lines => List.unmodifiable(_lines.values);
  double get indicativeTotal =>
      _lines.values.fold(0, (sum, line) => sum + line.indicativeSubtotal);
  void add(Product product, {int quantity = 1}) {
    _validate(quantity);
    if (_lines.isNotEmpty &&
        _lines.values.first.product.currency != product.currency) {
      throw ArgumentError('Cannot mix currencies in one cart');
    }
    final existing = _lines[product.id];
    if (existing == null && _lines.length >= maxLines) {
      throw CartCapacityExceeded();
    }
    final combined = (existing?.quantity ?? 0) + quantity;
    _validate(combined);
    _lines[product.id] = CartLine(product, combined);
  }

  void setQuantity(int productId, int quantity) {
    _validate(quantity);
    final line = _lines[productId];
    if (line == null) throw StateError('Product is not in cart');
    _lines[productId] = CartLine(line.product, quantity);
  }

  /// Called only after the application verifies a confirmed purchase.
  /// Preserve products and units added after the purchased snapshot.
  void consumePurchased(Map<int, int> quantities) {
    for (final entry in quantities.entries) {
      if (entry.key <= 0) throw ArgumentError('Product ID must be positive');
      _validate(entry.value);
    }
    for (final entry in quantities.entries) {
      final line = _lines[entry.key];
      if (line == null) continue;
      final remaining = line.quantity - entry.value;
      if (remaining <= 0) {
        _lines.remove(entry.key);
      } else {
        _lines[entry.key] = CartLine(line.product, remaining);
      }
    }
  }

  void remove(int productId) => _lines.remove(productId);
  void _validate(int quantity) {
    if (quantity <= 0 || quantity > 999) {
      throw ArgumentError('Quantity must be 1–999');
    }
  }
}
