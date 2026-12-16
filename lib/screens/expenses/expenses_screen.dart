
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/expense.dart';
import '../../services/expense_service.dart';
import '../../utils/app_colors.dart';
import 'expense_form_screen.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ExpenseService _expenseService = ExpenseService();

  List<Expense> _expenses = [];
  bool _isLoading = true;
  bool _isAdding = false;

  final Map<int, Map<String, dynamic>> _categoryInfo = {
    1: {
      'name': 'Transport',
      'icon': Icons.directions_bus_rounded,
      'color': 0xFF2878F0,
    },
    2: {
      'name': 'Alimentation',
      'icon': Icons.restaurant_rounded,
      'color': 0xFFF5A623,
    },
    3: {
      'name': 'Études',
      'icon': Icons.school_rounded,
      'color': 0xFF08B9D5,
    },
    4: {
      'name': 'Logement',
      'icon': Icons.home_rounded,
      'color': 0xFF00CFA5,
    },
    5: {
      'name': 'Santé',
      'icon': Icons.medical_services_rounded,
      'color': 0xFFF45B69,
    },
    6: {
      'name': 'Loisirs',
      'icon': Icons.sports_esports_rounded,
      'color': 0xFF8B5CF6,
    },
    7: {
      'name': 'Autres',
      'icon': Icons.category_rounded,
      'color': 0xFF718096,
    },
  };

  @override
  void initState() {
    super.initState();
    _loadExpenses();
  }

  // CHARGEMENT DES DEPENSES
  Future<void> _loadExpenses() async {
    try {
      final expenses = await _expenseService.getExpenses();

      if (!mounted) return;

      setState(() {
        _expenses = expenses;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur de chargement : $e'),
          backgroundColor: AppColors.expense,
        ),
      );
    }
  }

  // CALCUL DU TOTAL
  double get _total {
    return _expenses.fold(
      0.0,
          (sum, expense) => sum + expense.montant,
    );
  }

  // RECHERCHE ET TRI
  List<Expense> get _filteredExpenses {
    final query = _searchController.text.toLowerCase().trim();

    final result = _expenses.where((expense) {
      final category =
          _categoryInfo[expense.idCategorie]?['name'] ?? 'Autres';

      return expense.description.toLowerCase().contains(query) ||
          category.toString().toLowerCase().contains(query);
    }).toList();

    result.sort(
          (a, b) => b.dateDepense.compareTo(a.dateDepense),
    );

    return result;
  }

  // FORMATAGE DE LA DATE
  String _formatDate(String date) {
    try {
      final d = DateTime.parse(date);

      return '${d.day.toString().padLeft(2, '0')}/'
          '${d.month.toString().padLeft(2, '0')}/'
          '${d.year}';
    } catch (e) {
      return date;
    }
  }

  Future<void> _addExpense() async {
    if (_isAdding) return;

    _isAdding = true;

    try {
      final result = await Navigator.push<Expense>(
        context,
        MaterialPageRoute(
          builder: (_) => const ExpenseFormScreen(),
        ),
      );

      if (result != null && mounted) {
        await _loadExpenses();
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

  // MODIFICATION
  Future<void> _editExpense(Expense expense) async {
    final result = await Navigator.push<Expense>(
      context,
      MaterialPageRoute(
        builder: (_) => ExpenseFormScreen(expense: expense),
      ),
    );

    if (result != null && mounted) {
      try {
        await _expenseService.updateExpense(result);
        await _loadExpenses();
      } catch (e) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de la modification : $e'),
            backgroundColor: AppColors.expense,
          ),
        );
      }
    }
  }

  // SUPPRESSION
  Future<void> _deleteExpense(Expense expense) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Supprimer cette dépense ?',
            style: TextStyle(
              color: AppColors.navy,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            'Voulez-vous vraiment supprimer "${expense.description}" ?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text(
                'Annuler',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.expense,
                foregroundColor: AppColors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Supprimer'),
            ),
          ],
        );
      },
    );

    if (confirm == true &&
        expense.idDepense != null &&
        mounted) {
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
    _searchController.dispose();
    super.dispose();
  }

  // =====================================================
  // HEADER - MÊME STRUCTURE QUE SAVINGSSCREEN
  // =====================================================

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
          // Halo turquoise décoratif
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
                  // Titre et actualisation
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

                  // Carte récapitulative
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
        border: Border.all(
          color: AppColors.white.withValues(alpha: 0.14),
        ),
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
            '${_total.toStringAsFixed(2)} MAD',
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
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =====================================================
  // BARRE DE RECHERCHE
  // =====================================================

  Widget _buildSearch() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (_) {
          setState(() {});
        },
        decoration: InputDecoration(
          hintText: 'Rechercher une dépense...',
          hintStyle: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13,
          ),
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
            icon: const Icon(
              Icons.close_rounded,
              color: AppColors.textSecondary,
            ),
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

  // =====================================================
  // CARTE D'UNE DEPENSE
  // =====================================================

  Widget _buildExpenseCard(Expense expense) {
    final category =
        _categoryInfo[expense.idCategorie] ?? _categoryInfo[7]!;

    final color = Color(category['color'] as int);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 13),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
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
            child: Icon(
              category['icon'] as IconData,
              color: color,
              size: 24,
            ),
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
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  "${category['name']} • ${_formatDate(expense.dateDepense)}",
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  '- ${expense.montant.toStringAsFixed(2)} MAD',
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
            color: AppColors.white,
            surfaceTintColor: Colors.transparent,
            elevation: 8,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppColors.border),
            ),
            tooltip: 'Options',
            icon: const Icon(
              Icons.more_vert_rounded,
              color: AppColors.textSecondary,
            ),
            onSelected: (value) {
              if (value == 'edit') {
                _editExpense(expense);
              } else if (value == 'delete') {
                _deleteExpense(expense);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(
                      Icons.edit_outlined,
                      color: AppColors.navy,
                      size: 19,
                    ),
                    SizedBox(width: 10),
                    Text('Modifier'),
                  ],
                ),
              ),
              const PopupMenuItem(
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

  // =====================================================
  // AUCUNE DEPENSE
  // =====================================================

  Widget _buildEmptyState() {
    return Center(
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 13),
        padding: const EdgeInsets.all(25),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.receipt_long_rounded,
              color: AppColors.textSecondary.withValues(alpha: 0.6),
              size: 36,
            ),
            const SizedBox(height: 12),
            const Text(
              'Aucune dépense trouvée',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Ajoutez votre première dépense.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================================
  // AFFICHAGE PRINCIPAL
  // =====================================================

  @override
  Widget build(BuildContext context) {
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
                decoration: const BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                      child: _buildSearch(),
                    ),

                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Toutes les dépenses',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Text(
                            '${filteredExpenses.length} résultat${filteredExpenses.length > 1 ? 's' : ''}',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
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
                          physics:
                          const AlwaysScrollableScrollPhysics(),
                          slivers: [
                            if (filteredExpenses.isEmpty)
                              SliverFillRemaining(
                                hasScrollBody: false,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                  ),
                                  child: _buildEmptyState(),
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
                                        (context, index) {
                                      return _buildExpenseCard(
                                        filteredExpenses[index],
                                      );
                                    },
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
          icon: const Icon(
            Icons.add_rounded,
            size: 23,
          ),
          label: const Text(
            'Ajouter',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}
