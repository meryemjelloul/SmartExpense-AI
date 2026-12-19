import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:smart_expense_ai/database/database_helper.dart';
import 'package:smart_expense_ai/models/budget.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/screens/settings/rules_management_screen.dart';
import 'package:smart_expense_ai/services/budget_service.dart';
import 'package:smart_expense_ai/services/category_service.dart';
import 'package:smart_expense_ai/services/expense_service.dart';
import 'package:smart_expense_ai/services/preferences_service.dart';
import 'package:smart_expense_ai/services/statistics_service.dart';

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  final stopwatch = Stopwatch()..start();
  while (stopwatch.elapsed < timeout) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    if (finder.evaluate().isNotEmpty) return;
  }
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await DatabaseHelper.instance.resetForTest(dbPath: inMemoryDatabasePath);
  });

  tearDown(() async {
    await DatabaseHelper.instance.resetForTest();
  });

  group('Budget & Alertes (Partie 3)', () {
    test('calcule alerte à 80% et dépassement au-delà de 100%', () {
      const budget = Budget(mois: '2026-12', montantLimite: 1000);

      final ok = DashboardData(
        mois: '2026-12',
        budget: budget,
        totalDepenses: 500,
        topCategories: const [],
        totalSemaine: 100,
        totalSemainePrecedente: 0,
      );
      expect(ok.proche, isFalse);
      expect(ok.depasse, isFalse);
      expect(ok.alerte, isNull);

      final warning = DashboardData(
        mois: '2026-12',
        budget: budget,
        totalDepenses: 800,
        topCategories: const [],
        totalSemaine: 100,
        totalSemainePrecedente: 0,
      );
      expect(warning.proche, isTrue);
      expect(warning.depasse, isFalse);
      expect(warning.alerte, contains('80%'));

      final over = DashboardData(
        mois: '2026-12',
        budget: budget,
        totalDepenses: 1150,
        topCategories: const [],
        totalSemaine: 100,
        totalSemainePrecedente: 0,
      );
      expect(over.depasse, isTrue);
      expect(over.restant, -150);
      expect(over.alerte, contains('dépassé'));
    });

    test('saveBudget refuse <= 0 et deleteBudget réinitialise', () async {
      await expectLater(
        () => BudgetService.saveBudget('2027-04', 0),
        throwsArgumentError,
      );
      await expectLater(
        () => BudgetService.saveBudget('2027-04', -50),
        throwsArgumentError,
      );

      await BudgetService.saveBudget('2027-04', 2000);
      expect((await BudgetService.getBudget('2027-04'))?.montantLimite, 2000);
      await BudgetService.deleteBudget('2027-04');
      expect(await BudgetService.getBudget('2027-04'), isNull);
    });
  });

  group('Cohérence Statistiques & Thème', () {
    test('somme des catégories == totalDepenses et catégorie dominante exacte',
        () async {
      final cats = await CategoryService().getActiveCategories();
      final transport = cats.firstWhere((c) => c.nomCategorie == 'Transport');
      final expenseService = ExpenseService();

      await expenseService.addExpense(
        Expense(
          description: 'Voyage test',
          montant: 300.0,
          dateDepense: '2026-12-11',
          idCategorie: transport.idCategorie!,
        ),
      );

      final stats = await StatisticsService.loadStatistics(mois: '2026-12');
      final budgetTotal = await BudgetService.getTotalDepenses('2026-12');

      expect(stats.totalDepenses, closeTo(budgetTotal, 0.001));
      final sumCategories = stats.categoryStats.fold<double>(
        0.0,
        (sum, c) => sum + c.total,
      );
      expect(sumCategories, closeTo(stats.totalDepenses, 0.001));
      expect(stats.dominantCategory?.nomCategorie, 'Transport');
    });

    test('PreferencesService persiste le ThemeMode', () async {
      expect(await PreferencesService.loadThemeMode(), ThemeMode.system);
      await PreferencesService.setThemeMode(ThemeMode.dark);
      expect(PreferencesService.themeModeNotifier.value, ThemeMode.dark);
      expect(await PreferencesService.loadThemeMode(), ThemeMode.dark);
    });
  });

  group('Confirmation restauration règles', () {
    testWidgets('affiche une boîte de confirmation avant restauration',
        (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: RulesManagementScreen()));
      await _pumpUntilFound(tester, find.text('abonnement'));

      await tester.tap(find.byTooltip('Restaurer les règles par défaut'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(
        find.text('Restaurer les règles par défaut ?'),
        findsOneWidget,
      );
      await tester.tap(find.text('Annuler'));
      await tester.pump();
    });
  });
}