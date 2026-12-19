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

  /// Catégorie la plus coûteuse sur la période sélectionnée.
  CategoryStat? get dominantCategory =>
      categoryStats.isEmpty ? null : categoryStats.first;

  double get differenceVsPreviousMonth => totalDepenses - previousMonthTotal;

  double? get variationVsPreviousMonth {
    if (previousMonthTotal <= 0) return null;
    return ((totalDepenses - previousMonthTotal) / previousMonthTotal) * 100;
  }
}

class StatisticsService {
  StatisticsService._();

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
      final bounds = BudgetService.monthBounds(mois);
      startBound = bounds[0];
      endBound = bounds[1];
    } else {
      final startMonth = BudgetService.shiftMonth(mois, -5);
      startBound = BudgetService.monthBounds(startMonth)[0];
      endBound = BudgetService.monthBounds(mois)[1];
    }

    // Répartition par catégorie (source unique cohérente avec le total).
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

    final summaryRows = await db.rawQuery(
      '''
      SELECT COALESCE(MAX(montant), 0) AS max_val
      FROM depenses
      WHERE date_depense >= ? AND date_depense < ?
      ''',
      [startBound, endBound],
    );

    final totalDepenses = await BudgetService.getTotalBetween(
      startBound,
      endBound,
    );
    final expenseCount = categoryRows.fold<int>(
      0,
      (sum, row) => sum + (row['cnt'] as num).toInt(),
    );
    final averageExpense = expenseCount > 0
        ? totalDepenses / expenseCount
        : 0.0;
    final maxExpense = expenseCount > 0
        ? (summaryRows.first['max_val'] as num).toDouble()
        : 0.0;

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

    // Tendance sur les 6 derniers mois se terminant à `mois`.
    final trendMonths = [
      for (int offset = -5; offset <= 0; offset++)
        BudgetService.shiftMonth(mois, offset),
    ];
    final trendStartBound = BudgetService.monthBounds(trendMonths.first)[0];
    final trendEndBound = BudgetService.monthBounds(trendMonths.last)[1];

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

    final monthBounds = BudgetService.monthBounds(mois);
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
      BudgetService.shiftMonth(mois, -1),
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