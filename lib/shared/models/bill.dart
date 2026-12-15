import 'utility_account.dart';

/// Начисление за услугу. Оплаченное начисление — запись истории платежей.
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

  /// Сумма в тыйынах, чтобы не терять точность на дробных числах.
  final int amount;

  /// Первый день месяца, за который выставлено начисление.
  final DateTime period;
  final DateTime? paidAt;

  bool get isPaid => paidAt != null;

  factory Bill.fromMap(Map<String, Object?> map) {
    final paidAt = map['paid_at'] as String?;
    return Bill(
      id: map['id'] as int,
      accountId: map['utility_account_id'] as int,
      propertyId: map['property_id'] as int,
      propertyName: map['property_name'] as String,
      propertyAddress: map['property_address'] as String,
      type: UtilityType.values.byName(map['service_type'] as String),
      provider: map['provider'] as String,
      accountNumber: map['account_number'] as String,
      amount: map['amount'] as int,
      period: DateTime.parse(map['period'] as String),
      paidAt: paidAt == null ? null : DateTime.parse(paidAt),
    );
  }
}
