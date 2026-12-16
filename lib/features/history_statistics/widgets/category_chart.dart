
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../../utils/app_colors.dart';
import '../utils/history_utils.dart';

class CategoryChart extends StatelessWidget {
  final List<Map<String, dynamic>> categories;
  final ValueChanged<Map<String, dynamic>>? onCategoryTap;

  const CategoryChart({
    super.key,
    required this.categories,
    this.onCategoryTap,
  });

  @override
  Widget build(BuildContext context) {
    final total = categories.fold<double>(
      0,
          (sum, item) =>
      sum + ((item['total'] as num?)?.toDouble() ?? 0),
    );

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'RÃ©partition par catÃ©gorie',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Visualisez oÃ¹ va votre argent',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 20),

          if (categories.isEmpty || total == 0)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 35),
              child: Center(
                child: Text(
                  'Aucune dÃ©pense disponible pour cette pÃ©riode.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            )
          else ...[
            SizedBox(
              height: 190,
              child: PieChart(
                PieChartData(
                  sectionsSpace: 3,
                  centerSpaceRadius: 55,
                  pieTouchData: PieTouchData(
                    touchCallback: (event, response) {
                      if (!event.isInterestedForInteractions) return;

                      final index = response
                          ?.touchedSection
                          ?.touchedSectionIndex;

                      if (index == null ||
                          index < 0 ||
                          index >= categories.length) {
                        return;
                      }

                      onCategoryTap?.call(categories[index]);
                    },
                  ),
                  sections: categories.map((category) {
                    final amount =
                    (category['total'] as num).toDouble();

                    final percentage = (amount / total) * 100;

                    return PieChartSectionData(
                      value: amount,
                      color: categoryColor(
                        category['couleur'] as String?,
                      ),
                      radius: 45,
                      title: '${percentage.toStringAsFixed(1)}%',
                      titleStyle: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

            const SizedBox(height: 15),

            Center(
              child: Column(
                children: [
                  const Text(
                    'TOTAL DÃ‰PENSÃ‰',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    formatMad(total),
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                      color: AppColors.navy,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const Divider(color: AppColors.border),
            const SizedBox(height: 10),

            ...categories.map((category) {
              final amount =
              (category['total'] as num).toDouble();

              final percentage = (amount / total) * 100;

              final color = categoryColor(
                category['couleur'] as String?,
              );

              return InkWell(
                onTap: onCategoryTap == null
                    ? null
                    : () => onCategoryTap!(category),
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          category['nom_categorie']?.toString() ??
                              'Autres',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        '${percentage.toStringAsFixed(1)}%',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        formatMad(amount),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.navy,
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}

