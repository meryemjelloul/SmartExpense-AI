
import 'package:flutter/material.dart';

import '../../../utils/app_colors.dart';
import '../repositories/history_repository.dart';
import '../utils/history_utils.dart';
import '../widgets/category_chart.dart';
import '../widgets/period_comparison.dart';
import 'history_screen.dart';

class StatisticsScreen extends StatefulWidget {
  final ValueChanged<Map<String, dynamic>>? onCategoryTap;

  const StatisticsScreen({
    super.key,
    this.onCategoryTap,
  });

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  final HistoryRepository _repository = HistoryRepository();

  late DateTime _startDate;
  late DateTime _endDate;
  String _selectedPeriod = 'month';

  late Future<Map<String, dynamic>> _statisticsFuture;
  void _changePeriod(String period) {
    final now = DateTime.now();

    DateTime start;
    DateTime end = DateTime(now.year, now.month, now.day);

    switch (period) {
      case 'week':
      // Lundi de la semaine actuelle
        start = end.subtract(
          Duration(days: end.weekday - 1),
        );
        break;

      case 'month':
      // Premier jour du mois actuel
        start = DateTime(now.year, now.month, 1);
        break;

      default:
        return;
    }

    setState(() {
      _selectedPeriod = period;
      _startDate = start;
      _endDate = end;
      _statisticsFuture = _loadStatistics();
    });
  }
  @override
  void initState() {
    super.initState();

    final now = DateTime.now();

    _startDate = DateTime(now.year, now.month, 1);
    _endDate = DateTime(now.year, now.month, now.day);

    HistoryRepository.changes.addListener(_refreshStatistics);

    _statisticsFuture = _loadStatistics();
  }
  @override
  void dispose() {
    HistoryRepository.changes.removeListener(_refreshStatistics);
    super.dispose();
  }

  Future<Map<String, dynamic>> _loadStatistics() async {
    final categories = await _repository.getExpensesByCategory(
      startDate: _startDate,
      endDate: _endDate,
    );

    final total = categories.fold<double>(
      0,
          (sum, category) =>
      sum + ((category['total'] as num?)?.toDouble() ?? 0),
    );

    // Calcul de la pÃ©riode prÃ©cÃ©dente de mÃªme durÃ©e.
    final numberOfDays =
        _endDate.difference(_startDate).inDays + 1;

    final previousEnd = _startDate.subtract(
      const Duration(days: 1),
    );

    final previousStart = previousEnd.subtract(
      Duration(days: numberOfDays - 1),
    );

    final comparison = await _repository.comparePeriods(
      firstStart: previousStart,
      firstEnd: previousEnd,
      secondStart: _startDate,
      secondEnd: _endDate,
    );

    return {
      'categories': categories,
      'total': total,
      'comparison': comparison,
      'previousStart': previousStart,
      'previousEnd': previousEnd,
    };
  }

  void _refreshStatistics() {
    if (!mounted) return;

    setState(() {
      _statisticsFuture = _loadStatistics();
    });
  }
  Future<void> _selectPeriod() async {
    final selectedRange = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(
        start: _startDate,
        end: _endDate,
      ),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      helpText: 'SÃ©lectionner une pÃ©riode',
      cancelText: 'Annuler',
      confirmText: 'Valider',
      saveText: 'Valider',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppColors.navy,
              onPrimary: AppColors.white,
              surface: AppColors.white,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (selectedRange == null) return;

    setState(() {
      _selectedPeriod = 'custom';
      _startDate = selectedRange.start;
      _endDate = selectedRange.end;
      _statisticsFuture = _loadStatistics();
    });
  }

