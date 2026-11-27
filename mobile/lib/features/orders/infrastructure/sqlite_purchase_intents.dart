import 'package:sqflite/sqflite.dart' as sqlite;

import '../application/purchase_intents.dart';
import '../../../shared/persistence/shopping_database.dart';

final class SqlitePurchaseIntents implements PurchaseIntents {
  SqlitePurchaseIntents._(this._database);
  final sqlite.Database _database;

  static Future<SqlitePurchaseIntents> open(
    String path, {
    sqlite.DatabaseFactory? databaseFactory,
  }) async {
    try {
      final database = await openShoppingDatabase(
        path,
        databaseFactory: databaseFactory,
      );
      return SqlitePurchaseIntents._(database);
    } on sqlite.DatabaseException {
      throw const PurchaseStorageFailure();
    }
  }

  @override
  Future<PurchaseIntent?> read(String scope, String buyerId) => _guard(
    () => _database.transaction(
      (transaction) => _read(transaction, scope, buyerId),
    ),
  );

  @override
  Future<PurchaseIntent> reserve(PurchaseIntent proposed) => _guard(
    () => _database.transaction((transaction) async {
      final existing = await _read(
        transaction,
        proposed.scope,
        proposed.buyerId,
      );
      if (existing != null) return existing;
      await transaction.insert('purchase_intents', {
        'scope': proposed.scope,
        'buyer_id': proposed.buyerId,
        'operation_id': proposed.operationId,
      });
      for (final line in proposed.lines) {
        await transaction.insert('purchase_intent_lines', {
          'scope': proposed.scope,
          'buyer_id': proposed.buyerId,
          'product_id': line.productId,
          'quantity': line.quantity,
        });
      }
      return proposed;
    }),
  );

  @override
  Future<bool> clear(
    PurchaseIntent acknowledged, {
    bool consumeCart = false,
  }) => _guard(
    () => _database.transaction((tx) async {
      final current = await _read(tx, acknowledged.scope, acknowledged.buyerId);
      if (current == null || current.operationId != acknowledged.operationId) {
        return false;
      }
      if (consumeCart) {
        final owner = 'buyer:${current.buyerId}';
        for (final line in current.lines) {
          final rows = await tx.query(
            'cart_lines',
            columns: ['quantity'],
            where: 'scope=? AND owner=? AND product_id=?',
            whereArgs: [current.scope, owner, line.productId],
          );
          if (rows.isEmpty) continue;
          final quantity = rows.single['quantity'];
          if (quantity is! int) throw const PurchaseStorageFailure();
          if (quantity <= line.quantity) {
            await tx.delete(
              'cart_lines',
              where: 'scope=? AND owner=? AND product_id=?',
              whereArgs: [current.scope, owner, line.productId],
            );
          } else {
            await tx.update(
              'cart_lines',
              {'quantity': quantity - line.quantity},
              where: 'scope=? AND owner=? AND product_id=?',
              whereArgs: [current.scope, owner, line.productId],
            );
          }
        }
        await tx.rawUpdate(
          'UPDATE cart_headers SET revision=revision+1 WHERE scope=? AND owner=?',
          [current.scope, owner],
        );
        await pruneUnusedCartProducts(tx);
      }
      return await tx.delete(
            'purchase_intents',
            where: 'scope=? AND buyer_id=? AND operation_id=?',
            whereArgs: [current.scope, current.buyerId, current.operationId],
          ) ==
          1;
    }),
  );

  Future<PurchaseIntent?> _read(
    sqlite.DatabaseExecutor executor,
    String scope,
    String buyerId,
  ) async {
    final parents = await executor.query(
      'purchase_intents',
      where: 'scope=? AND buyer_id=?',
      whereArgs: [scope, buyerId],
    );
    if (parents.isEmpty) return null;
    final rows = await executor.query(
      'purchase_intent_lines',
      where: 'scope=? AND buyer_id=?',
      whereArgs: [scope, buyerId],
      orderBy: 'product_id',
    );
    final operation = parents.single['operation_id'];
    if (operation is! String ||
        rows.any(
          (row) => row['product_id'] is! int || row['quantity'] is! int,
        )) {
      throw const PurchaseStorageFailure();
    }
    try {
      return PurchaseIntent(
        scope,
        buyerId,
        operation,
        rows
            .map(
              (row) => CheckoutLine(
                row['product_id'] as int,
                row['quantity'] as int,
              ),
            )
            .toList(),
      );
    } on ArgumentError {
      throw const PurchaseStorageFailure();
    }
  }

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on sqlite.DatabaseException {
      throw const PurchaseStorageFailure();
    }
  }

  Future<void> close() => _database.close();
}
