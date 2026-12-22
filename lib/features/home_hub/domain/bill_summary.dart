import 'dart:math';

import '../../../shared/models/bill.dart';
import '../../../shared/models/utility_account.dart';

enum BillStatus { noBills, due, paid }

/// Сумма всех неоплаченных начислений в тыйынах.
int totalDue(Iterable<Bill> bills) =>
    bills.where((bill) => !bill.isPaid).fold(0, (sum, b) => sum + b.amount);

BillStatus statusOf(Iterable<Bill> bills) {
  if (bills.isEmpty) return BillStatus.noBills;
  return bills.any((bill) => !bill.isPaid) ? BillStatus.due : BillStatus.paid;
}

/// Оплаченные начисления, последние платежи первыми.
List<Bill> paymentHistory(Iterable<Bill> bills) =>
    bills.where((bill) => bill.isPaid).toList()
      ..sort((a, b) => b.paidAt!.compareTo(a.paidAt!));

/// Неоплаченные начисления: сначала те, у которых раньше срок, затем без срока.
List<Bill> unpaidBills(Iterable<Bill> bills) =>
    bills.where((bill) => !bill.isPaid).toList()
      ..sort((a, b) {
        final (first, second) = (a.dueDate, b.dueDate);
        if (first != null && second != null) return first.compareTo(second);
        if (first != null) return -1;
        if (second != null) return 1;
        return a.period.compareTo(b.period);
      });

/// Срок оплаты для нового начисления: как в прошлый раз, а у налогов на жильё
/// и землю — 1 сентября. null, если подсказать нечего.
DateTime? suggestDueDate(
  UtilityType type,
  DateTime period, {
  ({DateTime period, DateTime dueDate})? previous,
}) {
  if (previous != null) {
    final due = previous.dueDate;
    final offset = (due.year - previous.period.year) * 12 +
        due.month -
        previous.period.month;
    final month = DateTime(period.year, period.month + offset);
    final lastDay = DateTime(month.year, month.month + 1, 0).day;
    return DateTime(month.year, month.month, min(due.day, lastDay));
  }
  return switch (type) {
    UtilityType.propertyTax ||
    UtilityType.landTax =>
      DateTime(period.year, DateTime.september),
    _ => null,
  };
}
