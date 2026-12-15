import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onoy/core/database/app_database.dart';
import 'package:onoy/core/utils/formatters.dart';
import 'package:onoy/features/accounts/data/money_account_repository.dart';
import 'package:onoy/features/accounts/domain/account_totals.dart';
import 'package:onoy/features/accounts/domain/card_number.dart';
import 'package:onoy/features/accounts/presentation/money_account_form_screen.dart';
import 'package:onoy/shared/models/currency.dart';
import 'package:onoy/shared/models/money_account.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/memory_secrets.dart';

// Общеизвестный тестовый номер Visa.
const _testCard = '4111111111111111';

const _cardDraft = MoneyAccountDraft(
  kind: MoneyAccountKind.card,
  name: 'Зарплатная',
  currency: Currency.kgs,
  balance: 100050,
  number: _testCard,
  network: CardNetwork.visa,
);

void main() {
  group('суммы', () {
    test('разбор и вывод учитывают точность валюты', () {
      expect(parseAmount('0', Currency.kgs), 0);
      expect(parseAmount('1,005', Currency.usd), isNull);
      expect(parseAmount('0,015', Currency.btc), 1500000);
      expect(parseAmount('999999999,99999999', Currency.btc), isNotNull);
      expect(formatAmount(1500000, Currency.btc), '0,015 BTC');
      expect(formatAmount(-123450, Currency.usd), '−1 234,50 USD');
      expect(formatAmount(5, Currency.kgs), '0,05 сом');
      expect(formatAmount(0, Currency.kgs), '0 сом');
    });
  });

  group('номер карты', () {
    test('платёжная система определяется по началу номера', () {
      expect(detectNetwork('4'), CardNetwork.visa);
      expect(detectNetwork('5555'), CardNetwork.mastercard);
      expect(detectNetwork('2221'), CardNetwork.mastercard);
      expect(detectNetwork('9417'), CardNetwork.elcart);
      expect(detectNetwork('94'), isNull);
    });

    test('опечатка и неверная длина отклоняются', () {
      expect(validateCardNumber(''), isNull);
      expect(validateCardNumber(_testCard), isNull);
      expect(validateCardNumber('4111111111111112'), isNotNull);
      expect(validateCardNumber('41111'), isNotNull);
      expect(groupCardNumber(_testCard), '4111 1111 1111 1111');
    });
  });

  group('репозиторий', () {
    late Directory directory;
    late AppDatabase database;
    late MemorySecrets secrets;
    late MoneyAccountRepository repository;

    setUp(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      directory = await Directory.systemTemp.createTemp('onoy_accounts');
      await databaseFactory.setDatabasesPath(directory.path);
      database = AppDatabase(fileName: 'test.db');
      secrets = MemorySecrets();
      repository = MoneyAccountRepository(database: database, secrets: secrets);
    });

    tearDown(() async {
      await (await database.database).close();
      await directory.delete(recursive: true);
    });

    test('в базе остаются только последние 4 цифры номера', () async {
      await repository.add(_cardDraft);
      final rows = await (await database.database).query('money_accounts');
      expect(rows.single.values.join(' '), isNot(contains('4111')));
      final account = (await repository.getAccounts()).single;
      expect(account.numberTail, '1111');
      expect(await repository.readNumber(account.id), _testCard);
    });

    test('изменение без номера и удаление стирают номер', () async {
      await repository.add(_cardDraft);
      final id = (await repository.getAccounts()).single.id;
      await repository.update(
        id,
        const MoneyAccountDraft(
          kind: MoneyAccountKind.card,
          name: 'Другая',
          currency: Currency.usd,
          balance: -500,
          isCredit: true,
        ),
      );
      final updated = (await repository.getAccounts()).single;
      expect(updated.name, 'Другая');
      expect(updated.balance, -500);
      expect(updated.numberTail, isNull);
      expect(secrets.values, isEmpty);

      await repository.update(id, _cardDraft);
      await repository.delete(id);
      expect(secrets.values, isEmpty);
      expect(await repository.getAccounts(), isEmpty);
    });

    test('если номер не сохранился, счёт не появляется', () async {
      secrets.failOnWrite = true;
      await expectLater(repository.add(_cardDraft), throwsStateError);
      expect(await repository.getAccounts(), isEmpty);
    });

    test('итоги считаются по валютам, долг вычитается', () async {
      Future<void> add(Currency currency, int balance) => repository.add(
            MoneyAccountDraft(
              kind: MoneyAccountKind.wallet,
              name: 'Счёт',
              currency: currency,
              balance: balance,
            ),
          );
      await add(Currency.usd, 700);
      await add(Currency.kgs, 100000);
      await add(Currency.kgs, -30000);
      final totals = totalsByCurrency(await repository.getAccounts());
      expect(totals.entries.map((e) => (e.key, e.value)), [
        (Currency.kgs, 70000),
        (Currency.usd, 700),
      ]);
    });
  });

  testWidgets('кредитный долг сохраняется отрицательным, Visa определяется', (
    tester,
  ) async {
    MoneyAccountDraft? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: MoneyAccountFormScreen(
          kind: MoneyAccountKind.card,
          onSave: (draft) async => saved = draft,
        ),
      ),
    );
    await tester.enterText(find.byType(TextFormField).at(0), 'Кредитка');
    await tester.enterText(find.byType(TextFormField).at(1), _testCard);
    await tester.tap(find.text('Кредитная'));
    await tester.pumpAndSettle();
    expect(find.text('Visa'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(2), '5000');
    await tester.ensureVisible(find.text('Сохранить'));
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();

    expect(saved?.balance, -500000);
    expect(saved?.isCredit, isTrue);
    expect(saved?.network, CardNetwork.visa);
    expect(saved?.number, _testCard);
  });
}
