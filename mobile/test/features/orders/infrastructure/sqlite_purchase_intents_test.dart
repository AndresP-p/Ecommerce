import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ecommerce_mobile/features/orders/application/purchase_intents.dart';
import 'package:ecommerce_mobile/features/orders/infrastructure/sqlite_purchase_intents.dart';

void main() {
  const operation = '4a2b581d-3bd3-41ba-8a30-c77155701983';
  const other = '4a2b581d-3bd3-41ba-8a30-c77155701984';
  const scope = 'https://shop.example/store/api';
  sqfliteFfiInit();
  test('accepted intent survives closing and reopening, with normalized product lines', () async {
    final directory = await Directory.systemTemp.createTemp(
      'ecommerce-intent-',
    );
    final path = '${directory.path}/purchase.db';
    var store = await SqlitePurchaseIntents.open(
      path,
      databaseFactory: databaseFactoryFfi,
    );
    try {
      await store.reserve(
        PurchaseIntent(scope, 'alice', operation, [
          const CheckoutLine(7, 2),
          const CheckoutLine(3, 1),
        ]),
      );
      await store.close();
      store = await SqlitePurchaseIntents.open(
        path,
        databaseFactory: databaseFactoryFfi,
      );
      final saved = await store.read(scope, 'alice');
      expect(saved!.operationId, operation);
      expect(saved.lines.map((line) => (line.productId, line.quantity)), [
        (3, 1),
        (7, 2),
      ]);
      expect(await store.read(scope, 'bob'), isNull);
      expect(await store.read('https://other.example/api', 'alice'), isNull);
    } finally {
      await store.close();
      await File(path).delete();
      await directory.delete();
    }
  });
  test('concurrent reservations preserve the first intent and stale cleanup cannot erase it', () async {
    final store = await SqlitePurchaseIntents.open(
      inMemoryDatabasePath,
      databaseFactory: databaseFactoryFfi,
    );
    addTearDown(store.close);
    final first = PurchaseIntent(scope, 'alice', operation, [
      const CheckoutLine(7, 2),
    ]);
    final second = PurchaseIntent(scope, 'alice', other, [
      const CheckoutLine(9, 1),
    ]);
    final results = await Future.wait([
      store.reserve(first),
      store.reserve(second),
    ]);
    expect(results.map((result) => result.operationId).toSet().length, 1);
    final current = (await store.read(scope, 'alice'))!;
    final stale = current.operationId == operation ? second : first;
    expect(await store.clear(stale), isFalse);
    expect(
      (await store.read(scope, 'alice'))!.operationId,
      current.operationId,
    );
    expect(await store.clear(current), isTrue);
    expect(await store.read(scope, 'alice'), isNull);
  });
}
