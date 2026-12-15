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
      orderBy: 'service_type',
    );
    return rows.map(UtilityAccount.fromMap).toList();
  }

  /// Лицевые счета всех объектов.
  Future<List<(Property, UtilityAccount)>> getAllUtilityAccounts() async => [
        for (final property in await getProperties())
          for (final account in await getUtilityAccounts(property.id))
            (property, account),
      ];

  Future<void> saveUtilityAccount({
    required int propertyId,
    required UtilityType type,
    required String provider,
    required String accountNumber,
  }) async {
    final database = await _database.database;
    final details = {'provider': provider, 'account_number': accountNumber};

    // Не REPLACE: он удаляет строку, а вместе с ней начисления и показания.
    await database.transaction((transaction) async {
      final updated = await transaction.update(
        'utility_accounts',
        details,
        where: 'property_id = ? AND service_type = ?',
        whereArgs: [propertyId, type.name],
      );
      if (updated > 0) return;
      await transaction.insert('utility_accounts', {
        'property_id': propertyId,
        'service_type': type.name,
        ...details,
      });
    });
  }
}
