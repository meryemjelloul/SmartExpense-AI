import 'package:flutter/material.dart';
import '../utils/app_colors.dart';

/// ÉCRAN PROVISOIRE - onglet « Stats ».
/// Membre 4 : remplace le contenu de ce fichier (garde le nom de la classe
/// StatisticsScreen et le constructeur const StatisticsScreen({super.key})).
class StatisticsScreen extends StatelessWidget {
  const StatisticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        title: const Text('Statistiques'),
      ),
      body: const Center(child: Text('À remplacer par le Membre 4')),
    );
  }
}