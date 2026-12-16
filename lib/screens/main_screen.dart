import 'package:flutter/material.dart';
import '../models/expense.dart';
import '../services/expense_service.dart';
import '../utils/app_colors.dart';
import '../widgets/app_bottom_bar.dart';
import 'add_expense_screen.dart';
import 'dashboard_screen.dart';
import 'expenses_screen.dart';
import 'settings_screen.dart';
import 'statistics_screen.dart';

/// Écran principal : il contient la barre du bas et affiche l'onglet choisi.
/// - Onglets (même niveau)  -> IndexedStack + `currentIndex`
/// - Bouton +               -> Navigator.push vers le formulaire + insertion SQLite
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  final ExpenseService _expenseService = ExpenseService();
  int currentIndex = 0;

  late final List<Widget> _screens = [
    DashboardScreen(
      // « Voir tout » des catégories ouvre l'onglet Stats
      onSeeAllCategories: () => setState(() => currentIndex = 2),
    ),
    const ExpensesScreen(),
    const StatisticsScreen(),
    const SettingsScreen(),
  ];

  Future<void> openAddExpense() async {
    final result = await Navigator.push<Expense>(
      context,
      MaterialPageRoute(builder: (_) => const AddExpenseScreen()),
    );
    if (result == null || !mounted) return;

    try {
      await _expenseService.addExpense(result);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dépense enregistrée'),
          backgroundColor: AppColors.emerald,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de l’ajout : $e'),
          backgroundColor: AppColors.expense,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: AppBottomBar(
        currentIndex: currentIndex,
        onTap: (index) => setState(() => currentIndex = index),
        onAdd: openAddExpense,
      ),
    );
  }
}
