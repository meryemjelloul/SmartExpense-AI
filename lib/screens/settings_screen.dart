import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/training_data.dart';
import '../database/database_helper.dart';
import '../ml/classification_metrics.dart';
import '../models/budget.dart';
import '../services/budget_service.dart';
import '../services/category_service.dart';
import '../services/expense_service.dart';
import '../services/learning_service.dart';
import '../services/preferences_service.dart';
import '../utils/app_colors.dart';
import '../utils/format.dart';
import '../widgets/edit_budget_dialog.dart';
import 'settings/categories_management_screen.dart';
import 'settings/rules_management_screen.dart';

/// Écran Paramètres : gestion des catégories, règles IA, évaluation ML,
/// budgets mensuels, thème clair/sombre, préférences locales et export CSV.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final CategoryService _categoryService = CategoryService();
  final ExpenseService _expenseService = ExpenseService();

  int _categoryCount = 0;
  int _ruleCount = 0;
  List<Budget> _budgets = [];
  bool _autoClassify = true;
  ThemeMode _themeMode = PreferencesService.themeModeNotifier.value;
  bool _isLoading = true;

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
    final categories = await _categoryService.getActiveCategories();
    if (!mounted) return;
    final rules = await _categoryService.getRules();
    if (!mounted) return;
    final budgets = await BudgetService.getAllBudgets();
    if (!mounted) return;
    final autoClassify = await PreferencesService.isAutoClassifyEnabled();

    if (!mounted) return;
    setState(() {
      _categoryCount = categories.length;
      _ruleCount = rules.length;
      _budgets = budgets;
      _autoClassify = autoClassify;
      _themeMode = PreferencesService.themeModeNotifier.value;
      _isLoading = false;
    });
  }

  Future<void> _toggleAutoClassify(bool value) async {
    setState(() => _autoClassify = value);
    await PreferencesService.setAutoClassifyEnabled(value);
  }

  Future<void> _changeThemeMode(ThemeMode mode) async {
    setState(() => _themeMode = mode);
    await PreferencesService.setThemeMode(mode);
  }

  String _themeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Clair';
      case ThemeMode.dark:
        return 'Sombre';
      case ThemeMode.system:
        return 'Système (automatique)';
    }
  }

  Future<void> _chooseThemeDialog() async {
    final chosen = await showDialog<ThemeMode>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Thème de l\'application'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: ThemeMode.values.map((mode) {
            final selected = mode == _themeMode;
            return ListTile(
              leading: Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: selected ? AppColors.emerald : AppColors.textSecondary,
              ),
              title: Text(_themeLabel(mode)),
              onTap: () => Navigator.pop(ctx, mode),
            );
          }).toList(),
        ),
      ),
    );
    if (chosen != null) {
      await _changeThemeMode(chosen);
    }
  }

  Future<void> _showMlEvaluation() async {
    await LearningService.shared.train();
    final report = ClassificationMetrics.evaluate(
      LearningService.shared.classifier,
      evaluationExamples,
    );
    if (!mounted) return;

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Évaluation Naive Bayes (local)',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: SingleChildScrollView(
          child: SelectableText(
            report.formatSummary(),
            style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
          ),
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

  Future<void> _exportCsv() async {
    final csv = await _expenseService.exportExpensesToCsv();
    await Clipboard.setData(ClipboardData(text: csv));
    if (!mounted) return;

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Export CSV prêt',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Le CSV a été copié dans votre presse-papiers.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 12),
            Container(
              constraints: const BoxConstraints(maxHeight: 200),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(ctx).scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  csv,
                  style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                ),
              ),
            ),
          ],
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

  Future<void> _addNewMonthBudget() async {
    final now = DateTime.now();
    final controller = TextEditingController(text: BudgetService.monthKey(now));
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Choisir un mois',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Mois (YYYY-MM)',
            hintText: '2026-12',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.navy,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final text = controller.text.trim();
              if (RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(text)) {
                Navigator.pop(ctx, text);
              }
            },
            child: const Text('Continuer'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (picked == null || !mounted) return;
    final existing = await BudgetService.getBudget(picked);
    if (!mounted) return;
    await showEditBudgetDialog(
      context,
      mois: picked,
      current: existing?.montantLimite,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark
        ? theme.scaffoldBackgroundColor
        : AppColors.background;
    final currentMonth = BudgetService.monthKey(DateTime.now());
    Budget? currentBudget;
    for (final b in _budgets) {
      if (b.mois == currentMonth) {
        currentBudget = b;
        break;
      }
    }

    return Scaffold(
      backgroundColor: bgColor,
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.emerald),
            )
          : ListView(
              padding: EdgeInsets.zero,
              children: [
                _buildHeader(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionTitle(context, 'Intelligence & Catégories'),
                      _cardGroup(context, [
                        _navTile(
                          context,
                          icon: Icons.category_rounded,
                          color: AppColors.electricBlue,
                          title: 'Catégories de dépenses',
                          subtitle: '$_categoryCount catégorie(s) active(s)',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    const CategoriesManagementScreen(),
                              ),
                            );
                          },
                        ),
                        _divider(context),
                        _navTile(
                          context,
                          icon: Icons.rule_rounded,
                          color: AppColors.cyan,
                          title: 'Règles de classification',
                          subtitle: '$_ruleCount mot(s)-clé(s) configuré(s)',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const RulesManagementScreen(),
                              ),
                            );
                          },
                        ),
                        _divider(context),
                        _navTile(
                          context,
                          icon: Icons.model_training_rounded,
                          color: AppColors.emerald,
                          title: 'Évaluation du modèle ML',
                          subtitle: 'Accuracy, F1 et matrice sur corpus fictif',
                          onTap: _showMlEvaluation,
                        ),
                        _divider(context),
                        SwitchListTile(
                          secondary: CircleAvatar(
                            backgroundColor: AppColors.emerald.withValues(
                              alpha: 0.14,
                            ),
                            child: const Icon(
                              Icons.auto_awesome_rounded,
                              color: AppColors.emerald,
                            ),
                          ),
                          title: const Text(
                            'Classification automatique',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                          subtitle: const Text(
                            'Suggérer une catégorie à la saisie',
                            style: TextStyle(fontSize: 12),
                          ),
                          value: _autoClassify,
                          activeThumbColor: AppColors.emerald,
                          onChanged: _toggleAutoClassify,
                        ),
                      ]),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _sectionTitle(context, 'Budgets mensuels'),
                          TextButton.icon(
                            onPressed: _addNewMonthBudget,
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Ajouter un mois'),
                          ),
                        ],
                      ),
                      _cardGroup(context, [
                        _navTile(
                          context,
                          icon: Icons.account_balance_wallet_rounded,
                          color: AppColors.electricBlue,
                          title: 'Budget de ${monthLabel(currentMonth)}',
                          subtitle: currentBudget == null
                              ? 'Non défini'
                              : formatMad(currentBudget.montantLimite),
                          onTap: () {
                            showEditBudgetDialog(
                              context,
                              mois: currentMonth,
                              current: currentBudget?.montantLimite,
                            );
                          },
                        ),
                        ..._budgets
                            .where((b) => b.mois != currentMonth)
                            .take(4)
                            .map(
                              (b) => Column(
                                children: [
                                  _divider(context),
                                  _navTile(
                                    context,
                                    icon: Icons.calendar_month_rounded,
                                    color: AppColors.textSecondary,
                                    title: monthLabel(b.mois),
                                    subtitle: formatMad(b.montantLimite),
                                    onTap: () {
                                      showEditBudgetDialog(
                                        context,
                                        mois: b.mois,
                                        current: b.montantLimite,
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                      ]),
                      const SizedBox(height: 20),
                      _sectionTitle(context, 'Apparence'),
                      _cardGroup(context, [
                        _navTile(
                          context,
                          icon: Icons.brightness_6_rounded,
                          color: AppColors.warning,
                          title: 'Thème de l\'application',
                          subtitle: _themeLabel(_themeMode),
                          onTap: _chooseThemeDialog,
                        ),
                      ]),
                      const SizedBox(height: 20),
                      _sectionTitle(context, 'Données hors-ligne'),
                      _cardGroup(context, [
                        _navTile(
                          context,
                          icon: Icons.download_rounded,
                          color: AppColors.success,
                          title: 'Exporter les dépenses (CSV)',
                          subtitle: 'Copier les données locales en CSV',
                          onTap: _exportCsv,
                        ),
                      ]),
                      const SizedBox(height: 20),
                      _sectionTitle(context, 'À propos'),
                      _cardGroup(context, [
                        ListTile(
                          leading: CircleAvatar(
                            backgroundColor: AppColors.navy.withValues(
                              alpha: 0.1,
                            ),
                            child: const Icon(
                              Icons.lock_outline_rounded,
                              color: AppColors.cyan,
                            ),
                          ),
                          title: const Text(
                            'SmartExpense AI · v1.0.0',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text(
                            'Stockage 100% local sur SQLite (aucun cloud requis)',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ]),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.of(context).padding.top + 14,
        20,
        24,
      ),
      decoration: const BoxDecoration(
        gradient: AppColors.mainGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: const Row(
        children: [
          Icon(Icons.settings_rounded, color: Colors.white, size: 28),
          SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Paramètres',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Catégories, règles IA, thème et budgets',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        title,
        style: TextStyle(
          color: isDark ? theme.colorScheme.onSurface : AppColors.navy,
          fontSize: 15,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _divider(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Divider(
      height: 1,
      color: isDark ? theme.colorScheme.outlineVariant : AppColors.border,
    );
  }

  Widget _cardGroup(BuildContext context, List<Widget> children) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Material(
      color: isDark ? theme.colorScheme.surface : AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isDark ? theme.colorScheme.outlineVariant : AppColors.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }

  Widget _navTile(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.14),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      trailing: const Icon(Icons.chevron_right_rounded),
    );
  }
}