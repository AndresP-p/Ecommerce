import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/diagnostics/domain/diagnostic_journal.dart';

void main() {
  test('retains only the most recent bounded events', () {
    final journal = DiagnosticJournal(capacity: 3);
    for (var i = 0; i < 5; i++) {
      journal.record(DiagnosticCode.transport, at: DateTime.utc(2026, 1, 1, i));
    }
    final report = jsonDecode(journal.export(at: DateTime.utc(2026, 1, 1, 5)));
    expect(report['events'].length, 3);
    expect(report['events'].first['at'], '2026-01-01T02:00:00.000Z');
  });

  test('expires old records and excludes future timestamps', () {
    final journal = DiagnosticJournal();
    journal.record(DiagnosticCode.transport, at: DateTime.utc(2026, 1, 1));
    journal.record(DiagnosticCode.framework, at: DateTime.utc(2026, 1, 10));
    journal.record(DiagnosticCode.unhandled, at: DateTime.utc(2026, 1, 12));
    final report = jsonDecode(journal.export(at: DateTime.utc(2026, 1, 11)));
    expect(report['events'], [
      {'at': '2026-01-10T00:00:00.000Z', 'code': 'framework'},
    ]);
  });

  test('export contains only allowlisted schema and can be cleared', () {
    final journal = DiagnosticJournal();
    journal.record(DiagnosticCode.server, at: DateTime.utc(2026));
    final report = jsonDecode(journal.export(at: DateTime.utc(2026)));
    expect(report.keys.toSet(), {'schema', 'events'});
    expect(report['schema'], 1);
    expect(report['events'].single.keys.toSet(), {'at', 'code'});
    journal.clear();
    expect(
      jsonDecode(journal.export(at: DateTime.utc(2026)))['events'],
      isEmpty,
    );
  });

  test('rejects unbounded or invalid capacities', () {
    expect(() => DiagnosticJournal(capacity: 0), throwsArgumentError);
    expect(() => DiagnosticJournal(capacity: 65), throwsArgumentError);
  });
}
