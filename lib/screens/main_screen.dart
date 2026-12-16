
import 'package:flutter/material.dart';

import '../widgets/app_bottom_bar.dart';
import '../features/history_statistics/screens/history_statistics_navigation.dart';
import 'add_expense_screen.dart';
import 'dashboard_screen.dart';
import 'expenses_screen.dart';
import 'settings_screen.dart';

/// Écran principal de SmartExpense AI.
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int currentIndex = 0;
  int historyInitialIndex = 0;

  Future<void> openAddExpense() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const AddExpenseScreen(),
      ),
    );

    if (result == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dépense enregistrée'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      DashboardScreen(
        onSeeAllTransactions: () {
          setState(() {
            historyInitialIndex = 0; // 0 = Historique (history_screen.dart)
            currentIndex = 2;        // onglet Stats
          });
        },
      ),
      const ExpensesScreen(),
      HistoryStatisticsNavigation(
        key: ValueKey(historyInitialIndex),
        initialIndex: historyInitialIndex,
      ),
      const SettingsScreen(),
    ];

    return Scaffold(
      body: screens[currentIndex],
      bottomNavigationBar: AppBottomBar(
        currentIndex: currentIndex,
        onTap: (index) {
          setState(() {
            currentIndex = index;

            if (index == 2) {
              historyInitialIndex = 0;
            }
          });
        },
        onAdd: openAddExpense,
      ),
    );
  }
}
