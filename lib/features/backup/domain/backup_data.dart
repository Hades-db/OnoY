import 'dart:convert';

import '../../../core/database/app_database.dart';
import 'backup_file.dart';

typedef Row = Map<String, Object?>;

/// Содержимое копии: таблицы базы и полные номера счетов.
/// PIN-код сюда не входит: он относится к телефону, а не к данным.
class BackupData {
  const BackupData({
    required this.createdAt,
    required this.tables,
    required this.numbers,
  });

  /// Родительские таблицы раньше дочерних, чтобы работали внешние ключи.
  static const tableNames = [
    'properties',
    'utility_accounts',
    'bills',
    'meter_readings',
    'money_accounts',
    'settings',
  ];

  final DateTime createdAt;
  final Map<String, List<Row>> tables;

  /// Полные номера по id счёта из таблицы money_accounts.
  final Map<int, String> numbers;

  int count(String table) => tables[table]!.length;

  String encode() => jsonEncode({
        'database': AppDatabase.version,
        'createdAt': createdAt.toIso8601String(),
        'tables': tables,
        'numbers': {
          for (final MapEntry(:key, :value) in numbers.entries) '$key': value,
        },
      });

  factory BackupData.decode(String content) {
    final json = jsonDecode(content) as Map<String, Object?>;
    if (json['database'] as int > AppDatabase.version) {
      throw const BackupException(
        'Копия сделана в более новой версии OnoY. Обновите приложение.',
      );
    }
    final tables = json['tables'] as Map<String, Object?>;
    return BackupData(
      createdAt: DateTime.parse(json['createdAt'] as String),
      tables: {
        for (final name in tableNames)
          // В копии из старой версии новых таблиц может не быть.
          name: (tables[name] as List<Object?>? ?? []).cast<Row>(),
      },
      numbers: {
        for (final MapEntry(:key, :value)
            in (json['numbers'] as Map<String, Object?>).entries)
          int.parse(key): value as String,
      },
    );
  }
}
