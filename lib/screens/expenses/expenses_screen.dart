
import 'package:flutter/material.dart';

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
  final TextEditingController _searchController =
  TextEditingController();

  // Connexion avec le service SQLite.
  final ExpenseService _expenseService = ExpenseService();

  // Liste des dépenses récupérées depuis la base de données.
  List<Expense> _expenses = [];

  // Informations des catégories.
  final Map<int, Map<String, dynamic>> _categoryInfo = {
    1: {
      'name': 'Transport',
      'icon': Icons.directions_bus,
      'color': 0xFF2878F0,
    },
    2: {
      'name': 'Alimentation',
      'icon': Icons.restaurant,
      'color': 0xFFF5A623,
    },
    3: {
      'name': 'Etudes',
      'icon': Icons.school,
      'color': 0xFF08B9D5,
    },
    4: {
      'name': 'Logement',
      'icon': Icons.home,
      'color': 0xFF00CFA5,
    },
    5: {
      'name': 'Sante',
      'icon': Icons.medical_services,
      'color': 0xFFF45B69,
    },
    6: {
      'name': 'Loisirs',
      'icon': Icons.sports_esports,
      'color': 0xFF8B5CF6,
    },
    7: {
      'name': 'Autres',
      'icon': Icons.category,
      'color': 0xFF718096,
    },
  };

  // Charger les dépenses depuis SQLite.
  @override
  void initState() {
    super.initState();
    _loadExpenses();
  }

  Future<void> _loadExpenses() async {
    List<Expense> expenses =
    await _expenseService.getExpenses();

    if (!mounted) return;

    setState(() {
      _expenses = expenses;
    });
  }

  // Calculer le total des dépenses.
  double get _total {
    double total = 0;

    for (Expense expense in _expenses) {
      total += expense.montant;
    }

    return total;
  }

  // Rechercher une dépense par description.
  List<Expense> get _filteredExpenses {
    String query = _searchController.text.toLowerCase().trim();

    List<Expense> result = _expenses.where((expense) {
      return expense.description.toLowerCase().contains(query);
    }).toList();

    // Trier les dépenses par date, de la plus récente à la plus ancienne.
    result.sort((a, b) {
      return b.dateDepense.compareTo(a.dateDepense);
    });

    return result;
  }

  // Formater la date.
  String _formatDate(String date) {
    DateTime d = DateTime.parse(date);

    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/'
        '${d.year}';
  }

  // Ajouter une dépense.
  Future<void> _addExpense() async {
    Expense? result = await Navigator.push<Expense>(
      context,
      MaterialPageRoute(
        builder: (context) => const ExpenseFormScreen(),
      ),
    );

    if (result != null) {
      await _expenseService.addExpense(result);
      await _loadExpenses();
    }
  }

  // Modifier une dépense.
  Future<void> _editExpense(Expense expense) async {
    Expense? result = await Navigator.push<Expense>(
      context,
      MaterialPageRoute(
        builder: (context) {
          return ExpenseFormScreen(expense: expense);
        },
      ),
    );

    if (result != null) {
      await _expenseService.updateExpense(result);
      await _loadExpenses();
    }
  }

  // Supprimer une dépense.
  Future<void> _deleteExpense(Expense expense) async {
    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Supprimer la dépense ?'),

          content: Text(
            'Voulez-vous vraiment supprimer "${expense.description}" ?',
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: const Text('Annuler'),
            ),

            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.expense,
                foregroundColor: Colors.white,
              ),

              onPressed: () {
                Navigator.pop(context, true);
              },

              child: const Text('Supprimer'),
            ),
          ],
        );
      },
    );

    if (confirm == true && expense.idDepense != null) {
      await _expenseService.deleteExpense(expense.idDepense!);
      await _loadExpenses();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,

        title: const Text(
          'Mes dépenses',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),

        actions: [
          IconButton(
            onPressed: () {
              // Les filtres pourront être ajoutés plus tard.
            },
            icon: const Icon(Icons.tune),
            tooltip: 'Filtres',
          ),
        ],
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addExpense,
        backgroundColor: AppColors.emerald,
        foregroundColor: AppColors.navy,

        icon: const Icon(Icons.add),

        label: const Text(
          'Ajouter',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),

      body: Column(
        children: [
          // TOTAL DES DEPENSES
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),

            decoration: const BoxDecoration(
              gradient: AppColors.mainGradient,

              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(25),
              ),
            ),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Total des dépenses',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  '${_total.toStringAsFixed(2)} MAD',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  '${_expenses.length} dépenses enregistrées',
                  style: const TextStyle(
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),

          // RECHERCHE
          Padding(
            padding: const EdgeInsets.all(18),

            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() {});
              },

              decoration: InputDecoration(
                hintText: 'Rechercher une dépense...',

                prefixIcon: const Icon(
                  Icons.search,
                  color: AppColors.cyan,
                ),

                filled: true,
                fillColor: Colors.white,

                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // LISTE DES DEPENSES
          Expanded(
            child: _filteredExpenses.isEmpty

                ? const Center(
              child: Text(
                'Aucune dépense trouvée.',
                style: TextStyle(
                  color: AppColors.textSecondary,
                ),
              ),
            )

                : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),

              itemCount: _filteredExpenses.length,

              itemBuilder: (context, index) {
                Expense expense = _filteredExpenses[index];

                Map<String, dynamic> category =
                    _categoryInfo[expense.idCategorie] ??
                        _categoryInfo[7]!;

                Color color = Color(category['color'] as int);

                return Container(
                  margin: const EdgeInsets.only(bottom: 13),
                  padding: const EdgeInsets.all(14),

                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: AppColors.border),
                  ),

                  child: Row(
                    children: [
                      // ICONE DE LA CATEGORIE
                      CircleAvatar(
                        radius: 25,

                        backgroundColor: color.withOpacity(0.12),

                        child: Icon(
                          category['icon'] as IconData,
                          color: color,
                        ),
                      ),

                      const SizedBox(width: 13),

                      // INFORMATIONS DE LA DEPENSE
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              expense.description,

                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.navy,
                                fontSize: 15,
                              ),
                            ),

                            const SizedBox(height: 5),

                            Text(
                              '${category['name']} • ${_formatDate(expense.dateDepense)}',

                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),

                            const SizedBox(height: 7),

                            Text(
                              '- ${expense.montant.toStringAsFixed(2)} MAD',

                              style: const TextStyle(
                                color: AppColors.expense,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // MENU MODIFIER / SUPPRIMER
                      PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'edit') {
                            _editExpense(expense);
                          } else if (value == 'delete') {
                            _deleteExpense(expense);
                          }
                        },

                        itemBuilder: (context) => [
                          const PopupMenuItem(
                            value: 'edit',

                            child: Row(
                              children: [
                                Icon(Icons.edit_outlined),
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
              },
            ),
          ),
        ],
      ),
    );
  }
}
