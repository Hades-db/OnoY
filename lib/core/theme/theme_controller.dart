import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';

/// Выбранная тема. Хранится в базе, по умолчанию — как в системе.
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController({AppDatabase? database})
      : _database = database ?? AppDatabase.instance,
        super(ThemeMode.system);

  static const _key = 'theme_mode';

  final AppDatabase _database;

  Future<void> load() async {
    try {
      final database = await _database.database;
      final rows = await database.query(
        'settings',
        where: 'key = ?',
        whereArgs: [_key],
      );
      final name = rows.firstOrNull?['value'];
      value = ThemeMode.values.firstWhere(
        (mode) => mode.name == name,
        orElse: () => ThemeMode.system,
      );
    } catch (_) {
      // Из-за темы приложение не должно не открыться. Об ошибке базы
      // сообщат экраны, которым нужны данные.
      value = ThemeMode.system;
    }
  }

  Future<void> select(ThemeMode mode) async {
    value = mode;
    final database = await _database.database;
    await database.insert(
      'settings',
      {'key': _key, 'value': mode.name},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
