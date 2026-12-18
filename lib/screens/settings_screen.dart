import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../database/database_helper.dart';
import '../models/budget.dart';
import '../services/budget_service.dart';
import '../services/category_service.dart';
import '../services/expense_service.dart';
import '../services/preferences_service.dart';
import '../utils/app_colors.dart';
import '../utils/format.dart';
import '../widgets/edit_budget_dialog.dart';
import 'settings/categories_management_screen.dart';
import 'settings/rules_management_screen.dart';

/// Écran Paramètres : gestion des catégories, règles IA, budgets mensuels,
/// préférences locales et export CSV hors-ligne.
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
      _isLoading = false;
    });
  }

  Future<void> _toggleAutoClassify(bool value) async {
    setState(() => _autoClassify = value);
    await PreferencesService.setAutoClassifyEnabled(value);
  }

  Future<void> _exportCsv() async {
    final csv = await _expenseService.exportExpensesToCsv();
    await Clipboard.setData(ClipboardData(text: csv));
    if (!mounted) return;

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Export CSV prêt',
          style: TextStyle(
            color: AppColors.navy,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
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
                color: AppColors.background,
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
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Choisir un mois',
          style: TextStyle(
            color: AppColors.navy,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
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
    final currentMonth = BudgetService.monthKey(DateTime.now());
    Budget? currentBudget;
    for (final b in _budgets) {
      if (b.mois == currentMonth) {
        currentBudget = b;
        break;
      }
    }

    return Scaffold(
      backgroundColor: AppColors.background,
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
                      _sectionTitle('Intelligence & Catégories'),
                      _cardGroup([
                        _navTile(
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
                        const Divider(height: 1, color: AppColors.border),
                        _navTile(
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
                        const Divider(height: 1, color: AppColors.border),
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
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                          subtitle: const Text(
                            'Suggérer une catégorie à la saisie',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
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
                          _sectionTitle('Budgets mensuels'),
                          TextButton.icon(
                            onPressed: _addNewMonthBudget,
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Ajouter un mois'),
                          ),
                        ],
                      ),
                      _cardGroup([
                        _navTile(
                          icon: Icons.account_balance_wallet_rounded,
                          color: AppColors.navy,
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
                                  const Divider(
                                    height: 1,
                                    color: AppColors.border,
                                  ),
                                  _navTile(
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
                      _sectionTitle('Données hors-ligne'),
                      _cardGroup([
                        _navTile(
                          icon: Icons.download_rounded,
                          color: AppColors.success,
                          title: 'Exporter les dépenses (CSV)',
                          subtitle: 'Copier les données locales en CSV',
                          onTap: _exportCsv,
                        ),
                      ]),
                      const SizedBox(height: 20),
                      _sectionTitle('À propos'),
                      _cardGroup([
                        const ListTile(
                          leading: CircleAvatar(
                            backgroundColor: AppColors.background,
                            child: Icon(
                              Icons.lock_outline_rounded,
                              color: AppColors.navy,
                            ),
                          ),
                          title: Text(
                            'SmartExpense AI · v1.0.0',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            'Stockage 100% local sur SQLite (aucun cloud requis)',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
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
                'Catégories, règles IA et budgets',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        title,
        style: const TextStyle(
          color: AppColors.navy,
          fontSize: 15,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _cardGroup(List<Widget> children) {
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }

  Widget _navTile({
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
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: AppColors.textSecondary,
      ),
    );
  }
}
