
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/expense.dart';
import '../../services/expense_service.dart';
import 'expense_form_screen.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  static const Color navy = Color(0xFF061B49);
  static const Color blue = Color(0xFF123C70);
  static const Color cyan = Color(0xFF08B9D5);
  static const Color emerald = Color(0xFF00CFA5);
  static const Color background = Color(0xFFF4F7FC);
  static const Color textPrimary = Color(0xFF172B4D);
  static const Color textSecondary = Color(0xFF8491A5);
  static const Color expenseRed = Color(0xFFE66B7A);

  final TextEditingController _searchController =
  TextEditingController();

  final ExpenseService _expenseService = ExpenseService();

  List<Expense> _expenses = [];
  bool _isLoading = true;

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
          backgroundColor: expenseRed,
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

  // AJOUT
  Future<void> _addExpense() async {
    final result = await Navigator.push<Expense>(
      context,
      MaterialPageRoute(
        builder: (_) => const ExpenseFormScreen(),
      ),
    );

    if (result != null && mounted) {
      try {
        await _expenseService.addExpense(result);
        await _loadExpenses();
      } catch (e) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de l’ajout : $e'),
            backgroundColor: expenseRed,
          ),
        );
      }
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
            backgroundColor: expenseRed,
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
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text('Supprimer cette dépense ?'),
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
                style: TextStyle(color: textSecondary),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: expenseRed,
                foregroundColor: Colors.white,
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
            backgroundColor: emerald,
          ),
        );
      } catch (e) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de la suppression : $e'),
            backgroundColor: expenseRed,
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

  // HEADER
  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            navy,
            blue,
            emerald,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(28),
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -60,
            top: -45,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Colors.white.withOpacity(0.18),
                    Colors.white.withOpacity(0),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.2),
                          ),
                        ),
                        child: const Icon(
                          Icons.bar_chart_rounded,
                          color: Colors.white,
                          size: 27,
                        ),
                      ),
                      const SizedBox(width: 13),
                      const Expanded(
                        child: Text(
                          'Mes dépenses',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: _loadExpenses,
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: Colors.white,
                          size: 25,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(21),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(23),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.23),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: navy.withOpacity(0.12),
                          blurRadius: 18,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Total des dépenses',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.17),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: const Icon(
                                Icons.account_balance_wallet_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${_total.toStringAsFixed(2)} MAD',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 29,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.3,
                          ),
                        ),
                        const SizedBox(height: 9),
                        Row(
                          children: [
                            const Icon(
                              Icons.receipt_long_rounded,
                              color: Colors.white70,
                              size: 16,
                            ),
                            const SizedBox(width: 7),
                            Text(
                              '${_expenses.length} dépenses enregistrées',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ],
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

  // BARRE DE RECHERCHE
  Widget _buildSearch() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFE8EDF4),
        ),
        boxShadow: [
          BoxShadow(
            color: navy.withOpacity(0.035),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (_) {
          setState(() {});
        },
        decoration: InputDecoration(
          hintText: 'Rechercher une dépense...',
          hintStyle: const TextStyle(
            color: textSecondary,
            fontSize: 14,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: cyan,
            size: 25,
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
            onPressed: () {
              _searchController.clear();
              setState(() {});
            },
            icon: const Icon(
              Icons.close_rounded,
              color: textSecondary,
            ),
          )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 18,
          ),
        ),
      ),
    );
  }

  // CARTE D'UNE DEPENSE
  Widget _buildExpenseCard(Expense expense) {
    final category =
        _categoryInfo[expense.idCategorie] ?? _categoryInfo[7]!;

    final color = Color(category['color'] as int);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(
          color: const Color(0xFFE9EEF5),
        ),
        boxShadow: [
          BoxShadow(
            color: navy.withOpacity(0.045),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 55,
            width: 55,
            decoration: BoxDecoration(
              color: color.withOpacity(0.11),
              borderRadius: BorderRadius.circular(17),
            ),
            child: Icon(
              category['icon'] as IconData,
              color: color,
              size: 27,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  expense.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  "${category['name']} • ${_formatDate(expense.dateDepense)}",
                  style: const TextStyle(
                    color: textSecondary,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  '- ${expense.montant.toStringAsFixed(2)} MAD',
                  style: const TextStyle(
                    color: expenseRed,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Options',
            icon: const Icon(
              Icons.more_vert_rounded,
              color: textSecondary,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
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
                      color: blue,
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
                      color: expenseRed,
                    ),
                    SizedBox(width: 10),
                    Text('Supprimer'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // AUCUNE DEPENSE
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: cyan.withOpacity(0.09),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.receipt_long_rounded,
              color: cyan,
              size: 48,
            ),
          ),
          const SizedBox(height: 17),
          const Text(
            'Aucune dépense trouvée',
            style: TextStyle(
              color: textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'Ajoutez votre première dépense.',
            style: TextStyle(
              color: textSecondary,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  // AFFICHAGE PRINCIPAL
  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        // Barre d'état transparente
        statusBarColor: Colors.transparent,

        // Icônes de l'heure, batterie et réseau en blanc
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,

        // Barre de navigation Android
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: background,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    18,
                    21,
                    18,
                    0,
                  ),
                  child: Column(
                    children: [
                      _buildSearch(),
                      const SizedBox(height: 21),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Toutes les dépenses',
                              style: TextStyle(
                                color: navy,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Text(
                            '${_filteredExpenses.length} résultat(s)',
                            style: const TextStyle(
                              color: textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Expanded(
                        child: _isLoading
                            ? const Center(
                          child: CircularProgressIndicator(
                            color: emerald,
                          ),
                        )
                            : _filteredExpenses.isEmpty
                            ? _buildEmptyState()
                            : RefreshIndicator(
                          color: emerald,
                          onRefresh: _loadExpenses,
                          child: ListView.builder(
                            physics:
                            const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.only(
                              bottom: 105,
                            ),
                            itemCount:
                            _filteredExpenses.length,
                            itemBuilder: (context, index) {
                              return _buildExpenseCard(
                                _filteredExpenses[index],
                              );
                            },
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
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _addExpense,
          backgroundColor: emerald,
          foregroundColor: navy,
          elevation: 7,
          icon: const Icon(
            Icons.add_rounded,
            size: 25,
          ),
          label: const Text(
            'Ajouter',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}
