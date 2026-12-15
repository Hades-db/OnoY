import 'package:flutter_test/flutter_test.dart';
import 'package:onoy/core/utils/formatters.dart';

void main() {
  test('parseMoney переводит сомы в тыйыны без потери точности', () {
    expect(parseMoney('1250'), 125000);
    expect(parseMoney('1 250,5'), 125050);
    expect(parseMoney('0.29'), 29);
  });

  test('parseMoney отклоняет неверный ввод', () {
    for (final input in ['', '0', '-5', '12,345', 'abc', '1.2.3']) {
      expect(parseMoney(input), isNull, reason: input);
    }
  });

  test('formatMoney разделяет тысячи и показывает тыйыны при наличии', () {
    expect(formatMoney(123456789), '1 234 567,89 сом');
    expect(formatMoney(100005), '1 000,05 сом');
    expect(formatMoney(50000), '500 сом');
  });

  test('показания разбираются и выводятся без лишних нулей', () {
    expect(parseReading('1520,25'), 1520.25);
    expect(parseReading('-1'), isNull);
    expect(formatReading(1500), '1500');
    expect(formatReading(0), '0');
    expect(formatReading(12.5), '12,5');
  });
}
