import 'package:flutter/material.dart';
import '../utils/app_colors.dart';

/// ÉCRAN PROVISOIRE - onglet « Paramètres » (à attribuer plus tard).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        title: const Text('Paramètres'),
      ),
      body: const Center(child: Text('À faire plus tard')),
    );
  }
}