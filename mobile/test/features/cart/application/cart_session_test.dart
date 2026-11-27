import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ecommerce_mobile/features/cart/application/cart_drafts.dart';
import 'package:ecommerce_mobile/features/cart/application/cart_session.dart';
import 'package:ecommerce_mobile/features/cart/infrastructure/sqlite_cart_drafts.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';

const _scope = 'https://shop.example/api/';
const _product = Product(
  id: 7,
  name: 'Café',
  indicativePrice: 12.5,
  currency: 'USD',
);
void main() {
  sqfliteFfiInit();
  late Directory directory;
  late String file;
  late SqliteCartDrafts store;
  late CartSession session;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('cart-session-');
    file = '${directory.path}/shopping.db';
    store = await SqliteCartDrafts.open(
      file,
      databaseFactory: databaseFactoryFfi,
    );
    session = CartSession(store, _scope);
    await session.loadGuest();
  });
  tearDown(() async {
    await store.close();
    await File(file).delete();
    await directory.delete();
  });
  test(
    'queued mutations preserve both additions and restore from durable state',
    () async {
      await Future.wait([
        session.apply((cart) => cart.add(_product)),
        session.apply((cart) => cart.add(_product)),
      ]);
      expect(session.cart.lines.single.quantity, 2);
      final restored = CartSession(store, _scope);
      await restored.loadGuest();
      expect(restored.cart.lines.single.quantity, 2);
    },
  );
  test(
    'a failed durable write does not announce or display an uncommitted change',
    () async {
      await session.apply((cart) => cart.add(_product));
      final raw = await databaseFactoryFfi.openDatabase(
        file,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      try {
        await raw.execute(
          "CREATE TRIGGER reject_edit BEFORE INSERT ON cart_lines BEGIN SELECT RAISE(ABORT,'fixture write failure'); END",
        );
        await expectLater(
          session.apply((cart) => cart.add(_product)),
          throwsA(isA<CartStorageFailure>()),
        );
        expect(session.cart.lines.single.quantity, 1);
        expect((await store.read(_scope, 'guest')).lines.single.quantity, 1);
      } finally {
        await raw.close();
      }
    },
  );
  test(
    'logout switches to guest without exposing or discarding buyer cart',
    () async {
      await session.apply((cart) => cart.add(_product));
      await session.adoptBuyer('alice');
      expect(session.owner, 'buyer:alice');
      await session.loadGuest();
      expect(session.cart.lines, isEmpty);
      await session.adoptBuyer('bob');
      expect(session.cart.lines, isEmpty);
      await session.adoptBuyer('alice');
      expect(session.cart.lines.single.product.id, 7);
    },
  );
}
