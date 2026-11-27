import 'dart:collection';
import 'dart:convert';

/// Codes deliberately cannot carry exception messages or user content.
enum DiagnosticCode { transport, server, framework, unhandled }

/// Session-local diagnostics. No filesystem, account, URI or purchase data.
final class DiagnosticJournal {
  DiagnosticJournal({this.capacity = 64}) {
    if (capacity < 1 || capacity > 64) {
      throw ArgumentError.value(capacity, 'capacity');
    }
  }

  final int capacity;
  final _events = Queue<({DateTime at, DiagnosticCode code})>();
  static const retention = Duration(days: 7);

  void record(DiagnosticCode code, {required DateTime at}) {
    _events.addLast((at: at.toUtc(), code: code));
    while (_events.length > capacity) {
      _events.removeFirst();
    }
  }

  String export({required DateTime at}) {
    final now = at.toUtc();
    _events.removeWhere(
      (event) => now.difference(event.at) > retention || event.at.isAfter(now),
    );
    return jsonEncode({
      'schema': 1,
      'events': [
        for (final event in _events)
          {'at': event.at.toIso8601String(), 'code': event.code.name},
      ],
    });
  }

  void clear() => _events.clear();
}
