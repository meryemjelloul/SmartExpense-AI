import 'package:flutter/material.dart';
import 'screens/dashboard_screen.dart';
import 'utils/app_colors.dart';

// Version de TEST pour travailler seule sur le Dashboard.
// Au moment de l'intégration, UNE seule personne (Membre « navigation »)
// modifie ce fichier pour ajouter la barre de navigation et les autres écrans.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SmartExpenseApp());
}

class SmartExpenseApp extends StatelessWidget {
  const SmartExpenseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SmartExpense AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.navy,
          primary: AppColors.navy,
          secondary: AppColors.emerald,
        ),
      ),
      home: const DashboardScreen(),
    );
  }
}