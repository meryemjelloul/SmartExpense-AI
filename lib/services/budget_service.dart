import '../database/database_helper.dart';
import '../models/budget.dart';
import '../models/expense.dart';
import '../utils/format.dart';

/// Total dépensé pour une catégorie (pour « Catégories principales »).
class CategoryTotal {
  final String nom;
  final String? icone;
  final String? couleur;
  final double total;

  const CategoryTotal({
    required this.nom,
    this.icone,
    this.couleur,
    required this.total,
  });

  factory CategoryTotal.fromMap(Map<String, Object?> m) => CategoryTotal(
    nom: m['nom_categorie'] as String,
    icone: m['icone'] as String?,
    couleur: m['couleur'] as String?,
    total: (m['total'] as num).toDouble(),
  );
}

/// Données nécessaires au Dashboard (budget + top catégories + transactions récentes).
class DashboardData {
  final String mois;
  final Budget? budget;
  final double totalDepenses;
  final List<CategoryTotal> topCategories;
  final List<Expense> recentes;
  final double totalSemaine;
  final double totalSemainePrecedente;

  const DashboardData({
    required this.mois,
    required this.budget,
    required this.totalDepenses,
    required this.topCategories,
    this.recentes = const [],
    required this.totalSemaine,
    required this.totalSemainePrecedente,
  });

  bool get hasBudget => budget != null;
  double get limite => budget?.montantLimite ?? 0;

  double get restant => limite - totalDepenses;

  double get pourcentage =>
      hasBudget && limite > 0 ? totalDepenses / limite * 100 : 0;

  bool get depasse => hasBudget && totalDepenses > limite;
  bool get proche => hasBudget && !depasse && pourcentage >= 80;

  // ----- Budget hebdomadaire estimé -----
  double get plafondBase => limite / 4;

  double get reportSemaine {
    if (!hasBudget) return 0;
    final depassement = totalSemainePrecedente - plafondBase;
    return depassement > 0 ? depassement : 0;
  }

  double get limiteSemaine {
    final plafond = plafondBase - reportSemaine;
    return plafond > 0 ? plafond : 0;
  }

  double get restantSemaine => limiteSemaine - totalSemaine;

  double get pourcentageSemaine {
    if (!hasBudget) return 0;
    if (limiteSemaine <= 0) return 100;
    return totalSemaine / limiteSemaine * 100;
  }

  bool get depasseSemaine => hasBudget && totalSemaine > limiteSemaine;

  String? get alerte {
    if (depasse) return 'Budget dépassé de ${formatMad(-restant)} !';
    if (proche) {
      return 'Vous avez utilisé ${pourcentage.toStringAsFixed(0)}% de votre '
          'budget. Pensez à ralentir vos dépenses.';
    }
    return null;
  }
}

/// Requêtes SQL partagées du Dashboard et du budget.
class BudgetService {
  BudgetService._();

  /// DateTime -> "2026-12".
  static String monthKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';

  static String formatIsoDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime parseMonth(String mois) {
    final p = mois.split('-');
    return DateTime(int.parse(p[0]), int.parse(p[1]), 1);
  }

  static String shiftMonth(String mois, int deltaMonths) {
    final base = parseMonth(mois);
    final shifted = DateTime(base.year, base.month + deltaMonths, 1);
    return monthKey(shifted);
  }

  /// ["2026-12-01", "2027-01-01"] : début inclus, fin exclue.
  static List<String> monthBounds(String mois) {
    final start = parseMonth(mois);
    final end = DateTime(start.year, start.month + 1, 1);
    return [formatIsoDate(start), formatIsoDate(end)];
  }

  static Future<Budget?> getBudget(String mois) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query(
      'budgets',
      where: 'mois = ?',
      whereArgs: [mois],
    );
    return rows.isEmpty ? null : Budget.fromMap(rows.first);
  }

  static Future<List<Budget>> getAllBudgets() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('budgets', orderBy: 'mois DESC');
    return rows.map(Budget.fromMap).toList();
  }

  static Future<int> deleteBudget(String mois) async {
    final db = await DatabaseHelper.instance.database;
    final count = await db.delete(
      'budgets',
      where: 'mois = ?',
      whereArgs: [mois],
    );
    if (count > 0) {
      DatabaseHelper.notifyChange();
    }
    return count;
  }

  static Future<void> saveBudget(String mois, double montant) async {
    if (!montant.isFinite || montant <= 0) {
      throw ArgumentError('Le budget doit être strictement positif.');
    }

    final db = await DatabaseHelper.instance.database;
    final updated = await db.update(
      'budgets',
      {'montant_limite': montant},
      where: 'mois = ?',
      whereArgs: [mois],
    );

    if (updated == 0) {
      await db.insert('budgets', {'mois': mois, 'montant_limite': montant});
    }

    DatabaseHelper.notifyChange();
  }

  /// Total des dépenses entre [startBound] (inclus) et [endBound] (exclu).
  static Future<double> getTotalBetween(
    String startBound,
    String endBound,
  ) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(montant), 0) AS total FROM depenses '
      'WHERE date_depense >= ? AND date_depense < ?',
      [startBound, endBound],
    );
    return (rows.first['total'] as num).toDouble();
  }

  /// Total des dépenses d'un mois donné (source unique de calcul).
  static Future<double> getTotalDepenses(String mois) {
    final b = monthBounds(mois);
    return getTotalBetween(b[0], b[1]);
  }

  static DateTime debutSemaine() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day - (now.weekday - 1));
  }

  static Future<double> getTotalSemaine({int semainesEnArriere = 0}) async {
    final base = debutSemaine();
    final lundi = DateTime(
      base.year,
      base.month,
      base.day - 7 * semainesEnArriere,
    );
    final lundiSuivant = DateTime(lundi.year, lundi.month, lundi.day + 7);
    return getTotalBetween(formatIsoDate(lundi), formatIsoDate(lundiSuivant));
  }

  static Future<List<Expense>> getRecentExpenses({int limit = 3}) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.rawQuery(
      '''
      SELECT d.*, c.nom_categorie, c.icone, c.couleur
      FROM depenses d
      JOIN categories c ON c.id_categorie = d.id_categorie
      ORDER BY d.date_depense DESC, d.id_depense DESC
      LIMIT ?
      ''',
      [limit],
    );
    return rows.map(Expense.fromMap).toList();
  }

  static Future<List<CategoryTotal>> getTopCategories(
    String mois, {
    int limit = 4,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final b = monthBounds(mois);
    final rows = await db.rawQuery(
      '''
      SELECT c.nom_categorie, c.icone, c.couleur, SUM(d.montant) AS total
      FROM depenses d
      JOIN categories c ON c.id_categorie = d.id_categorie
      WHERE d.date_depense >= ? AND d.date_depense < ?
      GROUP BY c.id_categorie, c.nom_categorie
      ORDER BY total DESC
      LIMIT ?
      ''',
      [...b, limit],
    );
    return rows.map(CategoryTotal.fromMap).toList();
  }

  static Future<DashboardData> loadDashboard(String mois) async {
    return DashboardData(
      mois: mois,
      budget: await getBudget(mois),
      totalDepenses: await getTotalDepenses(mois),
      topCategories: await getTopCategories(mois),
      recentes: await getRecentExpenses(limit: 3),
      totalSemaine: await getTotalSemaine(),
      totalSemainePrecedente: await getTotalSemaine(semainesEnArriere: 1),
    );
  }
}