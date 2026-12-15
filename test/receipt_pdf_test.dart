import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:onoy/features/receipts/domain/receipt_pdf.dart';
import 'package:onoy/shared/models/bill.dart';
import 'package:onoy/shared/models/utility_account.dart';

// Все данные выдуманы.
Bill _bill({String provider = 'Поставщик', String address = ''}) => Bill(
      id: 15,
      accountId: 1,
      propertyId: 1,
      propertyName: 'Квартира',
      propertyAddress: address,
      type: UtilityType.electricity,
      provider: provider,
      accountNumber: '12345678',
      amount: 125050,
      period: DateTime(2026, 12),
      paidAt: DateTime(2026, 12, 15),
    );

void main() {
  ByteData font(String name) => ByteData.sublistView(
        File('assets/fonts/$name.ttf').readAsBytesSync(),
      );

  Future<Uint8List> build(Bill bill) => buildReceiptPdf(
        bill,
        regularFont: font('Roboto-Regular'),
        boldFont: font('Roboto-Bold'),
      );

  test('имя файла понятное и без запрещённых символов', () {
    final name = receiptFileName(_bill());
    expect(name, 'OnoY Электричество 2026-12 №15.pdf');
    expect(name, isNot(matches(RegExp(r'[\\/:*?"<>|]'))));
  });

  test('квитанция помещается на одну страницу даже с длинными данными',
      () async {
    final long = 'Очень длинное название ' * 8;
    for (final bill in [
      _bill(provider: 'Өнөр Үмүт Таң', address: 'ул. Примерная, 1'),
      _bill(provider: long, address: long),
    ]) {
      final pdf = await build(bill);
      expect(ascii.decode(pdf.sublist(0, 5)), '%PDF-');
      final text = latin1.decode(pdf);
      expect(RegExp(r'/Type\s*/Page\b').allMatches(text), hasLength(1));
    }
    // Для ручного просмотра: ONOY_PDF=путь flutter test …
    final path = Platform.environment['ONOY_PDF'];
    if (path != null) {
      await File(path).writeAsBytes(
        await build(
          _bill(provider: 'Өнөр Үмүт Таң', address: 'ул. Примерная, 1'),
        ),
      );
    }
  });
}
