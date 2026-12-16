import 'package:flutter/material.dart';

import '../../../utils/app_colors.dart';

const _months = [
  'janv.', 'fÃ©vr.', 'mars', 'avr.', 'mai', 'juin',
  'juil.', 'aoÃ»t', 'sept.', 'oct.', 'nov.', 'dÃ©c.',
];

/// 09 dÃ©c. 2026
String formatLongDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')} ${_months[d.month - 1]} ${d.year}';

/// 09/12
String formatShortDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

/// 1 500 MAD â€” dÃ©cimales seulement si nÃ©cessaire.
String formatMad(double value) {
  final hasDecimals = value % 1 != 0;
  final parts = value.toStringAsFixed(hasDecimals ? 2 : 0).split('.');
  final digits = parts[0];
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(' ');
    buffer.write(digits[i]);
  }
  return parts.length > 1 ? '$buffer,${parts[1]} MAD' : '$buffer MAD';
}

/// Nom d'icÃ´ne stockÃ© dans la table categories â†’ IconData Flutter.
IconData categoryIcon(String? name) {
  switch (name) {
    case 'directions_bus':
      return Icons.directions_bus_rounded;
    case 'restaurant':
      return Icons.restaurant_rounded;
    case 'school':
      return Icons.school_rounded;
    case 'home':
      return Icons.home_rounded;
    case 'medical_services':
      return Icons.medical_services_rounded;
    case 'sports_esports':
      return Icons.sports_esports_rounded;
    default:
      return Icons.category_rounded;
  }
}

/// Couleur "#RRGGBB" stockÃ©e dans la table categories â†’ Color.
Color categoryColor(String? hex) {
  if (hex == null) return AppColors.textSecondary;
  final clean = hex.replaceFirst('#', '');
  final value = int.tryParse(clean.length == 6 ? 'FF$clean' : clean, radix: 16);
  return value == null ? AppColors.textSecondary : Color(value);
}

