import 'dart:ui';

import '../../../shared/models/money_account.dart';

/// Начало и конец градиента карты. Белый текст читается на обоих.
typedef BrandGradient = (Color start, Color end);

const _green = (Color(0xFF047857), Color(0xFF065F46));
const _red = (Color(0xFFDC2626), Color(0xFF991B1B));
const _blue = (Color(0xFF2563EB), Color(0xFF1E40AF));
const _navy = (Color(0xFF1D4ED8), Color(0xFF1E3A8A));
const _orange = (Color(0xFFC2410C), Color(0xFF9A3412));
const _pink = (Color(0xFFBE185D), Color(0xFF9D174D));
const _sky = (Color(0xFF0369A1), Color(0xFF075985));
const _slate = (Color(0xFF475569), Color(0xFF334155));

/// Начала названий банков и кошельков, по-русски и латиницей.
const _brands = [
  (_green, ['mbank', 'мбанк']),
  (_red, ['optima', 'оптима']),
  (_blue, ['айыл', 'aiyl', 'ayil']),
  (_navy, ['бакай', 'bakai']),
  (_orange, ['demir', 'демир', 'qiwi', 'киви']),
  (_pink, ['о!', 'o!']),
  (_sky, ['элсом', 'elsom']),
];

/// Цвета банка или кошелька, если он узнаётся по названию, которое ввёл
/// пользователь: «MBank зарплатная», «О!Деньги».
BrandGradient? brandByName(String name) {
  final text = name.trim().toLowerCase();
  for (final (colors, names) in _brands) {
    if (names.any(text.startsWith)) return colors;
  }
  return null;
}

/// Цвета карты: по банку, а если он неизвестен — по платёжной системе.
BrandGradient cardGradient(MoneyAccount account) =>
    brandByName(account.name) ??
    switch (account.network) {
      CardNetwork.visa => _green,
      CardNetwork.mastercard => _red,
      CardNetwork.elcart => _blue,
      CardNetwork.other || null => _slate,
    };
