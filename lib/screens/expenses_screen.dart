import 'package:flutter/material.dart';
import '../utils/app_colors.dart';

class ExpensesScreen extends StatelessWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        title: const Text('Mes dépenses'),
      ),
      body: const Center(child: Text('À remplacer par le Membre 4')),
    );
  }
}