import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/cart/domain/purchase_selection.dart';

void main() {
  test('presentations convert to inventory units without changing stock', () {
    expect(
      PurchaseSelection(
        presentation: PurchasePresentation.single,
        count: 3,
      ).totalUnits,
      3,
    );
    expect(
      PurchaseSelection(
        presentation: PurchasePresentation.halfDozen,
        count: 2,
      ).totalUnits,
      12,
    );
    expect(
      PurchaseSelection(
        presentation: PurchasePresentation.dozen,
        count: 2,
      ).totalUnits,
      24,
    );
  });

  test('rejects empty, negative and excessive quantities', () {
    for (final count in [0, -1, 84]) {
      expect(
        () => PurchaseSelection(
          presentation: PurchasePresentation.dozen,
          count: count,
        ),
        throwsArgumentError,
      );
    }
    expect(
      PurchaseSelection(
        presentation: PurchasePresentation.dozen,
        count: 83,
      ).totalUnits,
      996,
    );
  });

  test('incomplete allocation cannot be submitted', () {
    final selection = PurchaseSelection(
      presentation: PurchasePresentation.dozen,
      count: 1,
      quantitiesByVariant: {38: 2, 39: 4},
    );
    expect(selection.remainingUnits, 6);
    expect(selection.isComplete, isFalse);
    expect(() => selection.requireCompleteAllocation(), throwsStateError);
  });

  test('complete assortment preserves exact variant quantities', () {
    final selection = PurchaseSelection(
      presentation: PurchasePresentation.dozen,
      count: 1,
      quantitiesByVariant: {138: 2, 139: 4, 140: 4, 141: 2},
    );
    expect(selection.isComplete, isTrue);
    expect(selection.requireCompleteAllocation(), {
      138: 2,
      139: 4,
      140: 4,
      141: 2,
    });
  });

  test('invalid variant IDs, zero allocations and excess are rejected', () {
    for (final allocation in [
      {0: 6},
      {-1: 6},
      {38: 0},
      {38: -1},
      {38: 7},
    ]) {
      expect(
        () => PurchaseSelection(
          presentation: PurchasePresentation.halfDozen,
          count: 1,
          quantitiesByVariant: allocation,
        ),
        throwsArgumentError,
      );
    }
  });

  test('selection owns an immutable copy of the allocation', () {
    final input = {138: 6};
    final selection = PurchaseSelection(
      presentation: PurchasePresentation.halfDozen,
      count: 1,
      quantitiesByVariant: input,
    );
    input[138] = 1;
    expect(selection.quantitiesByVariant[138], 6);
    expect(
      () => selection.quantitiesByVariant[138] = 2,
      throwsUnsupportedError,
    );
  });
}
