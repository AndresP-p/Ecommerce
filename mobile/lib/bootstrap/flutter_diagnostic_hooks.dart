import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../features/diagnostics/domain/diagnostic_journal.dart';

/// Observes root-isolate failures without declaring them handled.
/// The composition owner restores handlers when the app is disposed.
final class FlutterDiagnosticHooks {
  FlutterDiagnosticHooks.install(DiagnosticJournal journal)
    : _previousFlutter = FlutterError.onError,
      _previousPlatform = PlatformDispatcher.instance.onError {
    _flutter = (details) {
      journal.record(DiagnosticCode.framework, at: DateTime.now());
      (_previousFlutter ?? FlutterError.presentError)(details);
    };
    _platform = (error, stack) {
      journal.record(DiagnosticCode.unhandled, at: DateTime.now());
      return _previousPlatform?.call(error, stack) ?? false;
    };
    FlutterError.onError = _flutter;
    PlatformDispatcher.instance.onError = _platform;
  }

  final FlutterExceptionHandler? _previousFlutter;
  final ErrorCallback? _previousPlatform;
  late final FlutterExceptionHandler _flutter;
  late final ErrorCallback _platform;

  void dispose() {
    if (identical(FlutterError.onError, _flutter)) {
      FlutterError.onError = _previousFlutter;
    }
    if (identical(PlatformDispatcher.instance.onError, _platform)) {
      PlatformDispatcher.instance.onError = _previousPlatform;
    }
  }
}
