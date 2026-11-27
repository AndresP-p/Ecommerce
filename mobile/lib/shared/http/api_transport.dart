import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Bounded, abortable requests. Domain adapters own status interpretation.
final class ApiTransport {
  const ApiTransport(this.client);
  final http.Client client;
  Future<http.Response> send(
    Uri uri, {
    required String method,
    Map<String, String> headers = const {},
    Object? body,
  }) async {
    final abort = Completer<void>();
    final request =
        http.AbortableRequest(method, uri, abortTrigger: abort.future)
          ..headers.addAll(headers)
          ..followRedirects = false;
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    return _read(request, abort).timeout(
      const Duration(seconds: 20),
      onTimeout: () {
        if (!abort.isCompleted) abort.complete();
        throw TimeoutException('API deadline exceeded');
      },
    );
  }

  Future<http.Response> _read(
    http.BaseRequest request,
    Completer<void> abort,
  ) async {
    final response = await client.send(request);
    final bytes = <int>[];
    await for (final chunk in response.stream) {
      if (bytes.length + chunk.length > 256 * 1024) {
        if (!abort.isCompleted) abort.complete();
        throw http.ClientException('API response too large');
      }
      bytes.addAll(chunk);
    }
    return http.Response.bytes(
      bytes,
      response.statusCode,
      headers: response.headers,
      request: request,
    );
  }
}
