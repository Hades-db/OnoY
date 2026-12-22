import '../../shared/models/currency.dart';
import '../../shared/models/tariff.dart';

const _months = [
  'Январь',
  'Февраль',
  'Март',
  'Апрель',
  'Май',
  'Июнь',
  'Июль',
  'Август',
  'Сентябрь',
  'Октябрь',
  'Ноябрь',
  'Декабрь',
];

/// 123450 тыйын → «1 234,50 сом».
String formatMoney(int tyiyn) => formatAmount(tyiyn, Currency.kgs);

/// Сумма в долях единицы валюты → «−1 234,50 USD», «0,015 BTC».
String formatAmount(int amount, Currency currency) =>
    '${formatAmountValue(amount, currency)}\u00A0${currency.label}';

String formatAmountValue(int amount, Currency currency) {
  final digits = amount.abs().toString().padLeft(currency.decimals + 1, '0');
  final split = digits.length - currency.decimals;
  final whole = digits
      .substring(0, split)
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '\u00A0');
  var fraction = digits.substring(split);
  if (currency.isCrypto || int.parse(fraction) == 0) {
    fraction = fraction.replaceFirst(RegExp(r'0+$'), '');
  }
  final sign = amount < 0 ? '−' : '';
  return '$sign$whole${fraction.isEmpty ? '' : ',$fraction'}';
}

/// «1 234,5» → 123450; ноль допустим, null — это не сумма в данной валюте.
int? parseAmount(String input, Currency currency) {
  final text = input.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.');
  final decimals = currency.decimals;
  final match = RegExp(
    '^(\\d{1,9})(?:\\.(\\d{1,$decimals}))?\$',
  ).firstMatch(text);
  if (match == null) return null;
  return int.parse(match[1]! + (match[2] ?? '').padRight(decimals, '0'));
}

/// «1 234,5» → 123450 тыйын; null, если это не положительная сумма.
int? parseMoney(String input) {
  final amount = parseAmount(input, Currency.kgs);
  return amount == 0 ? null : amount;
}

/// Показание счётчика; null, если введено не число.
double? parseReading(String input) {
  final text = input.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.');
  if (!RegExp(r'^\d{1,9}(\.\d{1,3})?$').hasMatch(text)) return null;
  return double.parse(text);
}

String formatReading(double value) {
  final text = value.toStringAsFixed(3);
  return text.replaceFirst(RegExp(r'\.?0+$'), '').replaceAll('.', ',');
}

String formatPeriod(DateTime date) => '${_months[date.month - 1]} ${date.year}';

String formatDate(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(date.day)}.${two(date.month)}.${date.year}';
}

/// Тариф «1,64» → 16400 долей сома; null, если это не положительное число.
int? parsePrice(String input) {
  final text = input.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.');
  final match = RegExp(r'^(\d{1,6})(?:\.(\d{1,4}))?$').firstMatch(text);
  if (match == null) return null;
  final price = int.parse(match[1]! + (match[2] ?? '').padRight(4, '0'));
  return price == 0 ? null : price;
}

/// 16400 → «1,64», 172365 → «17,2365».
String formatPrice(int price) {
  final fraction = (price % Tariff.scale).toString().padLeft(4, '0');
  final text = '${price ~/ Tariff.scale},$fraction';
  return text.replaceFirst(RegExp(r',?0+$'), '', text.indexOf(','));
}

/// «1 счёт», «3 счёта», «5 счетов».
String formatCount(int count, String one, String few, String many) {
  final tens = count % 100;
  final units = count % 10;
  final word = tens >= 11 && tens <= 14
      ? many
      : switch (units) {
          1 => one,
          2 || 3 || 4 => few,
          _ => many,
        };
  return '$count $word';
}

const _shortMonths = [
  'янв', 'фев', 'мар', 'апр', 'май', 'июн', //
  'июл', 'авг', 'сен', 'окт', 'ноя', 'дек',
];

String shortMonth(int month) => _shortMonths[month - 1];