  String _periodLabel(DateTime start, DateTime end) {
    return '${formatShortDate(start)} - ${formatShortDate(end)}';
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.headerEnd,
      body: Column(
        children: [
          _buildHeader(),

          Expanded(
            child: Container(
              decoration: const BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
              ),
              child: FutureBuilder<Map<String, dynamic>>(
                future: _statisticsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState ==
                      ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.emerald,
                      ),
                    );
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 45,
                              color: AppColors.expense,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Impossible de charger les statistiques.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${snapshot.error}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 15),
                            ElevatedButton(
                              onPressed: _refreshStatistics,
                              child: const Text('RÃ©essayer'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final data = snapshot.data!;

                  final categories =
                  data['categories'] as List<Map<String, dynamic>>;

                  final total = data['total'] as double;

                  final comparison =
                  data['comparison'] as Map<String, double>;

                  final previousStart =
                  data['previousStart'] as DateTime;

                  final previousEnd =
                  data['previousEnd'] as DateTime;

                  return RefreshIndicator(
                    color: AppColors.emerald,
                    onRefresh: () async {
                      _refreshStatistics();
                      await _statisticsFuture;
                    },
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildPeriodSelector(),

                          const SizedBox(height: 20),

                          _buildTotalCard(total),

                          const SizedBox(height: 22),

                          CategoryChart(
                            categories: categories,
                            onCategoryTap: (category) {
                              widget.onCategoryTap?.call(category);
                            },
                          ),
                          const SizedBox(height: 20),

                          PeriodComparison(
                            comparison: comparison,
                            firstLabel: _periodLabel(
                              previousStart,
                              previousEnd,
                            ),
                            secondLabel: _periodLabel(
                              _startDate,
                              _endDate,
                            ),
                          ),

                          const SizedBox(height: 20),

                          _buildCategorySummary(categories),

                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.navy,
            AppColors.headerEnd,
          ],
        ),
      ),
      child: Stack(
        children: [
          // Halo turquoise dÃ©coratif
          Positioned(
            right: -60,
            top: -40,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.emerald.withValues(alpha: 0.35),
                    AppColors.emerald.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),

          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 30),
              child: Row(
                children: [
                  const Icon(
                    Icons.analytics_rounded,
                    color: AppColors.white,
                    size: 28,
                  ),

                  const SizedBox(width: 12),

                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Statistiques',
                          style: TextStyle(
                            color: AppColors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Analysez vos dÃ©penses',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),

                  IconButton(
                    tooltip: 'Actualiser',
                    onPressed: _refreshStatistics,
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: AppColors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }


  Widget _buildPeriodSelector() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.calendar_month_rounded,
                color: AppColors.emerald,
                size: 20,
              ),
              SizedBox(width: 8),
              Text(
                'PÃ©riode dâ€™analyse',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),

          const SizedBox(height: 15),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _periodChip(
                label: 'Cette semaine',
                value: 'week',
                onTap: () => _changePeriod('week'),
              ),
              _periodChip(
                label: 'Ce mois',
                value: 'month',
                onTap: () => _changePeriod('month'),
              ),
              _periodChip(
                label: 'PersonnalisÃ©e',
                value: 'custom',
                onTap: _selectPeriod,
              ),
            ],
          ),

          const SizedBox(height: 15),

          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.date_range_rounded,
                  color: AppColors.navy,
                  size: 19,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _periodLabel(_startDate, _endDate),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.success,
                  size: 18,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _periodChip({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    final isSelected = _selectedPeriod == value;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 13,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.navy
              : AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? AppColors.navy
                : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: isSelected
                ? AppColors.white
                : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }


  Widget _buildTotalCard(double total) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: AppColors.mainGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withOpacity(0.18),
            blurRadius: 15,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_outlined,
                color: Colors.white,
                size: 22,
              ),
              const SizedBox(width: 9),
              Text(
                'Total des dÃ©penses',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.85),
                  fontSize: 13,
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          Text(
            formatMad(total),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'Du ${formatLongDate(_startDate)} au ${formatLongDate(_endDate)}',
            style: TextStyle(
              color: Colors.white.withOpacity(0.80),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategorySummary(
      List<Map<String, dynamic>> categories,
      ) {
    final sortedCategories = [...categories];

    sortedCategories.sort(
          (a, b) => ((b['total'] as num?) ?? 0).compareTo(
        (a['total'] as num?) ?? 0,
      ),
    );

    final topCategory =
    sortedCategories.isEmpty ? null : sortedCategories.first;

    final totalExpenses = categories.fold<double>(
      0,
          (sum, category) =>
      sum + ((category['total'] as num?) ?? 0).toDouble(),
    );

    final topAmount = topCategory == null
        ? 0.0
        : ((topCategory['total'] as num?) ?? 0).toDouble();

    final percentage = totalExpenses > 0
        ? (topAmount / totalExpenses) * 100
        : 0.0;

    final categoryName =
        topCategory?['nom_categorie']?.toString() ?? 'Aucune';

    final topCategoryColor = topCategory == null
        ? AppColors.textSecondary
        : categoryColor(topCategory['couleur']);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'RÃ©sumÃ© des dÃ©penses',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),

          const SizedBox(height: 18),

          _summaryRow(
            icon: Icons.category_outlined,
            label: 'CatÃ©gories utilisÃ©es',
            value: '${categories.length}',
          ),

          const SizedBox(height: 18),

          const Divider(height: 1),

          const SizedBox(height: 18),

          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: topCategoryColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.emoji_events_outlined,
                  color: topCategoryColor,
                  size: 25,
                ),
              ),

              const SizedBox(width: 13),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'CatÃ©gorie la plus coÃ»teuse',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      categoryName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),

              Text(
                formatMad(topAmount),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: topCategoryColor,
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: percentage / 100,
              minHeight: 9,
              backgroundColor: AppColors.background,
              valueColor: AlwaysStoppedAnimation<Color>(topCategoryColor),
            ),
          ),

          const SizedBox(height: 9),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Part dans les dÃ©penses',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                '${percentage.toStringAsFixed(1)} %',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Icon(
          icon,
          color: AppColors.emerald,
          size: 20,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppColors.navy,
            ),
          ),
        ),
      ],
    );
  }
}

