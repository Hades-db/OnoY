import '../../../shared/models/bill.dart';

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
