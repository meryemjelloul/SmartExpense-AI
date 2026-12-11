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

/// Tout ce dont l'écran Dashboard a besoin, déjà calculé.
class DashboardData {
  final String mois;
  final Budget? budget;
  final double totalDepenses;
  final List<CategoryTotal> topCategories;
  final List<Expense> recentes;

  const DashboardData({
    required this.mois,
    required this.budget,
    required this.totalDepenses,
    required this.topCategories,
    required this.recentes,
  });

  bool get hasBudget => budget != null;
  double get limite => budget?.montantLimite ?? 0;

  /// Reste estimé = budget mensuel - dépenses réelles (peut être négatif).
  double get restant => limite - totalDepenses;

  double get pourcentage => hasBudget ? totalDepenses / limite * 100 : 0;
  bool get depasse => hasBudget && totalDepenses > limite;
  bool get proche => hasBudget && !depasse && pourcentage >= 80;

  String? get alerte {
    if (depasse) return 'Budget dépassé de ${formatMad(-restant)} !';
    if (proche) {
      return 'Vous avez utilisé ${pourcentage.toStringAsFixed(0)}% de votre '
          'budget. Pensez à ralentir vos dépenses.';
    }
    return null;
  }
}

/// Requêtes SQL du membre « Dashboard et budget ».
class BudgetService {
  BudgetService._();

  /// DateTime -> "2026-12" (même format que la colonne budgets.mois).
  static String monthKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';

  static String _fmt(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// ["2026-12-01", "2027-01-01"] : début inclus, fin exclue.
  static List<String> _bounds(String mois) {
    final p = mois.split('-');
    final y = int.parse(p[0]);
    final m = int.parse(p[1]);
    return [_fmt(DateTime(y, m, 1)), _fmt(DateTime(y, m + 1, 1))];
  }

  static Future<Budget?> getBudget(String mois) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('budgets', where: 'mois = ?', whereArgs: [mois]);
    return rows.isEmpty ? null : Budget.fromMap(rows.first);
  }

  /// Crée le budget du mois, ou le MODIFIE s'il existe déjà (UNIQUE sur mois).
  static Future<void> saveBudget(String mois, double montant) async {
    if (montant <= 0) {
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

  static Future<double> getTotalDepenses(String mois) async {
    final db = await DatabaseHelper.instance.database;
    final b = _bounds(mois);
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(montant), 0) AS total FROM depenses '
          'WHERE date_depense >= ? AND date_depense < ?',
      b,
    );
    return (rows.first['total'] as num).toDouble();
  }

  static Future<List<CategoryTotal>> getTopCategories(String mois,
      {int limit = 4}) async {
    final db = await DatabaseHelper.instance.database;
    final b = _bounds(mois);
    final rows = await db.rawQuery('''
      SELECT c.nom_categorie, c.icone, c.couleur, SUM(d.montant) AS total
      FROM depenses d
      JOIN categories c ON c.id_categorie = d.id_categorie
      WHERE d.date_depense >= ? AND d.date_depense < ?
      GROUP BY c.id_categorie, c.nom_categorie
      ORDER BY total DESC
      LIMIT ?''', [...b, limit]);
    return rows.map(CategoryTotal.fromMap).toList();
  }

  static Future<List<Expense>> getRecentExpenses(String mois,
      {int limit = 5}) async {
    final db = await DatabaseHelper.instance.database;
    final b = _bounds(mois);
    final rows = await db.rawQuery('''
      SELECT d.*, c.nom_categorie, c.icone, c.couleur
      FROM depenses d
      JOIN categories c ON c.id_categorie = d.id_categorie
      WHERE d.date_depense >= ? AND d.date_depense < ?
      ORDER BY d.date_depense DESC, d.id_depense DESC
      LIMIT ?''', [...b, limit]);
    return rows.map(Expense.fromMap).toList();
  }

  static Future<DashboardData> loadDashboard(String mois) async {
    return DashboardData(
      mois: mois,
      budget: await getBudget(mois),
      totalDepenses: await getTotalDepenses(mois),
      topCategories: await getTopCategories(mois),
      recentes: await getRecentExpenses(mois),
    );
  }
}