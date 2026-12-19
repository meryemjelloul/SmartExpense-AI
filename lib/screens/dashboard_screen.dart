import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../intelligence/anomaly_service.dart';
import '../intelligence/prediction_service.dart';
import '../intelligence/recommendation_service.dart';
import '../models/expense.dart';
import '../models/planned_expense.dart';
import '../services/budget_service.dart';
import '../services/planned_expense_service.dart';
import '../utils/app_colors.dart';
import '../utils/category_icons.dart';
import '../utils/format.dart';
import '../widgets/budget_card.dart';
import '../widgets/edit_budget_dialog.dart';
import '../widgets/header_waves.dart';
import '../widgets/week_card.dart';
import 'planned_expenses/planned_expenses_screen.dart';

/// Écran Accueil : budget, épargne, dépenses planifiées, analyses locales et transactions récentes.
class DashboardScreen extends StatefulWidget {
  final VoidCallback? onSeeAllTransactions;
  final VoidCallback? onSeeAllCategories;
  final VoidCallback? onOpenSavings;

  const DashboardScreen({
    super.key,
    this.onSeeAllTransactions,
    this.onSeeAllCategories,
    this.onOpenSavings,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final PlannedExpenseService _plannedExpenseService = PlannedExpenseService();
  final AnomalyService _anomalyService = AnomalyService();
  final RecommendationService _recommendationService = RecommendationService();
  final PredictionService _predictionService = PredictionService();

  DashboardData? data;
  List<PlannedExpense> plannedExpenses = [];
  bool isLoadingPlannedExpenses = true;
  MonthPrediction? _prediction;
  List<ExpenseAnomaly> _anomalies = const [];
  List<RecommendationItem> _recommendations = const [];

  @override
  void initState() {
    super.initState();
    loadData();
    DatabaseHelper.dataVersion.addListener(loadData);
  }

  @override
  void dispose() {
    DatabaseHelper.dataVersion.removeListener(loadData);
    super.dispose();
  }

  Future<void> loadData() async {
    try {
      final mois = BudgetService.monthKey(DateTime.now());
      final dashResult = await BudgetService.loadDashboard(mois);

      List<PlannedExpense> pending = const [];
      try {
        pending = await _plannedExpenseService.getPending();
      } catch (_) {}

      final prediction = await _predictionService.predictEndOfMonth(mois);
      final anomalies = await _anomalyService.detectAnomaliesForMonth(mois);
      final recommendations = await _recommendationService
          .generateRecommendations(mois);

      if (!mounted) return;
      setState(() {
        data = dashResult;
        plannedExpenses = pending;
        isLoadingPlannedExpenses = false;
        _prediction = prediction;
        _anomalies = anomalies;
        _recommendations = recommendations;
      });
    } catch (e) {
      debugPrint('Erreur chargement Dashboard : $e');
      if (!mounted) return;
      setState(() {
        isLoadingPlannedExpenses = false;
      });
    }
  }

  List<PlannedExpense> get _expensesToRemind {
    final today = DateUtils.dateOnly(DateTime.now());
    return plannedExpenses.where((expense) {
      if (expense.statut != 'a_payer') return false;
      final notificationDate = DateTime.tryParse(
        expense.dateNotification ?? '',
      );
      if (notificationDate == null) return false;
      final reminderDay = DateUtils.dateOnly(notificationDate);
      return !reminderDay.isAfter(today);
    }).toList();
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

  void _showPlannedExpenseReminders() {
    final reminders = _expensesToRemind;
    if (reminders.isEmpty) return;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.notifications_active_rounded,
                color: AppColors.expense,
                size: 25,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Dépenses à payer',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.expense.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${reminders.length}',
                  style: const TextStyle(
                    color: AppColors.expense,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Vous avez des paiements à effectuer.',
                    style: TextStyle(
                      color: _secondaryText(context),
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: reminders.length,
                    separatorBuilder: (_, _) =>
                        Divider(color: _borderColor(context), height: 18),
                    itemBuilder: (context, index) {
                      final expense = reminders[index];
                      final date = DateTime.tryParse(
                        expense.dateNotification ?? '',
                      );
                      final formattedDate = date == null
                          ? ''
                          : '${date.day.toString().padLeft(2, '0')}/'
                                '${date.month.toString().padLeft(2, '0')}/'
                                '${date.year}';

                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppColors.expense.withValues(alpha: 0.10),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.warning_amber_rounded,
                              color: AppColors.expense,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  expense.description,
                                  style: TextStyle(
                                    color: _primaryText(context),
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  formatMad(expense.montant),
                                  style: const TextStyle(
                                    color: AppColors.expense,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Date du rappel : $formattedDate',
                                  style: TextStyle(
                                    color: _secondaryText(context),
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Fermer'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navy,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () {
                Navigator.pop(dialogContext);
                _openPlannedExpenses();
              },
              child: const Text('Voir les dépenses'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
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
        onRefresh: loadData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            buildHeader(d),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BudgetCard(
                    data: d,
                    onEdit: () async {
                      final saved = await showEditBudgetDialog(
                        context,
                        mois: d.mois,
                        current: d.budget?.montantLimite,
                      );
                      if (!mounted) return;
                      if (saved) await loadData();
                    },
                  ),
                  BudgetAlertBanner(data: d),
                  WeekCard(data: d),
                  if (widget.onOpenSavings != null) ...[
                    const SizedBox(height: 18),
                    _buildSavingsCard(),
                  ],
                  const SizedBox(height: 18),
                  _buildPlannedExpensesCard(context),
                  const SizedBox(height: 20),
                  _buildIntelligenceSection(context),
                  const SizedBox(height: 20),
                  buildRecent(context, d),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSavingsCard() {
    return InkWell(
      onTap: widget.onOpenSavings,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 12, 18, 12),
        decoration: BoxDecoration(
          gradient: AppColors.mainGradient,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: AppColors.navy.withValues(alpha: 0.12),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            Image.asset(
              'assets/images/im_big.png',
              width: 84,
              height: 84,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const SizedBox(
                width: 64,
                height: 64,
                child: Icon(Icons.savings_rounded, color: Colors.white, size: 42),
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mon épargne',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Gérez vos objectifs et vos défis',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              color: Colors.white,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlannedExpensesCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: BoxDecoration(
        color: _cardColor(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor(context)),
        boxShadow: Theme.of(context).brightness == Brightness.dark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x14061B49),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Dépenses planifiées',
                  style: TextStyle(
                    color: _primaryText(context),
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              GestureDetector(
                onTap: _openPlannedExpenses,
                child: const Text(
                  'Voir tout →',
                  style: TextStyle(
                    color: AppColors.cyan,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (isLoadingPlannedExpenses)
            const Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(color: AppColors.emerald),
            )
          else if (plannedExpenses.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Aucune dépense planifiée',
                style: TextStyle(color: _secondaryText(context), fontSize: 13),
              ),
            )
          else
            ...plannedExpenses
                .take(3)
                .map((e) => _buildPlannedExpenseTile(context, e)),
        ],
      ),
    );
  }

  Future<void> _openPlannedExpenses() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PlannedExpensesScreen()),
    );
    if (!mounted) return;
    await loadData();
  }

  Widget _buildPlannedExpenseTile(
    BuildContext context,
    PlannedExpense expense,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _bgColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor(context)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppColors.cyan.withValues(alpha: 0.12),
            child: const Icon(Icons.event_note_rounded, color: AppColors.cyan),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  expense.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _primaryText(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'À payer le ${formatDate(expense.datePrevue)}',
                  style: TextStyle(
                    color: _secondaryText(context),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatMad(expense.montant),
            style: const TextStyle(
              color: AppColors.warning,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIntelligenceSection(BuildContext context) {
    final prediction = _prediction;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Analyses locales',
                style: TextStyle(
                  color: _primaryText(context),
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.electricBlue.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Hors-ligne',
                style: TextStyle(
                  color: AppColors.electricBlue,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (prediction != null) _buildPredictionCard(context, prediction),
        if (_anomalies.isNotEmpty) ...[
          const SizedBox(height: 10),
          _buildAnomaliesCard(context),
        ],
        if (_recommendations.isNotEmpty) ...[
          const SizedBox(height: 10),
          _buildRecommendationsCard(context),
        ],
      ],
    );
  }

  Widget _buildPredictionCard(BuildContext context, MonthPrediction pred) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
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
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.cyan.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.trending_up_rounded,
                  color: AppColors.cyan,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Prévision de fin de mois',
                  style: TextStyle(
                    color: _primaryText(context),
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
              if (pred.hasEnoughData)
                Text(
                  formatMad(pred.estimatedEndOfMonth),
                  style: const TextStyle(
                    color: AppColors.cyan,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            pred.message,
            style: TextStyle(color: _primaryText(context), fontSize: 13),
          ),
          const SizedBox(height: 6),
          Text(
            pred.disclaimer,
            style: TextStyle(color: _secondaryText(context), fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildAnomaliesCard(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.insights_rounded,
                color: AppColors.warning,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'Dépense(s) inhabituelle(s) détectée(s)',
                style: TextStyle(
                  color: _primaryText(context),
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ..._anomalies.take(2).map(
            (a) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '• ${a.expense.description} : ${a.message}',
                style: TextStyle(color: _primaryText(context), fontSize: 12.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecommendationsCard(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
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
              const Icon(
                Icons.lightbulb_outline_rounded,
                color: AppColors.emerald,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'Recommandations personnalisées',
                style: TextStyle(
                  color: _primaryText(context),
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ..._recommendations.map((rec) {
            final color = switch (rec.severity) {
              RecommendationSeverity.attention => AppColors.warning,
              RecommendationSeverity.positif => AppColors.emerald,
              RecommendationSeverity.info => AppColors.electricBlue,
            };
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rec.message,
                          style: TextStyle(
                            color: _primaryText(context),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          rec.justification,
                          style: TextStyle(
                            color: _secondaryText(context),
                            fontSize: 11,
                          ),
                        ),
                      ],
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

  Widget buildHeader(DashboardData d) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        gradient: AppColors.mainGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: HeaderWaves()),
          Positioned(
            right: 14,
            bottom: 12,
            child: Image.asset(
              'assets/images/im_wallet.png',
              width: 96,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.of(context).padding.top + 12,
              20,
              55,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.account_balance_wallet,
                      color: Colors.white,
                      size: 30,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'SmartExpense AI',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Notifications',
                      onPressed: () {
                        if (_expensesToRemind.isNotEmpty) {
                          _showPlannedExpenseReminders();
                        } else {
                          showAlerts(d);
                        }
                      },
                      style: IconButton.styleFrom(
                        backgroundColor: couleurCloche(d),
                      ),
                      icon: _buildNotificationBell(d),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  'Bonjour 👋',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                const Padding(
                  padding: EdgeInsets.only(right: 100),
                  child: Text(
                    'Gérez intelligemment vos finances !',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationBell(DashboardData d) {
    final hasAlerts =
        _expensesToRemind.isNotEmpty ||
        d.alerte != null ||
        _anomalies.isNotEmpty;

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: Colors.transparent,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white70, width: 2),
      ),
      child: Center(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const Icon(
              Icons.notifications_none_rounded,
              color: Colors.white,
              size: 28,
            ),
            if (hasAlerts)
              Positioned(
                right: -2,
                top: -2,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    color: AppColors.navy,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Color couleurCloche(DashboardData d) {
    if (d.depasse) return AppColors.expense;
    if (d.proche || _anomalies.isNotEmpty) return AppColors.warning;
    return Colors.transparent;
  }

  void showAlerts(DashboardData d) {
    final alerte = d.alerte;
    final color = alerte == null ? AppColors.emerald : budgetStatusColor(d);
    final buffer = StringBuffer(alerte ?? 'Votre budget est sous contrôle.');
    if (_anomalies.isNotEmpty) {
      buffer.write(
        '\n\n${_anomalies.length} dépense(s) inhabituelle(s) détectée(s) ce mois-ci.',
      );
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(
              alerte == null && _anomalies.isEmpty
                  ? Icons.check_circle
                  : Icons.error,
              color: color,
            ),
            const SizedBox(width: 10),
            const Text(
              'Notifications',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Text(buffer.toString(), style: const TextStyle(fontSize: 15)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  Widget buildRecentTitle(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'Transactions récentes',
          style: TextStyle(
            color: _primaryText(context),
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (widget.onSeeAllTransactions != null)
          GestureDetector(
            onTap: widget.onSeeAllTransactions,
            child: const Text(
              'Voir plus →',
              style: TextStyle(
                color: AppColors.cyan,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  Widget buildRecent(BuildContext context, DashboardData d) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: BoxDecoration(
        color: _cardColor(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor(context)),
        boxShadow: Theme.of(context).brightness == Brightness.dark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x14061B49),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: Column(
        children: [
          buildRecentTitle(context),
          const SizedBox(height: 12),
          if (d.recentes.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Aucune transaction',
                style: TextStyle(color: _secondaryText(context)),
              ),
            )
          else
            ...d.recentes.map((e) => buildExpenseTile(context, e)),
        ],
      ),
    );
  }

  Widget buildExpenseTile(BuildContext context, Expense e) {
    final color = AppColors.fromHex(e.couleur);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _bgColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor(context)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.15),
            child: Icon(iconFromName(e.icone), color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _primaryText(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${formatDate(e.dateDepense)} • ${e.nomCategorie ?? ''}',
                  style: TextStyle(
                    color: _secondaryText(context),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '- ${formatMad(e.montant)}',
            style: const TextStyle(
              color: AppColors.expense,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}