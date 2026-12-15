enum UtilityType {
  electricity,
  gas,
  waste,
  internet;

  String get label => switch (this) {
        UtilityType.electricity => 'Электричество',
        UtilityType.gas => 'Газ',
        UtilityType.waste => 'Вывоз мусора',
        UtilityType.internet => 'Интернет и ТВ',
      };

  /// Единица показаний счётчика; null, если у услуги нет счётчика.
  String? get meterUnit => switch (this) {
        UtilityType.electricity => 'кВт·ч',
        UtilityType.gas => 'м³',
        UtilityType.waste || UtilityType.internet => null,
      };
}

class UtilityAccount {
  const UtilityAccount({
    required this.id,
    required this.propertyId,
    required this.type,
    required this.provider,
    required this.accountNumber,
  });

  final int id;
  final int propertyId;
  final UtilityType type;
  final String provider;
  final String accountNumber;

  String get maskedNumber => accountNumber.length <= 4
      ? '••••'
      : '•••• ${accountNumber.substring(accountNumber.length - 4)}';

  factory UtilityAccount.fromMap(Map<String, Object?> map) {
    return UtilityAccount(
      id: map['id'] as int,
      propertyId: map['property_id'] as int,
      type: UtilityType.values.byName(map['service_type'] as String),
      provider: map['provider'] as String,
      accountNumber: map['account_number'] as String,
    );
  }
}
