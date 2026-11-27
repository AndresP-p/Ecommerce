import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/cart/domain/cart.dart';
import 'package:ecommerce_mobile/features/cart/domain/purchase_selection.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';

void main() {
  test(
    'dozen allocation uses variant prices and commits all lines together',
    () {
      const first = Product(
        id: 11,
        templateId: 3,
        name: 'Talla 38',
        indicativePrice: 12,
        currency: 'USD',
      );
      const second = Product(
        id: 12,
        templateId: 3,
        name: 'Talla 39',
        indicativePrice: 15,
        currency: 'USD',
      );
      const unrelated = Product(
        id: 12,
        templateId: 4,
        name: 'Otro modelo',
        indicativePrice: 15,
        currency: 'USD',
      );
      final selection = PurchaseSelection(
        presentation: PurchasePresentation.dozen,
        count: 1,
        quantitiesByVariant: {first.id: 5, second.id: 7},
      );
      final cart = Cart()..add(second, quantity: 993);
      expect(
        () => cart.addSelection(
          templateId: 3,
          selection: selection,
          variants: [first, second],
        ),
        throwsArgumentError,
      );
      expect(cart.lines.single.quantity, 993);
      cart.remove(second.id);
      expect(
        () => cart.addSelection(
          templateId: 3,
          selection: selection,
          variants: [first, unrelated],
        ),
        throwsArgumentError,
      );
      expect(cart.lines, isEmpty);
      final incomplete = PurchaseSelection(
        presentation: PurchasePresentation.dozen,
        count: 1,
        quantitiesByVariant: {11: 5},
      );
      expect(
        () => cart.addSelection(
          templateId: 3,
          selection: incomplete,
          variants: [first, second],
        ),
        throwsStateError,
      );
      expect(cart.lines, isEmpty);
      cart.addSelection(
        templateId: 3,
        selection: selection,
        variants: [first, second],
      );
      expect(cart.lines.map((line) => (line.product.id, line.quantity)), [
        (11, 5),
        (12, 7),
      ]);
      expect(cart.indicativeTotal, 165);
    },
  );

  test(
    'restoration replaces the whole cart only after validating every line',
    () {
      const old = Product(
        id: 1,
        name: 'Anterior',
        indicativePrice: 5,
        currency: 'USD',
      );
      const fresh = Product(
        id: 2,
        name: 'Nuevo',
        indicativePrice: 3,
        currency: 'USD',
      );
      final cart = Cart()..add(old);
      expect(
        () => cart.replaceLines([
          const CartLine(fresh, 2),
          const CartLine(old, 0),
        ]),
        throwsArgumentError,
      );
      expect(cart.lines.single.product.id, 1);
      cart.replaceLines([const CartLine(fresh, 2)]);
      expect(cart.lines.single.product.id, 2);
      expect(cart.lines.single.quantity, 2);
    },
  );
  test(
    'cart capacity rejects only new products and preserves existing quantities',
    () {
      final cart = Cart();
      for (var id = 1; id <= 100; id++) {
        cart.add(
          Product(
            id: id,
            name: 'Producto $id',
            indicativePrice: 1,
            currency: 'USD',
          ),
        );
      }
      expect(
        () => cart.add(
          const Product(
            id: 101,
            name: 'Extra',
            indicativePrice: 1,
            currency: 'USD',
          ),
        ),
        throwsA(isA<CartCapacityExceeded>()),
      );
      expect(cart.lines.length, 100);
      cart.add(cart.lines.first.product);
      expect(cart.lines.first.quantity, 2);
    },
  );

  const product = Product(id: 1, name: 'Café', indicativePrice: 12.5);
  test('PA-01 add, combine, change, subtotal and remove', () {
    final cart = Cart();
    cart.add(product);
    cart.add(product, quantity: 2);
    expect(cart.lines.length, 1);
    expect(cart.lines.single.quantity, 3);
    expect(cart.indicativeTotal, 37.5);
    cart.setQuantity(1, 2);
    expect(cart.indicativeTotal, 25);
    expect(() => cart.lines.clear(), throwsUnsupportedError);
    cart.remove(1);
    expect(cart.lines, isEmpty);
    expect(cart.indicativeTotal, 0);
  });
  test('invalid quantities leave the cart unchanged', () {
    final cart = Cart()..add(product);
    for (final quantity in [0, -1, 1000]) {
      expect(() => cart.add(product, quantity: quantity), throwsArgumentError);
      expect(() => cart.setQuantity(1, quantity), throwsArgumentError);
    }
    expect(cart.lines.single.quantity, 1);
    expect(() => cart.setQuantity(42, 1), throwsStateError);
  });
  test('cart rejects another currency without changing its contents', () {
    final cart = Cart()
      ..add(
        const Product(id: 1, name: 'A', indicativePrice: 10, currency: 'USD'),
      );
    expect(
      () => cart.add(
        const Product(id: 2, name: 'B', indicativePrice: 10, currency: 'EUR'),
      ),
      throwsArgumentError,
    );
    expect(cart.lines.length, 1);
    expect(cart.indicativeTotal, 10);
  });
  test(
    'confirmed purchase removes only purchased units and keeps later additions',
    () {
      final cart = Cart()..add(product, quantity: 5);
      const other = Product(id: 2, name: 'Té', indicativePrice: 3);
      cart.add(other, quantity: 2);
      cart.consumePurchased({1: 3, 99: 1});
      expect(cart.lines.first.quantity, 2);
      expect(cart.lines.last.product.id, 2);
      expect(cart.lines.last.quantity, 2);
      cart.consumePurchased({1: 7});
      expect(cart.lines.single.product.id, 2);
    },
  );
  test('invalid purchase quantities cannot partially mutate the cart', () {
    final cart = Cart()..add(product, quantity: 5);
    expect(() => cart.consumePurchased({1: 3, 2: 0}), throwsArgumentError);
    expect(cart.lines.single.quantity, 5);
    expect(() => cart.consumePurchased({0: 1}), throwsArgumentError);
    expect(cart.lines.single.quantity, 5);
  });
}
