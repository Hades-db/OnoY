import 'package:sqflite/sqflite.dart';

import 'app_database.dart';

/// Простые настройки «ключ — значение», в которых нет ничего секретного.
class SettingsRepository {
  SettingsRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  Future<String?> read(String key) async {
    final database = await _database.database;
    final rows = await database.query(
      'settings',
      where: 'key = ?',
      whereArgs: [key],
    );
    return rows.firstOrNull?['value'] as String?;
  }

  Future<void> write(String key, String value) async {
    final database = await _database.database;
    await database.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
