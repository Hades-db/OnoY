import '../../../core/database/app_database.dart';
import '../../../shared/models/property.dart';
import '../../../shared/models/utility_account.dart';

class PropertyRepository {
  PropertyRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  Future<List<Property>> getProperties() async {
    final database = await _database.database;
    final rows = await database.query(
      'properties',
      orderBy: 'created_at DESC, id DESC',
    );
    return rows.map(Property.fromMap).toList();
  }

  Future<int> addProperty({
    required String name,
    required String address,
  }) async {
    final database = await _database.database;
    return database.insert('properties', {
      'name': name,
      'address': address,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> updateProperty(
    int id, {
    required String name,
    required String address,
  }) async {
    final database = await _database.database;
    await database.update(
      'properties',
      {'name': name, 'address': address},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Вместе с объектом база удаляет его лицевые счета, начисления и показания.
  Future<void> deleteProperty(int id) async {
    final database = await _database.database;
    await database.delete('properties', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<UtilityAccount>> getUtilityAccounts(int propertyId) async {
    final database = await _database.database;
    final rows = await database.query(
      'utility_accounts',
      where: 'property_id = ?',
      whereArgs: [propertyId],
      orderBy: 'id',
    );
    return rows.map(UtilityAccount.fromMap).toList();
  }

  /// Лицевые счета всех объектов.
  Future<List<(Property, UtilityAccount)>> getAllUtilityAccounts() async => [
        for (final property in await getProperties())
          for (final account in await getUtilityAccounts(property.id))
            (property, account),
      ];

  Future<int> addUtilityAccount(
    int propertyId,
    UtilityAccountDraft draft,
  ) async {
    final database = await _database.database;
    return database.insert('utility_accounts', {
      'property_id': propertyId,
      ...draft.toMap(),
      'fixed_next': draft.fixedAmount == null ? null : _thisMonth(),
    });
  }

  /// Начисления и показания услуги остаются на месте.
  Future<void> updateUtilityAccount(int id, UtilityAccountDraft draft) async {
    final database = await _database.database;
    await database.transaction((transaction) async {
      final rows = await transaction.query(
        'utility_accounts',
        columns: ['fixed_next'],
        where: 'id = ?',
        whereArgs: [id],
      );
      await transaction.update(
        'utility_accounts',
        {
          ...draft.toMap(),
          // Если сумму только поправили, уже созданный месяц не повторяется.
          'fixed_next': draft.fixedAmount == null
              ? null
              : rows.firstOrNull?['fixed_next'] ?? _thisMonth(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  /// Вместе с услугой база удаляет её начисления и показания.
  Future<void> deleteUtilityAccount(int id) async {
    final database = await _database.database;
    await database.delete('utility_accounts', where: 'id = ?', whereArgs: [id]);
  }

  static String _thisMonth() {
    final now = DateTime.now();
    return DateTime(now.year, now.month).toIso8601String();
  }
}
