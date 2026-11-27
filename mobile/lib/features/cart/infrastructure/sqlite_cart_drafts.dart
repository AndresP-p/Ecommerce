import 'package:sqflite/sqflite.dart' as sqlite;

import '../application/cart_drafts.dart';
import '../domain/cart.dart';
import '../../catalog/domain/entities/product.dart';
import '../../../shared/persistence/shopping_database.dart';

final class SqliteCartDrafts implements CartDrafts {
  SqliteCartDrafts._(this._database);
  final sqlite.Database _database;
  static Future<SqliteCartDrafts> open(
    String path, {
    sqlite.DatabaseFactory? databaseFactory,
  }) async {
    try {
      return SqliteCartDrafts._(
        await openShoppingDatabase(path, databaseFactory: databaseFactory),
      );
    } on sqlite.DatabaseException {
      throw const CartStorageFailure();
    }
  }

  @override
  Future<CartDraft> read(String scope, String owner) => _guard(() async {
    validateCartBinding(scope, owner);
    return _database.transaction((tx) => _read(tx, scope, owner));
  });
  @override
  Future<CartDraft> write(
    String scope,
    String owner,
    int expectedRevision,
    List<CartLine> lines,
  ) => _guard(() async {
    validateCartBinding(scope, owner);
    if (expectedRevision < 0 || expectedRevision >= 9223372036854775806) {
      throw ArgumentError('Invalid cart revision');
    }
    final snapshot = snapshotCartDraft(lines);
    return _database.transaction(
      (tx) => _write(tx, scope, owner, expectedRevision, snapshot),
    );
  });

  @override
  Future<CartDraft> adoptGuest(
    String scope,
    String buyerId, {
    CartMergeChoice choice = CartMergeChoice.combine,
  }) => _guard(() async {
    final owner = 'buyer:$buyerId';
    validateCartBinding(scope, owner);
    return _database.transaction((tx) async {
      final guest = await _read(tx, scope, 'guest');
      final saved = await _read(tx, scope, owner);
      if (guest.lines.isEmpty) return saved;
      final combined = mergeCartLines(saved.lines, guest.lines, choice);
      final result = await _write(tx, scope, owner, saved.revision, combined);
      await _write(tx, scope, 'guest', guest.revision, const []);
      return result;
    });
  });

  Future<CartDraft> _write(
    sqlite.DatabaseExecutor tx,
    String scope,
    String owner,
    int expectedRevision,
    List<CartLine> snapshot,
  ) async {
    final existing = await _read(tx, scope, owner);
    if (existing.revision != expectedRevision) {
      throw const CartDraftConflict();
    }
    final revision = expectedRevision + 1;
    if (existing.revision == 0) {
      await tx.insert('cart_headers', {
        'scope': scope,
        'owner': owner,
        'revision': revision,
      });
    } else {
      await tx.update(
        'cart_headers',
        {'revision': revision},
        where: 'scope=? AND owner=?',
        whereArgs: [scope, owner],
      );
    }
    await tx.delete(
      'cart_lines',
      where: 'scope=? AND owner=?',
      whereArgs: [scope, owner],
    );
    for (var index = 0; index < snapshot.length; index++) {
      final line = snapshot[index], product = line.product;
      final values = <String, Object>{
        'name': product.name,
        'currency': product.currency,
        'indicative_price': product.indicativePrice,
      };
      final updated = await tx.update(
        'cart_products',
        values,
        where: 'scope=? AND product_id=?',
        whereArgs: [scope, product.id],
      );
      if (updated == 0) {
        await tx.insert('cart_products', {
          'scope': scope,
          'product_id': product.id,
          ...values,
        });
      }
      await tx.insert('cart_lines', {
        'scope': scope,
        'owner': owner,
        'product_id': product.id,
        'quantity': line.quantity,
        'position': index,
      });
    }
    await pruneUnusedCartProducts(tx);
    return CartDraft(revision, snapshot);
  }

  Future<CartDraft> _read(
    sqlite.DatabaseExecutor tx,
    String scope,
    String owner,
  ) async {
    final headers = await tx.query(
      'cart_headers',
      where: 'scope=? AND owner=?',
      whereArgs: [scope, owner],
    );
    if (headers.isEmpty) return CartDraft(0, const []);
    final revision = headers.single['revision'];
    if (revision is! int || revision < 1) throw const CartStorageFailure();
    final rows = await tx.rawQuery(
      '''SELECT p.product_id,p.name,p.currency,p.indicative_price,l.quantity
    FROM cart_lines l LEFT JOIN cart_products p ON p.scope=l.scope AND p.product_id=l.product_id
    WHERE l.scope=? AND l.owner=? ORDER BY l.position''',
      [scope, owner],
    );
    try {
      final lines = rows
          .map(
            (row) => CartLine(
              Product(
                id: row['product_id'] as int,
                name: row['name'] as String,
                currency: row['currency'] as String,
                indicativePrice: (row['indicative_price'] as num).toDouble(),
              ),
              row['quantity'] as int,
            ),
          )
          .toList();
      return CartDraft(revision, snapshotCartDraft(lines));
    } on ArgumentError {
      throw const CartStorageFailure();
    } on TypeError {
      throw const CartStorageFailure();
    }
  }

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on sqlite.DatabaseException {
      throw const CartStorageFailure();
    }
  }

  Future<void> close() => _database.close();
}
