import 'package:flutter/material.dart';

/// Фирменные цвета, одинаковые в светлой и тёмной теме.
abstract final class BrandColors {
  static const teal = Color(0xFF0F766E);
  static const tealDark = Color(0xFF115E59);
  static const amber = Color(0xFFF59E0B);

  /// Текст на [amber]: белый на нём не читается.
  static const onAmber = Color(0xFF111827);
}

/// Цвета интерфейса, которые зависят от темы: `context.colors.primary`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.primary,
    required this.onPrimary,
    required this.softPrimary,
    required this.onSoftPrimary,
    required this.background,
    required this.surface,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.due,
    required this.dueSoft,
    required this.paid,
    required this.paidSoft,
  });

  static const light = AppPalette(
    primary: BrandColors.teal,
    onPrimary: Color(0xFFFFFFFF),
    softPrimary: Color(0xFFCCFBF1),
    onSoftPrimary: BrandColors.tealDark,
    background: Color(0xFFF3F4F6),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFE5E7EB),
    textPrimary: Color(0xFF111827),
    textSecondary: Color(0xFF626973),
    // Темнее, чем в макете: мелкий текст на светлой подложке должен читаться.
    due: Color(0xFFB91C1C),
    dueSoft: Color(0xFFFEE2E2),
    paid: Color(0xFF047857),
    paidSoft: Color(0xFFD1FAE5),
  );

  static const dark = AppPalette(
    primary: Color(0xFF5EEAD4),
    onPrimary: Color(0xFF042F2B),
    softPrimary: Color(0xFF134E4A),
    onSoftPrimary: Color(0xFFCCFBF1),
    background: Color(0xFF0D1413),
    surface: Color(0xFF17211F),
    border: Color(0xFF2B3835),
    textPrimary: Color(0xFFECF3F1),
    textSecondary: Color(0xFF9DADA8),
    due: Color(0xFFFCA5A5),
    dueSoft: Color(0xFF4C1D1D),
    paid: Color(0xFF6EE7B7),
    paidSoft: Color(0xFF064E3B),
  );

  final Color primary;
  final Color onPrimary;
  final Color softPrimary;
  final Color onSoftPrimary;
  final Color background;
  final Color surface;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color due;
  final Color dueSoft;
  final Color paid;
  final Color paidSoft;

  /// Палитры только две, поэтому менять отдельные цвета не нужно.
  @override
  AppPalette copyWith() => this;

  /// Плавный переход при смене темы.
  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      primary: mix(primary, other.primary),
      onPrimary: mix(onPrimary, other.onPrimary),
      softPrimary: mix(softPrimary, other.softPrimary),
      onSoftPrimary: mix(onSoftPrimary, other.onSoftPrimary),
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      border: mix(border, other.border),
      textPrimary: mix(textPrimary, other.textPrimary),
      textSecondary: mix(textSecondary, other.textSecondary),
      due: mix(due, other.due),
      dueSoft: mix(dueSoft, other.dueSoft),
      paid: mix(paid, other.paid),
      paidSoft: mix(paidSoft, other.paidSoft),
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get colors =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}
