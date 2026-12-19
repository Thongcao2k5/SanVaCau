import 'package:flutter/material.dart';

class AppColors {
  const AppColors._();

  static const Color primary = Color(0xFFC81E2B);
  static const Color primaryDark = Color(0xFF991B1B);
  static const Color primarySoft = Color(0xFFFDF2F2);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF181B22);
  static const Color background = Color(0xFFF7F7F8);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF1F4F8);
  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color border = Color(0xFFE2E8F0);
  static const Color borderMuted = Color(0xFFE7E9EE);
  static const Color success = Color(0xFF16A34A);
  static const Color successSoft = Color(0xFFF0FDF4);
  static const Color booked = Color(0xFF94A3B8);
  static const Color bookedSoft = Color(0xFFF1F5F9);
  static const Color warning = Color(0xFFEA580C);
  static const Color warningSoft = Color(0xFFFFF7ED);
  static const Color info = Color(0xFF2563EB);
  static const Color infoSoft = Color(0xFFEFF6FF);

  static const List<BoxShadow> cardShadow = [
    BoxShadow(color: Color(0x0A0F172A), blurRadius: 14, offset: Offset(0, 4)),
  ];
}
