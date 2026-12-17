
import '../database/database_helper.dart';
import '../models/budget.dart';
import '../models/expense.dart';
import '../utils/format.dart';

// Total dépensé pour une catégorie.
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

  factory CategoryTotal.fromMap(Map<String, Object?> m) =>
      CategoryTotal(
        nom: m['nom_categorie'] as String,
        icone: m['icone'] as String?,
        couleur: m['couleur'] as String?,
        total: (m['total'] as num).toDouble(),
      );
}

// Données nécessaires au Dashboard.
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
    required this.recentes,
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

  // Budget hebdomadaire estimé.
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

  bool get depasseSemaine =>
      hasBudget && totalSemaine > limiteSemaine;

  String? get alerte {
    if (depasse) {
      return 'Budget dépassé de ${formatMad(-restant)} !';
    }

    if (proche) {
      return 'Vous avez utilisé ${pourcentage.toStringAsFixed(0)}% de votre '
          'budget. Pensez à ralentir vos dépenses.';
    }

    return null;
  }
}

// Requêtes SQL du Dashboard et du budget.
class BudgetService {
  BudgetService._();

  // DateTime -> "2026-12".
  static String monthKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';

  static String _fmt(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  // Début inclus, fin exclue.
  static List<String> _bounds(String mois) {
    final p = mois.split('-');
    final y = int.parse(p[0]);
    final m = int.parse(p[1]);

    return [
      _fmt(DateTime(y, m, 1)),
      _fmt(DateTime(y, m + 1, 1)),
    ];
  }

  // Récupérer le budget d'un mois.
  static Future<Budget?> getBudget(String mois) async {
    final db = await DatabaseHelper.instance.database;

    final rows = await db.query(
      'budgets',
      where: 'mois = ?',
      whereArgs: [mois],
    );

    return rows.isEmpty ? null : Budget.fromMap(rows.first);
  }

  // Récupérer TOUS les budgets.
  static Future<List<Budget>> getAllBudgets() async {
    final db = await DatabaseHelper.instance.database;

    final rows = await db.query(
      'budgets',
      orderBy: 'mois DESC',
    );

    return rows.map((row) => Budget.fromMap(row)).toList();
  }

  // Supprimer un budget.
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

  // Ajouter ou modifier un budget.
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
      await db.insert(
        'budgets',
        {
          'mois': mois,
          'montant_limite': montant,
        },
      );
    }

    DatabaseHelper.notifyChange();
  }

  // Total des dépenses d'un mois.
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

  // Lundi de la semaine actuelle.
  static DateTime debutSemaine() {
    final now = DateTime.now();

    return DateTime(
      now.year,
      now.month,
      now.day - (now.weekday - 1),
    );
  }

  // Total dépensé pendant une semaine.
  static Future<double> getTotalSemaine({
    int semainesEnArriere = 0,
  }) async {
    final base = debutSemaine();

    final lundi = DateTime(
      base.year,
      base.month,
      base.day - 7 * semainesEnArriere,
    );

    final lundiSuivant = DateTime(
      lundi.year,
      lundi.month,
      lundi.day + 7,
    );

    final db = await DatabaseHelper.instance.database;

    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(montant), 0) AS total FROM depenses '
          'WHERE date_depense >= ? AND date_depense < ?',
      [
        _fmt(lundi),
        _fmt(lundiSuivant),
      ],
    );

    return (rows.first['total'] as num).toDouble();
  }

  // Récupérer les dernières dépenses.
  static Future<List<Expense>> getRecentExpenses({
    int limit = 3,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final rows = await db.rawQuery('''
      SELECT d.*, c.nom_categorie, c.icone, c.couleur
      FROM depenses d
      JOIN categories c ON c.id_categorie = d.id_categorie
      ORDER BY d.date_depense DESC, d.id_depense DESC
      LIMIT ?
    ''', [limit]);

    return rows.map((row) => Expense.fromMap(row)).toList();
  }

  // Récupérer les catégories principales d'un mois.
  static Future<List<CategoryTotal>> getTopCategories(
      String mois, {
        int limit = 4,
      }) async {
    final db = await DatabaseHelper.instance.database;
    final b = _bounds(mois);

    final rows = await db.rawQuery('''
      SELECT
        c.nom_categorie,
        c.icone,
        c.couleur,
        SUM(d.montant) AS total
      FROM depenses d
      JOIN categories c ON c.id_categorie = d.id_categorie
      WHERE d.date_depense >= ? AND d.date_depense < ?
      GROUP BY c.id_categorie, c.nom_categorie
      ORDER BY total DESC
      LIMIT ?
    ''', [...b, limit]);

    return rows.map((row) => CategoryTotal.fromMap(row)).toList();
  }

  // Charger toutes les données du Dashboard.
  static Future<DashboardData> loadDashboard(String mois) async {
    return DashboardData(
      mois: mois,
      budget: await getBudget(mois),
      totalDepenses: await getTotalDepenses(mois),
      topCategories: await getTopCategories(mois),
      recentes: await getRecentExpenses(limit: 3),
      totalSemaine: await getTotalSemaine(),
      totalSemainePrecedente:
      await getTotalSemaine(semainesEnArriere: 1),
    );
  }
}
