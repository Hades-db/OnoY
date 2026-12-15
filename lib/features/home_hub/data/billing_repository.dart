import '../../../core/database/app_database.dart';
import '../../../shared/models/bill.dart';
import '../../../shared/models/meter_reading.dart';

class BillingRepository {
  BillingRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  /// Все начисления или только по одному лицевому счёту, новые периоды первыми.
  Future<List<Bill>> getBills({int? accountId}) async {
    final database = await _database.database;
    final rows = await database.rawQuery('''
      SELECT b.*, a.property_id, a.service_type, a.provider,
             a.account_number, p.name AS property_name,
             p.address AS property_address
      FROM bills b
      JOIN utility_accounts a ON a.id = b.utility_account_id
      JOIN properties p ON p.id = a.property_id
      ${accountId == null ? '' : 'WHERE b.utility_account_id = ?'}
      ORDER BY b.period DESC, b.id DESC
    ''', [if (accountId != null) accountId]);
    return rows.map(Bill.fromMap).toList();
  }

  Future<int> addBill({
    required int accountId,
    required int amount,
    required DateTime period,
  }) async {
    final database = await _database.database;
    return database.insert('bills', {
      'utility_account_id': accountId,
      'amount': amount,
      'period': DateTime(period.year, period.month).toIso8601String(),
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  /// [paidAt] == null возвращает начисление в неоплаченные.
  Future<void> setPaidAt(int billId, DateTime? paidAt) async {
    final database = await _database.database;
    await database.update(
      'bills',
      {'paid_at': paidAt?.toIso8601String()},
      where: 'id = ?',
      whereArgs: [billId],
    );
  }

  Future<void> deleteBill(int billId) async {
    final database = await _database.database;
    await database.delete('bills', where: 'id = ?', whereArgs: [billId]);
  }

  /// Показания счётчика, последние первыми.
  Future<List<MeterReading>> getReadings(int accountId) async {
    final database = await _database.database;
    final rows = await database.query(
      'meter_readings',
      where: 'utility_account_id = ?',
      whereArgs: [accountId],
      orderBy: 'taken_at DESC, id DESC',
    );
    return rows.map(MeterReading.fromMap).toList();
  }

  Future<int> addReading({
    required int accountId,
    required double value,
  }) async {
    final database = await _database.database;
    return database.insert('meter_readings', {
      'utility_account_id': accountId,
      'value': value,
      'taken_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteReading(int readingId) async {
    final database = await _database.database;
    await database.delete(
      'meter_readings',
      where: 'id = ?',
      whereArgs: [readingId],
    );
  }
}
