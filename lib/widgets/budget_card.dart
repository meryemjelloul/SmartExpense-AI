import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../services/budget_service.dart';
import '../utils/app_colors.dart';
import '../utils/format.dart';
import 'gradient_button.dart';

/// Couleur de l'état du budget : vert (ok), orange (>= 80 %), rouge (dépassé).
Color budgetStatusColor(DashboardData d) {
  if (d.depasse) return AppColors.expense;
  if (d.proche) return AppColors.warning;
  return AppColors.emerald;
}

/// Carte « Budget mensuel ».
/// StatefulWidget car la carte a un état local : `hidden` (montants floutés ou non).
class BudgetCard extends StatefulWidget {
  final DashboardData data;
  final VoidCallback onEdit;

  const BudgetCard({super.key, required this.data, required this.onEdit});

  @override
  State<BudgetCard> createState() => _BudgetCardState();
}

class _BudgetCardState extends State<BudgetCard> {
  bool hidden = false; // false = montants visibles, true = floutés

  /// Floute le widget reçu seulement si hidden == true.
  Widget blurIfHidden(Widget child) {
    if (!hidden) return child;
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final status = budgetStatusColor(data);

    // Toucher la carte inverse hidden, puis setState reconstruit l'écran.
    return GestureDetector(
      onTap: () {
        setState(() {
          hidden = !hidden;
        });
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(
              color: Color(0x14061B49),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          children: [
            // ----- Ligne du haut : titre, budget, bouton modifier -----
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.calendar_month,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Budget mensuel · ${monthLabel(data.mois)}',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                      blurIfHidden(
                        Text(
                          data.hasBudget
                              ? formatMad(data.limite)
                              : 'Non défini',
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Modifier le budget',
                  onPressed: widget.onEdit,
                  icon: const Icon(Icons.edit, color: AppColors.navy),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ----- Pas de budget : bouton pour le définir -----
            if (!data.hasBudget) ...[
              const Text(
                'Définissez votre budget du mois pour suivre vos dépenses.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              GradientButton(
                label: 'Définir mon budget',
                icon: Icons.add,
                onPressed: widget.onEdit,
              ),
            ] else
              // ----- Budget défini : cercle + dépensé + reste -----
              Row(
                children: [
                  SizedBox(
                    width: 110,
                    height: 110,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: math.min(1.0, data.pourcentage / 100),
                            strokeWidth: 12,
                            backgroundColor: AppColors.border,
                            valueColor: AlwaysStoppedAnimation(status),
                          ),
                        ),
                        Text(
                          '${data.pourcentage.toStringAsFixed(1)}%',
                          style: TextStyle(
                            color: status,
                            fontWeight: FontWeight.bold,
                            fontSize: 17,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        legend(
                          AppColors.electricBlue,
                          'Dépensé',
                          formatMad(data.totalDepenses),
                          AppColors.textPrimary,
                        ),
                        const SizedBox(height: 14),
                        legend(
                          data.depasse ? AppColors.expense : AppColors.emerald,
                          data.depasse ? 'Dépassement' : 'Reste estimé',
                          formatMad(
                            data.depasse ? -data.restant : data.restant,
                          ),
                          data.depasse
                              ? AppColors.expense
                              : AppColors.textPrimary,
                        ),
                      ],
                    ),
                  ),
                ],
              ),

            // ----- Petite indication pour l'utilisateur -----
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  hidden ? Icons.visibility_off : Icons.visibility,
                  size: 16,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Text(
                  hidden
                      ? 'Montants masqués · touchez pour afficher'
                      : 'Touchez la carte pour masquer les montants',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Une ligne « point coloré + libellé + montant » (montant flouté si hidden).
  Widget legend(Color dot, String label, String value, Color valueColor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 4),
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
            blurIfHidden(
              Text(
                value,
                style: TextStyle(
                  color: valueColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Bandeau d'alerte visuelle (orange à 80 %, rouge si dépassé).
class BudgetAlertBanner extends StatelessWidget {
  final DashboardData data;
  const BudgetAlertBanner({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final message = data.alerte;
    if (message == null) return const SizedBox.shrink();
    final color = budgetStatusColor(data);

    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(
            data.depasse ? Icons.error : Icons.warning_amber_rounded,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
