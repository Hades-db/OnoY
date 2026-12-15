import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:onoy/core/database/app_database.dart';
import 'package:onoy/features/home_hub/data/billing_repository.dart';
import 'package:onoy/features/home_hub/data/property_repository.dart';
import 'package:onoy/features/home_hub/domain/bill_summary.dart';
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
    await properties.saveUtilityAccount(
      propertyId: propertyId,
      type: UtilityType.electricity,
      provider: 'Поставщик',
      accountNumber: '12345678',
    );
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

    await properties.saveUtilityAccount(
      propertyId: home,
      type: UtilityType.electricity,
      provider: 'Другой',
      accountNumber: '999',
    );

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
}
