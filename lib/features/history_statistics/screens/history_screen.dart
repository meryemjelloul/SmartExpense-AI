import 'dart:async';

import 'package:flutter/material.dart';

import '../../../utils/app_colors.dart';
import '../models/expense_model.dart';
import '../repositories/history_repository.dart';
import '../utils/history_utils.dart';
import '../widgets/expense_item.dart';
import '../widgets/history_filters.dart';
import '../../../models/expense.dart' as legacy;
import '../../../services/expense_service.dart';
import '../../../screens/expenses/expense_form_screen.dart';

class HistoryScreen extends StatefulWidget {
  final int? initialCategoryId;
  final String? initialCategoryName;
  final int? highlightedExpenseId;

  const HistoryScreen({
    super.key,
    this.initialCategoryId,
    this.initialCategoryName,
    this.highlightedExpenseId,
  });

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _repository = HistoryRepository();
  final _searchController = TextEditingController();
  Timer? _debounce;
  Timer? _newBadgeTimer;
  int? _newExpenseId;
  List<Expense> _expenses = [];
  List<Map<String, dynamic>> _categories = [];
  bool _loading = true;
  String? _error;
  final ExpenseService _expenseService = ExpenseService();

  int? _categoryId;
  String? _categoryName;
  DateTimeRange? _period;
  bool _ascending = false;

  bool get _hasFilters => _categoryId != null || _period != null || _ascending;

  double get _total => _expenses.fold(0, (sum, e) => sum + e.amount);

  @override
  void initState() {
    super.initState();
    _newExpenseId = widget.highlightedExpenseId;

    if (_newExpenseId != null) {
      _newBadgeTimer = Timer(const Duration(seconds: 5), () {
        if (!mounted) return;

        setState(() {
          _newExpenseId = null;
        });
      });
    }

    _categoryId = widget.initialCategoryId;
    _categoryName = widget.initialCategoryName;

    HistoryRepository.changes.addListener(_loadExpenses);

    _loadCategories();
    _loadExpenses();
  }

  @override
  void dispose() {
    HistoryRepository.changes.removeListener(_loadExpenses);
    _debounce?.cancel();
    _searchController.dispose();
    _newBadgeTimer?.cancel();
    super.dispose();
  }

  // ---------- Données ----------

  Future<void> _loadCategories() async {
    try {
      final categories = await _repository.getCategories();
      if (mounted) setState(() => _categories = categories);
    } catch (_) {}
  }

