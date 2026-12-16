
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../../utils/app_colors.dart';
import '../utils/history_utils.dart';

class PeriodComparison extends StatelessWidget {
  final Map<String, double> comparison;
  final String firstLabel;
  final String secondLabel;

  const PeriodComparison({
    super.key,
    required this.comparison,
    required this.firstLabel,
    required this.secondLabel,
  });

  @override
  Widget build(BuildContext context) {
    final firstTotal = comparison['firstTotal'] ?? 0;
    final secondTotal = comparison['secondTotal'] ?? 0;
    final difference = comparison['difference'] ?? 0;
    final percentage = comparison['percentage'] ?? 0;

    final isIncrease = difference > 0;
    final isDecrease = difference < 0;

    final changeColor = isIncrease
        ? AppColors.expense
        : isDecrease
        ? AppColors.success
        : AppColors.textSecondary;

    final maxValue = [
      firstTotal,
      secondTotal,
      1.0,
    ].reduce((a, b) => a > b ? a : b);

    final maxY = maxValue * 1.25;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Comparaison des pÃ©riodes',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            'Comparez vos habitudes de dÃ©penses',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),

          const SizedBox(height: 25),

          Row(
            children: [
              Expanded(
                child: _periodCard(
                  label: firstLabel,
                  amount: firstTotal,
                  color: AppColors.electricBlue,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _periodCard(
                  label: secondLabel,
                  amount: secondTotal,
                  color: AppColors.emerald,
                ),
              ),
            ],
          ),

          const SizedBox(height: 25),

          SizedBox(
            height: 200,
            child: BarChart(
              BarChartData(
                maxY: maxY,
                minY: 0,
                alignment: BarChartAlignment.spaceAround,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: maxY / 4,
                  getDrawingHorizontalLine: (value) {
                    return FlLine(
                      color: AppColors.border,
                      strokeWidth: 1,
                    );
                  },
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 42,
                      getTitlesWidget: (value, meta) {
                        return Text(
                          value.toInt().toString(),
                          style: TextStyle(
                            fontSize: 9,
                            color: AppColors.textSecondary,
                          ),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        String label;

                        if (value.toInt() == 0) {
                          label = 'PÃ©riode 1';
                        } else if (value.toInt() == 1) {
                          label = 'PÃ©riode 2';
                        } else {
                          return const SizedBox.shrink();
                        }

                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  _barGroup(0, firstTotal, AppColors.electricBlue),
                  _barGroup(1, secondTotal, AppColors.emerald),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),
          const Divider(color: AppColors.border),
          const SizedBox(height: 15),

          Row(
            children: [
              Expanded(
                child: Text(
                  'Ã‰volution des dÃ©penses',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Icon(
                isIncrease
                    ? Icons.trending_up
                    : isDecrease
                    ? Icons.trending_down
                    : Icons.trending_flat,
                size: 19,
                color: changeColor,
              ),
              const SizedBox(width: 5),
              Text(
                firstTotal == 0
                    ? 'Pas de rÃ©fÃ©rence'
                    : '${isIncrease ? '+' : ''}${percentage.toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: changeColor,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Text(
            firstTotal == 0
                ? 'La premiÃ¨re pÃ©riode ne contient aucune dÃ©pense pour servir de rÃ©fÃ©rence.'
                : isIncrease
                ? 'Vos dÃ©penses ont augmentÃ© de ${formatMad(difference.abs())}.'
                : isDecrease
                ? 'Vos dÃ©penses ont diminuÃ© de ${formatMad(difference.abs())}.'
                : 'Vos dÃ©penses sont restÃ©es stables.',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _periodCard({
    required String label,
    required double amount,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            formatMad(amount),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  BarChartGroupData _barGroup(
      int x,
      double amount,
      Color color,
      ) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: amount,
          color: color,
          width: 35,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(8),
          ),
        ),
      ],
    );
  }
}
