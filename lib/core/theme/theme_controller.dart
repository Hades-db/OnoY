import 'package:flutter/material.dart';

import '../database/app_database.dart';
import '../database/settings_repository.dart';

/// Выбранная тема. По умолчанию — как в системе.
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController({AppDatabase? database})
      : _settings = SettingsRepository(database: database),
        super(ThemeMode.system);

  static const _key = 'theme_mode';

  final SettingsRepository _settings;

  Future<void> load() async {
    try {
      final name = await _settings.read(_key);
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
    await _settings.write(_key, mode.name);
  }
}
