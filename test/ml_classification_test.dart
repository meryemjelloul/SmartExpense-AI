import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:smart_expense_ai/data/training_data.dart';
import 'package:smart_expense_ai/database/database_helper.dart';
import 'package:smart_expense_ai/ml/classification_metrics.dart';
import 'package:smart_expense_ai/ml/naive_bayes_classifier.dart';
import 'package:smart_expense_ai/ml/text_preprocessor.dart';
import 'package:smart_expense_ai/services/category_service.dart';
import 'package:smart_expense_ai/services/classification_service.dart';
import 'package:smart_expense_ai/services/learning_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await DatabaseHelper.instance.resetForTest(dbPath: inMemoryDatabasePath);
    LearningService.shared.resetForTest();
  });

  tearDown(() async {
    LearningService.shared.resetForTest();
    await DatabaseHelper.instance.resetForTest();
  });

  group('TextPreprocessor', () {
    test('normalise accents, supprime mots vides et montants', () {
      final prep = TextPreprocessor();
      final tokens = prep.tokenize('Achat Café et Pain pour 25 DH !');
      expect(tokens, equals(['cafe', 'pain']));
    });
  });

  group('NaiveBayesClassifier', () {
    test('entraîne sur trainingExamples et prédit des descriptions inédites', () {
      final nb = NaiveBayesClassifier();
      nb.train(trainingExamples);

      expect(nb.isTrained, isTrue);
      expect(nb.categories.contains('Autres'), isFalse);

      final pred = nb.predict('Trajet matin tramway rabat');
      expect(pred, isNotNull);
      expect(pred!.categoryName, 'Transport');
      expect(pred.confidence, greaterThan(0.25));
      expect(pred.confidence, lessThanOrEqualTo(1.0));
      expect(pred.recognizedWords, isNotEmpty);
    });

    test('retourne null pour mots totalement inconnus (aucune prédiction inventée)', () {
      final nb = NaiveBayesClassifier();
      nb.train(trainingExamples);

      expect(nb.predict('Xylophone zoroastre blabla'), isNull);
      expect(nb.predict('Achat paiement depense 150 DH'), isNull);
    });

    test('respecte le seuil de confiance configurable', () {
      final nb = NaiveBayesClassifier(confidenceThreshold: 0.99);
      nb.train(trainingExamples);

      // Une prédiction incertaine en dessous de 0.99 doit retourner null.
      expect(nb.predict('Facture'), isNull);
    });

    test('évalue les métriques expérimentales sur 44 descriptions séparées', () {
      expect(evaluationExamples.length, greaterThanOrEqualTo(40));

      // Aucune fuite : aucune description exacte partagée entre train et eval.
      final trainSet = trainingExamples.map((e) => e.description).toSet();
      final evalSet = evaluationExamples.map((e) => e.description).toSet();
      expect(trainSet.intersection(evalSet), isEmpty);

      final nb = NaiveBayesClassifier();
      nb.train(trainingExamples);

      final report = ClassificationMetrics.evaluate(nb, evaluationExamples);
      expect(report.totalSamples, evaluationExamples.length);
      expect(report.accuracy, greaterThanOrEqualTo(0.75));
      expect(report.macroF1, greaterThanOrEqualTo(0.70));
      expect(report.confusionMatrix.length, greaterThanOrEqualTo(11));
      expect(report.formatSummary(), contains('petit corpus fictif'));
    });
  });

  group('LearningService.shared & ClassificationService intégrés', () {
    test('useMl = true prédit via Naive Bayes lorsqu\'aucune règle ne matche', () async {
      // "Voyage interurbain" : ni "voyage" seul? Attention "voyage" est règle Loisirs!
      // Utilisons une description sans mot-clé de règle exact mais avec mots ML ("cantine", "tajine", "etudiante"...)
      // Ici créons une expression sans règle SQLite : "Bilan vitamine clinique" (supprimons les règles ou testons mots du corpus ML hors règles comme "tajine", "bilan", "semestre").
      final cats = await CategoryService().getActiveCategories();
      expect(cats, isNotEmpty);

      final serviceMl = ClassificationService(enableMl: true);
      final result = await serviceMl.classify('Tajine midi campus');
      expect(result, isNotNull);
      expect(result!.isAutomatic, isTrue);
      expect(result.source, 'ml');
      expect(result.nomCategorie, 'Alimentation');
      expect(result.explanation, contains('Naive Bayes'));
      expect(result.explanation, contains('données fictives'));
    });

    test('useMl = false continue de fonctionner uniquement avec règles et corrections', () async {
      final serviceNoMl = ClassificationService(enableMl: false);

      final ruleResult = await serviceNoMl.classify('Taxi 25 DH');
      expect(ruleResult!.source, 'regle');
      expect(ruleResult.nomCategorie, 'Transport');

      final mlOnlyText = await serviceNoMl.classify('Tajine midi campus');
      expect(mlOnlyText!.isAutomatic, isFalse);
      expect(mlOnlyText.source, 'repli');
      expect(mlOnlyText.explanation, 'Catégorie à confirmer');
    });

    test('saveCorrection enregistre l\'exemple, actualise le modèle et prime sur une prédiction contradictoire', () async {
      final cats = await CategoryService().getActiveCategories();
      final etudes = cats.firstWhere((c) => c.nomCategorie == 'Études');

      await LearningService.shared.saveCorrection(
        description: 'Tajine midi campus',
        idCategorie: etudes.idCategorie!,
        selectedKeyword: 'tajine',
      );

      final examples = await LearningService.shared.getSavedExamples();
      expect(examples.length, 1);
      expect(examples.first.texteNormalise, 'tajine midi campus');

      // Vérifie absence de doublon si enregistrée une seconde fois.
      final insertedAgain = await LearningService.shared.saveCorrection(
        description: 'Tajine midi campus',
        idCategorie: etudes.idCategorie!,
        selectedKeyword: 'tajine',
      );
      expect(insertedAgain, isFalse);
      expect((await LearningService.shared.getSavedExamples()).length, 1);

      final service = ClassificationService(enableMl: true);
      final result = await service.classify('Tajine midi campus');
      expect(result!.nomCategorie, 'Études');
      expect(result.source, 'correction');
      expect(result.explanation, 'Appris de vos corrections · simulation locale');
    });
  });
}