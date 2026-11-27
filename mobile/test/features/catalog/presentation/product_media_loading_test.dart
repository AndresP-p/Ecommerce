import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/catalog/presentation/widgets/product_media.dart';
import 'package:ecommerce_mobile/shared/presentation/app_theme.dart';

void main() {
  for (final compact in [false, true]) {
    testWidgets(
      'preserves the full photograph without cropping (compact=$compact)',
      (tester) async {
        final response = Completer<HttpClientResponse>();
        final previous = debugNetworkImageHttpClientProvider;
        debugNetworkImageHttpClientProvider = () => _Client(_Request(response));
        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: appTheme(),
              home: Scaffold(
                body: ProductMedia(
                  uri: Uri.parse('https://image.test/aspect-$compact'),
                  name: 'Calzado',
                  compact: compact,
                ),
              ),
            ),
          );
          final image = tester.widget<Image>(find.byType(Image));
          expect(image.fit, BoxFit.contain);
        } finally {
          response.complete(_Missing());
          await tester.pumpAndSettle();
          debugNetworkImageHttpClientProvider = previous;
          PaintingBinding.instance.imageCache.clear();
        }
      },
    );
  }
  testWidgets(
    'photo announces loading before headers and distinguishes missing image',
    (tester) async {
      final response = Completer<HttpClientResponse>();
      final previous = debugNetworkImageHttpClientProvider;
      debugNetworkImageHttpClientProvider = () => _Client(_Request(response));
      addTearDown(() {
        debugNetworkImageHttpClientProvider = previous;
        PaintingBinding.instance.imageCache.clear();
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: ProductMedia(
              uri: Uri.parse('https://image.test/before-headers'),
              name: 'Producto',
            ),
          ),
        ),
      );
      try {
        expect(
          find.byType(CircularProgressIndicator),
          findsOneWidget,
          reason: 'No bytes received is still loading, not an empty photo',
        );
      } finally {
        response.complete(_Missing());
        await tester.pumpAndSettle();
        debugNetworkImageHttpClientProvider = previous;
      }
      expect(find.bySemanticsLabel('Sin fotografía de Producto'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Reintentar fotografía'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

class _Client extends Fake implements HttpClient {
  _Client(this.request);
  final HttpClientRequest request;
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => request;
}

class _Request extends Fake implements HttpClientRequest {
  _Request(this.response);
  final Completer<HttpClientResponse> response;
  @override
  Future<HttpClientResponse> close() => response.future;
}

class _Missing extends Fake implements HttpClientResponse {
  @override
  int get statusCode => HttpStatus.notFound;
  @override
  Future<T> drain<T>([T? futureValue]) async => futureValue as T;
}
