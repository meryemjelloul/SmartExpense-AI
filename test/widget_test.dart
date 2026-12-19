import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:smart_expense_ai/database/database_helper.dart';
import 'package:smart_expense_ai/main.dart';
import 'package:smart_expense_ai/services/expense_service.dart';
import 'package:smart_expense_ai/services/learning_service.dart';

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
    LearningService.shared.resetForTest();
  });

  tearDown(() async {
    LearningService.shared.resetForTest();
    await DatabaseHelper.instance.resetForTest();
  });

  testWidgets('SmartExpenseApp launches and loads dashboard',
      (WidgetTester tester) async {
    await tester.pumpWidget(const SmartExpenseApp());
    await _pumpUntilFound(tester, find.text('SmartExpense AI'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 400)),
    );
    await tester.pump();

    expect(find.byType(SmartExpenseApp), findsOneWidget);
    expect(find.text('SmartExpense AI'), findsOneWidget);
  });

  testWidgets(
      'Adding expense via bottom + button classifies and saves to SQLite',
      (WidgetTester tester) async {
    await tester.pumpWidget(const SmartExpenseApp());
    await _pumpUntilFound(tester, find.text('SmartExpense AI'));

    // Toucher le bouton + central dans AppBottomBar.
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await _pumpUntilFound(tester, find.text('Nouvelle dépense'));
    await _pumpUntilFound(tester, find.text('Autres'));

    expect(find.text('Nouvelle dépense'), findsOneWidget);

    // Saisir une description et un montant.
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Course taxi gare',
    );
    await tester.enterText(find.byType(TextFormField).at(1), '45.50');

    // Déclencher le debounce (400ms) puis attendre le résultat SQLite.
    await tester.pump(const Duration(milliseconds: 450));
    await _pumpUntilFound(
      tester,
      find.text('Règle utilisée : taxi · simulation locale'),
    );

    expect(
      find.text('Règle utilisée : taxi · simulation locale'),
      findsOneWidget,
    );

    // Enregistrer la dépense.
    await tester.ensureVisible(find.text('Enregistrer la dépense'));
    await tester.tap(find.text('Enregistrer la dépense'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await _pumpUntilFound(tester, find.text('Dépense enregistrée'));

    expect(find.text('Dépense enregistrée'), findsWidgets);

    final expenses =
        await tester.runAsync(() => ExpenseService().getExpenses());
    expect(
      expenses!.any(
        (e) =>
            e.description == 'Course taxi gare' &&
            e.montant == 45.5 &&
            e.nomCategorie == 'Transport',
      ),
      isTrue,
    );

    // Démonter l'arbre de widgets puis flusher les dernières requêtes SQLite.
    await tester.pumpWidget(const SizedBox.shrink());
    for (int i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
  });
}