import '../../shared/models/currency.dart';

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
