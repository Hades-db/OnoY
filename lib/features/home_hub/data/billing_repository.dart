import '../../../core/database/app_database.dart';
import '../../../shared/models/bill.dart';
import '../../../shared/models/meter_reading.dart';
import '../../../shared/models/utility_account.dart';
import '../domain/bill_summary.dart';

class BillingRepository {
  BillingRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  /// Все начисления или только по одному лицевому счёту, новые периоды первыми.
  Future<List<Bill>> getBills({int? accountId}) async {
    final database = await _database.database;
    final rows = await database.rawQuery('''
      SELECT b.*, a.property_id, a.service_type, a.provider,
             a.account_number, a.title, p.name AS property_name,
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
    DateTime? dueDate,
  }) async {
    final database = await _database.database;
    return database.insert('bills', {
      'utility_account_id': accountId,
      'amount': amount,
      'period': DateTime(period.year, period.month).toIso8601String(),
      'due_date': dueDate?.toIso8601String(),
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> updateBill(
    int billId, {
    required int amount,
    required DateTime period,
    DateTime? dueDate,
  }) async {
    final database = await _database.database;
    await database.update(
      'bills',
      {
        'amount': amount,
        'period': DateTime(period.year, period.month).toIso8601String(),
        'due_date': dueDate?.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [billId],
    );
  }

  /// Создаёт постоянные начисления за все наступившие месяцы.
  ///
  /// Месяц, за который начисление уже есть, пропускается, а удалённое
  /// человеком начисление заново не появляется.
  Future<void> createFixedBills(DateTime now) async {
    final database = await _database.database;
    final current = DateTime(now.year, now.month);
    await database.transaction((transaction) async {
      final accounts = await transaction.query(
        'utility_accounts',
        where: 'fixed_amount IS NOT NULL AND fixed_next <= ?',
        whereArgs: [current.toIso8601String()],
      );
      for (final account in accounts) {
        final id = account['id'] as int;
        final type = UtilityType.values.byName(
          account['service_type'] as String,
        );
        final last = await transaction.query(
          'bills',
          columns: ['period', 'due_date'],
          where: 'utility_account_id = ? AND due_date IS NOT NULL',
          whereArgs: [id],
          orderBy: 'period DESC, id DESC',
          limit: 1,
        );
        final previous = last.isEmpty
            ? null
            : (
                period: DateTime.parse(last.single['period'] as String),
                dueDate: DateTime.parse(last.single['due_date'] as String),
              );
        var period = DateTime.parse(account['fixed_next'] as String);
        while (!period.isAfter(current)) {
          final existing = await transaction.query(
            'bills',
            columns: ['id'],
            where: 'utility_account_id = ? AND period = ?',
            whereArgs: [id, period.toIso8601String()],
            limit: 1,
          );
          if (existing.isEmpty) {
            await transaction.insert('bills', {
              'utility_account_id': id,
              'amount': account['fixed_amount'],
              'period': period.toIso8601String(),
              'due_date': suggestDueDate(type, period, previous: previous)
                  ?.toIso8601String(),
              'created_at': now.toIso8601String(),
            });
          }
          period = DateTime(period.year, period.month + 1);
        }
        await transaction.update(
          'utility_accounts',
          {'fixed_next': period.toIso8601String()},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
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
    DateTime? takenAt,
  }) async {
    final database = await _database.database;
    return database.insert('meter_readings', {
      'utility_account_id': accountId,
      'value': value,
      'taken_at': (takenAt ?? DateTime.now()).toIso8601String(),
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
