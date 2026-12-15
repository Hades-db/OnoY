import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onoy/core/database/app_database.dart';
import 'package:onoy/core/theme/app_colors.dart';
import 'package:onoy/core/theme/app_theme.dart';
import 'package:onoy/core/theme/theme_controller.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

double _contrast(Color a, Color b) {
  final lighter = [a, b].map((c) => c.computeLuminance()).toList()..sort();
  return (lighter[1] + 0.05) / (lighter[0] + 0.05);
}

void main() {
  for (final (name, p) in [
    ('светлая', AppPalette.light),
    ('тёмная', AppPalette.dark),
  ]) {
    test('$name палитра: текст читается на своих фонах', () {
      for (final (what, text, background) in [
        ('текст на карточке', p.textPrimary, p.surface),
        ('текст на фоне', p.textPrimary, p.background),
        ('подпись на карточке', p.textSecondary, p.surface),
        ('подпись на фоне', p.textSecondary, p.background),
        ('ссылка на карточке', p.primary, p.surface),
        ('ссылка на фоне', p.primary, p.background),
        ('кнопка', p.onPrimary, p.primary),
        ('мягкая кнопка', p.onSoftPrimary, p.softPrimary),
        ('иконка на подложке', p.primary, p.softPrimary),
        ('долг', p.due, p.dueSoft),
        ('долг на фоне', p.due, p.background),
        ('оплачено', p.paid, p.paidSoft),
        ('оплачено на фоне', p.paid, p.background),
        ('кнопка удаления', p.onPrimary, p.due),
      ]) {
        expect(
          _contrast(text, background),
          greaterThanOrEqualTo(4.5),
          reason: what,
        );
      }
    });
  }

  test('акцентная кнопка читается', () {
    expect(
      _contrast(BrandColors.onAmber, BrandColors.amber),
      greaterThanOrEqualTo(4.5),
    );
  });

  testWidgets('палитра берётся из текущей темы', (tester) async {
    for (final (theme, palette) in [
      (lightTheme, AppPalette.light),
      (darkTheme, AppPalette.dark),
    ]) {
      late AppPalette actual;
      await tester.pumpWidget(
        Theme(
          data: theme,
          child: Builder(
            builder: (context) {
              actual = context.colors;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(actual, same(palette));
    }
  });

  test('выбор темы сохраняется, по умолчанию — как в системе', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final directory = await Directory.systemTemp.createTemp('onoy_theme');
    await databaseFactory.setDatabasesPath(directory.path);
    final database = AppDatabase(fileName: 'test.db');

    final first = ThemeController(database: database);
    await first.load();
    expect(first.value, ThemeMode.system);
    await first.select(ThemeMode.light);
    await first.select(ThemeMode.dark);

    final second = ThemeController(database: database);
    await second.load();
    expect(second.value, ThemeMode.dark);

    await database.erase();
    await second.load();
    expect(second.value, ThemeMode.system);

    await (await database.database).close();
    await directory.delete(recursive: true);
  });
}
