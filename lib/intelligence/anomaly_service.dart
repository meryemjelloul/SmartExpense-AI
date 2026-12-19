import 'dart:math' as math;

import '../database/database_helper.dart';
import '../models/expense.dart';
import '../services/budget_service.dart';
import '../utils/format.dart';

/// Résultat d'analyse statistique d'une dépense inhabituelle.
class ExpenseAnomaly {
  final Expense expense;
  final String categoryName;
  final double historicalMean;
  final double standardDeviation;
  final double zScore;
  final int comparableCount;
  final String message;

  const ExpenseAnomaly({
    required this.expense,
    required this.categoryName,
    required this.historicalMean,
    required this.standardDeviation,
    required this.zScore,
    required this.comparableCount,
    required this.message,
  });
}

/// Détection locale d'anomalies fondée sur l'historique SQLite par catégorie.
class AnomalyService {
  static const int minComparableExpenses = 5;
  static const double zScoreThreshold = 2.0;

  final DatabaseHelper _helper = DatabaseHelper.instance;

  /// Évalue si [expense] est inhabituellement élevée par rapport aux autres
  /// dépenses historiques de la même catégorie.
  Future<ExpenseAnomaly?> evaluateExpense(Expense expense) async {
    if (!expense.montant.isFinite || expense.montant <= 0) return null;

    final db = await _helper.database;
    final whereClause = expense.idDepense != null
        ? 'd.id_categorie = ? AND d.id_depense != ?'
        : 'd.id_categorie = ?';
    final whereArgs = expense.idDepense != null
        ? [expense.idCategorie, expense.idDepense]
        : [expense.idCategorie];

    final rows = await db.rawQuery(
      '''
      SELECT d.montant, c.nom_categorie
      FROM depenses d
      INNER JOIN categories c ON c.id_categorie = d.id_categorie
      WHERE $whereClause
      ''',
      whereArgs,
    );

    if (rows.length < minComparableExpenses) {
      return null;
    }

    final amounts = rows.map((r) => (r['montant'] as num).toDouble()).toList();
    final categoryName =
        expense.nomCategorie ?? (rows.first['nom_categorie'] as String);

    final n = amounts.length;
    final mean = amounts.reduce((a, b) => a + b) / n;
    final variance =
        amounts
            .map((x) => (x - mean) * (x - mean))
            .reduce((a, b) => a + b) /
        n;
    final stdDev = math.sqrt(variance);

    if (stdDev == 0) {
      // Historique constant : éviter toute division par zéro et les faux positifs mineurs.
      final isSignificantJump =
          expense.montant >= mean * 2.0 && (expense.montant - mean) >= 20.0;
      if (!isSignificantJump) return null;

      final ratioScore = mean > 0
          ? ((expense.montant - mean) / mean).clamp(2.0, 99.0)
          : zScoreThreshold;

      return ExpenseAnomaly(
        expense: expense,
        categoryName: categoryName,
        historicalMean: mean,
        standardDeviation: 0.0,
        zScore: ratioScore.toDouble(),
        comparableCount: n,
        message:
            'Cette dépense (${formatMad(expense.montant)}) est nettement '
            'supérieure à vos dépenses habituelles dans "$categoryName" '
            '(moyenne : ${formatMad(mean)} sur $n dépenses).',
      );
    }

    final zScore = (expense.montant - mean) / stdDev;
    if (zScore < zScoreThreshold || expense.montant <= mean * 1.25) {
      return null;
    }

    return ExpenseAnomaly(
      expense: expense,
      categoryName: categoryName,
      historicalMean: mean,
      standardDeviation: stdDev,
      zScore: zScore,
      comparableCount: n,
      message:
          'Cette dépense (${formatMad(expense.montant)}) est nettement '
          'supérieure à vos dépenses habituelles dans "$categoryName" '
          '(moyenne : ${formatMad(mean)} sur $n dépenses).',
    );
  }

  /// Retourne les dépenses inhabituelles détectées pour un mois donné.
  Future<List<ExpenseAnomaly>> detectAnomaliesForMonth(String mois) async {
    final db = await _helper.database;
    final bounds = BudgetService.monthBounds(mois);
    final rows = await db.rawQuery(
      '''
      SELECT d.*, c.nom_categorie, c.icone, c.couleur
      FROM depenses d
      INNER JOIN categories c ON c.id_categorie = d.id_categorie
      WHERE d.date_depense >= ? AND d.date_depense < ?
      ORDER BY d.date_depense DESC
      ''',
      bounds,
    );

    final anomalies = <ExpenseAnomaly>[];
    for (final row in rows) {
      final expense = Expense.fromMap(row);
      final anomaly = await evaluateExpense(expense);
      if (anomaly != null) {
        anomalies.add(anomaly);
      }
    }

    anomalies.sort((a, b) => b.zScore.compareTo(a.zScore));
    return anomalies;
  }
}