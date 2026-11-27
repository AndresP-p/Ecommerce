import 'package:sqflite/sqflite.dart' as sqlite;

/// One local transaction boundary for cart updates and acknowledged purchases.
Future<sqlite.Database> openShoppingDatabase(
  String path, {
  sqlite.DatabaseFactory? databaseFactory,
}) => (databaseFactory ?? sqlite.databaseFactory).openDatabase(
  path,
  options: sqlite.OpenDatabaseOptions(
    version: 2,
    singleInstance: false,
    onConfigure: (db) async {
      await db.execute('PRAGMA foreign_keys = ON');
      await db.execute('PRAGMA synchronous = FULL');
    },
    onCreate: (db, version) async {
      await _createPurchases(db);
      await _createCarts(db);
    },
    onUpgrade: (db, oldVersion, newVersion) async {
      if (oldVersion < 2) await _createCarts(db);
    },
  ),
);
Future<void> _createPurchases(sqlite.Database db) async {
  await db.execute('''CREATE TABLE purchase_intents (
              scope TEXT NOT NULL CHECK(length(scope) BETWEEN 1 AND 2048),
              buyer_id TEXT NOT NULL CHECK(length(buyer_id) BETWEEN 1 AND 128),
              operation_id TEXT NOT NULL CHECK(length(operation_id)=36 AND
                substr(operation_id,9,1)='-' AND substr(operation_id,14,1)='-' AND
                substr(operation_id,19,1)='-' AND substr(operation_id,24,1)='-' AND
                length(replace(operation_id,'-',''))=32 AND
                replace(operation_id,'-','') NOT GLOB '*[^0-9a-f]*' AND
                operation_id<>'00000000-0000-0000-0000-000000000000'),
              PRIMARY KEY(scope,buyer_id)
            )''');
  await db.execute('''CREATE TABLE purchase_intent_lines (
              scope TEXT NOT NULL,
              buyer_id TEXT NOT NULL,
              product_id INTEGER NOT NULL CHECK(typeof(product_id)='integer' AND product_id>0),
              quantity INTEGER NOT NULL CHECK(typeof(quantity)='integer' AND quantity BETWEEN 1 AND 999),
              PRIMARY KEY(scope,buyer_id,product_id),
              FOREIGN KEY(scope,buyer_id) REFERENCES purchase_intents(scope,buyer_id) ON DELETE CASCADE
            )''');
}

Future<void> _createCarts(sqlite.Database db) async {
  await db.execute('''CREATE TABLE cart_headers (
 scope TEXT NOT NULL CHECK(typeof(scope)='text' AND length(scope) BETWEEN 1 AND 2048),
 owner TEXT NOT NULL CHECK(typeof(owner)='text' AND length(owner) BETWEEN 1 AND 134),
 revision INTEGER NOT NULL CHECK(typeof(revision)='integer' AND revision BETWEEN 1 AND 9223372036854775806),
 PRIMARY KEY(scope,owner))''');
  await db.execute('''CREATE TABLE cart_products (
 scope TEXT NOT NULL CHECK(typeof(scope)='text' AND length(scope) BETWEEN 1 AND 2048),
 product_id INTEGER NOT NULL CHECK(typeof(product_id)='integer' AND product_id>0),
 name TEXT NOT NULL CHECK(typeof(name)='text' AND length(name) BETWEEN 1 AND 2048),
 currency TEXT NOT NULL CHECK(typeof(currency)='text' AND length(currency) BETWEEN 1 AND 10),
 indicative_price REAL NOT NULL CHECK(typeof(indicative_price) IN ('real','integer') AND indicative_price>=0 AND indicative_price<=1.7976931348623157e308),
 PRIMARY KEY(scope,product_id))''');
  await db.execute(
    '''CREATE TABLE cart_lines (
 scope TEXT NOT NULL, owner TEXT NOT NULL,
 product_id INTEGER NOT NULL CHECK(typeof(product_id)='integer' AND product_id>0),
 quantity INTEGER NOT NULL CHECK(typeof(quantity)='integer' AND quantity BETWEEN 1 AND 999),
 position INTEGER NOT NULL CHECK(typeof(position)='integer' AND position BETWEEN 0 AND 99),
 PRIMARY KEY(scope,owner,product_id), UNIQUE(scope,owner,position),
 FOREIGN KEY(scope,owner) REFERENCES cart_headers(scope,owner) ON DELETE CASCADE,
 FOREIGN KEY(scope,product_id) REFERENCES cart_products(scope,product_id) ON DELETE RESTRICT)''',
  );
  await db.execute(
    'CREATE INDEX cart_lines_product ON cart_lines(scope,product_id)',
  );
}

Future<void> pruneUnusedCartProducts(sqlite.DatabaseExecutor executor) async {
  await executor.rawDelete(
    'DELETE FROM cart_products WHERE NOT EXISTS (SELECT 1 FROM cart_lines WHERE cart_lines.scope=cart_products.scope AND cart_lines.product_id=cart_products.product_id)',
  );
}
