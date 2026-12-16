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
  final double totalSemaine; // dépensé depuis lundi (semaine en cours)
  final double totalSemainePrecedente; // dépensé la semaine d'avant
  final List<Expense> recentes; // les dernières dépenses enregistrées

  const DashboardData({
    required this.mois,
    required this.budget,
    required this.totalDepenses,
    required this.topCategories,
    required this.totalSemaine,
    required this.totalSemainePrecedente,
    required this.recentes,
  });

  bool get hasBudget => budget != null;
  double get limite => budget?.montantLimite ?? 0;

  /// Reste estimé = budget mensuel - dépenses réelles (peut être négatif).
  double get restant => limite - totalDepenses;

  double get pourcentage => hasBudget ? totalDepenses / limite * 100 : 0;
  bool get depasse => hasBudget && totalDepenses > limite;
  bool get proche => hasBudget && !depasse && pourcentage >= 80;

  // ----- Budget hebdomadaire (estimation) -----
  /// La base n'a pas de plafond par semaine : on l'estime = budget mensuel / 4.
  double get plafondBase => limite / 4;

  /// Dépassement de la SEMAINE PRÉCÉDENTE (0 si elle n'a pas dépassé).
  /// Seule la semaine d'avant compte : pas de chaîne sur plusieurs semaines.
  double get reportSemaine {
    if (!hasBudget) return 0;
    final depassement = totalSemainePrecedente - plafondBase;
    return depassement > 0 ? depassement : 0;
  }

  /// Plafond de la semaine en cours = plafond de base - report (jamais < 0).
  double get limiteSemaine {
    final plafond = plafondBase - reportSemaine;
    return plafond > 0 ? plafond : 0;
  }

  double get restantSemaine => limiteSemaine - totalSemaine;

  double get pourcentageSemaine {
    if (!hasBudget) return 0;
    if (limiteSemaine <= 0) return 100; // plafond épuisé : évite la division par 0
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

  /// Lit la table `depenses` (remplie par le membre « gestion des dépenses »).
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

  /// Lundi de la semaine en cours. Recalculé à chaque appel avec la date du
  /// jour : le lundi suivant, la semaine « change » toute seule.
  static DateTime debutSemaine() {
    final now = DateTime.now();
    // weekday : lundi = 1 ... dimanche = 7
    return DateTime(now.year, now.month, now.day - (now.weekday - 1));
  }

  /// Total dépensé de la semaine en cours (du lundi au dimanche).
  /// semainesEnArriere : 0 = cette semaine, 1 = la semaine dernière.
  static Future<double> getTotalSemaine({int semainesEnArriere = 0}) async {
    final base = debutSemaine();
    final lundi = DateTime(base.year, base.month, base.day - 7 * semainesEnArriere);
    final lundiSuivant = DateTime(lundi.year, lundi.month, lundi.day + 7);

    final db = await DatabaseHelper.instance.database;
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(montant), 0) AS total FROM depenses '
          'WHERE date_depense >= ? AND date_depense < ?',
      [_fmt(lundi), _fmt(lundiSuivant)],
    );
    return (rows.first['total'] as num).toDouble();
  }

  /// Lit `depenses` + `categories` (catégories gérées par un autre membre).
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

  /// Les `limit` dernières dépenses (les plus récentes d'abord).
  /// Lit `depenses` + `categories` : rien à demander aux autres membres.
  static Future<List<Expense>> getRecentExpenses({int limit = 3}) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.rawQuery('''
      SELECT d.*, c.nom_categorie, c.icone, c.couleur
      FROM depenses d
      JOIN categories c ON c.id_categorie = d.id_categorie
      ORDER BY d.date_depense DESC, d.id_depense DESC
      LIMIT ?''', [limit]);
    return rows.map(Expense.fromMap).toList();
  }

  static Future<DashboardData> loadDashboard(String mois) async {
    return DashboardData(
      mois: mois,
      budget: await getBudget(mois),
      totalDepenses: await getTotalDepenses(mois),
      topCategories: await getTopCategories(mois),
      totalSemaine: await getTotalSemaine(),
      totalSemainePrecedente: await getTotalSemaine(semainesEnArriere: 1),
      recentes: await getRecentExpenses(limit: 3),
    );
  }
}