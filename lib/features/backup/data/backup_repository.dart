import '../../../core/database/app_database.dart';
import '../../../core/utils/secret_store.dart';
import '../../accounts/data/money_account_repository.dart';
import '../domain/backup_data.dart';

class BackupRepository {
  BackupRepository({
    AppDatabase? database,
    SecretStore secrets = const SecureSecretStore(),
  })  : _database = database ?? AppDatabase.instance,
        _secrets = secrets;

  final AppDatabase _database;
  final SecretStore _secrets;

  Future<BackupData> read() async {
    final database = await _database.database;
    final tables = await database.transaction(
      (transaction) async => {
        for (final name in BackupData.tableNames)
          name: await transaction.query(name),
      },
    );
    final numbers = <int, String>{};
    for (final row in tables['money_accounts']!) {
      final id = row['id'] as int;
      final number = await _secrets.read(MoneyAccountRepository.numberKey(id));
      if (number != null) numbers[id] = number;
    }
    return BackupData(
      createdAt: DateTime.now(),
      tables: tables,
      numbers: numbers,
    );
  }

  /// Заменяет все данные содержимым копии. При ошибке остаются прежние.
  Future<void> restore(BackupData backup) async {
    final database = await _database.database;
    final oldIds = <int>[];
    final newIds = <int>[];
    try {
      await database.transaction((transaction) async {
        for (final row
            in await transaction.query('money_accounts', columns: ['id'])) {
          oldIds.add(row['id'] as int);
        }
        for (final table in BackupData.tableNames.reversed) {
          await transaction.delete(table);
        }
        for (final table in BackupData.tableNames) {
          for (final row in backup.tables[table]!) {
            if (table != 'money_accounts') {
              await transaction.insert(table, row);
              continue;
            }
            // Счета получают новые id, чтобы номера из копии не легли поверх
            // прежних: те ещё понадобятся, если восстановление сорвётся.
            final id = await transaction.insert(table, {...row}..remove('id'));
            newIds.add(id);
            final number = backup.numbers[row['id']];
            if (number != null) {
              await _secrets.write(
                MoneyAccountRepository.numberKey(id),
                number,
              );
            }
          }
        }
      });
    } on Object {
      await _forget(newIds);
      rethrow;
    }
    await _forget(oldIds);
  }

  /// Неудача не страшна: на номер без счёта уже ничего не ссылается.
  Future<void> _forget(List<int> accountIds) async {
    for (final id in accountIds) {
      try {
        await _secrets.delete(MoneyAccountRepository.numberKey(id));
      } on Object {
        continue;
      }
    }
  }
}
