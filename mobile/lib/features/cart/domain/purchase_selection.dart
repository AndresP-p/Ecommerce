/// Multipliers of the product's inventory unit, not separate inventories.
/// For footwear the inventory unit is one pair, never one individual shoe.
enum PurchasePresentation {
  single(1),
  halfDozen(6),
  dozen(12);

  const PurchasePresentation(this.units);
  final int units;
}

/// A local selection. Completeness does not imply availability or reservation.
/// Variant keys are product IDs supplied by the catalogue, not size labels.
final class PurchaseSelection {
  PurchaseSelection({
    required this.presentation,
    required this.count,
    Map<int, int> quantitiesByVariant = const {},
  }) : quantitiesByVariant = Map.unmodifiable(quantitiesByVariant) {
    if (count <= 0 || count > 999 ~/ presentation.units) {
      throw ArgumentError('Selection must contain 1–999 inventory units');
    }
    var assigned = 0;
    for (final entry in this.quantitiesByVariant.entries) {
      if (entry.key <= 0 || entry.value <= 0 || entry.value > totalUnits) {
        throw ArgumentError(
          'Allocation requires positive variant IDs and quantities',
        );
      }
      assigned += entry.value;
      if (assigned > totalUnits) {
        throw ArgumentError('Allocation exceeds selected inventory units');
      }
    }
    assignedUnits = assigned;
  }

  final PurchasePresentation presentation;
  final int count;
  final Map<int, int> quantitiesByVariant;
  late final int assignedUnits;

  int get totalUnits => presentation.units * count;
  int get remainingUnits => totalUnits - assignedUnits;
  bool get isComplete => remainingUnits == 0;

  Map<int, int> requireCompleteAllocation() {
    if (!isComplete) throw StateError('Assign every selected inventory unit');
    return quantitiesByVariant;
  }
}
