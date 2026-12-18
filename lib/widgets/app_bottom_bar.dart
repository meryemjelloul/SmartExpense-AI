import 'package:flutter/material.dart';

import '../utils/app_colors.dart';

/// Barre de navigation du bas : Accueil, Dépenses, [+], Stats, Paramètres.
/// Elle ne connaît AUCUN écran : elle prévient seulement MainScreen
/// qu'on a touché un bouton (callbacks, séance 6).
class AppBottomBar extends StatelessWidget {
  final int currentIndex; // 0 Accueil, 1 Dépenses, 2 Stats, 3 Paramètres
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
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        boxShadow: [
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
          height: 64,
          child: Row(
            children: [
              item(0, Icons.home, 'Accueil'),
              item(1, Icons.receipt_long, 'Dépenses'),
              // Bouton + au centre (ouvre le formulaire, ne change pas d'onglet)
              GestureDetector(
                onTap: onAdd,
                child: Container(
                  width: 52,
                  height: 52,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: const BoxDecoration(
                    gradient: AppColors.financeGradient,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.add, color: Colors.white, size: 30),
                ),
              ),
              item(2, Icons.bar_chart, 'Stats'),
              item(3, Icons.settings, 'Paramètres'),
            ],
          ),
        ),
      ),
    );
  }

  Widget item(int index, IconData icon, String label) {
    final selected = currentIndex == index;
    final color = selected ? AppColors.navy : AppColors.textSecondary;
    return Expanded(
      child: InkWell(
        onTap: () => onTap(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
