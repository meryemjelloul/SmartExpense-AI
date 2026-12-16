
import 'package:flutter/material.dart';

import '../features/savings/screens/savings_screen.dart';
import '../widgets/app_bottom_bar.dart';
import '../features/history_statistics/screens/history_screen.dart';
import '../features/history_statistics/screens/statistics_screen.dart';
import '../models/expense.dart' as legacy;
import '../services/expense_service.dart';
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

  /// Ouvre le formulaire, enregistre la dépense,
  /// puis redirige vers l'Historique.
  Future<void> openAddExpense() async {
    final result = await Navigator.push<legacy.Expense>(
      context,
      MaterialPageRoute(
        builder: (_) => const ExpenseFormScreen(),
      ),
    );

    if (result == null || !mounted) return;

    try {
      final insertedId = await _expenseService.addExpense(result);

      if (!mounted) return;

      setState(() {
        _showSavings = false;

        // Réinitialiser le filtre de catégorie.
        _selectedCategoryId = null;
        _selectedCategoryName = null;

        // Identifier la nouvelle dépense.
        _highlightedExpenseId = insertedId;

        // Recréer l'Historique pour actualiser son affichage.
        _historyKey++;

        // Ouvrir l'onglet Historique.
        _selectedIndex = 1;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dépense enregistrée'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Erreur lors de l’enregistrement : $e',
          ),
        ),
      );
    }
  }

  void _openStatistics() {
    setState(() {
      _selectedIndex = 3;
    });
  }

  void _openCategoryHistory(Map<String, dynamic> category) {
    setState(() {
      _selectedCategoryId = category['id_categorie'] as int;
      _selectedCategoryName =
          category['nom_categorie']?.toString() ?? 'Autres';

      // Éviter de réafficher un ancien badge après recréation.
      _highlightedExpenseId = null;

      _historyKey++;
      _selectedIndex = 1;
    });
  }

  void _onNavigationTap(int index) {
    setState(() {
      _showSavings = false;
      _selectedIndex = index;

      // Ne pas conserver un ancien ID pour une future recréation.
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
          StatisticsScreen(
            onCategoryTap: _openCategoryHistory,
          ),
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
