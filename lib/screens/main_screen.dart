import 'package:flutter/material.dart';
import '../widgets/app_bottom_bar.dart';
import 'add_expense_screen.dart';
import 'dashboard_screen.dart';
import 'expenses_screen.dart';
import 'settings_screen.dart';
import 'statistics_screen.dart';

/// Écran principal : il contient la barre du bas et affiche l'onglet choisi.
/// - Onglets (même niveau)  -> on change `currentIndex`        (séance 7 : NavigationBar)
/// - Bouton +               -> Navigator.push vers le formulaire (séance 7 : push / pop)
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int currentIndex = 0;

  Future<void> openAddExpense() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const AddExpenseScreen()),
    );
    // Le formulaire renvoie true quand la dépense est enregistrée.
    if (result == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dépense enregistrée')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      DashboardScreen(
        // « Voir tout » des catégories ouvre l'onglet Stats
        onSeeAllCategories: () => setState(() => currentIndex = 2),
      ),
      const ExpensesScreen(),
      const StatisticsScreen(),
      const SettingsScreen(),
    ];

    return Scaffold(
      body: screens[currentIndex],
      bottomNavigationBar: AppBottomBar(
        currentIndex: currentIndex,
        onTap: (index) => setState(() => currentIndex = index),
        onAdd: openAddExpense,
      ),
    );
  }
}