import 'package:flutter/material.dart';

/// Charte graphique SmartExpense AI (identique pour les 4 membres).
class AppColors {
  AppColors._();

  // Couleurs principales
  static const Color navy = Color(0xFF061B49);
  static const Color headerEnd = Color(0xFF0B3570);
  static const Color emerald = Color(0xFF00CFA5);
  static const Color cyan = Color(0xFF08B9D5);
  static const Color electricBlue = Color(0xFF2878F0);
  static const Color white = Color(0xFFFFFFFF);

  // Couleurs complémentaires
  static const Color background = Color(0xFFF5F7FB);
  static const Color textPrimary = Color(0xFF172B4D);
  static const Color textSecondary = Color(0xFF718096);
  static const Color border = Color(0xFFE5EAF2);
  static const Color expense = Color(0xFFF45B69);
  static const Color warning = Color(0xFFF5A623);
  static const Color success = Color(0xFF16A675);

  // Dégradés
  static const LinearGradient mainGradient = LinearGradient(
    colors: [navy, emerald],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );
  static const LinearGradient aiGradient = LinearGradient(
    colors: [electricBlue, cyan],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );
  static const LinearGradient financeGradient = LinearGradient(
    colors: [Color(0xFF00A982), Color(0xFF00E0A8)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  /// Convertit "#2878F0" (stocké dans la table categories) en Color.
  static Color fromHex(String? hex, {Color fallback = textSecondary}) {
    if (hex == null || hex.isEmpty) return fallback;
    final clean = hex.replaceAll('#', '');
    final value = int.tryParse('FF$clean', radix: 16);
    return value == null ? fallback : Color(value);
  }
}
