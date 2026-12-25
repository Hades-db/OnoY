import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:onoy/core/database/app_database.dart';
import 'package:onoy/features/home_hub/data/billing_repository.dart';
import 'package:onoy/features/home_hub/data/property_repository.dart';
import 'package:onoy/features/reminders/data/notification_gateway.dart';
import 'package:onoy/features/reminders/data/reminder_repository.dart';
import 'package:onoy/features/reminders/domain/reminder_plan.dart';
import 'package:onoy/features/reminders/presentation/reminder_controller.dart';
import 'package:onoy/shared/models/bill.dart';
import 'package:onoy/shared/models/utility_account.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeNotifications implements NotificationGateway {
  bool allowed = false;
  bool grants = true;
  List<PlannedReminder> scheduled = [];

  @override
  Future<bool> isAllowed() async => allowed;

  @override
  Future<bool> requestPermission() async => allowed = grants;

  @override
  Future<void> replaceAll(List<PlannedReminder> reminders) async =>
      scheduled = reminders;
}

Bill _bill(UtilityType type, int amount,
        {DateTime? paidAt, DateTime? dueDate}) =>
    Bill(
      id: 1,
      accountId: 1,
      propertyId: 1,
      propertyName: 'Квартира',
      propertyAddress: '',
      type: type,
      provider: 'Поставщик',
      accountNumber: '1',
      amount: amount,
      period: DateTime(2026, 12),
      dueDate: dueDate,
      paidAt: paidAt,
    );

