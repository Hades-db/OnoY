import 'package:flutter/material.dart';

abstract final class AppColors {
  static const primary = Color(0xFF0F766E);
  static const primaryDark = Color(0xFF115E59);
  static const softPrimary = Color(0xFFCCFBF1);
  static const accent = Color(0xFFF59E0B);
  static const background = Color(0xFFF3F4F6);
  static const surface = Color(0xFFFFFFFF);
  static const border = Color(0xFFE5E7EB);
  static const textPrimary = Color(0xFF111827);
  static const textSecondary = Color(0xFF6B7280);

  // Темнее, чем в макете: мелкий текст на светлой подложке должен читаться.
  static const due = Color(0xFFB91C1C);
  static const dueSoft = Color(0xFFFEE2E2);
  static const paid = Color(0xFF047857);
  static const paidSoft = Color(0xFFD1FAE5);
}
