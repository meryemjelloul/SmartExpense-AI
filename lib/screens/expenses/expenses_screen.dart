import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../database/database_helper.dart';
import '../../models/category.dart';
import '../../models/expense.dart';
import '../../services/category_service.dart';
import '../../services/expense_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/category_icons.dart';
import '../../utils/format.dart';
import 'expense_form_screen.dart';

enum _ExpenseSort { dateDesc, dateAsc, amountDesc }

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ExpenseService _expenseService = ExpenseService();
  final CategoryService _categoryService = CategoryService();

  List<Expense> _expenses = [];
  List<Category> _categories = [];
  Map<int, Category> _categoriesById = {};
  int? _selectedCategoryFilterId;
  String? _selectedMonthFilter;
  DateTimeRange? _selectedDateRange;
  _ExpenseSort _sort = _ExpenseSort.dateDesc;
  bool _isLoading = true;
  bool _isAdding = false;

  @override
  void initState() {
    super.initState();
    _loadExpenses();
    DatabaseHelper.dataVersion.addListener(_loadExpenses);
  }

  Future<void> _loadExpenses() async {
    try {
      final expenses = await _expenseService.getExpenses();
      final categories = await _categoryService.getAllCategories();

      if (!mounted) return;

      setState(() {
        _expenses = expenses;
        _categories = categories.where((c) => c.active).toList();
        _categoriesById = {
          for (final category in categories)
            if (category.idCategorie != null) category.idCategorie!: category,
        };
        if (_selectedCategoryFilterId != null &&
            !_categories.any(
              (c) => c.idCategorie == _selectedCategoryFilterId,
            )) {
          _selectedCategoryFilterId = null;
        }
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur de chargement : $e'),
          backgroundColor: AppColors.expense,
        ),
      );
    }
  }

  double get _total =>
      _expenses.fold(0.0, (sum, expense) => sum + expense.montant);

  String _categoryName(Expense expense) {
    return expense.nomCategorie ??
        _categoriesById[expense.idCategorie]?.nomCategorie ??
        'Autres';
  }

  List<String> get _availableMonths {
    final months = <String>{
      for (final e in _expenses)
        if (e.dateDepense.length >= 7) e.dateDepense.substring(0, 7),
    }.toList()..sort((a, b) => b.compareTo(a));
    return months;
  }

  List<Expense> get _filteredExpenses {
    final query = _searchController.text.toLowerCase().trim();

    final result = _expenses.where((expense) {
      if (_selectedCategoryFilterId != null &&
          expense.idCategorie != _selectedCategoryFilterId) {
        return false;
      }
      if (_selectedMonthFilter != null &&
          !expense.dateDepense.startsWith(_selectedMonthFilter!)) {
        return false;
      }
      if (_selectedDateRange != null) {
        final d = DateTime.tryParse(expense.dateDepense);
        if (d == null) return false;
        final day = DateUtils.dateOnly(d);
        if (day.isBefore(DateUtils.dateOnly(_selectedDateRange!.start)) ||
            day.isAfter(DateUtils.dateOnly(_selectedDateRange!.end))) {
          return false;
        }
      }
      if (query.isEmpty) return true;

      final category = _categoryName(expense);
      return expense.description.toLowerCase().contains(query) ||
          category.toLowerCase().contains(query);
    }).toList();

    result.sort((a, b) {
      switch (_sort) {
        case _ExpenseSort.dateDesc:
          return b.dateDepense.compareTo(a.dateDepense);
        case _ExpenseSort.dateAsc:
          return a.dateDepense.compareTo(b.dateDepense);
        case _ExpenseSort.amountDesc:
          return b.montant.compareTo(a.montant);
      }
    });

    return result;
  }

  double get _filteredTotal =>
      _filteredExpenses.fold(0.0, (sum, e) => sum + e.montant);

  bool get _hasActiveFilters =>
      _searchController.text.trim().isNotEmpty ||
      _selectedCategoryFilterId != null ||
      _selectedMonthFilter != null ||
      _selectedDateRange != null;

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedCategoryFilterId = null;
      _selectedMonthFilter = null;
      _selectedDateRange = null;
    });
  }

  String _formatDate(String date) {
    try {
      final d = DateTime.parse(date);
      return '${d.day.toString().padLeft(2, '0')}/'
          '${d.month.toString().padLeft(2, '0')}/'
          '${d.year}';
    } catch (_) {
      return date;
    }
  }

  Future<void> _pickDateRange() async {
    final now = DateUtils.dateOnly(DateTime.now());
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now,
      initialDateRange: _selectedDateRange,
      helpText: 'Filtrer sur une période',
      saveText: 'Appliquer',
      cancelText: 'Annuler',
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDateRange = picked;
        _selectedMonthFilter = null;
      });
    }
  }

  Future<void> _addExpense() async {
    if (_isAdding) return;
    _isAdding = true;

    try {
      final result = await Navigator.push<Expense>(
        context,
        MaterialPageRoute(
          builder: (_) => ExpenseFormScreen(
            onPersist: _expenseService.addExpense,
          ),
        ),
      );

      if (result != null && mounted) {
        await _loadExpenses();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Dépense enregistrée'),
            backgroundColor: AppColors.emerald,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de l’ajout : $e'),
          backgroundColor: AppColors.expense,
        ),
      );
    } finally {
      _isAdding = false;
    }
  }

  Future<void> _editExpense(Expense expense) async {
    final result = await Navigator.push<Expense>(
      context,
      MaterialPageRoute(
        builder: (_) => ExpenseFormScreen(
          expense: expense,
          onPersist: _expenseService.updateExpense,
        ),
      ),
    );

    if (result != null && mounted) {
      await _loadExpenses();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dépense modifiée'),
          backgroundColor: AppColors.emerald,
        ),
      );
    }
  }

  Future<void> _deleteExpense(Expense expense) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Supprimer cette dépense ?',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: Text(
            'Voulez-vous vraiment supprimer "${expense.description}" ?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.expense,
                foregroundColor: AppColors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Supprimer'),
            ),
          ],
        );
      },
    );

    if (confirm == true && expense.idDepense != null && mounted) {
      try {
        await _expenseService.deleteExpense(expense.idDepense!);
        await _loadExpenses();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Dépense supprimée avec succès.'),
            backgroundColor: AppColors.success,
          ),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de la suppression : $e'),
            backgroundColor: AppColors.expense,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    DatabaseHelper.dataVersion.removeListener(_loadExpenses);
    _searchController.dispose();
    super.dispose();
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
                crossAxisAlignment: CrossAxisAlignment.start,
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
                          'Mes dépenses',
                          style: TextStyle(
                            color: AppColors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      PopupMenuButton<_ExpenseSort>(
                        tooltip: 'Trier',
                        icon: const Icon(
                          Icons.sort_rounded,
                          color: AppColors.white,
                        ),
                        initialValue: _sort,
                        onSelected: (value) => setState(() => _sort = value),
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: _ExpenseSort.dateDesc,
                            child: Text('Plus récentes d\'abord'),
                          ),
                          PopupMenuItem(
                            value: _ExpenseSort.dateAsc,
                            child: Text('Plus anciennes d\'abord'),
                          ),
                          PopupMenuItem(
                            value: _ExpenseSort.amountDesc,
                            child: Text('Montant décroissant'),
                          ),
                        ],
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
                  _buildExpenseSummary(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpenseSummary() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.white.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                color: AppColors.emerald,
                size: 19,
              ),
              SizedBox(width: 8),
              Text(
                'TOTAL DES DÉPENSES',
                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            formatMad(_total),
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 25,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                Icons.receipt_long_outlined,
                color: AppColors.emerald,
                size: 16,
              ),
              const SizedBox(width: 7),
              Text(
                '${_expenses.length} dépense${_expenses.length > 1 ? 's' : ''} enregistrée${_expenses.length > 1 ? 's' : ''}',
                style: const TextStyle(color: AppColors.white, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearch(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardColor = isDark ? theme.colorScheme.surface : AppColors.white;
    final borderColor = isDark
        ? theme.colorScheme.outlineVariant
        : AppColors.border;
    final secondaryColor = isDark
        ? theme.colorScheme.onSurfaceVariant
        : AppColors.textSecondary;

    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: 'Rechercher une dépense...',
          hintStyle: TextStyle(color: secondaryColor, fontSize: 13),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: AppColors.emerald,
            size: 22,
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                  },
                  icon: Icon(Icons.close_rounded, color: secondaryColor),
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryFilters(BuildContext context) {
    if (_categories.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final chipBg = isDark ? theme.colorScheme.surface : Colors.white;
    final chipText = isDark
        ? theme.colorScheme.onSurface
        : AppColors.textPrimary;
    final chipBorder = isDark
        ? theme.colorScheme.outlineVariant
        : AppColors.border;

    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: const Text('Toutes'),
              selected: _selectedCategoryFilterId == null,
              selectedColor: AppColors.navy,
              backgroundColor: chipBg,
              labelStyle: TextStyle(
                color: _selectedCategoryFilterId == null
                    ? Colors.white
                    : chipText,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              side: BorderSide(color: chipBorder),
              onSelected: (_) {
                setState(() => _selectedCategoryFilterId = null);
              },
            ),
          ),
          ..._categories.map((category) {
            final selected = _selectedCategoryFilterId == category.idCategorie;
            final color = AppColors.fromHex(category.couleur);
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                avatar: Icon(
                  iconFromName(category.icone),
                  size: 16,
                  color: selected ? Colors.white : color,
                ),
                label: Text(category.nomCategorie),
                selected: selected,
                selectedColor: color,
                backgroundColor: chipBg,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : chipText,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                side: BorderSide(color: chipBorder),
                onSelected: (_) {
                  setState(() {
                    _selectedCategoryFilterId = selected
                        ? null
                        : category.idCategorie;
                  });
                },
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildActiveFiltersBar() {
    if (!_hasActiveFilters) return const SizedBox.shrink();
    final labels = <String>[
      if (_searchController.text.trim().isNotEmpty)
        'Recherche : "${_searchController.text.trim()}"',
      if (_selectedCategoryFilterId != null)
        'Catégorie : ${_categoriesById[_selectedCategoryFilterId]?.nomCategorie ?? ''}',
      if (_selectedMonthFilter != null)
        'Mois : ${monthLabel(_selectedMonthFilter!)}',
      if (_selectedDateRange != null)
        'Du ${formatDayMonth(_selectedDateRange!.start)} au ${formatDayMonth(_selectedDateRange!.end)}',
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: labels
                    .map(
                      (label) => Container(
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.cyan.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          label,
                          style: const TextStyle(
                            color: AppColors.cyan,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
          TextButton(
            onPressed: _clearFilters,
            child: const Text('Réinitialiser'),
          ),
        ],
      ),
    );
  }

  Widget _buildExpenseCard(BuildContext context, Expense expense) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardColor = isDark ? theme.colorScheme.surface : AppColors.white;
    final borderColor = isDark
        ? theme.colorScheme.outlineVariant
        : AppColors.border;
    final primaryColor = isDark
        ? theme.colorScheme.onSurface
        : AppColors.textPrimary;
    final secondaryColor = isDark
        ? theme.colorScheme.onSurfaceVariant
        : AppColors.textSecondary;

    final fallbackCat = _categoriesById[expense.idCategorie];
    final categoryName = _categoryName(expense);
    final iconName = expense.icone ?? fallbackCat?.icone;
    final color = AppColors.fromHex(expense.couleur ?? fallbackCat?.couleur);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 13),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: AppColors.navy.withValues(alpha: 0.035),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Row(
        children: [
          Container(
            height: 50,
            width: 50,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(iconFromName(iconName), color: color, size: 24),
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
                    color: primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$categoryName • ${_formatDate(expense.dateDepense)}',
                  style: TextStyle(color: secondaryColor, fontSize: 11),
                ),
                const SizedBox(height: 7),
                Text(
                  '- ${formatMad(expense.montant)}',
                  style: const TextStyle(
                    color: AppColors.expense,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Options',
            icon: Icon(Icons.more_vert_rounded, color: secondaryColor),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            onSelected: (value) {
              if (value == 'edit') {
                _editExpense(expense);
              } else if (value == 'delete') {
                _deleteExpense(expense);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, color: AppColors.navy, size: 19),
                    SizedBox(width: 10),
                    Text('Modifier'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(
                      Icons.delete_outline,
                      color: AppColors.expense,
                      size: 19,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Supprimer',
                      style: TextStyle(color: AppColors.expense),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardColor = isDark ? theme.colorScheme.surface : AppColors.white;
    final borderColor = isDark
        ? theme.colorScheme.outlineVariant
        : AppColors.border;
    final primaryColor = isDark
        ? theme.colorScheme.onSurface
        : AppColors.textPrimary;
    final secondaryColor = isDark
        ? theme.colorScheme.onSurfaceVariant
        : AppColors.textSecondary;

    return Center(
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 13),
        padding: const EdgeInsets.all(25),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.receipt_long_rounded,
              color: secondaryColor.withValues(alpha: 0.6),
              size: 36,
            ),
            const SizedBox(height: 12),
            Text(
              'Aucune dépense trouvée',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: primaryColor,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _hasActiveFilters
                  ? 'Essayez de modifier ou réinitialiser vos filtres.'
                  : 'Ajoutez votre première dépense.',
              textAlign: TextAlign.center,
              style: TextStyle(color: secondaryColor, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark
        ? theme.scaffoldBackgroundColor
        : AppColors.background;
    final cardColor = isDark ? theme.colorScheme.surface : Colors.white;
    final borderColor = isDark
        ? theme.colorScheme.outlineVariant
        : AppColors.border;
    final primaryColor = isDark
        ? theme.colorScheme.onSurface
        : AppColors.textPrimary;
    final secondaryColor = isDark
        ? theme.colorScheme.onSurfaceVariant
        : AppColors.textSecondary;

    final months = _availableMonths;
    final selectedMonth = months.contains(_selectedMonthFilter)
        ? _selectedMonthFilter
        : null;
    final filteredExpenses = _filteredExpenses;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AppColors.headerEnd,
        body: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                      child: _buildSearch(context),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: _buildCategoryFilters(context),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: _buildActiveFiltersBar(),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Toutes les dépenses',
                                  style: TextStyle(
                                    color: primaryColor,
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  _hasActiveFilters
                                      ? '${filteredExpenses.length} résultat(s) • ${formatMad(_filteredTotal)}'
                                      : '${filteredExpenses.length} résultat(s)',
                                  style: TextStyle(
                                    color: secondaryColor,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Filtrer par période',
                            onPressed: _pickDateRange,
                            icon: Icon(
                              Icons.date_range_rounded,
                              color: _selectedDateRange != null
                                  ? AppColors.emerald
                                  : AppColors.cyan,
                            ),
                          ),
                          if (months.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: cardColor,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: borderColor),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String?>(
                                  value: selectedMonth,
                                  isDense: true,
                                  icon: const Icon(
                                    Icons.calendar_month_rounded,
                                    size: 16,
                                    color: AppColors.cyan,
                                  ),
                                  style: TextStyle(
                                    color: primaryColor,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  items: [
                                    const DropdownMenuItem<String?>(
                                      value: null,
                                      child: Text('Tous les mois'),
                                    ),
                                    ...months.map(
                                      (m) => DropdownMenuItem<String?>(
                                        value: m,
                                        child: Text(monthLabel(m)),
                                      ),
                                    ),
                                  ],
                                  onChanged: (value) {
                                    setState(() {
                                      _selectedMonthFilter = value;
                                      if (value != null) {
                                        _selectedDateRange = null;
                                      }
                                    });
                                  },
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: _isLoading
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: AppColors.emerald,
                              ),
                            )
                          : RefreshIndicator(
                              color: AppColors.emerald,
                              onRefresh: _loadExpenses,
                              child: CustomScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                slivers: [
                                  if (filteredExpenses.isEmpty)
                                    SliverFillRemaining(
                                      hasScrollBody: false,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 20,
                                        ),
                                        child: _buildEmptyState(context),
                                      ),
                                    )
                                  else
                                    SliverPadding(
                                      padding: const EdgeInsets.fromLTRB(
                                        20,
                                        0,
                                        20,
                                        105,
                                      ),
                                      sliver: SliverList(
                                        delegate: SliverChildBuilderDelegate(
                                          (context, index) => _buildExpenseCard(
                                            context,
                                            filteredExpenses[index],
                                          ),
                                          childCount: filteredExpenses.length,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _addExpense,
          backgroundColor: AppColors.emerald,
          foregroundColor: AppColors.navy,
          elevation: 5,
          icon: const Icon(Icons.add_rounded, size: 23),
          label: const Text(
            'Ajouter',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
        ),
      ),
    );
  }
}