import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:onoy/core/database/app_database.dart';
import 'package:onoy/core/database/settings_repository.dart';
import 'package:onoy/features/accounts/data/money_account_repository.dart';
import 'package:onoy/features/backup/data/backup_repository.dart';
import 'package:onoy/features/backup/domain/backup_data.dart';
import 'package:onoy/features/backup/domain/backup_file.dart';
import 'package:onoy/features/home_hub/data/billing_repository.dart';
import 'package:onoy/features/home_hub/data/property_repository.dart';
import 'package:onoy/shared/models/currency.dart';
import 'package:onoy/shared/models/money_account.dart';
import 'package:onoy/shared/models/utility_account.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/memory_secrets.dart';

Matcher _fails(String part) => throwsA(
      isA<BackupException>()
          .having((error) => error.message, 'message', contains(part)),
    );

void main() {
  group('файл', () {
    test('Argon2id совпадает с эталонным значением', () {
      final key = deriveKey(
        utf8.encode('password'),
        utf8.encode('somesalt'),
        memoryKiB: 256,
        iterations: 2,
      );
      expect(
        key.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join(),
        '9dfeb910e80bad0311fee20f9c0e2b12'
        'c17987b4cac90c2ef54d5b3021c68bfe',
      );
    });

    test('открывается только своим паролем и целым', () {
      const content = '{"имя": "Квартира"}';
      final file = encryptBackup(content, 'верный пароль');
      expect(decryptBackup(file, 'верный пароль'), content);
      expect(utf8.decode(file, allowMalformed: true), isNot(contains('имя')));
      expect(encryptBackup(content, 'верный пароль'), isNot(file));

      expect(() => decryptBackup(file, 'другой'), _fails('Неверный пароль'));
      final damaged = Uint8List.fromList(file)..last ^= 1;
      expect(
        () => decryptBackup(damaged, 'верный пароль'),
        _fails('Неверный пароль'),
      );
    });

    test('чужие, обрезанные и новые файлы узнаются без пароля', () {
      Uint8List file(int version, int length) =>
          Uint8List(length)..setAll(0, [...'OnoY'.codeUnits, version]);
      expect(() => checkBackupFile(Uint8List(0)), _fails('не резервная'));
      expect(() => checkBackupFile(Uint8List(100)), _fails('не резервная'));
      expect(() => checkBackupFile(file(1, 20)), _fails('повреждён'));
      expect(() => checkBackupFile(file(2, 100)), _fails('новой версии'));
      checkBackupFile(file(1, 100));
    });
  });

  group('данные', () {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    late Directory directory;
    late AppDatabase database;
    late MemorySecrets secrets;
    late BackupRepository backups;
    late MoneyAccountRepository accounts;
    late PropertyRepository properties;
    late BillingRepository billing;
    late SettingsRepository settings;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('onoy_test');
      await databaseFactory.setDatabasesPath(directory.path);
      database = AppDatabase(fileName: 'test.db');
      secrets = MemorySecrets();
      backups = BackupRepository(database: database, secrets: secrets);
      accounts = MoneyAccountRepository(database: database, secrets: secrets);
      properties = PropertyRepository(database: database);
      billing = BillingRepository(database: database);
      settings = SettingsRepository(database: database);
    });

    tearDown(() async {
      await (await database.database).close();
      await directory.delete(recursive: true);
    });

    Future<void> addCard(String name, String number) => accounts.add(
          MoneyAccountDraft(
            kind: MoneyAccountKind.card,
            name: name,
            currency: Currency.kgs,
            balance: 5000,
            number: number,
            network: CardNetwork.visa,
            isCredit: false,
          ),
        );

    Future<void> fill() async {
      final home = await properties.addProperty(name: 'Квартира', address: '');
      await properties.addUtilityAccount(
          home,
          UtilityAccountDraft(
            type: UtilityType.electricity,
            provider: 'Поставщик',
            accountNumber: '12345678',
          ));
      final account = (await properties.getUtilityAccounts(home)).single;
      await billing.addBill(
        accountId: account.id,
        amount: 125050,
        period: DateTime(2026, 11),
      );
      await (await database.database).insert('meter_readings', {
        'utility_account_id': account.id,
        'value': 10.0,
        'taken_at': DateTime(2026, 11, 5).toIso8601String(),
      });
      await settings.write('theme_mode', 'dark');
      await addCard('Старая', '4111111111111111');
    }

    test('в копию входят все таблицы базы', () async {
      final tables = await (await database.database).query(
        'sqlite_master',
        columns: ['name'],
        where: "type = 'table' AND name NOT LIKE 'sqlite_%' "
            "AND name != 'android_metadata'",
      );
      expect(
        BackupData.tableNames,
        unorderedEquals(tables.map((row) => row['name'])),
      );
    });

    test('восстановление возвращает всё и удаляет лишнее', () async {
      await fill();
      secrets.values['lock_pin'] = 'pin';
      final content = (await backups.read()).encode();
      expect(content, isNot(contains('lock_pin')));
      final saved = BackupData.decode(content);

      final old = (await accounts.getAccounts()).single;
      await accounts.delete(old.id);
      await addCard('Новая', '5555555555554444');
      await properties.addProperty(name: 'Дача', address: '');
      await settings.write('theme_mode', 'light');

      await backups.restore(saved);

      final card = (await accounts.getAccounts()).single;
      expect(card.name, 'Старая');
      expect(await accounts.readNumber(card.id), '4111111111111111');
      expect(secrets.values, hasLength(2));
      expect(secrets.values['lock_pin'], 'pin');
      expect((await properties.getProperties()).single.name, 'Квартира');
      expect(await settings.read('theme_mode'), 'dark');
      final again = await backups.read();
      for (final table in BackupData.tableNames) {
        if (table == 'money_accounts') continue;
        expect(again.tables[table], saved.tables[table], reason: table);
      }
    });

    test('копия из версии без сроков и тарифов восстанавливается', () async {
      await fill();
      final json = jsonDecode((await backups.read()).encode()) as Map
        ..['database'] = 4;
      final tables = json['tables'] as Map;
      for (final row in tables['utility_accounts'] as List) {
        (row as Map).removeWhere(
          (key, _) => !const {
            'id',
            'property_id',
            'service_type',
            'provider',
            'account_number',
          }.contains(key),
        );
      }
      for (final row in tables['bills'] as List) {
        (row as Map).remove('due_date');
      }
      await backups.restore(BackupData.decode(jsonEncode(json)));
      final home = (await properties.getProperties()).single;
      final account = (await properties.getUtilityAccounts(home.id)).single;
      expect((account.name, account.hasMeter), ('Электричество', true));
      expect((await billing.getBills()).single.amount, 125050);
    });

    test('сорвавшееся восстановление ничего не меняет', () async {
      await fill();
      final saved = await backups.read();
      await addCard('Вторая', '5555555555554444');
      final before = await backups.read();

      secrets.failOnWrite = true;
      await expectLater(backups.restore(saved), throwsStateError);

      final after = await backups.read();
      expect(after.tables, before.tables);
      expect(after.numbers, before.numbers);
      expect(secrets.values, hasLength(2));
    });

    test('копия из более новой версии приложения не принимается', () {
      final content = jsonEncode({'database': AppDatabase.version + 1});
      expect(() => BackupData.decode(content), _fails('новой версии'));
    });
  });
}
