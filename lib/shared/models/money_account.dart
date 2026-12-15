import 'currency.dart';

enum MoneyAccountKind {
  card('Банковская карта'),
  wallet('Электронный кошелёк'),
  savings('Банковский счёт или вклад'),
  crypto('Криптокошелёк');

  const MoneyAccountKind(this.label);

  final String label;
}

enum CardNetwork {
  visa('Visa'),
  mastercard('Mastercard'),
  elcart('Элкарт'),
  other('Другая');

  const CardNetwork(this.label);

  final String label;
}

/// Карта, кошелёк или счёт. Полный номер здесь намеренно отсутствует: он лежит
/// в защищённом хранилище, см. MoneyAccountRepository.
class MoneyAccount {
  const MoneyAccount({
    required this.id,
    required this.kind,
    required this.name,
    required this.currency,
    required this.balance,
    required this.updatedAt,
    this.network,
    this.isCredit = false,
    this.numberTail,
  });

  final int id;
  final MoneyAccountKind kind;
  final String name;
  final Currency currency;

  /// В долях единицы валюты. Долг по кредитной карте — отрицательное число.
  final int balance;
  final DateTime updatedAt;

  /// Только для карт.
  final CardNetwork? network;
  final bool isCredit;

  /// Последние 4 символа номера или null, если номер не указан.
  final String? numberTail;

  factory MoneyAccount.fromMap(Map<String, Object?> map) {
    final network = map['network'] as String?;
    return MoneyAccount(
      id: map['id'] as int,
      kind: MoneyAccountKind.values.byName(map['kind'] as String),
      name: map['name'] as String,
      currency: Currency.values.byName(map['currency'] as String),
      balance: map['balance'] as int,
      updatedAt: DateTime.parse(map['updated_at'] as String),
      network: network == null ? null : CardNetwork.values.byName(network),
      isCredit: map['is_credit'] == 1,
      numberTail: map['number_tail'] as String?,
    );
  }
}

/// Введённые в форме данные: новый счёт или новая версия существующего.
class MoneyAccountDraft {
  const MoneyAccountDraft({
    required this.kind,
    required this.name,
    required this.currency,
    required this.balance,
    this.number = '',
    this.network,
    this.isCredit = false,
  });

  final MoneyAccountKind kind;
  final String name;
  final Currency currency;
  final int balance;

  /// Полный номер без пробелов; пустая строка — не указан.
  final String number;
  final CardNetwork? network;
  final bool isCredit;
}
