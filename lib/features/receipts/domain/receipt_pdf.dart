import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/utils/formatters.dart';
import '../../../shared/models/bill.dart';

/// «OnoY Электричество 2026-12 №15.pdf»
String receiptFileName(Bill bill) {
  final month = bill.period.month.toString().padLeft(2, '0');
  return 'OnoY ${bill.type.label} ${bill.period.year}-$month №${bill.id}.pdf';
}

/// Квитанция об оплаченном начислении. Шрифты передаются снаружи: встроенные
/// в PDF не содержат кириллицы.
Future<Uint8List> buildReceiptPdf(
  Bill bill, {
  required ByteData regularFont,
  required ByteData boldFont,
}) {
  const primary = PdfColor.fromInt(0xFF0F766E);
  const muted = PdfColor.fromInt(0xFF6B7280);
  const line = PdfColor.fromInt(0xFFE5E7EB);

  pw.Widget row(String label, String value) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 7),
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: line)),
        ),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(
              width: 110,
              child: pw.Text(label, style: const pw.TextStyle(color: muted)),
            ),
            pw.Expanded(child: pw.Text(value)),
          ],
        ),
      );

  final document = pw.Document(
    title: 'Квитанция OnoY №${bill.id}',
    creator: 'OnoY',
    theme: pw.ThemeData.withFont(
      base: pw.Font.ttf(regularFont),
      bold: pw.Font.ttf(boldFont),
    ).copyWith(defaultTextStyle: const pw.TextStyle(fontSize: 11)),
  );

  document.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(32),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'OnoY',
                style: const pw.TextStyle(
                  color: primary,
                  fontSize: 22,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text('№${bill.id}', style: const pw.TextStyle(color: muted)),
            ],
          ),
          pw.SizedBox(height: 18),
          pw.Text(
            'Квитанция об оплате',
            style: const pw.TextStyle(
                fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            formatMoney(bill.amount),
            style: const pw.TextStyle(
              color: primary,
              fontSize: 26,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 14),
          row('Услуга', bill.type.label),
          row('Поставщик', bill.provider),
          row('Лицевой счёт', bill.accountNumber),
          row('Период', formatPeriod(bill.period)),
          row('Объект', bill.propertyName),
          if (bill.propertyAddress.isNotEmpty)
            row('Адрес', bill.propertyAddress),
          row('Дата оплаты', formatDate(bill.paidAt!)),
          pw.Spacer(),
          pw.Text(
            'Составлено в приложении OnoY по отметке пользователя. '
            'Не заменяет чек банка или поставщика услуги.',
            style: const pw.TextStyle(color: muted, fontSize: 9),
          ),
        ],
      ),
    ),
  );
  return document.save();
}