void main() {
  group('план', () {
    const all = ReminderSettings(bills: true, readings: true);

    List<PlannedReminder> plan(
      DateTime now, {
      ReminderSettings settings = all,
      List<Bill> bills = const [],
      List<Meter> meters = const [],
    }) =>
        planReminders(
          now: now,
          settings: settings,
          bills: bills,
          meters: meters,
        );

    test('три ближайших месяца, прошедший день переносится', () {
      final bills = [_bill(UtilityType.gas, 100)];
      expect(plan(DateTime(2026, 12, 10, 9), bills: bills).map((r) => r.at), [
        DateTime(2026, 12, 10, 10),
        DateTime(2027, 1, 10, 10),
        DateTime(2027, 2, 10, 10),
      ]);
      expect(
        plan(DateTime(2026, 12, 10, 10), bills: bills).first.at,
        DateTime(2027, 1, 10, 10),
      );
    });

    test('считает только неоплаченное и молчит без долгов', () {
      final now = DateTime(2026, 12, 1);
      final paid = _bill(UtilityType.waste, 999, paidAt: now);
      final body = plan(
        now,
        bills: [
          _bill(UtilityType.gas, 35000),
          _bill(UtilityType.electricity, 100050),
          _bill(UtilityType.gas, 5000),
          paid,
        ],
      ).first.body;
      expect(
        body,
        'Не оплачено: Электричество, Газ — всего 1 400,50 сом',
      );
      expect(plan(now, bills: [paid]), isEmpty);
      expect(
        plan(
          now,
          settings: const ReminderSettings(readings: true),
          bills: [_bill(UtilityType.gas, 1)],
        ),
        isEmpty,
      );
    });

    test('о показаниях не напоминает в месяц, когда они внесены', () {
      final reminders = plan(
        DateTime(2026, 12, 1),
        meters: [
          (type: UtilityType.gas, lastReading: DateTime(2026, 12, 1)),
        ],
      );
      expect(reminders.map((r) => r.at.month), [1, 2]);
      expect(reminders.first.body, 'Счётчики: Газ');
      expect(
        plan(
          DateTime(2026, 12, 1),
          meters: [(type: UtilityType.gas, lastReading: null)],
        ),
        hasLength(3),
      );
    });

    test('о сроке — за три дня, а позже в последний день', () {
      List<PlannedReminder> deadlines(DateTime now) => plan(
            now,
            bills: [
              _bill(UtilityType.gas, 100, dueDate: DateTime(2026, 12, 25)),
              _bill(UtilityType.waste, 50, dueDate: DateTime(2026, 12, 25)),
              _bill(UtilityType.landTax, 5, dueDate: DateTime(2027, 9)),
              _bill(
                UtilityType.internet,
                7,
                dueDate: DateTime(2026, 12, 25),
                paidAt: now,
              ),
            ],
          ).where((reminder) => reminder.id >= 300).toList();

      final early = deadlines(DateTime(2026, 12, 1));
      expect(early.map((r) => r.at), [
        DateTime(2026, 12, 22, 10),
        DateTime(2027, 8, 29, 10),
      ]);
      expect(early.first.title, 'Оплатить до 25.12.2026');
      expect(early.first.body, 'Газ, Вывоз мусора — всего 1,50\u00A0сом');
      expect(
        deadlines(DateTime(2026, 12, 23)).first.at,
        DateTime(2026, 12, 25, 10),
      );
      expect(deadlines(DateTime(2026, 12, 25, 11)), hasLength(1));
    });
  });

  group('контроллер', () {
    late Directory directory;
    late AppDatabase database;
    late _FakeNotifications notifications;

    ReminderController create() => ReminderController(
          repository: ReminderRepository(database: database),
          billing: BillingRepository(database: database),
          notifications: notifications,
          now: () => DateTime(2026, 12, 1),
        );

    setUp(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      directory = await Directory.systemTemp.createTemp('onoy_reminders');
      await databaseFactory.setDatabasesPath(directory.path);
      database = AppDatabase(fileName: 'test.db');
      notifications = _FakeNotifications();
    });

    tearDown(() async {
      await (await database.database).close();
      await directory.delete(recursive: true);
    });

    test('без разрешения настройка не включается', () async {
      notifications.grants = false;
      final controller = create();
      expect(
        await controller.update(const ReminderSettings(bills: true)),
        isFalse,
      );
      await controller.sync();
      expect(controller.settings.bills, isFalse);
      expect(notifications.scheduled, isEmpty);
    });

    test('расписание следует за данными и настройками', () async {
      final properties = PropertyRepository(database: database);
      final billing = BillingRepository(database: database);
      final home = await properties.addProperty(name: 'Дом', address: '');
      for (final type in [UtilityType.gas, UtilityType.internet]) {
        await properties.addUtilityAccount(
            home,
            UtilityAccountDraft(
              type: type,
              provider: 'Поставщик',
              accountNumber: '1',
            ));
      }
      final gas = (await properties.getUtilityAccounts(home))
          .singleWhere((account) => account.type == UtilityType.gas);
      final bill = await billing.addBill(
        accountId: gas.id,
        amount: 500,
        period: DateTime(2026, 12),
      );

      final controller = create();
      await controller.update(
        const ReminderSettings(bills: true, readings: true, day: 5, hour: 18),
      );
      // Счётчик есть только у газа, у интернета его нет.
      expect(notifications.scheduled, hasLength(6));
      expect(notifications.scheduled.first.at, DateTime(2026, 12, 5, 18));
      expect(notifications.scheduled[1].body, 'Счётчики: Газ');

      await billing.setPaidAt(bill, DateTime(2026, 12, 1));
      final restarted = create();
      await restarted.sync();
      expect(restarted.settings.day, 5);
      expect(notifications.scheduled.map((r) => r.id),
          everyElement(greaterThanOrEqualTo(200)));

      await restarted.update(
        restarted.settings.copyWith(bills: false, readings: false),
      );
      expect(notifications.scheduled, isEmpty);
    });

    test('о постоянной сумме напоминает и без открытия приложения', () async {
      final properties = PropertyRepository(database: database);
      final billing = BillingRepository(database: database);
      final home = await properties.addProperty(name: 'Дом', address: '');
      final id = await properties.addUtilityAccount(
        home,
        const UtilityAccountDraft(
          type: UtilityType.internet,
          provider: 'Провайдер',
          accountNumber: '1',
          fixedAmount: 99000,
        ),
      );
      await (await database.database).update(
        'utility_accounts',
        {'fixed_next': '2026-12-01T00:00:00.000'},
      );
      await billing.createFixedBills(DateTime(2026, 12));
      final december = (await billing.getBills(accountId: id)).single;
      await billing.updateBill(
        december.id,
        amount: december.amount,
        period: december.period,
        dueDate: DateTime(2026, 12, 25),
      );
      await billing.setPaidAt(december.id, DateTime(2026, 12));

      await create().update(const ReminderSettings(bills: true));
      final monthly = notifications.scheduled.where((r) => r.id < 200);
      expect(monthly.map((r) => (r.at.month, r.body)), [
        (1, 'Не оплачено: Интернет и ТВ — всего 990\u00A0сом'),
        (2, 'Не оплачено: Интернет и ТВ — всего 1\u00A0980\u00A0сом'),
      ]);
      final deadlines = notifications.scheduled.where((r) => r.id >= 300);
      expect(deadlines.first.at, DateTime(2027, 1, 22, 10));
      expect(await billing.getBills(), hasLength(1));
    });

    test('запрет в телефоне виден после включения', () async {
      final controller = create();
      await controller.update(const ReminderSettings(bills: true));
      expect(controller.isAllowed, isTrue);
      notifications.allowed = false;
      await controller.sync();
      expect(controller.isAllowed, isFalse);
    });
  });
}
