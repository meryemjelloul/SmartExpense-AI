import '../database/database_helper.dart';
import '../services/budget_service.dart';
import '../utils/format.dart';

enum RecommendationSeverity { info, attention, positif }

/// Recommandation locale justifiée par des données chiffrées SQLite.
class RecommendationItem {
  final String id;
  final String title;
  final String message;
  final String justification;
  final RecommendationSeverity severity;

  const RecommendationItem({
    required this.id,
    required this.title,
    required this.message,
    required this.justification,
    required this.severity,
  });
}

/// Génère des conseils personnalisés, réalistes et non culpabilisants depuis SQLite.
class RecommendationService {
  final DatabaseHelper _helper = DatabaseHelper.instance;

  Future<Map<int, _CategoryAgg>> _loadCategoryTotals(String mois) async {
    final db = await _helper.database;
    final bounds = BudgetService.monthBounds(mois);
    final rows = await db.rawQuery(
      '''
      SELECT c.id_categorie,
             c.nom_categorie,
             SUM(d.montant) AS total,
             COUNT(d.id_depense) AS cnt
      FROM depenses d
      INNER JOIN categories c ON c.id_categorie = d.id_categorie
      WHERE d.date_depense >= ? AND d.date_depense < ?
      GROUP BY c.id_categorie, c.nom_categorie
      ORDER BY total DESC
      ''',
      bounds,
    );

    return {
      for (final r in rows)
        r['id_categorie'] as int: _CategoryAgg(
          id: r['id_categorie'] as int,
          name: r['nom_categorie'] as String,
          total: (r['total'] as num).toDouble(),
          count: (r['cnt'] as num).toInt(),
        ),
    };
  }

  Future<List<RecommendationItem>> generateRecommendations(String mois) async {
    final currentMap = await _loadCategoryTotals(mois);
    if (currentMap.isEmpty) {
      return const [];
    }

    final currentList = currentMap.values.toList()
      ..sort((a, b) => b.total.compareTo(a.total));
    final totalCurrent = currentList.fold<double>(
      0.0,
      (sum, c) => sum + c.total,
    );
    final totalCount = currentList.fold<int>(0, (sum, c) => sum + c.count);

    if (totalCurrent <= 0 || totalCount < 2) {
      return const [];
    }

    final prevMonth = BudgetService.shiftMonth(mois, -1);
    final prevMap = await _loadCategoryTotals(prevMonth);
    final budget = await BudgetService.getBudget(mois);

    final recommendations = <RecommendationItem>[];
    final usedCategories = <int>{};

    // 1. Catégorie en hausse notable par rapport au mois précédent.
    _CategoryAgg? biggestIncrease;
    double biggestDiff = 0.0;
    double biggestPrev = 0.0;

    for (final curr in currentList) {
      final prev = prevMap[curr.id];
      if (prev == null || prev.total <= 0) continue;
      final diff = curr.total - prev.total;
      if (curr.total >= prev.total * 1.25 &&
          diff >= 30.0 &&
          diff > biggestDiff) {
        biggestIncrease = curr;
        biggestDiff = diff;
        biggestPrev = prev.total;
      }
    }

    if (biggestIncrease != null) {
      final pct = (biggestDiff / biggestPrev) * 100;
      usedCategories.add(biggestIncrease.id);
      recommendations.add(
        RecommendationItem(
          id: 'increase_${biggestIncrease.id}',
          title: 'Évolution en ${biggestIncrease.name}',
          message:
              'Vos dépenses de "${biggestIncrease.name}" ont augmenté de '
              '${pct.toStringAsFixed(0)}% par rapport au mois dernier.',
          justification:
              'Comparaison locale : ${formatMad(biggestPrev)} en '
              '${monthLabel(prevMonth)} contre ${formatMad(biggestIncrease.total)} '
              'en ${monthLabel(mois)}.',
          severity: RecommendationSeverity.attention,
        ),
      );
    }

    // 2. Part importante d'une catégorie (hors catégorie déjà citée).
    final dominantCandidate = currentList
        .where((c) => !usedCategories.contains(c.id))
        .cast<_CategoryAgg?>()
        .firstWhere((_) => true, orElse: () => null);

    if (dominantCandidate != null && totalCount >= 3) {
      final shareOfTotal = (dominantCandidate.total / totalCurrent) * 100;
      final shareOfBudget = budget != null && budget.montantLimite > 0
          ? (dominantCandidate.total / budget.montantLimite) * 100
          : null;

      if (shareOfTotal >= 38.0 ||
          (shareOfBudget != null && shareOfBudget >= 35.0)) {
        usedCategories.add(dominantCandidate.id);
        final message = shareOfBudget != null
            ? 'Vous consacrez ${shareOfBudget.toStringAsFixed(0)}% de votre '
                'budget mensuel à la catégorie "${dominantCandidate.name}".'
            : 'La catégorie "${dominantCandidate.name}" représente '
                '${shareOfTotal.toStringAsFixed(0)}% de vos dépenses du mois.';

        recommendations.add(
          RecommendationItem(
            id: 'share_${dominantCandidate.id}',
            title: 'Poste principal : ${dominantCandidate.name}',
            message: message,
            justification:
                'Calcul local : ${formatMad(dominantCandidate.total)} sur '
                '${dominantCandidate.count} dépense(s) (${formatMad(totalCurrent)} au total).',
            severity: RecommendationSeverity.info,
          ),
        );
      }
    }

    // 3. Pression budgétaire (>= 80 %) : piste d'ajustement réaliste.
    if (budget != null && budget.montantLimite > 0) {
      final budgetRatio = (totalCurrent / budget.montantLimite) * 100;
      if (budgetRatio >= 80.0) {
        final adjustable = currentList
            .where((c) => !usedCategories.contains(c.id))
            .cast<_CategoryAgg?>()
            .firstWhere((_) => true, orElse: () => currentList.first);

        if (adjustable != null) {
          usedCategories.add(adjustable.id);
          final remaining = budget.montantLimite - totalCurrent;
          recommendations.add(
            RecommendationItem(
              id: 'budget_pressure_${adjustable.id}',
              title: 'Maintien du budget mensuel',
              message:
                  'Réduire légèrement vos dépenses en "${adjustable.name}" '
                  'pourrait vous aider à respecter votre budget.',
              justification:
                  'Calcul local : ${budgetRatio.toStringAsFixed(0)}% du budget '
                  'utilisé (${remaining >= 0 ? 'reste ${formatMad(remaining)}' : 'dépassement de ${formatMad(-remaining)}'}) '
                  'et ${formatMad(adjustable.total)} en "${adjustable.name}".',
              severity: RecommendationSeverity.attention,
            ),
          );
        }
      } else if (recommendations.isEmpty && totalCount >= 3) {
        recommendations.add(
          RecommendationItem(
            id: 'budget_ok_$mois',
            title: 'Budget maîtrisé',
            message:
                'Vos dépenses actuelles restent compatibles avec votre budget mensuel.',
            justification:
                'Calcul local : ${budgetRatio.toStringAsFixed(0)}% utilisé '
                '(${formatMad(totalCurrent)} sur ${formatMad(budget.montantLimite)}).',
            severity: RecommendationSeverity.positif,
          ),
        );
      }
    }

    return recommendations.take(3).toList();
  }
}

class _CategoryAgg {
  final int id;
  final String name;
  final double total;
  final int count;

  const _CategoryAgg({
    required this.id,
    required this.name,
    required this.total,
    required this.count,
  });
}