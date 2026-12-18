import '../database/database_helper.dart';
import 'budget_service.dart';

/// Statistiques agrégées pour une catégorie donnée.
class CategoryStat {
  final int idCategorie;
  final String nomCategorie;
  final String? icone;
  final String? couleur;
  final double total;
  final int count;
  final double percentage;

  const CategoryStat({
    required this.idCategorie,
    required this.nomCategorie,
    this.icone,
    this.couleur,
    required this.total,
    required this.count,
    required this.percentage,
  });
}

/// Point mensuel pour l'évolution sur 6 mois (dépenses réelles vs budget).
class MonthlyTrendPoint {
  final String mois;
  final double totalDepenses;
  final double? budgetLimite;

  const MonthlyTrendPoint({
    required this.mois,
    required this.totalDepenses,
    this.budgetLimite,
  });
}

/// Point journalier pour la courbe/histogramme du mois.
class DailySpendPoint {
  final int day;
  final double total;

  const DailySpendPoint({required this.day, required this.total});
}

/// Période d'analyse disponible sur l'écran Statistiques.
enum StatisticsPeriod { month, last6Months }

/// Données complètes calculées depuis SQLite pour StatisticsScreen.
class StatisticsData {
  final String selectedMonth;
  final StatisticsPeriod period;
  final double totalDepenses;
  final int expenseCount;
  final double averageExpense;
  final double maxExpense;
  final double? budgetLimite;
  final double previousMonthTotal;
  final List<CategoryStat> categoryStats;
  final List<MonthlyTrendPoint> monthlyTrend;
  final List<DailySpendPoint> dailySpending;
  final List<String> availableMonths;

  const StatisticsData({
    required this.selectedMonth,
    required this.period,
    required this.totalDepenses,
    required this.expenseCount,
    required this.averageExpense,
    required this.maxExpense,
    this.budgetLimite,
    required this.previousMonthTotal,
    required this.categoryStats,
    required this.monthlyTrend,
    required this.dailySpending,
    required this.availableMonths,
  });

  double? get variationVsPreviousMonth {
    if (previousMonthTotal <= 0) return null;
    return ((totalDepenses - previousMonthTotal) / previousMonthTotal) * 100;
  }
}

class StatisticsService {
  StatisticsService._();

  static String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime _parseMonth(String mois) {
    final p = mois.split('-');
    return DateTime(int.parse(p[0]), int.parse(p[1]), 1);
  }

  static List<String> _monthBounds(String mois) {
    final start = _parseMonth(mois);
    final end = DateTime(start.year, start.month + 1, 1);
    return [_fmtDate(start), _fmtDate(end)];
  }

  static String _shiftMonth(String mois, int deltaMonths) {
    final base = _parseMonth(mois);
    final shifted = DateTime(base.year, base.month + deltaMonths, 1);
    return BudgetService.monthKey(shifted);
  }

  /// Liste les mois présents dans `depenses` ou `budgets` + le mois courant.
  static Future<List<String>> getAvailableMonths() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.rawQuery('''
      SELECT DISTINCT substr(date_depense, 1, 7) AS mois FROM depenses
      UNION
      SELECT DISTINCT mois FROM budgets
    ''');

    final set = <String>{
      BudgetService.monthKey(DateTime.now()),
      for (final row in rows)
        if (row['mois'] is String && (row['mois'] as String).length == 7)
          row['mois'] as String,
    };

