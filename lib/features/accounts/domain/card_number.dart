import '../../../shared/models/money_account.dart';

/// Платёжная система по первым цифрам номера; null, если определить нельзя.
CardNetwork? detectNetwork(String digits) {
  if (digits.startsWith('4')) return CardNetwork.visa;
  if (digits.startsWith('9417')) return CardNetwork.elcart;
  if (digits.length < 4) return null;
  final prefix = int.parse(digits.substring(0, 4));
  if ((prefix >= 5100 && prefix <= 5599) ||
      (prefix >= 2221 && prefix <= 2720)) {
    return CardNetwork.mastercard;
  }
  return null;
}

/// Текст ошибки или null, если номер подходит. Пустой номер допустим.
String? validateCardNumber(String digits) {
  if (digits.isEmpty) return null;
  if (digits.length != 16) return 'В номере карты должно быть 16 цифр';
  final network = detectNetwork(digits);
  // Контрольную сумму проверяем только там, где она точно применяется.
  final hasChecksum =
      network == CardNetwork.visa || network == CardNetwork.mastercard;
  if (hasChecksum && !_passesLuhn(digits)) {
    return 'Проверьте номер: в нём есть ошибка';
  }
  return null;
}

bool _passesLuhn(String digits) {
  var sum = 0;
  for (var i = 0; i < digits.length; i++) {
    var digit = int.parse(digits[digits.length - 1 - i]);
    if (i.isOdd) {
      digit *= 2;
      if (digit > 9) digit -= 9;
    }
    sum += digit;
  }
  return sum % 10 == 0;
}

/// «4111111111111111» → «4111 1111 1111 1111».
String groupCardNumber(String digits) => digits.replaceAllMapped(
      RegExp(r'.{4}(?!$)'),
      (match) => '${match.group(0)} ',
    );
