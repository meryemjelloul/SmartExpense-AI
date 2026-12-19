import 'package:flutter/material.dart';

import '../utils/app_colors.dart';

/// Barre de navigation principale :
/// Accueil, Historique, Ajouter, Statistiques, Paramètres.
class AppBottomBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback onAdd;

  const AppBottomBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final barBg = isDark ? theme.colorScheme.surface : AppColors.white;

    return Container(
      decoration: BoxDecoration(
        color: barBg,
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A061B49),
            blurRadius: 12,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: [
              _item(context, 0, Icons.home_rounded, 'Accueil'),
              _item(context, 1, Icons.history_rounded, 'Historique'),

              // Bouton central : action Ajouter.
              Expanded(
                child: Center(
                  child: GestureDetector(
                    onTap: onAdd,
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        gradient: AppColors.financeGradient,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.add,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                  ),
                ),
              ),

              _item(context, 3, Icons.bar_chart_rounded, 'Statistiques'),
              _item(context, 4, Icons.settings_rounded, 'Paramètres'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(
    BuildContext context,
    int index,
    IconData icon,
    String label,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final selected = currentIndex == index;
    final selectedColor = isDark ? AppColors.emerald : AppColors.navy;
    final unselectedColor = isDark
        ? theme.colorScheme.onSurfaceVariant
        : AppColors.textSecondary;
    final color = selected ? selectedColor : unselectedColor;

    return Expanded(
      child: InkWell(
        onTap: () => onTap(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}