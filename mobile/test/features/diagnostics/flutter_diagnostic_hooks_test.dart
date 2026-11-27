import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/bootstrap/flutter_diagnostic_hooks.dart';
import 'package:ecommerce_mobile/features/diagnostics/domain/diagnostic_journal.dart';

void main() {
  test(
    'records framework code and delegates original details without swallowing',
    () {
      final original = FlutterError.onError;
      final originalPlatform = PlatformDispatcher.instance.onError;
      addTearDown(() {
        FlutterError.onError = original;
        PlatformDispatcher.instance.onError = originalPlatform;
      });
      FlutterErrorDetails? received;
      void previous(FlutterErrorDetails details) {
        received = details;
      }

      FlutterError.onError = previous;
      final journal = DiagnosticJournal();
      final hooks = FlutterDiagnosticHooks.install(journal);
      final details = FlutterErrorDetails(
        exception: StateError('private data'),
      );
      FlutterError.reportError(details);
      expect(received, same(details));
      final report = journal.export(at: DateTime.now());
      expect(report, isNot(contains('private')));
      expect(jsonDecode(report)['events'].single['code'], 'framework');
      hooks.dispose();
      expect(FlutterError.onError, same(previous));
      expect(PlatformDispatcher.instance.onError, same(originalPlatform));
    },
  );

  test('preserves platform handler result and restores null handler', () {
    final original = PlatformDispatcher.instance.onError;
    addTearDown(() => PlatformDispatcher.instance.onError = original);
    PlatformDispatcher.instance.onError = null;
    final journal = DiagnosticJournal();
    final hooks = FlutterDiagnosticHooks.install(journal);
    expect(
      PlatformDispatcher.instance.onError!(
        StateError('secret'),
        StackTrace.empty,
      ),
      isFalse,
    );
    hooks.dispose();
    expect(PlatformDispatcher.instance.onError, isNull);
    var calls = 0;
    PlatformDispatcher.instance.onError = (_, _) {
      calls++;
      return true;
    };
    final second = FlutterDiagnosticHooks.install(journal);
    expect(
      PlatformDispatcher.instance.onError!(
        StateError('secret'),
        StackTrace.empty,
      ),
      isTrue,
    );
    expect(calls, 1);
    second.dispose();
  });

  test('does not overwrite handlers installed later', () {
    final original = FlutterError.onError;
    final platform = PlatformDispatcher.instance.onError;
    addTearDown(() {
      FlutterError.onError = original;
      PlatformDispatcher.instance.onError = platform;
    });
    final hooks = FlutterDiagnosticHooks.install(DiagnosticJournal());
    void replacement(FlutterErrorDetails _) {}
    FlutterError.onError = replacement;
    hooks.dispose();
    expect(FlutterError.onError, same(replacement));
  });
}
