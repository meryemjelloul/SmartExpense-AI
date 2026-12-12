import 'package:flutter/material.dart';
import 'screens/main_screen.dart';
import 'utils/app_colors.dart';

// main.dart ne contient que le démarrage : MainScreen gère la navigation.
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
      home: const MainScreen(),
    );
  }
}