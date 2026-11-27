import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

// Keep the existing filename so pending purchases survive this migration.
Future<String> localShoppingPath() async =>
    path.join(await getDatabasesPath(), 'purchase-intents.db');
