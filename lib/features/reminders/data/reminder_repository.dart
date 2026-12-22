import '../../../core/database/app_database.dart';
import '../../../core/database/settings_repository.dart';
import '../../../shared/models/utility_account.dart';
import '../domain/reminder_plan.dart';

class ReminderRepository {
  ReminderRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance,
        _settings = SettingsRepository(database: database);

  static const _billsKey = 'reminder_bills';
  static const _readingsKey = 'reminder_readings';
  static const _whenKey = 'reminder_when';

  final AppDatabase _database;
  final SettingsRepository _settings;

  Future<ReminderSettings> readSettings() async {
    final when = (await _settings.read(_whenKey))?.split(':').map(int.parse);
    final settings = ReminderSettings(
      bills: await _settings.read(_billsKey) == '1',
      readings: await _settings.read(_readingsKey) == '1',
    );
    if (when == null) return settings;
    final [day, hour, minute] = when.toList();
    return settings.copyWith(day: day, hour: hour, minute: minute);
  }

  Future<void> writeSettings(ReminderSettings settings) async {
    await _settings.write(_billsKey, settings.bills ? '1' : '0');
    await _settings.write(_readingsKey, settings.readings ? '1' : '0');
    await _settings.write(
      _whenKey,
      '${settings.day}:${settings.hour}:${settings.minute}',
    );
  }

  /// Подключённые услуги со счётчиком и дата последнего показания.
  Future<List<Meter>> getMeters() async {
    final database = await _database.database;
    final rows = await database.rawQuery('''
      SELECT a.service_type, MAX(r.taken_at) AS last_reading
      FROM utility_accounts a
      LEFT JOIN meter_readings r ON r.utility_account_id = a.id
      WHERE a.has_meter = 1
      GROUP BY a.id
    ''');
    return [
      for (final row in rows)
        if (UtilityType.values.byName(row['service_type'] as String)
            case final type when type.meterUnit != null)
          (
            type: type,
            lastReading: switch (row['last_reading'] as String?) {
              final date? => DateTime.parse(date),
              null => null,
            },
          ),
    ];
  }
}
