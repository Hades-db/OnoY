import 'dart:convert';

/// Содержимое QR-кода с квитанции.
///
/// Платёжные QR обычно построены по схеме EMVCo: «номер поля, длина, значение»
/// подряд, иногда внутри ссылки после «#». Если код устроен иначе, доступен
/// только исходный текст [raw].
class PaymentQr {
  const PaymentQr({required this.raw, this.fields = const []});

  final String raw;

  /// Поля верхнего уровня в порядке следования; пусто, если схема другая.
  final List<QrField> fields;

  bool get isPayment => fields.isNotEmpty;

  String? get merchant => _value('59');

  String? get amountText => _value('54');

  /// 417 — сом; если валюта не указана, тоже считаем сомами.
  bool get isSom => (_value('53') ?? '417') == '417';

  /// Возможные суммы в тыйынах.
  ///
  /// Дробное число — однозначно сомы. Целое может оказаться и сомами (так в
  /// EMVCo), и тыйынами, поэтому вариантов два, и выбрать должен человек.
  List<int> get amountCandidates {
    final match = RegExp(
      r'^(\d{1,9})(?:\.(\d{0,2}))?$',
    ).firstMatch(amountText ?? '');
    if (match == null || !isSom) return const [];
    final whole = int.parse(match[1]!);
    final fraction = match[2];
    final inSoms = whole * 100 + int.parse((fraction ?? '').padRight(2, '0'));
    if (inSoms == 0) return const [];
    return fraction == null ? [whole, inSoms] : [inSoms];
  }

  String? _value(String id) {
    for (final field in fields) {
      if (field.id == id && field.value.isNotEmpty) return field.value;
    }
    return null;
  }

  factory PaymentQr.parse(String raw) {
    for (final candidate in _candidates(raw.trim())) {
      final fields = _parseFields(candidate);
      if (fields != null && fields.first.id == '00') {
        return PaymentQr(raw: raw, fields: fields);
      }
    }
    return PaymentQr(raw: raw);
  }

  /// Сам текст и, если это ссылка, всё, что в ней могло быть спрятано.
  static Iterable<String> _candidates(String text) sync* {
    yield text;
    final hash = text.indexOf('#');
    if (hash >= 0) yield _decode(text.substring(hash + 1));
    final query = text.indexOf('?');
    if (query < 0) return;
    for (final pair in text.substring(query + 1).split(RegExp('[&#]'))) {
      yield _decode(pair.substring(pair.indexOf('=') + 1));
    }
  }

  static String _decode(String text) {
    try {
      return Uri.decodeComponent(text);
    } on ArgumentError {
      return text;
    }
  }

  static List<QrField>? _parseFields(String text) =>
      _split(text.length, text.substring) ?? _splitBytes(text);

  /// Некоторые программы считают длину кириллицы в байтах, а не в символах.
  static List<QrField>? _splitBytes(String text) {
    final bytes = utf8.encode(text);
    if (bytes.length == text.length) return null;
    try {
      return _split(
        bytes.length,
        (start, end) => utf8.decode(bytes.sublist(start, end)),
      );
    } on FormatException {
      return null;
    }
  }

  /// null, если поля не укладываются в текст точно до конца.
  static List<QrField>? _split(
    int length,
    String Function(int start, int end) slice,
  ) {
    final fields = <QrField>[];
    var position = 0;
    while (position < length) {
      if (position + 4 > length) return null;
      final header = slice(position, position + 4);
      if (!RegExp(r'^\d{4}$').hasMatch(header)) return null;
      final start = position + 4;
      final end = start + int.parse(header.substring(2));
      if (end > length) return null;
      fields.add(QrField(header.substring(0, 2), slice(start, end)));
      position = end;
    }
    return fields.isEmpty ? null : fields;
  }
}

class QrField {
  const QrField(this.id, this.value);

  final String id;
  final String value;

  /// Вложенные поля: ими бывают реквизиты получателя и данные счёта.
  List<QrField> get children {
    final number = int.parse(id);
    final isTemplate =
        (number >= 26 && number <= 51) || number == 62 || number >= 80;
    return isTemplate ? PaymentQr._parseFields(value) ?? const [] : const [];
  }
}
