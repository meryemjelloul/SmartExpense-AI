/// 1500 -> "1 500 MAD" ; 25.5 -> "25,50 MAD" (décimales seulement si nécessaire).
String formatMad(double v) {
  final negative = v < 0;
  final abs = v.abs();
  final hasDecimals = abs.truncateToDouble() != abs;
  final parts = abs.toStringAsFixed(hasDecimals ? 2 : 0).split('.');
  final entier = parts[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]} ',
  );
  final dec = parts.length > 1 ? ',${parts[1]}' : '';
  return '${negative ? '-' : ''}$entier$dec MAD';
}

/// "2026-12-09" -> "09/12/2026"
String formatDate(String iso) {
  final p = iso.split('-');
  if (p.length != 3) return iso;
  return '${p[2]}/${p[1]}/${p[0]}';
}

const List<String> _moisFr = [
  'Janvier',
  'Février',
  'Mars',
  'Avril',
  'Mai',
  'Juin',
  'Juillet',
  'Août',
  'Septembre',
  'Octobre',
  'Novembre',
  'Décembre',
];

/// "2026-12" -> "Décembre 2026"
String monthLabel(String mois) {
  final p = mois.split('-');
  if (p.length != 2) return mois;
  final m = int.tryParse(p[1]) ?? 1;
  return '${_moisFr[(m - 1).clamp(0, 11)]} ${p[0]}';
}

/// DateTime -> "14/12" (jour/mois, pour afficher une semaine)
String formatDayMonth(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
