import 'package:http/http.dart' as http;

import '../domain/diagnostic_journal.dart';

/// Owns the delegated client. Does not inspect URLs, headers or body streams.
final class DiagnosticHttpClient extends http.BaseClient {
  DiagnosticHttpClient(this._inner, this._journal);
  final http.Client _inner;
  final DiagnosticJournal _journal;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    try {
      final response = await _inner.send(request);
      if (response.statusCode >= 500) {
        _journal.record(DiagnosticCode.server, at: DateTime.now());
      }
      return response;
    } on http.ClientException {
      _journal.record(DiagnosticCode.transport, at: DateTime.now());
      rethrow;
    }
  }

  @override
  void close() => _inner.close();
}
