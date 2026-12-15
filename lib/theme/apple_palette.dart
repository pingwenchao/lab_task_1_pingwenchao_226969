import 'package:flutter/material.dart';

/// Centralized Apple HIG color palette supporting Light and OLED Dark modes.
class ApplePalette {
  final bool isDark;

  const ApplePalette(this.isDark);

  Color get groupedBackground =>
      isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7);
  Color get cardSurface =>
      isDark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);
  Color get secondarySurface =>
      isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7);
  Color get separator =>
      isDark ? const Color(0xFF38383A) : const Color(0xFFE5E5EA);
  Color get primaryText =>
      isDark ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
  Color get secondaryText =>
      isDark ? const Color(0xFF8E8E93) : const Color(0xFF6C6C70);
  Color get accentBlue =>
      isDark ? const Color(0xFF0A84FF) : const Color(0xFF007AFF);
  Color get systemGreen =>
      isDark ? const Color(0xFF30D158) : const Color(0xFF34C759);
  Color get systemOrange =>
      isDark ? const Color(0xFFFF9F0A) : const Color(0xFFFF9500);
  Color get systemRed =>
      isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
  Color get systemPurple =>
      isDark ? const Color(0xFFBF5AF2) : const Color(0xFFAF52DE);
}
