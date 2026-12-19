import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:smart_expense_ai/database/database_helper.dart';
import 'package:smart_expense_ai/intelligence/anomaly_service.dart';
import 'package:smart_expense_ai/intelligence/prediction_service.dart';
import 'package:smart_expense_ai/intelligence/recommendation_service.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/services/budget_service.dart';
import 'package:smart_expense_ai/services/category_service.dart';
import 'package:smart_expense_ai/services/expense_service.dart';

void main() {
  final anomalyService = AnomalyService();
  final recommendationService = RecommendationService();
  final predictionService = PredictionService();
  final expenseService = ExpenseService();
  final categoryService = CategoryService();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await DatabaseHelper.instance.resetForTest(dbPath: inMemoryDatabasePath);
  });

  tearDown(() async {
    await DatabaseHelper.instance.resetForTest();
  });

  group('AnomalyService', () {
    test('retourne null si moins de 5 dépenses comparables', () async {
      final cats = await categoryService.getActiveCategories();
      final loisirs = cats.firstWhere((c) => c.nomCategorie == 'Loisirs');

      final candidate = Expense(
        description: 'Sortie exceptionnelle',
        montant: 900.0,
        dateDepense: '2026-12-12',
        idCategorie: loisirs.idCategorie!,
        nomCategorie: loisirs.nomCategorie,
      );

      // Base initiale : 1 seule dépense en Loisirs.
      expect(await anomalyService.evaluateExpense(candidate), isNull);
    });

    test('détecte une anomalie avec >= 5 antécédents et exclut la dépense elle-même',
        () async {
      final cats = await categoryService.getActiveCategories();
      final food = cats.firstWhere((c) => c.nomCategorie == 'Alimentation');

      // Base initiale a déjà 1 dépense Alimentation (40). On en ajoute 4 (35, 42, 38, 45).
      for (final amount in [35.0, 42.0, 38.0, 45.0]) {
        await expenseService.addExpense(
          Expense(
            description: 'Repas campus',
            montant: amount,
            dateDepense: '2026-12-10',
            idCategorie: food.idCategorie!,
          ),
        );
      }

      // Dépense normale -> null.
      final normal = Expense(
        description: 'Snack',
        montant: 42.0,
        dateDepense: '2026-12-11',
        idCategorie: food.idCategorie!,
      );
      expect(await anomalyService.evaluateExpense(normal), isNull);

      // Dépense très élevée -> anomalie détectée.
      await expenseService.addExpense(
        Expense(
          description: 'Dîner groupe',
          montant: 320.0,
          dateDepense: '2026-12-12',
          idCategorie: food.idCategorie!,
        ),
      );

      final anomalies = await anomalyService.detectAnomaliesForMonth('2026-12');
      expect(anomalies.length, 1);
      expect(anomalies.first.expense.description, 'Dîner groupe');
      expect(anomalies.first.comparableCount, 5);
      expect(anomalies.first.zScore, greaterThanOrEqualTo(2.0));
      expect(anomalies.first.message, contains('Alimentation'));
    });

    test('gère un écart-type nul sans division par zéro', () async {
      final cats = await categoryService.getActiveCategories();
      final shopping = cats.firstWhere((c) => c.nomCategorie == 'Shopping');

      for (int i = 0; i < 5; i++) {
        await expenseService.addExpense(
          Expense(
            description: 'Article fixe $i',
            montant: 50.0,
            dateDepense: '2026-12-0$i'.replaceAll('2026-12-00', '2026-12-01'),
            idCategorie: shopping.idCategorie!,
          ),
        );
      }

      final same = Expense(
        description: 'Même prix',
        montant: 50.0,
        dateDepense: '2026-12-12',
        idCategorie: shopping.idCategorie!,
      );
      expect(await anomalyService.evaluateExpense(same), isNull);

      final outlier = Expense(
        description: 'Achat exceptionnel',
        montant: 200.0,
        dateDepense: '2026-12-12',
        idCategorie: shopping.idCategorie!,
      );
      final detected = await anomalyService.evaluateExpense(outlier);
      expect(detected, isNotNull);
      expect(detected!.standardDeviation, 0.0);
      expect(detected.zScore.isFinite, isTrue);
    });
  });

  group('RecommendationService', () {
    test('retourne une liste vide si aucune donnée sur le mois', () async {
      final recs = await recommendationService.generateRecommendations(
        '2025-02',
      );
      expect(recs, isEmpty);
    });

    test('détecte une hausse par rapport au mois précédent et une pression budget',
        () async {
      final cats = await categoryService.getActiveCategories();
      final transport = cats.firstWhere((c) => c.nomCategorie == 'Transport');
      final loisirs = cats.firstWhere((c) => c.nomCategorie == 'Loisirs');

      // Mois précédent 2027-01 : Transport = 100.
      await expenseService.addExpense(
        Expense(
          description: 'Taxi janvier',
          montant: 100.0,
          dateDepense: '2027-01-10',
          idCategorie: transport.idCategorie!,
        ),
      );

      // Mois cible 2027-02 (budget initial = 1600) : Transport = 450, Loisirs = 950 (total = 1400 -> 87.5%).
      await expenseService.addExpense(
        Expense(
          description: 'Voyage train février',
          montant: 450.0,
          dateDepense: '2027-02-05',
          idCategorie: transport.idCategorie!,
        ),
      );
      await expenseService.addExpense(
        Expense(
          description: 'Sortie février',
          montant: 950.0,
          dateDepense: '2027-02-08',
          idCategorie: loisirs.idCategorie!,
        ),
      );

      final recs = await recommendationService.generateRecommendations(
        '2027-02',
      );
      expect(recs, isNotEmpty);
      expect(
        recs.any((r) => r.message.contains('Transport') && r.message.contains('augmenté')),
        isTrue,
      );
      expect(
        recs.any((r) => r.justification.contains('Calcul local')),
        isTrue,
      );
    });
  });

  group('PredictionService', () {
    test('calcule la prévision et une fourchette cohérente en milieu de mois',
        () async {
      // Base initiale 2026-12 : total = 425 MAD.
      final pred = await predictionService.predictEndOfMonth(
        '2026-12',
        referenceDate: DateTime(2026, 12, 15),
      );

      expect(pred.hasEnoughData, isTrue);
      expect(pred.elapsedDays, 15);
      expect(pred.totalDaysInMonth, 31);
      expect(pred.spentSoFar, closeTo(425.0, 0.001));
      expect(pred.dailyAverage, closeTo(425.0 / 15.0, 0.001));
      expect(pred.estimatedEndOfMonth, closeTo((425.0 / 15.0) * 31.0, 0.01));
      expect(pred.lowerBound, greaterThanOrEqualTo(pred.spentSoFar));
      expect(pred.upperBound, greaterThan(pred.estimatedEndOfMonth));
      expect(pred.message, contains('Estimation illustrative'));
    });

    test('gère un mois vide et un mois futur sans division par zéro', () async {
      final emptyPred = await predictionService.predictEndOfMonth(
        '2025-03',
        referenceDate: DateTime(2025, 3, 10),
      );
      expect(emptyPred.hasEnoughData, isFalse);
      expect(emptyPred.estimatedEndOfMonth, 0.0);

      final futurePred = await predictionService.predictEndOfMonth(
        '2027-06',
        referenceDate: DateTime(2026, 12, 18),
      );
      expect(futurePred.hasEnoughData, isFalse);
      expect(futurePred.elapsedDays, 0);
    });

    test('gère une grosse dépense dès le 1er jour du mois sans planter',
        () async {
      final cats = await categoryService.getActiveCategories();
      final logement = cats.firstWhere((c) => c.nomCategorie == 'Logement');
      await BudgetService.saveBudget('2027-03', 3000);
      await expenseService.addExpense(
        Expense(
          description: 'Loyer mars',
          montant: 1500.0,
          dateDepense: '2027-03-01',
          idCategorie: logement.idCategorie!,
        ),
      );

      final pred = await predictionService.predictEndOfMonth(
        '2027-03',
        referenceDate: DateTime(2027, 3, 1),
      );
      expect(pred.hasEnoughData, isTrue);
      expect(pred.elapsedDays, 1);
      expect(pred.lowerBound, greaterThanOrEqualTo(1500.0));
      expect(pred.disclaimer, contains('illustrative'));
    });
  });
}