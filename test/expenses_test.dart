import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onoy/core/app_version.dart';
import 'package:onoy/core/utils/formatters.dart';
import 'package:onoy/features/expenses/domain/expense_summary.dart';
import 'package:onoy/features/expenses/presentation/expenses_screen.dart';
import 'package:onoy/features/home_hub/domain/bill_summary.dart';
import 'package:onoy/features/home_hub/domain/meter_usage.dart';
import 'package:onoy/features/home_hub/domain/usage_cost.dart';
import 'package:onoy/shared/models/bill.dart';
import 'package:onoy/shared/models/meter_reading.dart';
import 'package:onoy/shared/models/tariff.dart';
import 'package:onoy/shared/models/utility_account.dart';

Bill _bill(
  UtilityType type,
  int amount, {
  DateTime? paidAt,
  DateTime? dueDate,
  String title = '',
}) =>
    Bill(
      id: amount,
      accountId: 1,
      propertyId: 1,
      propertyName: 'Квартира',
      propertyAddress: '',
      type: type,
      title: title,
      provider: '',
      accountNumber: '',
      amount: amount,
      period: DateTime(2026),
      dueDate: dueDate,
      paidAt: paidAt,
    );

void main() {
  final bills = [
    _bill(UtilityType.gas, 30000, paidAt: DateTime(2026, 11, 30, 23, 59)),
    _bill(UtilityType.gas, 20000, paidAt: DateTime(2026, 12, 1)),
    _bill(UtilityType.landTax, 60000, paidAt: DateTime(2026, 12, 5)),
    _bill(UtilityType.gas, 100, title: 'Баня', paidAt: DateTime(2026, 12, 6)),
    _bill(UtilityType.gas, 77700, paidAt: DateTime(2025, 12, 5)),
    _bill(UtilityType.gas, 88800),
  ];

  test('расходы по месяцам и услугам', () {
    final months = paidByMonth(bills, 2026);
    expect(months, hasLength(12));
    expect((months[10], months[11]), (30000, 80100));
    expect(paidByService(bills, 2026).map((s) => (s.name, s.amount)), [
      ('Земельный налог', 60000),
      ('Газ', 50000),
      ('Баня', 100),
    ]);
    expect(paidByService(bills, 2026, month: 11).single.amount, 30000);
  });

  testWidgets('нажатие на месяц показывает только его', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ExpensesScreen(
          bills: bills,
          properties: const [],
          now: DateTime(2026, 12, 22),
        ),
      ),
    );
    expect(find.text('Оплачено за год'), findsOneWidget);
    expect(find.text(formatMoney(110100)), findsOneWidget);

    await tester.tap(find.text('ноя'));
    await tester.pumpAndSettle();
    expect(find.text('Ноябрь 2026'), findsOneWidget);
    expect(find.text('Земельный налог'), findsNothing);
    expect(find.text('100 %'), findsOneWidget);

    await tester.tap(find.byTooltip('Предыдущий год'));
    await tester.pumpAndSettle();
    expect(find.text('2025 год'), findsOneWidget);
    expect(find.text(formatMoney(77700)), findsWidgets);
  });

  test('тариф с лимитом и без', () {
    const light = Tariff.electricity2026;
    expect(light.cost(100), 16400);
    expect(light.cost(700), 114800);
    expect(light.cost(800), 114800 + 29400);
    expect(const Tariff(price: 172365).cost(10), 17237);
  });

  group('месячный лимит тарифа', () {
    MeterReading reading(double value, DateTime takenAt) =>
        MeterReading(id: 1, value: value, takenAt: takenAt);
    int? amount(List<MeterReading> readings) =>
        usageCost(Tariff.electricity2026, readings, 0)?.amount;

    test('за два месяца действует два лимита', () {
      final cost = usageCost(
        Tariff.electricity2026,
        [reading(1200, DateTime(2026, 12)), reading(0, DateTime(2026, 10))],
        0,
      )!;
      expect((cost.amount, cost.months), (196800, 2));
    });

    test('несколько показаний за месяц делят один лимит', () {
      final all = [
        reading(1000, DateTime(2026, 12, 30)),
        reading(500, DateTime(2026, 12, 15)),
        reading(0, DateTime(2026, 12)),
      ];
      expect(amount(all.sublist(1))! + amount(all)!, 203000);
    });

    test('обычные ежемесячные показания друг на друга не влияют', () {
      expect(
        amount([
          reading(1000, DateTime(2026, 12, 31)),
          reading(500, DateTime(2026, 12)),
          reading(0, DateTime(2026, 11)),
        ]),
        82000,
      );
    });
  });

  test('цена разбирается и показывается без потерь', () {
    for (final (text, price) in [
      ('1,64', 16400),
      ('17,2365', 172365),
      ('10', 100000),
      ('0,5', 5000),
    ]) {
      expect(parsePrice(text), price);
      expect(formatPrice(price), text);
    }
    for (final text in ['', '0', '-1', '1,23456', 'а']) {
      expect(parsePrice(text), isNull, reason: text);
    }
  });

  test('склонение числа', () {
    String count(int n) => formatCount(n, 'счёт', 'счёта', 'счетов');
    expect(
      [1, 3, 5, 11, 21, 112].map(count),
      ['1 счёт', '3 счёта', '5 счетов', '11 счетов', '21 счёт', '112 счетов'],
    );
  });

  test('в последний день срок ещё не прошёл', () {
    final bill = _bill(UtilityType.gas, 1, dueDate: DateTime(2026, 12, 25));
    expect(bill.isOverdue(DateTime(2026, 12, 25, 23, 59)), isFalse);
    expect(bill.isOverdue(DateTime(2026, 12, 26)), isTrue);
    expect(_bill(UtilityType.gas, 1).isOverdue(DateTime(2030)), isFalse);
  });

  test('неоплаченное идёт по срокам, без срока — в конце', () {
    final sorted = unpaidBills([
      _bill(UtilityType.gas, 1),
      _bill(UtilityType.gas, 2, dueDate: DateTime(2027)),
      _bill(UtilityType.gas, 3, dueDate: DateTime(2026)),
      _bill(UtilityType.gas, 4, paidAt: DateTime(2026)),
    ]);
    expect(sorted.map((bill) => bill.amount), [3, 2, 1]);
  });

  test('срок следующего месяца повторяет прошлый', () {
    final previous = (
      period: DateTime(2026, 12),
      dueDate: DateTime(2027, 1, 31),
    );
    expect(
      suggestDueDate(UtilityType.gas, DateTime(2027), previous: previous),
      DateTime(2027, 2, 28),
    );
    expect(suggestDueDate(UtilityType.gas, DateTime(2027)), isNull);
    expect(suggestDueDate(UtilityType.vehicleTax, DateTime(2027)), isNull);
    expect(
      suggestDueDate(UtilityType.landTax, DateTime(2027)),
      DateTime(2027, 9),
    );
  });

  test('замена счётчика не считается расходом', () {
    MeterReading reading(int id, double value) =>
        MeterReading(id: id, value: value, takenAt: DateTime(2026, id));
    final usage = meterUsage([
      reading(4, 15),
      reading(3, 5),
      reading(2, 130),
      reading(1, 100),
    ]);
    expect(usage.map((u) => (u.reading.id, u.used)), [(4, 10), (2, 30)]);
  });

  test('версия на экране совпадает со сборкой', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('version: $appVersion+'),
    );
  });
}
