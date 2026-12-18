import 'package:flutter/material.dart';

import '../services/budget_service.dart';
import '../utils/app_colors.dart';
import '../utils/format.dart';

/// Carte « Cette semaine » : budget hebdomadaire (estimation).
/// StatelessWidget : elle affiche seulement les données reçues (séance 6).
class WeekCard extends StatelessWidget {
  final DashboardData data;

  const WeekCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    // Sans budget mensuel, on ne peut pas estimer la semaine : on cache la carte.
    if (!data.hasBudget) return const SizedBox.shrink();

    // Dates de la semaine affichée : du lundi au dimanche.
    final lundi = BudgetService.debutSemaine();
    final dimanche = DateTime(lundi.year, lundi.month, lundi.day + 6);

    // Même logique de couleurs que la carte du budget mensuel.
    Color color = AppColors.emerald;
    if (data.depasseSemaine) {
      color = AppColors.expense;
    } else if (data.pourcentageSemaine >= 80) {
      color = AppColors.warning;
    }

    // Barre de progression : valeur entre 0.0 et 1.0.
    double progression = data.pourcentageSemaine / 100;
    if (progression > 1) progression = 1;

    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.date_range, color: AppColors.navy),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Cette semaine',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'du ${formatDayMonth(lundi)} au ${formatDayMonth(dimanche)}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${data.pourcentageSemaine.toStringAsFixed(0)}%',
                style: TextStyle(color: color, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progression,
              minHeight: 10,
              backgroundColor: AppColors.border,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${formatMad(data.totalSemaine)} dépensés sur '
            '${formatMad(data.limiteSemaine)}',
            style: const TextStyle(color: AppColors.textPrimary),
          ),

          // Report : la semaine dernière a dépassé -> le plafond est réduit.
          if (data.reportSemaine > 0) ...[
            const SizedBox(height: 4),
            Text(
              'Plafond réduit de ${formatMad(data.reportSemaine)} '
              '(dépassement de la semaine dernière)',
              style: const TextStyle(color: AppColors.warning, fontSize: 12),
            ),
          ],
          const SizedBox(height: 6),

          // Dépassé -> message rouge. Sinon -> ce qu'il reste.
          if (data.depasseSemaine)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.expense.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.expense.withValues(alpha: 0.5),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error, color: AppColors.expense),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Vous avez dépassé votre budget de cette semaine de '
                      '${formatMad(-data.restantSemaine)} !',
                      style: const TextStyle(
                        color: AppColors.expense,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            Text(
              'Reste ${formatMad(data.restantSemaine)} cette semaine',
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
        ],
      ),
    );
  }
}
