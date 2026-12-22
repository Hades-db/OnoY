import '../../core/utils/formatters.dart';
import 'utility_account.dart';

/// Начисление за услугу или налог. Оплаченное — запись истории платежей.
class Bill {
  const Bill({
    required this.id,
    required this.accountId,
    required this.propertyId,
    required this.propertyName,
    required this.propertyAddress,
    required this.type,
    required this.provider,
    required this.accountNumber,
    required this.amount,
    required this.period,
    this.title = '',
    this.dueDate,
    this.paidAt,
  });

  final int id;
  final int accountId;
  final int propertyId;
  final String propertyName;
  final String propertyAddress;
  final UtilityType type;
  final String provider;
  final String accountNumber;

  /// Своё название услуги; пусто — обычное.
  final String title;

  /// Сумма в тыйынах, чтобы не терять точность на дробных числах.
  final int amount;

  /// Первый день месяца или года, за который выставлено начисление.
  final DateTime period;

  /// Последний день оплаты; null, если срок не указан.
  final DateTime? dueDate;
  final DateTime? paidAt;

  bool get isPaid => paidAt != null;

  String get name => title.isEmpty ? type.label : title;

  String get periodLabel =>
      type.isYearly ? '${period.year} год' : formatPeriod(period);

  /// В сам день срока оплатить ещё не поздно.
  bool isOverdue(DateTime now) {
    final due = dueDate;
    return !isPaid &&
        due != null &&
        DateTime(due.year, due.month, due.day + 1).compareTo(now) <= 0;
  }

  factory Bill.fromMap(Map<String, Object?> map) {
    DateTime? date(String column) => switch (map[column] as String?) {
          final text? => DateTime.parse(text),
          null => null,
        };
    return Bill(
      id: map['id'] as int,
      accountId: map['utility_account_id'] as int,
      propertyId: map['property_id'] as int,
      propertyName: map['property_name'] as String,
      propertyAddress: map['property_address'] as String,
      type: UtilityType.values.byName(map['service_type'] as String),
      provider: map['provider'] as String,
      accountNumber: map['account_number'] as String,
      title: map['title'] as String,
      amount: map['amount'] as int,
      period: DateTime.parse(map['period'] as String),
      dueDate: date('due_date'),
      paidAt: date('paid_at'),
    );
  }
}
