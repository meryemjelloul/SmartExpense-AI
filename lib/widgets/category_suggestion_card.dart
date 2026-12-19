import 'package:flutter/material.dart';

import '../models/category.dart';
import '../models/classification_result.dart';
import '../utils/app_colors.dart';
import '../utils/category_icons.dart';

/// Carte affichant la catégorie suggérée par l'IA locale ou choisie manuellement.
class CategorySuggestionCard extends StatelessWidget {
  final Category? category;
  final ClassificationResult? result;
  final bool isManualOverride;
  final bool isLoading;
  final VoidCallback? onReclassify;

  const CategorySuggestionCard({
    super.key,
    required this.category,
    required this.result,
    required this.isManualOverride,
    this.isLoading = false,
    this.onReclassify,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardColor = isDark ? theme.colorScheme.surface : Colors.white;
    final borderColor = isDark
        ? theme.colorScheme.outlineVariant
        : AppColors.border;
    final titleColor = isDark ? theme.colorScheme.onSurface : AppColors.navy;
    final subtitleColor = isDark
        ? theme.colorScheme.onSurfaceVariant
        : AppColors.textSecondary;

    if (isLoading || category == null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.cyan,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'Analyse locale en cours...',
              style: TextStyle(color: subtitleColor, fontSize: 13),
            ),
          ],
        ),
      );
    }

    final categoryColor = AppColors.fromHex(category!.couleur);
    final bool needsConfirmation =
        !isManualOverride && result != null && !result!.isAutomatic;

    final String subtitle;
    if (isManualOverride) {
      subtitle = 'Catégorie choisie manuellement';
    } else if (result != null && result!.isAutomatic) {
      subtitle = result!.explanation;
    } else if (result != null) {
      subtitle = 'Catégorie à confirmer · ${result!.explanation}';
    } else {
      subtitle = 'Catégorie par défaut';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: needsConfirmation
              ? AppColors.warning.withValues(alpha: 0.6)
              : borderColor,
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: AppColors.navy.withValues(alpha: 0.035),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
      ),
      child: Row(
        children: [
          Container(
            height: 51,
            width: 51,
            decoration: BoxDecoration(
              color: categoryColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              iconFromName(category!.icone),
              color: categoryColor,
              size: 25,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  needsConfirmation
                      ? '${category!.nomCategorie} (à confirmer)'
                      : category!.nomCategorie,
                  style: TextStyle(
                    color: titleColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: TextStyle(color: subtitleColor, fontSize: 11),
                ),
              ],
            ),
          ),
          if (isManualOverride && onReclassify != null)
            IconButton(
              tooltip: 'Reclassifier automatiquement',
              onPressed: onReclassify,
              icon: const Icon(
                Icons.auto_fix_high_rounded,
                color: AppColors.electricBlue,
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                gradient: needsConfirmation
                    ? const LinearGradient(
                        colors: [AppColors.warning, Color(0xFFF97316)],
                      )
                    : AppColors.aiGradient,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                needsConfirmation
                    ? Icons.help_outline_rounded
                    : Icons.auto_awesome_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
        ],
      ),
    );
  }
}