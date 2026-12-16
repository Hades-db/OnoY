import '../../../core/database/app_database.dart';
import '../../../core/utils/secret_store.dart';
import '../../../shared/models/money_account.dart';

/// Счета хранятся в базе, а полные номера — отдельно, в защищённом хранилище.
class MoneyAccountRepository {
  MoneyAccountRepository({
    AppDatabase? database,
    SecretStore secrets = const SecureSecretStore(),
  })  : _database = database ?? AppDatabase.instance,
        _secrets = secrets;

  final AppDatabase _database;
  final SecretStore _secrets;

  Future<List<MoneyAccount>> getAccounts() async {
    final database = await _database.database;
    final rows = await database.query('money_accounts', orderBy: 'id');
    return rows.map(MoneyAccount.fromMap).toList();
  }

  Future<String?> readNumber(int accountId) => _secrets.read(numberKey(accountId));

  Future<void> add(MoneyAccountDraft draft) async {
    final database = await _database.database;
    final id = await database.insert('money_accounts', _toRow(draft));
    try {
      await _saveNumber(id, draft.number);
    } on Object {
      // Без номера запись показывала бы цифры, которые нельзя скопировать.
      await database.delete('money_accounts', where: 'id = ?', whereArgs: [id]);
      rethrow;
    }
  }

  Future<void> update(int accountId, MoneyAccountDraft draft) async {
    final database = await _database.database;
    await _saveNumber(accountId, draft.number);
    await database.update(
      'money_accounts',
      _toRow(draft),
      where: 'id = ?',
      whereArgs: [accountId],
    );
  }

  Future<void> delete(int accountId) async {
    final database = await _database.database;
    // Сначала номер: если это не удастся, запись останется и можно повторить.
    await _secrets.delete(numberKey(accountId));
    await database.delete(
      'money_accounts',
      where: 'id = ?',
      whereArgs: [accountId],
    );
  }

  Future<void> _saveNumber(int accountId, String number) => number.isEmpty
      ? _secrets.delete(numberKey(accountId))
      : _secrets.write(numberKey(accountId), number);

  static String numberKey(int accountId) => 'money_account_number_$accountId';

  static Map<String, Object?> _toRow(MoneyAccountDraft draft) {
    final number = draft.number;
    return {
      'kind': draft.kind.name,
      'name': draft.name,
      'currency': draft.currency.name,
      'balance': draft.balance,
      'network': draft.network?.name,
      'is_credit': draft.isCredit ? 1 : 0,
      // У слишком короткого номера хвост раскрыл бы его почти целиком.
      'number_tail': number.isEmpty
          ? null
          : number.length < 8
              ? ''
              : number.substring(number.length - 4),
      'updated_at': DateTime.now().toIso8601String(),
    };
  }
}