  Future<void> _loadExpenses() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _repository.getExpenses(
        query: _searchController.text,
        startDate: _period?.start,
        endDate: _period?.end,
        categoryId: _categoryId,
        ascending: _ascending,
      );
      if (!mounted) return;
      setState(() {
        _expenses = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _onSearchChanged(String _) {
    setState(() {}); // met à jour le bouton d’effacement
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _loadExpenses);
  }

  void _clearSearch() {
    _searchController.clear();
    _loadExpenses();
  }

  void _clearFilters() {
    setState(() {
      _categoryId = null;
      _categoryName = null;
      _period = null;
      _ascending = false;
    });
    _loadExpenses();
  }

  void _toggleSort() {
    setState(() => _ascending = !_ascending);
    _loadExpenses();
  }

  Future<void> _editExpense(Expense expense) async {
    if (expense.id == null) return;

    final legacyExpense = legacy.Expense(
      idDepense: expense.id,
      description: expense.description,
      montant: expense.amount,
      dateDepense: expense.date.toIso8601String().substring(0, 10),
      idCategorie: expense.categoryId,
      categorieModifiee: expense.categoryModified,
      nomCategorie: expense.categoryName,
      icone: expense.icon,
      couleur: expense.color,
    );

    final result = await Navigator.push<legacy.Expense>(
      context,
      MaterialPageRoute(
        builder: (_) => ExpenseFormScreen(expense: legacyExpense),
      ),
    );

    if (result == null || !mounted) return;

    try {
      await _expenseService.updateExpense(result);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dépense modifiée avec succès')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur lors de la modification : $e')),
      );
    }
  }

  Future<void> _deleteExpense(Expense expense) async {
    if (expense.id == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Supprimer cette dépense ?',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Voulez-vous vraiment supprimer « ${expense.description} » ? '
              'Cette action est irréversible.',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              'Annuler',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.expense,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _expenseService.deleteExpense(expense.id!);

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Dépense supprimée')));
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur lors de la suppression : $e')),
      );
    }
  }

  Future<void> _pickPeriod() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2),
      initialDateRange: _period,
      helpText: 'Choisir une période',
      saveText: 'Appliquer',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.navy,
            secondary: AppColors.emerald,
            onPrimary: AppColors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (range == null) return;
    setState(() => _period = range);
    _loadExpenses();
  }

  Future<void> _pickCategory() async {
    const all = -1;
    final selected = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.7,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Filtrer par catégorie',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: 12),
                  children: [
                    _categoryTile(
                      sheetContext,
                      all,
                      'Toutes les catégories',
                      Icons.apps_rounded,
                      AppColors.navy,
                    ),
                    ..._categories.map(
                          (c) => _categoryTile(
                        sheetContext,
                        c['id_categorie'] as int,
                        c['nom_categorie'] as String,
                        categoryIcon(c['icone'] as String?),
                        categoryColor(c['couleur'] as String?),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (selected == null) return;
    setState(() {
      if (selected == all) {
        _categoryId = null;
        _categoryName = null;
      } else {
        _categoryId = selected;
        _categoryName =
        _categories.firstWhere(
              (c) => c['id_categorie'] == selected,
        )['nom_categorie']
        as String;
      }
    });
    _loadExpenses();
  }

  Widget _categoryTile(
      BuildContext sheetContext,
      int id,
      String name,
      IconData icon,
      Color color,
      ) {
    final isSelected = id == (_categoryId ?? -1);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color, size: 22),
      ),
      title: Text(
        name,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          color: AppColors.textPrimary,
        ),
      ),
      trailing: isSelected
          ? const Icon(Icons.check_circle_rounded, color: AppColors.emerald)
          : null,
      onTap: () => Navigator.pop(sheetContext, id),
    );
  }

  // ---------- Interface ----------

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
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                    child: HistoryFilters(
                      categoryLabel: _categoryName ?? 'Catégorie',
                      categoryActive: _categoryId != null,
                      periodLabel: _period == null
                          ? 'Période'
                          : '${formatShortDate(_period!.start)} – ${formatShortDate(_period!.end)}',
                      periodActive: _period != null,
                      ascending: _ascending,
                      onCategoryTap: _pickCategory,
                      onPeriodTap: _pickPeriod,
                      onSortTap: _toggleSort,
                      onClear: _hasFilters ? _clearFilters : null,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: _buildSummary(),
                  ),
                  Expanded(child: _buildBody()),
                ],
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
          colors: [AppColors.navy, AppColors.headerEnd],
        ),
      ),
      child: Stack(
        children: [
          // Halo turquoise décoratif, comme sur les maquettes.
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
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 22),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.receipt_long_rounded,
                        color: AppColors.white,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Historique',
                          style: TextStyle(
                            color: AppColors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Actualiser',
                        onPressed: _loadExpenses,
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: AppColors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _buildSearchField(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      onChanged: _onSearchChanged,
      textInputAction: TextInputAction.search,
      style: const TextStyle(color: AppColors.textPrimary, fontSize: 15),
      decoration: InputDecoration(
        hintText: 'Rechercher une dépense...',
        hintStyle: const TextStyle(color: AppColors.textSecondary),
        prefixIcon: const Icon(
          Icons.search_rounded,
          color: AppColors.textPrimary,
        ),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
          icon: const Icon(
            Icons.close_rounded,
            color: AppColors.textSecondary,
          ),
          onPressed: _clearSearch,
        ),
        filled: true,
        fillColor: AppColors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildSummary() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.expense.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.account_balance_wallet_rounded,
              color: AppColors.expense,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Total dépensé',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  formatMad(_total),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.emerald.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '${_expenses.length} dépense${_expenses.length > 1 ? 's' : ''}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.success,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading && _expenses.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.emerald),
      );
    }

    if (_error != null) {
      return _buildMessage(
        icon: Icons.error_outline_rounded,
        color: AppColors.expense,
        title: 'Impossible de charger l’historique',
        message: _error!,
      );
    }

    if (_expenses.isEmpty) {
      final filtered = _hasFilters || _searchController.text.isNotEmpty;
      return _buildMessage(
        icon: Icons.receipt_long_rounded,
        color: AppColors.cyan,
        title: 'Aucune dépense trouvée',
        message: filtered
            ? 'Essayez de modifier la recherche ou les filtres.'
            : 'Les dépenses ajoutées apparaîtront ici.',
      );
    }

    return RefreshIndicator(
      color: AppColors.emerald,
      onRefresh: _loadExpenses,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        itemCount: _expenses.length,
        itemBuilder: (context, index) {
          final expense = _expenses[index];

          return ExpenseItem(
            expense: expense,
            isNew: expense.id != null && expense.id == _newExpenseId,
            onEdit: () => _editExpense(expense),
            onDelete: () => _deleteExpense(expense),
          );
        },
      ),
    );
  }

  Widget _buildMessage({
    required IconData icon,
    required Color color,
    required String title,
    required String message,
  }) {
    return RefreshIndicator(
      color: AppColors.emerald,
      onRefresh: _loadExpenses,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
        children: [
          Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 40, color: color),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}