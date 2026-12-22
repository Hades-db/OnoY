import 'tariff.dart';

enum UtilityCategory {
  utilities('Коммунальные счета'),
  taxes('Налоги');

  const UtilityCategory(this.label);

  final String label;
}

/// Имена значений записаны в базе и в резервных копиях, менять их нельзя.
enum UtilityType {
  electricity('Электричество', meterUnit: 'кВт·ч'),
  gas('Газ', meterUnit: 'м³'),
  coldWater('Холодная вода', meterUnit: 'м³'),
  hotWater('Горячая вода', meterUnit: 'м³'),
  heating('Отопление'),
  waste('Вывоз мусора'),
  internet('Интернет и ТВ'),
  maintenance('Обслуживание дома'),
  combined('Единая квитанция'),
  other('Другая услуга'),
  propertyTax('Налог на недвижимость', category: UtilityCategory.taxes),
  landTax('Земельный налог', category: UtilityCategory.taxes),
  vehicleTax('Налог на транспорт', category: UtilityCategory.taxes);

  const UtilityType(
    this.label, {
    this.meterUnit,
    this.category = UtilityCategory.utilities,
  });

  final String label;

  /// Единица показаний счётчика; null, если у услуги нет счётчика.
  final String? meterUnit;
  final UtilityCategory category;

  bool get isTax => category == UtilityCategory.taxes;

  /// Налоги начисляются за год, остальное — за месяц.
  bool get isYearly => isTax;
}

class UtilityAccount {
  const UtilityAccount({
    required this.id,
    required this.propertyId,
    required this.type,
    required this.provider,
    required this.accountNumber,
    this.title = '',
    this.hasMeter = true,
    this.tariff,
    this.fixedAmount,
  });

  final int id;
  final int propertyId;
  final UtilityType type;

  /// Может быть пустым: у налогов поставщика и лицевого счёта часто нет.
  final String provider;
  final String accountNumber;

  /// Своё название, например «Свет в гараже»; пусто — название услуги.
  final String title;
  final bool hasMeter;
  final Tariff? tariff;

  /// Сумма, которая начисляется каждый месяц сама, в тыйынах.
  final int? fixedAmount;

  String get name => title.isEmpty ? type.label : title;

  /// Единица показаний; null, если счётчика нет.
  String? get meterUnit => hasMeter ? type.meterUnit : null;

  String get maskedNumber => accountNumber.length <= 4
      ? '••••'
      : '•••• ${accountNumber.substring(accountNumber.length - 4)}';

  factory UtilityAccount.fromMap(Map<String, Object?> map) {
    final tariff = map['tariff'] as int?;
    return UtilityAccount(
      id: map['id'] as int,
      propertyId: map['property_id'] as int,
      type: UtilityType.values.byName(map['service_type'] as String),
      provider: map['provider'] as String,
      accountNumber: map['account_number'] as String,
      title: map['title'] as String,
      hasMeter: map['has_meter'] == 1,
      tariff: tariff == null
          ? null
          : Tariff(
              price: tariff,
              limit: (map['tariff_limit'] as num?)?.toDouble(),
              overPrice: map['tariff_over'] as int?,
            ),
      fixedAmount: map['fixed_amount'] as int?,
    );
  }
}

/// Введённые в форме данные: новая услуга или новая версия подключённой.
class UtilityAccountDraft {
  const UtilityAccountDraft({
    required this.type,
    this.provider = '',
    this.accountNumber = '',
    this.title = '',
    this.hasMeter = true,
    this.tariff,
    this.fixedAmount,
  });

  final UtilityType type;
  final String provider;
  final String accountNumber;
  final String title;
  final bool hasMeter;
  final Tariff? tariff;
  final int? fixedAmount;

  Map<String, Object?> toMap() => {
        'service_type': type.name,
        'provider': provider,
        'account_number': accountNumber,
        'title': title,
        'has_meter': hasMeter ? 1 : 0,
        'tariff': tariff?.price,
        'tariff_limit': tariff?.limit,
        'tariff_over': tariff?.overPrice,
        'fixed_amount': fixedAmount,
      };
}
