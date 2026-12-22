import '../../../shared/models/bill.dart';
import '../../../shared/models/utility_account.dart';

/// Расходы считаются по дате оплаты: сколько денег ушло в этом месяце.
int paidInMonth(Iterable<Bill> bills, DateTime month) => _sum(
      bills.where((bill) {
        final paidAt = bill.paidAt;
        return paidAt != null &&
            paidAt.year == month.year &&
            paidAt.month == month.month;
      }),
    );

/// Оплачено за год, по месяцам: всегда 12 чисел.
List<int> paidByMonth(Iterable<Bill> bills, int year) => [
      for (var month = 1; month <= 12; month++)
        paidInMonth(bills, DateTime(year, month)),
    ];

typedef ExpenseShare = ({UtilityType type, String name, int amount});

/// На что ушли деньги, крупное первым. [month] == null — за весь год.
///
/// Одинаковые услуги разных объектов складываются, а названные по-своему
/// показываются отдельно.
List<ExpenseShare> paidByService(Iterable<Bill> bills, int year, {int? month}) {
  final totals = <(UtilityType, String), int>{};
  for (final bill in bills) {
    final paidAt = bill.paidAt;
    if (paidAt == null || paidAt.year != year) continue;
    if (month != null && paidAt.month != month) continue;
    final key = (bill.type, bill.name);
    totals[key] = (totals[key] ?? 0) + bill.amount;
  }
  return [
    for (final MapEntry(key: (type, name), value: amount) in totals.entries)
      (type: type, name: name, amount: amount),
  ]..sort((a, b) => b.amount.compareTo(a.amount));
}

int _sum(Iterable<Bill> bills) => bills.fold(0, (sum, b) => sum + b.amount);
