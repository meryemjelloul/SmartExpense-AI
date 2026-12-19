import 'package:flutter/material.dart';

import '../features/history_statistics/screens/history_screen.dart';
import '../features/history_statistics/screens/statistics_screen.dart';
import '../features/savings/screens/savings_screen.dart';
import '../models/expense.dart';
import '../services/expense_service.dart';
import '../utils/app_colors.dart';
import '../widgets/app_bottom_bar.dart';
import 'dashboard_screen.dart';
import 'expenses/expense_form_screen.dart';
import 'settings_screen.dart';

/// Écran principal de SmartExpense AI.
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;
  bool _showSavings = false;

  int? _selectedCategoryId;
  String? _selectedCategoryName;

  int _historyKey = 0;
  int? _highlightedExpenseId;

  final ExpenseService _expenseService = ExpenseService();

  void _openSavings() {
    setState(() {
      _showSavings = true;
    });
  }

  void _closeSavings() {
    setState(() {
      _showSavings = false;
      _selectedIndex = 0;
    });
  }

  /// Ouvre le formulaire de dépense avec enregistrement SQLite + apprentissage.
  Future<void> openAddExpense() async {
    final savedExpense = await Navigator.push<Expense>(
      context,
      MaterialPageRoute(
        builder: (_) => ExpenseFormScreen(
          onPersist: _expenseService.addExpense,
        ),
      ),
    );
    if (savedExpense == null || !mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Dépense enregistrée'),
        backgroundColor: AppColors.emerald,
      ),
    );
  }

  void _openStatistics() {
    setState(() {
      _selectedIndex = 3;
    });
  }

  void _openCategoryHistory(Map<String, dynamic> category) {
    setState(() {
      _selectedCategoryId = category['id_categorie'] as int;
      _selectedCategoryName = category['nom_categorie']?.toString() ?? 'Autres';
      _highlightedExpenseId = null;
      _historyKey++;
      _selectedIndex = 1;
    });
  }

  void _onNavigationTap(int index) {
    setState(() {
      _showSavings = false;
      _selectedIndex = index;

      if (index != 1) {
        _highlightedExpenseId = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _showSavings
          ? SavingsScreen(onBack: _closeSavings)
          : IndexedStack(
              index: switch (_selectedIndex) {
                0 => 0,
                1 => 1,
                3 => 2,
                4 => 3,
                _ => 0,
              },
              children: [
                DashboardScreen(
                  onSeeAllTransactions: () {
                    setState(() {
                      _selectedCategoryId = null;
                      _selectedCategoryName = null;
                      _highlightedExpenseId = null;
                      _historyKey++;
                      _selectedIndex = 1;
                    });
                  },
                  onSeeAllCategories: _openStatistics,
                  onOpenSavings: _openSavings,
                ),
                HistoryScreen(
                  key: ValueKey(_historyKey),
                  initialCategoryId: _selectedCategoryId,
                  initialCategoryName: _selectedCategoryName,
                  highlightedExpenseId: _highlightedExpenseId,
                ),
                StatisticsScreen(onCategoryTap: _openCategoryHistory),
                const SettingsScreen(),
              ],
            ),
      bottomNavigationBar: AppBottomBar(
        currentIndex: _selectedIndex,
        onTap: _onNavigationTap,
        onAdd: openAddExpense,
      ),
    );
  }
}