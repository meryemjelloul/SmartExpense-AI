import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/main_screen.dart';
import 'services/preferences_service.dart';
import 'utils/app_colors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await PreferencesService.loadThemeMode();

  await SystemChrome.setEnabledSystemUIMode(
    SystemUiMode.manual,
    overlays: [SystemUiOverlay.top],
  );

  runApp(const SmartExpenseApp());
}

class SmartExpenseApp extends StatelessWidget {
  const SmartExpenseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: PreferencesService.themeModeNotifier,
      builder: (context, themeMode, _) {
        return MaterialApp(
          title: 'SmartExpense AI',
          debugShowCheckedModeBanner: false,
          themeMode: themeMode,

          // Thème clair
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            scaffoldBackgroundColor: AppColors.background,
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.navy,
              primary: AppColors.navy,
              secondary: AppColors.emerald,
              brightness: Brightness.light,
            ),
          ),

          // Thème sombre
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.navy,
              primary: AppColors.emerald,
              secondary: AppColors.cyan,
              brightness: Brightness.dark,
            ),
          ),

          // Écran principal avec navigation
          home: const MainScreen(),
        );
      },
    );
  }
}