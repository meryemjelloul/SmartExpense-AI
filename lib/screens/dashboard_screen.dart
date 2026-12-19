import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../intelligence/anomaly_service.dart';
import '../intelligence/prediction_service.dart';
import '../intelligence/recommendation_service.dart';
import '../services/budget_service.dart';
import '../utils/app_colors.dart';
import '../utils/category_icons.dart';
import '../utils/format.dart';
import '../widgets/budget_card.dart';
import '../widgets/edit_budget_dialog.dart';
import '../widgets/week_card.dart';

/// Écran « Accueil » : budget du mois, total dépensé, reste estimé,
/// prévisions locales, anomalies, recommandations et catégories principales.
class DashboardScreen extends StatefulWidget {
  final VoidCallback? onSeeAllCategories;

  const DashboardScreen({super.key, this.onSeeAllCategories});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final AnomalyService _anomalyService = AnomalyService();
  final RecommendationService _recommendationService = RecommendationService();
  final PredictionService _predictionService = PredictionService();

  DashboardData? data;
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
    final mois = BudgetService.monthKey(DateTime.now());
    final result = await BudgetService.loadDashboard(mois);
    final prediction = await _predictionService.predictEndOfMonth(mois);
    final anomalies = await _anomalyService.detectAnomaliesForMonth(mois);
    final recommendations = await _recommendationService.generateRecommendations(
      mois,
    );

    if (!mounted) return;
    setState(() {
      data = result;
      _prediction = prediction;
      _anomalies = anomalies;
      _recommendations = recommendations;
    });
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
                    onEdit: () {
                      showEditBudgetDialog(
                        context,
                        mois: d.mois,
                        current: d.budget?.montantLimite,
                      );
                    },
                  ),
                  BudgetAlertBanner(data: d),
                  WeekCard(data: d),
                  const SizedBox(height: 22),
                  _buildIntelligenceSection(context),
                  const SizedBox(height: 22),
                  buildCategoriesTitle(context),
                  const SizedBox(height: 10),
                  buildCategories(context, d),
                ],
              ),
            ),
          ],
        ),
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
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.of(context).padding.top + 12,
        20,
        24,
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
                onPressed: () => showAlerts(d),
                style: IconButton.styleFrom(backgroundColor: couleurCloche(d)),
                icon: Icon(
                  d.alerte == null && _anomalies.isEmpty
                      ? Icons.notifications_none
                      : Icons.notifications_active,
                  color: Colors.white,
                  size: 28,
                ),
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
          const Text(
            'Gérez intelligemment vos finances !',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
        ],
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
    final buffer = StringBuffer(
      alerte ?? 'Votre budget est sous contrôle.',
    );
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
        content: Text(
          buffer.toString(),
          style: const TextStyle(fontSize: 15),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  Widget buildCategoriesTitle(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'Catégories principales',
          style: TextStyle(
            color: _primaryText(context),
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (widget.onSeeAllCategories != null)
          GestureDetector(
            onTap: widget.onSeeAllCategories,
            child: const Text(
              'Voir tout →',
              style: TextStyle(
                color: AppColors.cyan,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  Widget buildCategories(BuildContext context, DashboardData d) {
    if (d.topCategories.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: _cardColor(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _borderColor(context)),
        ),
        child: Text(
          'Aucune dépense ce mois-ci',
          textAlign: TextAlign.center,
          style: TextStyle(color: _secondaryText(context)),
        ),
      );
    }

    return SizedBox(
      height: 126,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: d.topCategories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final c = d.topCategories[index];
          final color = AppColors.fromHex(c.couleur);
          return Container(
            width: 104,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _cardColor(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _borderColor(context)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: color.withValues(alpha: 0.15),
                  child: Icon(iconFromName(c.icone), color: color),
                ),
                const SizedBox(height: 8),
                Text(
                  c.nom,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _primaryText(context),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                Text(
                  formatMad(c.total),
                  style: TextStyle(
                    color: _secondaryText(context),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}