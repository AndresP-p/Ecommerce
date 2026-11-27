import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ecommerce_mobile/features/cart/application/cart_drafts.dart';
import 'package:ecommerce_mobile/features/cart/infrastructure/sqlite_cart_drafts.dart';
import 'package:ecommerce_mobile/features/cart/domain/cart.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/features/orders/application/purchase_intents.dart';
import 'package:ecommerce_mobile/features/orders/infrastructure/sqlite_purchase_intents.dart';

const _scope = 'https://shop.example/api/';
const _operation = '4a2b581d-3bd3-41ba-8a30-c77155701983';
const _product = Product(
  id: 7,
  name: 'Café',
  indicativePrice: 12.5,
  currency: 'USD',
);
const _other = Product(id: 9, name: 'Té', indicativePrice: 3, currency: 'USD');
void main() {
  sqfliteFfiInit();
  late Directory directory;
  late String file;
  late SqliteCartDrafts carts;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('shopping-cart-');
    file = '${directory.path}/shopping.db';
    carts = await SqliteCartDrafts.open(
      file,
      databaseFactory: databaseFactoryFfi,
    );
  });
  tearDown(() async {
    await carts.close();
    await File(file).delete();
    await directory.delete();
  });
  test(
    'guest adoption merges quantities once without mixing another buyer',
    () async {
      await carts.write(_scope, 'guest', 0, [const CartLine(_product, 2)]);
      await carts.write(_scope, 'buyer:alice', 0, [
        const CartLine(_product, 3),
      ]);
      await carts.write(_scope, 'buyer:bob', 0, [const CartLine(_other, 4)]);
      final merged = await carts.adoptGuest(_scope, 'alice');
      expect(merged.lines.single.quantity, 5);
      expect((await carts.read(_scope, 'guest')).lines, isEmpty);
      expect(
        (await carts.adoptGuest(_scope, 'alice')).lines.single.quantity,
        5,
      );
      expect(
        (await carts.read(_scope, 'buyer:bob')).lines.single.product.id,
        9,
      );
    },
  );
  test(
    'merge conflict preserves both carts until an explicit choice',
    () async {
      await carts.write(_scope, 'guest', 0, [const CartLine(_product, 2)]);
      await carts.write(_scope, 'buyer:alice', 0, [
        const CartLine(_product, 999),
      ]);
      await expectLater(
        carts.adoptGuest(_scope, 'alice'),
        throwsA(isA<CartMergeConflict>()),
      );
      expect((await carts.read(_scope, 'guest')).lines.single.quantity, 2);
      expect(
        (await carts.read(_scope, 'buyer:alice')).lines.single.quantity,
        999,
      );
      final selected = await carts.adoptGuest(
        _scope,
        'alice',
        choice: CartMergeChoice.useGuest,
      );
      expect(selected.lines.single.quantity, 2);
      expect((await carts.read(_scope, 'guest')).lines, isEmpty);
    },
  );
  test(
    'currency conflict can keep saved cart only after explicit choice',
    () async {
      const euro = Product(
        id: 10,
        name: 'Otro',
        indicativePrice: 1,
        currency: 'EUR',
      );
      await carts.write(_scope, 'guest', 0, [const CartLine(euro, 1)]);
      await carts.write(_scope, 'buyer:alice', 0, [
        const CartLine(_product, 1),
      ]);
      await expectLater(
        carts.adoptGuest(_scope, 'alice'),
        throwsA(isA<CartMergeConflict>()),
      );
      final selected = await carts.adoptGuest(
        _scope,
        'alice',
        choice: CartMergeChoice.keepSaved,
      );
      expect(selected.lines.single.product.currency, 'USD');
      expect((await carts.read(_scope, 'guest')).lines, isEmpty);
    },
  );
  test('version one pending purchases survive cart schema migration', () async {
    await carts.close();
    await databaseFactoryFfi.deleteDatabase(file);
    final legacy = await databaseFactoryFfi.openDatabase(
      file,
      options: OpenDatabaseOptions(
        version: 1,
        singleInstance: false,
        onCreate: (db, version) async {
          await db.execute(
            'CREATE TABLE purchase_intents(scope TEXT NOT NULL,buyer_id TEXT NOT NULL,operation_id TEXT NOT NULL,PRIMARY KEY(scope,buyer_id))',
          );
          await db.execute(
            'CREATE TABLE purchase_intent_lines(scope TEXT NOT NULL,buyer_id TEXT NOT NULL,product_id INTEGER NOT NULL,quantity INTEGER NOT NULL,PRIMARY KEY(scope,buyer_id,product_id),FOREIGN KEY(scope,buyer_id) REFERENCES purchase_intents(scope,buyer_id) ON DELETE CASCADE)',
          );
        },
      ),
    );
    await legacy.insert('purchase_intents', {
      'scope': _scope,
      'buyer_id': 'alice',
      'operation_id': _operation,
    });
    await legacy.insert('purchase_intent_lines', {
      'scope': _scope,
      'buyer_id': 'alice',
      'product_id': 7,
      'quantity': 2,
    });
    await legacy.close();
    carts = await SqliteCartDrafts.open(
      file,
      databaseFactory: databaseFactoryFfi,
    );
    final intents = await SqlitePurchaseIntents.open(
      file,
      databaseFactory: databaseFactoryFfi,
    );
    try {
      final preserved = await intents.read(_scope, 'alice');
      expect(preserved!.operationId, _operation);
      expect(preserved.lines.single.quantity, 2);
      expect((await carts.read(_scope, 'buyer:alice')).lines, isEmpty);
    } finally {
      await intents.close();
    }
  });
  test(
    'cart survives reopening and is isolated by buyer and API prefix',
    () async {
      final saved = await carts.write(_scope, 'buyer:alice', 0, [
        const CartLine(_product, 2),
      ]);
      expect(saved.revision, 1);
      await carts.close();
      carts = await SqliteCartDrafts.open(
        file,
        databaseFactory: databaseFactoryFfi,
      );
      final loaded = await carts.read(_scope, 'buyer:alice');
      expect(loaded.lines.single.product.name, 'Café');
      expect(loaded.lines.single.quantity, 2);
      expect(loaded.lines.single.product.indicativePrice, 12.5);
      expect((await carts.read(_scope, 'buyer:bob')).lines, isEmpty);
      expect(
        (await carts.read('https://other.example/api/', 'buyer:alice')).lines,
        isEmpty,
      );
      expect((await carts.read(_scope, 'guest')).lines, isEmpty);
      expect(() => loaded.lines.clear(), throwsUnsupportedError);
    },
  );
  test(
    'stale revision and invalid quantities cannot replace a newer cart',
    () async {
      await carts.write(_scope, 'guest', 0, [const CartLine(_product, 3)]);
      await expectLater(
        carts.write(_scope, 'guest', 0, []),
        throwsA(isA<CartDraftConflict>()),
      );
      await expectLater(
        carts.write(_scope, 'guest', 1, [const CartLine(_product, 0)]),
        throwsArgumentError,
      );
      expect((await carts.read(_scope, 'guest')).lines.single.quantity, 3);
    },
  );
  test('failure after deleting old lines rolls back the whole write', () async {
    await carts.write(_scope, 'guest', 0, [const CartLine(_product, 3)]);
    final raw = await databaseFactoryFfi.openDatabase(
      file,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    try {
      await raw.execute(
        "CREATE TRIGGER reject_fixture BEFORE INSERT ON cart_lines WHEN NEW.product_id=9 BEGIN SELECT RAISE(ABORT,'fixture write failure'); END",
      );
      await expectLater(
        carts.write(_scope, 'guest', 1, [const CartLine(_other, 1)]),
        throwsA(isA<CartStorageFailure>()),
      );
      final loaded = await carts.read(_scope, 'guest');
      expect(loaded.revision, 1);
      expect(loaded.lines.single.product.id, 7);
      expect(
        await raw.query('cart_products', where: 'product_id=?', whereArgs: [9]),
        isEmpty,
      );
    } finally {
      await raw.close();
    }
  });
  test('confirmed acknowledgment consumes only purchased units atomically and invalidates stale writes', () async {
    await carts.write(_scope, 'buyer:alice', 0, [
      const CartLine(_product, 5),
      const CartLine(_other, 2),
    ]);
    final intents = await SqlitePurchaseIntents.open(
      file,
      databaseFactory: databaseFactoryFfi,
    );
    try {
      final intent = await intents.reserve(
        PurchaseIntent(_scope, 'alice', _operation, [const CheckoutLine(7, 3)]),
      );
      expect(await intents.clear(intent, consumeCart: true), isTrue);
      expect(await intents.read(_scope, 'alice'), isNull);
      final remaining = await carts.read(_scope, 'buyer:alice');
      expect(remaining.lines.map((line) => (line.product.id, line.quantity)), [
        (7, 2),
        (9, 2),
      ]);
      expect(remaining.revision, 2);
      expect(await intents.clear(intent, consumeCart: true), isFalse);
      expect((await carts.read(_scope, 'buyer:alice')).lines.first.quantity, 2);
      await expectLater(
        carts.write(_scope, 'buyer:alice', 1, [const CartLine(_product, 5)]),
        throwsA(isA<CartDraftConflict>()),
      );
    } finally {
      await intents.close();
    }
  });
  test('rejected acknowledgment preserves cart and stale intent cannot consume another purchase', () async {
    await carts.write(_scope, 'buyer:alice', 0, [const CartLine(_product, 5)]);
    final intents = await SqlitePurchaseIntents.open(
      file,
      databaseFactory: databaseFactoryFfi,
    );
    try {
      final intent = await intents.reserve(
        PurchaseIntent(_scope, 'alice', _operation, [const CheckoutLine(7, 3)]),
      );
      final stale = PurchaseIntent(
        _scope,
        'alice',
        '4a2b581d-3bd3-41ba-8a30-c77155701984',
        [const CheckoutLine(7, 3)],
      );
      expect(await intents.clear(stale, consumeCart: true), isFalse);
      expect(await intents.clear(intent), isTrue);
      expect(
        (await carts.read(_scope, 'buyer:alice')).lines.single.quantity,
        5,
      );
    } finally {
      await intents.close();
    }
  });
  test(
    'failure during consumption preserves both the cart and pending intent',
    () async {
      await carts.write(_scope, 'buyer:alice', 0, [
        const CartLine(_product, 5),
      ]);
      final intents = await SqlitePurchaseIntents.open(
        file,
        databaseFactory: databaseFactoryFfi,
      );
      final raw = await databaseFactoryFfi.openDatabase(
        file,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      try {
        final intent = await intents.reserve(
          PurchaseIntent(_scope, 'alice', _operation, [
            const CheckoutLine(7, 3),
          ]),
        );
        await raw.execute(
          "CREATE TRIGGER reject_consume BEFORE UPDATE ON cart_lines BEGIN SELECT RAISE(ABORT,'fixture consume failure'); END",
        );
        await expectLater(
          intents.clear(intent, consumeCart: true),
          throwsA(isA<PurchaseStorageFailure>()),
        );
        expect((await intents.read(_scope, 'alice'))!.operationId, _operation);
        expect(
          (await carts.read(_scope, 'buyer:alice')).lines.single.quantity,
          5,
        );
      } finally {
        await raw.close();
        await intents.close();
      }
    },
  );
}