    final list = set.toList()..sort((a, b) => b.compareTo(a));
    return list;
  }

  static Future<StatisticsData> loadStatistics({
    required String mois,
    StatisticsPeriod period = StatisticsPeriod.month,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final availableMonths = await getAvailableMonths();

    final String startBound;
    final String endBound;
    if (period == StatisticsPeriod.month) {
      final bounds = _monthBounds(mois);
      startBound = bounds[0];
      endBound = bounds[1];
    } else {
      final startMonth = _shiftMonth(mois, -5);
      startBound = _monthBounds(startMonth)[0];
      endBound = _monthBounds(mois)[1];
    }

    // Agrégats globaux sur la période choisie.
    final summaryRows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(montant), 0) AS total,
             COUNT(*) AS cnt,
             COALESCE(AVG(montant), 0) AS avg_val,
             COALESCE(MAX(montant), 0) AS max_val
      FROM depenses
      WHERE date_depense >= ? AND date_depense < ?
      ''',
      [startBound, endBound],
    );

    final summary = summaryRows.first;
    final totalDepenses = (summary['total'] as num).toDouble();
    final expenseCount = (summary['cnt'] as num).toInt();
    final averageExpense = expenseCount > 0
        ? (summary['avg_val'] as num).toDouble()
        : 0.0;
    final maxExpense = expenseCount > 0
        ? (summary['max_val'] as num).toDouble()
        : 0.0;

    // Répartition par catégorie.
    final categoryRows = await db.rawQuery(
      '''
      SELECT c.id_categorie,
             c.nom_categorie,
             c.icone,
             c.couleur,
             SUM(d.montant) AS total,
             COUNT(d.id_depense) AS cnt
      FROM depenses d
      INNER JOIN categories c ON c.id_categorie = d.id_categorie
      WHERE d.date_depense >= ? AND d.date_depense < ?
      GROUP BY c.id_categorie, c.nom_categorie, c.icone, c.couleur
      ORDER BY total DESC
      ''',
      [startBound, endBound],
    );

    final categoryStats = categoryRows.map((row) {
      final catTotal = (row['total'] as num).toDouble();
      return CategoryStat(
        idCategorie: row['id_categorie'] as int,
        nomCategorie: row['nom_categorie'] as String,
        icone: row['icone'] as String?,
        couleur: row['couleur'] as String?,
        total: catTotal,
        count: (row['cnt'] as num).toInt(),
        percentage: totalDepenses > 0 ? (catTotal / totalDepenses) * 100 : 0.0,
      );
    }).toList();

    // Tendance sur les 6 derniers mois se terminant à `mois` (2 requêtes SQL).
    final trendMonths = [
      for (int offset = -5; offset <= 0; offset++) _shiftMonth(mois, offset),
    ];
    final trendStartBound = _monthBounds(trendMonths.first)[0];
    final trendEndBound = _monthBounds(trendMonths.last)[1];

    final trendSpendRows = await db.rawQuery(
      '''
      SELECT substr(date_depense, 1, 7) AS mois,
             COALESCE(SUM(montant), 0) AS total
      FROM depenses
      WHERE date_depense >= ? AND date_depense < ?
      GROUP BY substr(date_depense, 1, 7)
      ''',
      [trendStartBound, trendEndBound],
    );
    final spendByMonth = <String, double>{
      for (final r in trendSpendRows)
        if (r['mois'] is String)
          r['mois'] as String: (r['total'] as num).toDouble(),
    };

    final placeholders = List.filled(trendMonths.length, '?').join(',');
    final trendBudgetRows = await db.rawQuery(
      'SELECT mois, montant_limite FROM budgets WHERE mois IN ($placeholders)',
      trendMonths,
    );
    final budgetByMonth = <String, double>{
      for (final r in trendBudgetRows)
        r['mois'] as String: (r['montant_limite'] as num).toDouble(),
    };

    final trend = trendMonths
        .map(
          (m) => MonthlyTrendPoint(
            mois: m,
            totalDepenses: spendByMonth[m] ?? 0.0,
            budgetLimite: budgetByMonth[m],
          ),
        )
        .toList();

    // Dépenses journalières pour le mois sélectionné.
    final monthBounds = _monthBounds(mois);
    final dailyRows = await db.rawQuery('''
      SELECT CAST(substr(date_depense, 9, 2) AS INTEGER) AS day,
             SUM(montant) AS total
      FROM depenses
      WHERE date_depense >= ? AND date_depense < ?
      GROUP BY day
      ORDER BY day ASC
      ''', monthBounds);

    final dailySpending = dailyRows
        .map(
          (r) => DailySpendPoint(
            day: (r['day'] as num).toInt(),
            total: (r['total'] as num).toDouble(),
          ),
        )
        .toList();

    final currentBudget = period == StatisticsPeriod.month
        ? await BudgetService.getBudget(mois)
        : null;
    final previousMonthTotal = await BudgetService.getTotalDepenses(
      _shiftMonth(mois, -1),
    );

    return StatisticsData(
      selectedMonth: mois,
      period: period,
      totalDepenses: totalDepenses,
      expenseCount: expenseCount,
      averageExpense: averageExpense,
      maxExpense: maxExpense,
      budgetLimite: currentBudget?.montantLimite,
      previousMonthTotal: previousMonthTotal,
      categoryStats: categoryStats,
      monthlyTrend: trend,
      dailySpending: dailySpending,
      availableMonths: availableMonths,
    );
  }
}
