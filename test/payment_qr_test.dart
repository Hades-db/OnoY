import 'package:flutter_test/flutter_test.dart';
import 'package:onoy/features/qr_scanner/domain/payment_qr.dart';

String _field(String id, String value) =>
    '$id${value.length.toString().padLeft(2, '0')}$value';

// Все данные выдуманы.
String _code({String amount = '', String name = 'TEST SERVICE'}) => [
      _field('00', '01'),
      _field('01', '12'),
      _field('32', _field('00', 'example.kg') + _field('10', '000111222')),
      _field('53', '417'),
      if (amount.isNotEmpty) _field('54', amount),
      _field('59', name),
      _field('63', 'ABCD'),
    ].join();

void main() {
  test('разбирает поля, получателя и вложенные реквизиты', () {
    final qr = PaymentQr.parse(_code(amount: '1250.50'));
    expect(qr.isPayment, isTrue);
    expect(qr.merchant, 'TEST SERVICE');
    expect(qr.amountCandidates, [125050]);
    final account = qr.fields.firstWhere((field) => field.id == '32');
    expect(account.children.map((f) => f.value), ['example.kg', '000111222']);
  });

  test('целая сумма даёт два варианта: тыйыны и сомы', () {
    expect(PaymentQr.parse(_code(amount: '125050')).amountCandidates, [
      125050,
      12505000,
    ]);
  });

  test('нет суммы, ноль или другая валюта — вариантов нет', () {
    expect(PaymentQr.parse(_code()).amountCandidates, isEmpty);
    expect(PaymentQr.parse(_code(amount: '0')).amountCandidates, isEmpty);
    final usd = _code(amount: '10.00').replaceFirst('5303417', '5303840');
    expect(PaymentQr.parse(usd).amountCandidates, isEmpty);
  });

  test('находит данные внутри ссылки', () {
    final code = _code(amount: '99.90');
    for (final link in [
      'https://bank.example/qr#$code',
      'https://bank.example/qr#${Uri.encodeComponent(code)}',
      'https://bank.example/pay?x=1&data=${Uri.encodeComponent(code)}',
    ]) {
      final qr = PaymentQr.parse(link);
      expect(qr.amountCandidates, [9990], reason: link);
      expect(qr.raw, link);
    }
  });

  test('понимает длину кириллицы и в символах, и в байтах', () {
    expect(PaymentQr.parse(_code(name: 'Тазалык')).merchant, 'Тазалык');
    final inBytes = _code().replaceFirst('5912TEST SERVICE', '5914Тазалык');
    expect(PaymentQr.parse(inBytes).merchant, 'Тазалык');
  });

  test('обычный текст, ссылка и битый код не принимаются за платёж', () {
    final code = _code(amount: '1250.50');
    for (final raw in [
      '',
      'Привет',
      'https://example.com/#top',
      '1234567890',
      'https://example.com/?q=%E0%A4%A',
      code.substring(0, code.length - 1),
    ]) {
      expect(PaymentQr.parse(raw).isPayment, isFalse, reason: raw);
    }
  });
}
