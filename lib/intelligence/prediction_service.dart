import 'dart:math' as math;

import '../database/database_helper.dart';
import '../services/budget_service.dart';
import '../utils/format.dart';

/// Estimation illustrative des dépenses en fin de mois.
class MonthPrediction {
  final String mois;
  final double spentSoFar;
  final int elapsedDays;
  final int totalDaysInMonth;
  final double dailyAverage;
  final double estimatedEndOfMonth;
  final double lowerBound;
  final double upperBound;
  final double uncertaintyPercent;
  final bool hasEnoughData;
  final String message;
  final String disclaimer;

  const MonthPrediction({
    required this.mois,
    required this.spentSoFar,
    required this.elapsedDays,
    required this.totalDaysInMonth,
    required this.dailyAverage,
    required this.estimatedEndOfMonth,
    required this.lowerBound,
    required this.upperBound,
    required this.uncertaintyPercent,
    required this.hasEnoughData,
    required this.message,
    required this.disclaimer,
  });
}

/// Calcule une projection linéaire locale avec marge d'incertitude illustrative.
class PredictionService {
  final DatabaseHelper _helper = DatabaseHelper.instance;

  Future<MonthPrediction> predictEndOfMonth(
    String mois, {
    DateTime? referenceDate,
  }) async {
    final now = referenceDate ?? DateTime.now();
    final monthStart = BudgetService.parseMonth(mois);
    final nextMonthStart = DateTime(monthStart.year, monthStart.month + 1, 1);
    final totalDaysInMonth = DateTime(
      monthStart.year,
      monthStart.month + 1,
      0,
    ).day;

    final int elapsedDays;
    final today = DateTime(now.year, now.month, now.day);
    if (!today.isBefore(nextMonthStart)) {
      elapsedDays = totalDaysInMonth;
    } else if (today.isBefore(monthStart)) {
      elapsedDays = 0;
    } else {
      elapsedDays = today.day.clamp(1, totalDaysInMonth);
    }

    final db = await _helper.database;
    final bounds = BudgetService.monthBounds(mois);
    final rows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(montant), 0) AS total,
             COUNT(*) AS cnt
      FROM depenses
      WHERE date_depense >= ? AND date_depense < ?
      ''',
      bounds,
    );

    final spentSoFar = (rows.first['total'] as num).toDouble();
    final expenseCount = (rows.first['cnt'] as num).toInt();

    const disclaimer =
        'Estimation illustrative calculée localement à partir de votre rythme actuel ; elle ne constitue pas une certitude.';

    if (elapsedDays == 0 || expenseCount == 0 || spentSoFar <= 0) {
      return MonthPrediction(
        mois: mois,
        spentSoFar: spentSoFar,
        elapsedDays: elapsedDays,
        totalDaysInMonth: totalDaysInMonth,
        dailyAverage: 0.0,
        estimatedEndOfMonth: spentSoFar,
        lowerBound: spentSoFar,
        upperBound: spentSoFar,
        uncertaintyPercent: 0.0,
        hasEnoughData: false,
        message: elapsedDays == 0
            ? 'Ce mois n’a pas encore commencé pour établir une estimation.'
            : 'Pas encore assez de dépenses ce mois-ci pour estimer la fin de mois.',
        disclaimer: disclaimer,
      );
    }

    final dailyAverage = spentSoFar / elapsedDays;
    final estimatedEndOfMonth = dailyAverage * totalDaysInMonth;

    final remainingDays = totalDaysInMonth - elapsedDays;
    final remainingRatio = remainingDays / totalDaysInMonth;
    final double uncertaintyRate = remainingDays == 0
        ? 0.0
        : (0.05 + 0.25 * remainingRatio).clamp(0.05, 0.30);

    final margin = estimatedEndOfMonth * uncertaintyRate;
    final lowerBound = math.max(spentSoFar, estimatedEndOfMonth - margin);
    final upperBound = estimatedEndOfMonth + margin;

    final String message;
    if (remainingDays == 0) {
      message =
          'Le mois est terminé : vos dépenses atteignent ${formatMad(spentSoFar)} '
          '(moyenne de ${formatMad(dailyAverage)}/jour).';
    } else {
      message =
          'Au rythme actuel (${formatMad(dailyAverage)}/jour), vos dépenses mensuelles '
          'pourraient atteindre environ ${formatMad(estimatedEndOfMonth)}. '
          'Estimation illustrative (fourchette : ${formatMad(lowerBound)} – ${formatMad(upperBound)}).';
    }

    return MonthPrediction(
      mois: mois,
      spentSoFar: spentSoFar,
      elapsedDays: elapsedDays,
      totalDaysInMonth: totalDaysInMonth,
      dailyAverage: dailyAverage,
      estimatedEndOfMonth: estimatedEndOfMonth,
      lowerBound: lowerBound,
      upperBound: upperBound,
      uncertaintyPercent: uncertaintyRate * 100,
      hasEnoughData: true,
      message: message,
      disclaimer: disclaimer,
    );
  }
}