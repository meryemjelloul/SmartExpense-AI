import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../services/budget_service.dart';
import '../services/statistics_service.dart';
import '../utils/app_colors.dart';
import '../utils/category_icons.dart';
import '../utils/format.dart';

/// Écran Statistiques : répartition par catégorie, catégorie dominante,
/// comparaison entre périodes et évolution mensuelle depuis SQLite.
class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  String _selectedMonth = BudgetService.monthKey(DateTime.now());
  StatisticsPeriod _period = StatisticsPeriod.month;
  StatisticsData? _data;
  int _touchedPieIndex = -1;

  @override
  void initState() {
    super.initState();
    _loadData();
    DatabaseHelper.dataVersion.addListener(_loadData);
  }

  @override
  void dispose() {
    DatabaseHelper.dataVersion.removeListener(_loadData);
    super.dispose();
  }

  Future<void> _loadData() async {
    final result = await StatisticsService.loadStatistics(
      mois: _selectedMonth,
      period: _period,
    );
    if (!mounted) return;
    setState(() {
      _data = result;
      _touchedPieIndex = -1;
    });
  }

  String _shortMonth(String mois) {
    final parts = mois.split('-');
    if (parts.length != 2) return mois;
    const labels = [
      'Jan',
      'Fév',
      'Mar',
      'Avr',
      'Mai',
      'Jun',
      'Jul',
      'Aoû',
      'Sep',
      'Oct',
      'Nov',
      'Déc',
    ];
    final m = int.tryParse(parts[1]) ?? 1;
    return labels[(m - 1).clamp(0, 11)];
  }

  Color _bgColor(BuildContext context) {
    final theme = Theme.of(context);
    return theme.brightness == Brightness.dark
        ? theme.scaffoldBackgroundColor
        : AppColors.background;
  }

  Color _cardColor(BuildContext context) {
    final theme = Theme.of(context);
    return theme.brightness == Brightness.dark
        ? theme.colorScheme.surface
        : AppColors.white;
  }

  Color _borderColor(BuildContext context) {
    final theme = Theme.of(context);
    return theme.brightness == Brightness.dark
        ? theme.colorScheme.outlineVariant
        : AppColors.border;
  }

  Color _primaryText(BuildContext context) {
    final theme = Theme.of(context);
    return theme.brightness == Brightness.dark
        ? theme.colorScheme.onSurface
        : AppColors.textPrimary;
  }

  Color _secondaryText(BuildContext context) {
    final theme = Theme.of(context);
    return theme.brightness == Brightness.dark
        ? theme.colorScheme.onSurfaceVariant
        : AppColors.textSecondary;
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    if (d == null) {
      return Scaffold(
        backgroundColor: _bgColor(context),
        body: const Center(
          child: CircularProgressIndicator(color: AppColors.emerald),
        ),
      );
    }

    return Scaffold(
      backgroundColor: _bgColor(context),
      body: RefreshIndicator(
        color: AppColors.emerald,
        onRefresh: _loadData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            _buildHeader(d),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildKpiGrid(context, d),
                  if (d.period == StatisticsPeriod.month) ...[
                    const SizedBox(height: 16),
                    _buildPeriodComparisonCard(context, d),
                  ],
                  const SizedBox(height: 16),
                  if (d.expenseCount == 0)
                    _buildEmptyState(context)
                  else ...[
                    if (d.dominantCategory != null) ...[
                      _buildDominantCategoryCard(context, d.dominantCategory!),
                      const SizedBox(height: 16),
                    ],
                    _buildCategoryPieCard(context, d),
                    const SizedBox(height: 16),
                    _buildCategoryBreakdownCard(context, d),
                  ],
                  const SizedBox(height: 16),
                  _buildMonthlyTrendCard(context, d),
                  if (d.period == StatisticsPeriod.month &&
                      d.dailySpending.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _buildDailySpendingCard(context, d),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(StatisticsData d) {
    final months = d.availableMonths.contains(_selectedMonth)
        ? d.availableMonths
        : [_selectedMonth, ...d.availableMonths];

    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.of(context).padding.top + 14,
        20,
        22,
      ),
      decoration: const BoxDecoration(
        gradient: AppColors.mainGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.bar_chart_rounded,
                color: Colors.white,
                size: 28,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Statistiques',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedMonth,
                    dropdownColor: AppColors.navy,
                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    items: months
                        .map(
                          (m) => DropdownMenuItem<String>(
                            value: m,
                            child: Text(monthLabel(m)),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedMonth = value);
                        _loadData();
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _periodButton(
                label: 'Ce mois',
                selected: _period == StatisticsPeriod.month,
                onTap: () {
                  if (_period == StatisticsPeriod.month) return;
                  setState(() => _period = StatisticsPeriod.month);
                  _loadData();
                },
              ),
              const SizedBox(width: 10),
              _periodButton(
                label: '6 derniers mois',
                selected: _period == StatisticsPeriod.last6Months,
                onTap: () {
                  if (_period == StatisticsPeriod.last6Months) return;
                  setState(() => _period = StatisticsPeriod.last6Months);
                  _loadData();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _periodButton({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? Colors.white
                : Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: selected ? AppColors.navy : Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKpiGrid(BuildContext context, StatisticsData d) {
    final variation = d.variationVsPreviousMonth;
    String? deltaLabel;
    Color deltaColor = _secondaryText(context);
    if (d.period == StatisticsPeriod.month && variation != null) {
      final sign = variation >= 0 ? '+' : '';
      deltaLabel = '$sign${variation.toStringAsFixed(0)}% vs mois préc.';
      deltaColor = variation > 0 ? AppColors.expense : AppColors.success;
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _kpiCard(
                context,
                title: 'Total dépensé',
                value: formatMad(d.totalDepenses),
                subtitle: deltaLabel,
                subtitleColor: deltaColor,
                icon: Icons.account_balance_wallet_rounded,
                iconColor: AppColors.electricBlue,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _kpiCard(
                context,
                title: 'Transactions',
                value: '${d.expenseCount}',
                subtitle: d.period == StatisticsPeriod.month
                    ? monthLabel(d.selectedMonth)
                    : 'Sur 6 mois',
                subtitleColor: _secondaryText(context),
                icon: Icons.receipt_long_rounded,
                iconColor: AppColors.cyan,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _kpiCard(
                context,
                title: 'Dépense moyenne',
                value: formatMad(d.averageExpense),
                icon: Icons.analytics_outlined,
                iconColor: AppColors.emerald,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _kpiCard(
                context,
                title: 'Plus grosse dépense',
                value: formatMad(d.maxExpense),
                icon: Icons.trending_up_rounded,
                iconColor: AppColors.warning,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _kpiCard(
    BuildContext context, {
    required String title,
    required String value,
    String? subtitle,
    Color? subtitleColor,
    required IconData icon,
    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardColor(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderColor(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 18),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _secondaryText(context),
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              color: _primaryText(context),
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                color: subtitleColor ?? _secondaryText(context),
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPeriodComparisonCard(BuildContext context, StatisticsData d) {
    final prevMonth = BudgetService.shiftMonth(d.selectedMonth, -1);
    final diff = d.differenceVsPreviousMonth;
    final variation = d.variationVsPreviousMonth;
    final String summary;
    final Color badgeColor;

    if (d.previousMonthTotal <= 0 && d.totalDepenses <= 0) {
      summary = 'Aucune dépense sur les deux périodes comparées.';
      badgeColor = _secondaryText(context);
    } else if (d.previousMonthTotal <= 0) {
      summary =
          'Aucune dépense enregistrée en ${monthLabel(prevMonth)} pour comparer.';
      badgeColor = AppColors.cyan;
    } else {
      final sign = diff >= 0 ? '+' : '-';
      final pct = variation == null
          ? ''
          : ' (${variation >= 0 ? '+' : ''}${variation.toStringAsFixed(1)}%)';
      summary =
          '$sign${formatMad(diff.abs())}$pct par rapport à ${monthLabel(prevMonth)} (${formatMad(d.previousMonthTotal)}).';
      badgeColor = diff > 0 ? AppColors.expense : AppColors.success;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _cardColor(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderColor(context)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.compare_arrows_rounded, color: badgeColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Comparaison entre périodes',
                  style: TextStyle(
                    color: _primaryText(context),
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  summary,
                  style: TextStyle(
                    color: _secondaryText(context),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDominantCategoryCard(BuildContext context, CategoryStat top) {
    final color = AppColors.fromHex(top.couleur);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _cardColor(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: color.withValues(alpha: 0.15),
            child: Icon(iconFromName(top.icone), color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Catégorie la plus coûteuse',
                  style: TextStyle(
                    color: _secondaryText(context),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  top.nomCategorie,
                  style: TextStyle(
                    color: _primaryText(context),
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatMad(top.total),
                style: TextStyle(
                  color: _primaryText(context),
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
              Text(
                '${top.percentage.toStringAsFixed(1)}%',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _cardColor(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor(context)),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.pie_chart_outline_rounded,
            color: AppColors.cyan,
            size: 44,
          ),
          const SizedBox(height: 10),
          Text(
            'Aucune dépense sur cette période',
            style: TextStyle(
              color: _primaryText(context),
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Ajoutez des dépenses ou sélectionnez un autre mois.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _secondaryText(context), fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryPieCard(BuildContext context, StatisticsData d) {
    final stats = d.categoryStats;
    final touched = _touchedPieIndex >= 0 && _touchedPieIndex < stats.length
        ? stats[_touchedPieIndex]
        : null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardColor(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Répartition par catégorie',
            style: TextStyle(
              color: _primaryText(context),
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 210,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: 52,
                    pieTouchData: PieTouchData(
                      touchCallback: (event, response) {
                        if (!event.isInterestedForInteractions ||
                            response == null ||
                            response.touchedSection == null) {
                          if (_touchedPieIndex != -1) {
                            setState(() => _touchedPieIndex = -1);
                          }
                          return;
                        }
                        setState(() {
                          _touchedPieIndex =
                              response.touchedSection!.touchedSectionIndex;
                        });
                      },
                    ),
                    sections: List.generate(stats.length, (i) {
                      final s = stats[i];
                      final isTouched = i == _touchedPieIndex;
                      final color = AppColors.fromHex(s.couleur);
                      return PieChartSectionData(
                        value: s.total,
                        color: color,
                        radius: isTouched ? 54 : 46,
                        title: s.percentage >= 8
                            ? '${s.percentage.toStringAsFixed(0)}%'
                            : '',
                        titleStyle: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      );
                    }),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      touched?.nomCategorie ?? 'Total',
                      style: TextStyle(
                        color: _secondaryText(context),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatMad(touched?.total ?? d.totalDepenses),
                      style: TextStyle(
                        color: _primaryText(context),
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryBreakdownCard(BuildContext context, StatisticsData d) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardColor(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Détail par catégorie',
            style: TextStyle(
              color: _primaryText(context),
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          ...d.categoryStats.map((stat) {
            final color = AppColors.fromHex(stat.couleur);
            final ratio = (stat.percentage / 100).clamp(0.0, 1.0);
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: color.withValues(alpha: 0.14),
                        child: Icon(
                          iconFromName(stat.icone),
                          color: color,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              stat.nomCategorie,
                              style: TextStyle(
                                color: _primaryText(context),
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              '${stat.count} dépense(s)',
                              style: TextStyle(
                                color: _secondaryText(context),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatMad(stat.total),
                            style: TextStyle(
                              color: _primaryText(context),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            '${stat.percentage.toStringAsFixed(1)}%',
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 7,
                      backgroundColor: _borderColor(context),
                      valueColor: AlwaysStoppedAnimation(color),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildMonthlyTrendCard(BuildContext context, StatisticsData d) {
    final points = d.monthlyTrend;
    double maxY = 100;
    for (final p in points) {
      maxY = math.max(maxY, p.totalDepenses);
      if (p.budgetLimite != null) {
        maxY = math.max(maxY, p.budgetLimite!);
      }
    }
    maxY *= 1.2;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardColor(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Évolution sur 6 mois',
            style: TextStyle(
              color: _primaryText(context),
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Dépenses réelles (bleu) vs budget mensuel (vert)',
            style: TextStyle(color: _secondaryText(context), fontSize: 12),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 200,
            child: BarChart(
              BarChartData(
                maxY: maxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: _borderColor(context),
                    strokeWidth: 1,
                  ),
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
                      reservedSize: 44,
                      getTitlesWidget: (value, meta) => SideTitleWidget(
                        meta: meta,
                        child: Text(
                          value.toInt().toString(),
                          style: TextStyle(
                            color: _secondaryText(context),
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= points.length) {
                          return const SizedBox.shrink();
                        }
                        return SideTitleWidget(
                          meta: meta,
                          child: Text(
                            _shortMonth(points[idx].mois),
                            style: TextStyle(
                              color: _secondaryText(context),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: List.generate(points.length, (i) {
                  final p = points[i];
                  return BarChartGroupData(
                    x: i,
                    barsSpace: 4,
                    barRods: [
                      BarChartRodData(
                        toY: p.totalDepenses,
                        width: 12,
                        color: AppColors.electricBlue,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(5),
                        ),
                      ),
                      if (p.budgetLimite != null)
                        BarChartRodData(
                          toY: p.budgetLimite!,
                          width: 12,
                          color: AppColors.emerald.withValues(alpha: 0.75),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(5),
                          ),
                        ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDailySpendingCard(BuildContext context, StatisticsData d) {
    final points = d.dailySpending;
    double maxY = 50;
    for (final p in points) {
      maxY = math.max(maxY, p.total);
    }
    maxY *= 1.2;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardColor(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Dépenses par jour · ${monthLabel(d.selectedMonth)}',
            style: TextStyle(
              color: _primaryText(context),
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 180,
            child: BarChart(
              BarChartData(
                maxY: maxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: _borderColor(context),
                    strokeWidth: 1,
                  ),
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
                      getTitlesWidget: (value, meta) => SideTitleWidget(
                        meta: meta,
                        child: Text(
                          value.toInt().toString(),
                          style: TextStyle(
                            color: _secondaryText(context),
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= points.length) {
                          return const SizedBox.shrink();
                        }
                        return SideTitleWidget(
                          meta: meta,
                          child: Text(
                            '${points[idx].day}',
                            style: TextStyle(
                              color: _secondaryText(context),
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: List.generate(points.length, (i) {
                  return BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: points[i].total,
                        width: 14,
                        color: AppColors.cyan,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(5),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}