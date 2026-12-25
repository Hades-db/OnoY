import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:onoy/core/database/app_database.dart';
import 'package:onoy/features/home_hub/data/billing_repository.dart';
import 'package:onoy/features/home_hub/data/property_repository.dart';
import 'package:onoy/features/home_hub/domain/bill_summary.dart';
import 'package:onoy/shared/models/tariff.dart';
import 'package:onoy/shared/models/utility_account.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory directory;
  late AppDatabase database;
  late PropertyRepository properties;
  late BillingRepository billing;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('onoy_test');
    await databaseFactory.setDatabasesPath(directory.path);
    database = AppDatabase(fileName: 'test.db');
    properties = PropertyRepository(database: database);
    billing = BillingRepository(database: database);
  });

  tearDown(() async {
    await (await database.database).close();
    await directory.delete(recursive: true);
  });

  Future<UtilityAccount> connectElectricity(int propertyId) async {
    await properties.addUtilityAccount(
        propertyId,
        UtilityAccountDraft(
          type: UtilityType.electricity,
          provider: 'Поставщик',
          accountNumber: '12345678',
        ));
    return (await properties.getUtilityAccounts(propertyId)).single;
  }

  test('долг, оплата, история и отмена оплаты', () async {
    final home = await properties.addProperty(name: 'Квартира', address: '');
    final account = await connectElectricity(home);
    expect(statusOf(await billing.getBills()), BillStatus.noBills);

    final id = await billing.addBill(
      accountId: account.id,
      amount: 125050,
      period: DateTime(2026, 11, 20),
    );
    var bills = await billing.getBills();
    expect(statusOf(bills), BillStatus.due);
    expect(totalDue(bills), 125050);
    expect(bills.single.period, DateTime(2026, 11));
    expect(bills.single.propertyName, 'Квартира');

    await billing.setPaidAt(id, DateTime(2026, 12, 1));
    bills = await billing.getBills(accountId: account.id);
    expect(statusOf(bills), BillStatus.paid);
    expect(totalDue(bills), 0);
    expect(paymentHistory(bills).single.id, id);

    await billing.setPaidAt(id, null);
    expect(totalDue(await billing.getBills()), 125050);
  });

  test('изменение лицевого счёта сохраняет начисления и показания', () async {
    final home = await properties.addProperty(name: 'Дом', address: '');
    final account = await connectElectricity(home);
    await billing.addBill(
      accountId: account.id,
      amount: 100,
      period: DateTime(2026, 12),
    );
    await billing.addReading(accountId: account.id, value: 10.5);

    await properties.updateUtilityAccount(
        account.id,
        const UtilityAccountDraft(
          type: UtilityType.electricity,
          provider: 'Другой',
          accountNumber: '999',
        ));

    final updated = (await properties.getUtilityAccounts(home)).single;
    expect(updated.id, account.id);
    expect(updated.provider, 'Другой');
    expect(await billing.getBills(accountId: account.id), hasLength(1));
    expect((await billing.getReadings(account.id)).single.value, 10.5);
  });

  test('изменение и удаление объекта не затрагивают другие', () async {
    final home = await properties.addProperty(name: 'Квратира', address: '');
    final office = await properties.addProperty(name: 'Офис', address: '');
    for (final id in [home, office]) {
      final account = await connectElectricity(id);
      await billing.addBill(
        accountId: account.id,
        amount: 100,
        period: DateTime(2026, 12),
      );
      await billing.addReading(accountId: account.id, value: 1);
    }

    await properties.updateProperty(home, name: 'Квартира', address: 'Адрес');
    final updated = (await properties.getProperties())
        .singleWhere((property) => property.id == home);
    expect((updated.name, updated.address), ('Квартира', 'Адрес'));
    expect(await billing.getBills(), hasLength(2));

    await properties.deleteProperty(home);
    expect((await properties.getProperties()).single.id, office);
    expect((await billing.getBills()).single.propertyId, office);
    final readings = await (await database.database).query('meter_readings');
    expect(readings, hasLength(1));
  });

  test('база версии 1 обновляется без потери данных', () async {
    final old = await databaseFactory.openDatabase(
      join(directory.path, 'test.db'),
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE properties (id INTEGER PRIMARY KEY AUTOINCREMENT, '
            "name TEXT NOT NULL, address TEXT NOT NULL DEFAULT '', "
            'created_at TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE utility_accounts ('
            'id INTEGER PRIMARY KEY AUTOINCREMENT, '
            'property_id INTEGER NOT NULL, service_type TEXT NOT NULL, '
            'provider TEXT NOT NULL, account_number TEXT NOT NULL, '
            'UNIQUE (property_id, service_type), '
            'FOREIGN KEY (property_id) REFERENCES properties (id) '
            'ON DELETE CASCADE)',
          );
          await db.insert('properties', {
            'name': 'Старый дом',
            'created_at': '2026-10-16T00:00:00.000',
          });
        },
      ),
    );
    await old.close();

    final home = (await properties.getProperties()).single;
    expect(home.name, 'Старый дом');
    final account = await connectElectricity(home.id);
    await billing.addBill(
      accountId: account.id,
      amount: 500,
      period: DateTime(2026, 12),
    );
    expect(totalDue(await billing.getBills()), 500);
  });

  test('база версии 4 сохраняет начисления и показания', () async {
    final old = await databaseFactory.openDatabase(
      join(directory.path, 'test.db'),
      options: OpenDatabaseOptions(
        version: 4,
        onCreate: (db, _) async {
          for (final sql in [
            'CREATE TABLE properties (id INTEGER PRIMARY KEY AUTOINCREMENT, '
                "name TEXT NOT NULL, address TEXT NOT NULL DEFAULT '', "
                'created_at TEXT NOT NULL)',
            'CREATE TABLE utility_accounts ('
                'id INTEGER PRIMARY KEY AUTOINCREMENT, '
                'property_id INTEGER NOT NULL, service_type TEXT NOT NULL, '
                'provider TEXT NOT NULL, account_number TEXT NOT NULL, '
                'UNIQUE (property_id, service_type), '
                'FOREIGN KEY (property_id) REFERENCES properties (id) '
                'ON DELETE CASCADE)',
            'CREATE TABLE bills (id INTEGER PRIMARY KEY AUTOINCREMENT, '
                'utility_account_id INTEGER NOT NULL, '
                'amount INTEGER NOT NULL CHECK (amount > 0), '
                'period TEXT NOT NULL, created_at TEXT NOT NULL, paid_at TEXT, '
                'FOREIGN KEY (utility_account_id) '
                'REFERENCES utility_accounts (id) ON DELETE CASCADE)',
            'CREATE TABLE meter_readings ('
                'id INTEGER PRIMARY KEY AUTOINCREMENT, '
                'utility_account_id INTEGER NOT NULL, '
                'value REAL NOT NULL CHECK (value >= 0), '
                'taken_at TEXT NOT NULL, '
                'FOREIGN KEY (utility_account_id) '
                'REFERENCES utility_accounts (id) ON DELETE CASCADE)',
          ]) {
            await db.execute(sql);
          }
          const day = '2026-12-01T00:00:00.000';
          await db.insert('properties', {'name': 'Дом', 'created_at': day});
          await db.insert('utility_accounts', {
            'id': 7,
            'property_id': 1,
            'service_type': 'gas',
            'provider': 'Газ',
            'account_number': '55501',
          });
          await db.insert('bills', {
            'utility_account_id': 7,
            'amount': 900,
            'period': day,
            'created_at': day,
          });
          await db.insert('meter_readings', {
            'utility_account_id': 7,
            'value': 12.5,
            'taken_at': day,
          });
        },
      ),
    );
    await old.close();

    final account = (await properties.getUtilityAccounts(1)).single;
    expect((account.id, account.accountNumber), (7, '55501'));
    expect((account.hasMeter, account.tariff), (true, null));
    expect((await billing.getBills()).single.amount, 900);
    expect((await billing.getBills()).single.dueDate, isNull);
    expect((await billing.getReadings(7)).single.value, 12.5);

    // Внешние ключи после обновления снова работают.
    await properties.deleteUtilityAccount(7);
    expect(await billing.getBills(), isEmpty);
    expect(await billing.getReadings(7), isEmpty);
  });

  test('несколько счетов одной услуги и срок оплаты', () async {
    final home = await properties.addProperty(name: 'Дом', address: '');
    await connectElectricity(home);
    final garage = await properties.addUtilityAccount(
      home,
      const UtilityAccountDraft(
        type: UtilityType.electricity,
        title: 'Свет в гараже',
        tariff: Tariff.electricity2026,
        hasMeter: false,
      ),
    );
    final saved = (await properties.getUtilityAccounts(home)).last;
    expect((saved.id, saved.name), (garage, 'Свет в гараже'));
    expect(saved.tariff!.overPrice, 29400);
    expect(saved.meterUnit, isNull);

    final id = await billing.addBill(
      accountId: garage,
      amount: 100,
      period: DateTime(2026, 11),
      dueDate: DateTime(2026, 12, 25),
    );
    await billing.updateBill(id, amount: 200, period: DateTime(2026, 12));
    final bill = (await billing.getBills()).single;
    expect((bill.name, bill.amount), ('Свет в гараже', 200));
    expect((bill.period, bill.dueDate), (DateTime(2026, 12), null));
  });

  group('постоянная сумма', () {
    Future<int> connect(int home, String next) async {
      final id = await properties.addUtilityAccount(
        home,
        const UtilityAccountDraft(
          type: UtilityType.internet,
          provider: 'Провайдер',
          accountNumber: '1',
          fixedAmount: 89000,
        ),
      );
      await (await database.database).update(
        'utility_accounts',
        {'fixed_next': next},
        where: 'id = ?',
        whereArgs: [id],
      );
      return id;
    }

    test('начисляется за пропущенные месяцы один раз', () async {
      final home = await properties.addProperty(name: 'Дом', address: '');
      final id = await connect(home, '2026-11-01T00:00:00.000');
      await billing.addBill(
        accountId: id,
        amount: 5,
        period: DateTime(2026, 12),
        dueDate: DateTime(2026, 12, 31),
      );

      await billing.createFixedBills(DateTime(2027, 2, 3));
      await billing.createFixedBills(DateTime(2027, 2, 4));
      var bills = await billing.getBills();
      expect(bills.map((b) => (b.period.month, b.amount)), [
        (2, 89000),
        (1, 89000),
        (12, 5),
        (11, 89000),
      ]);
      expect(bills.first.dueDate, DateTime(2027, 2, 28));

      await billing.deleteBill(bills.first.id);
      await billing.createFixedBills(DateTime(2027, 2, 5));
      bills = await billing.getBills();
      expect(bills, hasLength(3), reason: 'удалённое не возвращается');
    });

    test('сбой часов не создаёт сотню начислений', () async {
      final home = await properties.addProperty(name: 'Дом', address: '');
      await connect(home, '2026-12-01T00:00:00.000');
      await billing.createFixedBills(DateTime(2036, 12));
      expect(await billing.getBills(), hasLength(12));
      // Часы вернулись: начисления продолжаются.
      await billing.createFixedBills(DateTime(2027, 1));
      await billing.createFixedBills(DateTime(2027, 2));
      expect(await billing.getBills(), hasLength(14));
    });

    test('после отключения не начисляется', () async {
      final home = await properties.addProperty(name: 'Дом', address: '');
      final id = await connect(home, '2026-12-01T00:00:00.000');
      await properties.updateUtilityAccount(
        id,
        const UtilityAccountDraft(type: UtilityType.internet),
      );
      await billing.createFixedBills(DateTime(2027, 3));
      expect(await billing.getBills(), isEmpty);
    });
  });
}
