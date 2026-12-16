import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:smart_expense_ai/database/database_helper.dart';
import 'package:smart_expense_ai/models/category_rule.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/screens/expenses/expenses_screen.dart';
import 'package:smart_expense_ai/screens/settings_screen.dart';
import 'package:smart_expense_ai/screens/statistics_screen.dart';
import 'package:smart_expense_ai/services/budget_service.dart';
import 'package:smart_expense_ai/services/category_service.dart';
import 'package:smart_expense_ai/services/expense_service.dart';
import 'package:smart_expense_ai/services/preferences_service.dart';
import 'package:smart_expense_ai/services/statistics_service.dart';

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 10),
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

  group('Phase P1 Services', () {
    test('CategoryService full CRUD and rule management', () async {
      final service = CategoryService();

      // Ajouter et modifier une catégorie.
      final newCatId = await service.addCategory(
        nom: 'Voyages',
        icone: 'flight',
        couleur: '#2878F0',
      );
      expect(newCatId, greaterThan(0));

      await service.updateCategory(
        idCategorie: newCatId,
        nom: 'Voyages & Hôtels',
        icone: 'flight',
        couleur: '#08B9D5',
      );

      final all = await service.getAllCategories();
      final edited = all.firstWhere((c) => c.idCategorie == newCatId);
      expect(edited.nomCategorie, 'Voyages & Hôtels');
      expect(edited.active, isTrue);

      // Désactiver puis réactiver.
      await service.setCategoryActive(newCatId, false);
      final activeOnly = await service.getActiveCategories();
      expect(activeOnly.any((c) => c.idCategorie == newCatId), isFalse);

      await service.setCategoryActive(newCatId, true);
      final reactivated = await service.getActiveCategories();
      expect(reactivated.any((c) => c.idCategorie == newCatId), isTrue);

      // Protection de "Autres".
      final autres = activeOnly.firstWhere((c) => c.nomCategorie == 'Autres');
      await expectLater(
        () => service.setCategoryActive(autres.idCategorie!, false),
        throwsArgumentError,
      );

      // Gestion des règles.
      final ruleId = await service.addRule(
        CategoryRule(motCle: 'billet avion', idCategorie: newCatId),
      );
      await service.updateRule(
        CategoryRule(
          idRegle: ruleId,
          motCle: 'hotel',
          idCategorie: newCatId,
        ),
      );
      final detailedRules = await service.getRulesWithCategory();
      expect(
        detailedRules.any(
          (r) =>
              r.rule.idRegle == ruleId &&
              r.rule.motCle == 'hotel' &&
              r.nomCategorie == 'Voyages & Hôtels',
        ),
        isTrue,
      );

      await service.deleteRule(ruleId);
      final afterDelete = await service.getRules();
      expect(afterDelete.any((r) => r.idRegle == ruleId), isFalse);
    });

    test('StatisticsService computes monthly and 6-month aggregates', () async {
      // Les données initiales contiennent 6 dépenses en 2026-12 (25+40+80+100+120+60 = 425).
      final stats = await StatisticsService.loadStatistics(
        mois: '2026-12',
        period: StatisticsPeriod.month,
      );

      expect(stats.expenseCount, 6);
      expect(stats.totalDepenses, closeTo(425.0, 0.001));
      expect(stats.maxExpense, closeTo(120.0, 0.001));
      expect(stats.budgetLimite, closeTo(1500.0, 0.001));
      expect(stats.monthlyTrend.length, 6);
      expect(stats.dailySpending, isNotEmpty);

      final pctSum = stats.categoryStats.fold<double>(
        0.0,
        (sum, s) => sum + s.percentage,
      );
      expect(pctSum, closeTo(100.0, 0.01));

      // Mois sans dépenses.
      final emptyStats = await StatisticsService.loadStatistics(
        mois: '2025-01',
        period: StatisticsPeriod.month,
      );
      expect(emptyStats.expenseCount, 0);
      expect(emptyStats.totalDepenses, 0.0);
    });

    test('ExpenseService CSV export and BudgetService helpers', () async {
      final expenseService = ExpenseService();
      final categories = await CategoryService().getActiveCategories();
      final food =
          categories.firstWhere((c) => c.nomCategorie == 'Alimentation');

      await expenseService.addExpense(
        Expense(
          description: 'Dîner "spécial", café',
          montant: 55.5,
          dateDepense: '2026-12-10',
          idCategorie: food.idCategorie!,
        ),
      );

      final csv = await expenseService.exportExpensesToCsv();
      expect(
        csv,
        contains(
          'id_depense,date_depense,description,montant,categorie,categorie_modifiee',
        ),
      );
      expect(csv, contains('"Dîner ""spécial"", café"'));

      final budgets = await BudgetService.getAllBudgets();
      expect(budgets.length, greaterThanOrEqualTo(3));

      await BudgetService.saveBudget('2027-05', 2200);
      expect((await BudgetService.getBudget('2027-05'))?.montantLimite, 2200);
      await BudgetService.deleteBudget('2027-05');
      expect(await BudgetService.getBudget('2027-05'), isNull);
    });

    test('PreferencesService persists auto-classification setting', () async {
      expect(await PreferencesService.isAutoClassifyEnabled(), isTrue);
      await PreferencesService.setAutoClassifyEnabled(false);
      expect(await PreferencesService.isAutoClassifyEnabled(), isFalse);
    });
  });

  group('Phase P1 Screens', () {
    testWidgets('StatisticsScreen renders charts and period switch',
        (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: StatisticsScreen()));
      await _pumpUntilFound(tester, find.text('Statistiques'));
      await _pumpUntilFound(tester, find.text('Total dépensé'));

      expect(find.text('Évolution sur 6 mois'), findsOneWidget);

      await tester.tap(find.text('6 derniers mois'));
      await tester.pump();
      await _pumpUntilFound(tester, find.text('Sur 6 mois'));
      expect(find.text('Sur 6 mois'), findsOneWidget);
    });

    testWidgets('ExpensesScreen filters by category chip',
        (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: ExpensesScreen()));
      await _pumpUntilFound(tester, find.text('Taxi vers ENIAD'));

      expect(find.text('Taxi vers ENIAD'), findsOneWidget);
      expect(find.text('Restaurant'), findsOneWidget);

      // Filtrer sur Alimentation (premier chip visible).
      await tester.tap(find.widgetWithText(ChoiceChip, 'Alimentation'));
      await tester.pump();

      expect(find.text('Restaurant'), findsOneWidget);
      expect(find.text('Taxi vers ENIAD'), findsNothing);
    });

    testWidgets(
        'SettingsScreen opens Categories and Rules management screens',
        (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
      await _pumpUntilFound(tester, find.text('Catégories de dépenses'));

      // Ouvrir gestion des catégories.
      await tester.tap(find.text('Catégories de dépenses'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await _pumpUntilFound(tester, find.text('Nouvelle catégorie'));
      expect(find.text('Transport'), findsOneWidget);

      // Revenir aux paramètres et attendre la fin de l'animation de retour.
      await tester.pageBack();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      // Ouvrir gestion des règles et filtrer sur "taxi".
      await tester.tap(find.text('Règles de classification'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await _pumpUntilFound(tester, find.text('bus'));

      await tester.enterText(find.byType(TextField), 'taxi');
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(ListView),
          matching: find.text('taxi'),
        ),
        findsOneWidget,
      );
    });
  });
}
