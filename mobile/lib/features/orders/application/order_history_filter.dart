/// Date bounds are instants; the upper bound is exclusive.
final class OrderHistoryFilter {
  const OrderHistoryFilter({
    this.from,
    this.before,
    this.reference,
    this.state,
  });
  final DateTime? from, before;
  final String? reference, state;
  bool get isEmpty =>
      from == null &&
      before == null &&
      (reference?.trim().isEmpty ?? true) &&
      state == null;

  Map<String, String> toQuery({DateTime? now}) {
    final current = (now ?? DateTime.now()).toUtc();
    final text = reference?.trim();
    if ((from != null &&
            from!.microsecondsSinceEpoch % Duration.microsecondsPerSecond !=
                0) ||
        (before != null &&
            before!.microsecondsSinceEpoch % Duration.microsecondsPerSecond !=
                0) ||
        (from?.isAfter(current) ?? false) ||
        (before?.isAfter(current.add(const Duration(days: 1))) ?? false) ||
        (from != null && before != null && !from!.isBefore(before!)) ||
        (text != null &&
            (text.length > 64 ||
                RegExp(r'[\x00-\x1f\x7f-\x9f]').hasMatch(text))) ||
        (state != null &&
            !const ['draft', 'sent', 'sale', 'cancel'].contains(state))) {
      throw ArgumentError('Invalid history filter');
    }
    return {
      if (from != null) 'issuedFrom': from!.toUtc().toIso8601String(),
      if (before != null) 'issuedBefore': before!.toUtc().toIso8601String(),
      if (text != null && text.isNotEmpty) 'reference': text,
      'state': ?state,
    };
  }
}
