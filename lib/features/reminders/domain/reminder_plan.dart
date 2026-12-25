import 'package:flutter/material.dart' show DateUtils;

import '../../../core/utils/formatters.dart';
import '../../../shared/models/bill.dart';
import '../../../shared/models/utility_account.dart';

class ReminderSettings {
  const ReminderSettings({
    this.bills = false,
    this.readings = false,
    this.day = 10,
    this.hour = 10,
    this.minute = 0,
  });

  /// Чтобы выбранный день был в каждом месяце, включая февраль.
  static const maxDay = 28;

  /// На сколько месяцев вперёд составляется план.
  static const months = 3;

  /// За сколько дней предупреждать о сроке оплаты.
  static const daysBeforeDue = 3;

  /// Напоминать о неоплаченных счетах.
  final bool bills;

  /// Напоминать внести показания счётчиков.
  final bool readings;
  final int day;
  final int hour;
  final int minute;

  bool get isEnabled => bills || readings;

  ReminderSettings copyWith({
    bool? bills,
    bool? readings,
    int? day,
    int? hour,
    int? minute,
  }) =>
      ReminderSettings(
        bills: bills ?? this.bills,
        readings: readings ?? this.readings,
        day: day ?? this.day,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
      );
}

/// Счётчик и дата его последнего показания.
typedef Meter = ({UtilityType type, DateTime? lastReading});

class PlannedReminder {
  const PlannedReminder({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
  });

  final int id;
  final DateTime at;
  final String title;
  final String body;
}

/// Уведомления на ближайшие [months] месяцев.
///
/// План составляется заново при каждом изменении данных, а запас в несколько
/// месяцев нужен на случай, если приложение долго не открывали.
List<PlannedReminder> planReminders({
  required DateTime now,
  required ReminderSettings settings,
  required Iterable<Bill> bills,
  required Iterable<Meter> meters,
  int months = ReminderSettings.months,
}) {
  final unpaid = bills.where((bill) => !bill.isPaid).toList();
  final plan = <PlannedReminder>[];

  for (final (index, at) in _dates(now, settings, months).indexed) {
    // Среди начислений есть и будущие: в напоминание попадают наступившие.
    final month = DateTime(at.year, at.month);
    final current = unpaid.where((bill) => !bill.period.isAfter(month));
    if (settings.bills && current.isNotEmpty) {
      final total = current.fold(0, (sum, bill) => sum + bill.amount);
      plan.add(
        PlannedReminder(
          id: 100 + index,
          at: at,
          title: 'Пора оплатить счета',
          body: 'Не оплачено: ${_types(current.map((bill) => bill.type))} — '
              'всего ${formatMoney(total)}',
        ),
      );
    }

    // Если показание за этот месяц уже внесено, напоминать не о чем.
    final waiting = meters.where((meter) {
      final last = meter.lastReading;
      return last == null ||
          DateTime(last.year, last.month).isBefore(DateTime(at.year, at.month));
    });
    if (settings.readings && waiting.isNotEmpty) {
      plan.add(
        PlannedReminder(
          id: 200 + index,
          at: at,
          title: 'Пора внести показания',
          body: 'Счётчики: ${_types(waiting.map((meter) => meter.type))}',
        ),
      );
    }
  }

  if (settings.bills) plan.addAll(_deadlines(now, settings, unpaid));
  return plan;
}

/// За [ReminderSettings.daysBeforeDue] дней до срока, а если они уже прошли —
/// в последний день.
Iterable<PlannedReminder> _deadlines(
  DateTime now,
  ReminderSettings settings,
  List<Bill> unpaid,
) sync* {
  final byDate = <DateTime, List<Bill>>{};
  for (final bill in unpaid) {
    if (bill.dueDate case final due?) {
      byDate.putIfAbsent(DateUtils.dateOnly(due), () => []).add(bill);
    }
  }
  var id = 300;
  for (final due in byDate.keys.toList()..sort()) {
    DateTime before(int days) => DateTime(
          due.year,
          due.month,
          due.day - days,
          settings.hour,
          settings.minute,
        );
    final at = [before(ReminderSettings.daysBeforeDue), before(0)]
        .where((time) => time.isAfter(now))
        .firstOrNull;
    if (at == null) continue;
    final bills = byDate[due]!;
    final total = bills.fold(0, (sum, bill) => sum + bill.amount);
    yield PlannedReminder(
      id: id++,
      at: at,
      title: 'Оплатить до ${formatDate(due)}',
      body: '${{for (final bill in bills) bill.name}.join(', ')} — '
          'всего ${formatMoney(total)}',
    );
  }
}

List<DateTime> _dates(DateTime now, ReminderSettings settings, int count) {
  DateTime inMonth(int offset) => DateTime(
        now.year,
        now.month + offset,
        settings.day,
        settings.hour,
        settings.minute,
      );
  final first = inMonth(0).isAfter(now) ? 0 : 1;
  return [for (var i = 0; i < count; i++) inMonth(first + i)];
}

/// «электричество, газ» — без повторов, в обычном порядке услуг.
String _types(Iterable<UtilityType> types) {
  final unique = types.toSet();
  return [
    for (final type in UtilityType.values)
      if (unique.contains(type)) type.label,
  ].join(', ');
}
