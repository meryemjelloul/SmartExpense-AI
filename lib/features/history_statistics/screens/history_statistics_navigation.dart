
import 'package:flutter/material.dart';

import '../../../utils/app_colors.dart';
import '../../savings/screens/savings_screen.dart';
import 'history_screen.dart';
import 'statistics_screen.dart';

class HistoryStatisticsNavigation extends StatefulWidget {
  final int initialIndex;

  const HistoryStatisticsNavigation({
    super.key,
    this.initialIndex = 0,
  });

  @override
  State<HistoryStatisticsNavigation> createState() =>
      _HistoryStatisticsNavigationState();
}

class _HistoryStatisticsNavigationState
    extends State<HistoryStatisticsNavigation> {
  int _selectedIndex = 0;

  int? _selectedCategoryId;
  String? _selectedCategoryName;

  int _historyKey = 0;
  @override
  void initState() {
    super.initState();

    _selectedIndex = widget.initialIndex.clamp(0, 2);
  }

  void _openCategoryHistory(Map<String, dynamic> category) {
    setState(() {
      _selectedCategoryId = category['id_categorie'] as int;
      _selectedCategoryName =
          category['nom_categorie']?.toString() ?? 'Autres';

      _historyKey++;
      _selectedIndex = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      body: IndexedStack(
        index: _selectedIndex,
        children: [
          HistoryScreen(
            key: ValueKey(_historyKey),
            initialCategoryId: _selectedCategoryId,
            initialCategoryName: _selectedCategoryName,
          ),

          StatisticsScreen(
            onCategoryTap: _openCategoryHistory,
          ),

          const SavingsScreen(),
        ],
      ),

      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        backgroundColor: AppColors.white,
        indicatorColor: AppColors.emerald.withValues(alpha: 0.15),
        elevation: 8,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.history_rounded),
            selectedIcon: Icon(
              Icons.history_rounded,
              color: AppColors.emerald,
            ),
            label: 'Historique',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_rounded),
            selectedIcon: Icon(
              Icons.bar_chart_rounded,
              color: AppColors.emerald,
            ),
            label: 'Statistiques',
          ),
          NavigationDestination(
            icon: Icon(Icons.savings_rounded),
            selectedIcon: Icon(
              Icons.savings_rounded,
              color: AppColors.emerald,
            ),
            label: 'Ã‰pargne',
          ),
        ],
      ),
    );
  }
}

