import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:smart_expense_ai/database/database_helper.dart';
import 'package:smart_expense_ai/models/category_rule.dart';
import 'package:smart_expense_ai/services/category_service.dart';
import 'package:smart_expense_ai/services/classification_service.dart';
import 'package:smart_expense_ai/services/learning_service.dart';

void main() {
  final classificationService = ClassificationService();
  final categoryService = CategoryService();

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

  group('Classification sur >= 30 descriptions (12 catégories)', () {
    final cases = <String, String>{
      // Transport
      'Taxi 25 DH': 'Transport',
      'Grand taxi Berkane Oujda': 'Transport',
      'Ticket tramway Rabat': 'Transport',
      'Carburant station Afriquia': 'Transport',
      'Billet train ONCF': 'Transport',
      // Alimentation
      'Courses Marjane': 'Alimentation',
      'Achat Carrefour market': 'Alimentation',
      'Hanout du quartier': 'Alimentation',
      'Commande Glovo tacos': 'Alimentation',
      'Déjeuner au restaurant': 'Alimentation',
      // Logement
      'Paiement loyer mensuel': 'Logement',
      'Facture syndic immeuble': 'Logement',
      'Chambre résidence universitaire': 'Logement',
      // Santé
      'Achat de pharmacie': 'Santé',
      'Consultation MÉDECIN généraliste': 'Santé',
      'Médicaments grippe': 'Santé',
      'Passage aux hôpitaux': 'Santé',
      // Études
      'Achat cahiers et stylos': 'Études',
      'Livre Python programmation': 'Études',
      'Photocopie cours université': 'Études',
      'Frais inscription faculté': 'Études',
      // Shopping
      'Vêtements Zara': 'Shopping',
      'Chaussures basket promo': 'Shopping',
      'Commande Jumia sac': 'Shopping',
      // Factures et services
      'Facture Lydec mois': 'Factures et services',
      'Recharge Inwi 50 DH': 'Factures et services',
      'Forfait Maroc Telecom': 'Factures et services',
      'Forfait Orange fibre': 'Factures et services',
      // Loisirs
      'Billet de cinéma': 'Loisirs',
      'Abonnement salle de sport': 'Loisirs',
      // Abonnements
      'Abonnement Spotify étudiant': 'Abonnements',
      'Renouvellement Netflix': 'Abonnements',
      // Soins personnels
      'Passage chez le coiffeur': 'Soins personnels',
      'Gel douche et dentifrice': 'Soins personnels',
      // Famille
      'Aide familiale parents': 'Famille',
      'Envoi argent à maman': 'Famille',
      // Repli (mots génériques / inconnus)
      'Achat divers': 'Autres',
      'Paiement truc inconnu': 'Autres',
    };

    cases.forEach((description, expectedCategory) {
      test('"$description" -> $expectedCategory', () async {
        final result = await classificationService.classify(description);
        expect(result, isNotNull);
        expect(result!.nomCategorie, expectedCategory);
      });
    });
  });

  group('Cas limites, priorités et conflits', () {
    test('Chaîne vide ou ponctuation seule -> null', () async {
      expect(await classificationService.classify('   '), isNull);
      expect(await classificationService.classify('--- !!!'), isNull);
    });

    test('Faux positifs évités : "business" ne déclenche pas "bus"', () async {
      final result = await classificationService.classify('Business plan');
      expect(result, isNotNull);
      expect(result!.isAutomatic, isFalse);
      expect(result.nomCategorie, 'Autres');
      expect(result.motCle, isNull);
    });

    test('Expressions composées prioritaires : "Abonnement transport" -> Transport',
        () async {
      final result =
          await classificationService.classify('Abonnement transport mensuel');
      expect(result, isNotNull);
      expect(result!.nomCategorie, 'Transport');
      expect(result.motCle, 'abonnement transport');
    });

    test('Conflit entre deux catégories de même priorité -> repli', () async {
      final result =
          await classificationService.classify('Taxi et cinéma ce soir');
      expect(result, isNotNull);
      expect(result!.isAutomatic, isFalse);
      expect(result.source, 'repli');
      expect(result.nomCategorie, 'Autres');
    });

    test('Catégorie désactivée est ignorée lors de la classification',
        () async {
      final cats = await categoryService.getAllCategories();
      final loisirs = cats.firstWhere((c) => c.nomCategorie == 'Loisirs');
      await categoryService.setCategoryActive(loisirs.idCategorie!, false);

      final result = await classificationService.classify('Billet de cinéma');
      expect(result, isNotNull);
      expect(result!.isAutomatic, isFalse);
      expect(result.nomCategorie, 'Autres');
    });

    test('Règle par défaut supprimée est mémorisée et restaurable', () async {
      final rulesOnlyService = ClassificationService(enableMl: false);
      final rules = await categoryService.getRules();
      final cinemaRule = rules.firstWhere((r) => r.motCle == 'cinema');
      await categoryService.deleteRule(cinemaRule.idRegle!);

      final afterDelete =
          await rulesOnlyService.classify('Billet de cinéma');
      expect(afterDelete!.isAutomatic, isFalse);

      // initializeDefaultRules ne réinsère pas une règle supprimée (tombstone).
      await categoryService.initializeDefaultRules();
      final afterInit =
          await rulesOnlyService.classify('Billet de cinéma');
      expect(afterInit!.isAutomatic, isFalse);

      // restoreDefaultRules restaure explicitement sans casser les règles perso.
      final cats = await categoryService.getActiveCategories();
      final shopping = cats.firstWhere((c) => c.nomCategorie == 'Shopping');
      await categoryService.addRule(
        CategoryRule(
          motCle: 'boutique perso',
          idCategorie: shopping.idCategorie!,
        ),
      );

      await categoryService.restoreDefaultRules();
      final afterRestore =
          await rulesOnlyService.classify('Billet de cinéma');
      expect(afterRestore!.isAutomatic, isTrue);
      expect(afterRestore.nomCategorie, 'Loisirs');

      final perso = await rulesOnlyService.classify('Boutique perso');
      expect(perso!.nomCategorie, 'Shopping');
    });

    test('Règle utilisateur empêche les doublons normalisés avec accents',
        () async {
      final cats = await categoryService.getActiveCategories();
      final sante = cats.firstWhere((c) => c.nomCategorie == 'Santé');

      await expectLater(
        () => categoryService.addRule(
          CategoryRule(motCle: 'Médecin', idCategorie: sante.idCategorie!),
        ),
        throwsArgumentError,
      );
    });

    test('Priorité stricte : correction utilisateur contredit règle par défaut',
        () async {
      final cats = await categoryService.getActiveCategories();
      final etudes = cats.firstWhere((c) => c.nomCategorie == 'Études');

      await categoryService.learnFromCorrection(
        description: 'taxi',
        idCategorie: etudes.idCategorie!,
      );

      final result = await classificationService.classify('Grand taxi campus');
      expect(result, isNotNull);
      expect(result!.nomCategorie, 'Études');
      expect(result.source, 'correction');
    });

    test('Règle personnalisée utilisateur prime sur règle par défaut',
        () async {
      final cats = await categoryService.getActiveCategories();
      final shopping = cats.firstWhere((c) => c.nomCategorie == 'Shopping');

      await categoryService.addRule(
        CategoryRule(motCle: 'promo', idCategorie: shopping.idCategorie!),
      );

      final result = await classificationService.classify('Promo restaurant');
      expect(result, isNotNull);
      expect(result!.nomCategorie, 'Shopping');
      expect(result.source, 'regle');
    });
  });

  group('Migration SQLite v5 -> v6', () {
    test(
      'migre classification_examples vers exemples_classification sans perte ni réinsertion de règles supprimées',
      () async {
        final dbDir = await getDatabasesPath();
        final testDbPath = p.join(dbDir, 'test_migration_v5_v6.db');
        await databaseFactory.deleteDatabase(testDbPath);

        final v5Db = await openDatabase(
          testDbPath,
          version: 5,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE categories (
                id_categorie INTEGER PRIMARY KEY AUTOINCREMENT,
                nom_categorie TEXT NOT NULL UNIQUE,
                icone TEXT,
                couleur TEXT,
                active INTEGER NOT NULL DEFAULT 1
              )''');
            await db.execute('''
              CREATE TABLE regles_categorisation (
                id_regle INTEGER PRIMARY KEY AUTOINCREMENT,
                mot_cle TEXT NOT NULL COLLATE NOCASE UNIQUE,
                id_categorie INTEGER NOT NULL,
                origine TEXT NOT NULL DEFAULT 'defaut'
              )''');
            await db.execute('''
              CREATE TABLE regles_supprimees (
                id_suppression INTEGER PRIMARY KEY AUTOINCREMENT,
                mot_cle TEXT NOT NULL COLLATE NOCASE UNIQUE,
                date_suppression TEXT NOT NULL
              )''');
            await db.execute('''
              CREATE TABLE classification_examples (
                id_example INTEGER PRIMARY KEY AUTOINCREMENT,
                description TEXT NOT NULL,
                normalized_text TEXT NOT NULL,
                id_categorie INTEGER NOT NULL,
                source TEXT NOT NULL DEFAULT 'user_correction',
                created_at TEXT NOT NULL
              )''');
            await db.execute('''
              INSERT INTO categories (nom_categorie, icone, couleur, active) VALUES
              ('Transport', 'directions_bus', '#2878F0', 1),
              ('Santé', 'medical_services', '#F45B69', 1),
              ('Études', 'school', '#08B9D5', 1),
              ('Famille', 'family_restroom', '#14B8A6', 1)
            ''');
            await db.execute('''
              INSERT INTO regles_supprimees (mot_cle, date_suppression)
              VALUES ('taxi', '2026-12-01T00:00:00.000'), ('faculte', '2026-12-01T00:00:00.000')
            ''');
            await db.execute('''
              INSERT INTO classification_examples
                (description, normalized_text, id_categorie, source, created_at)
              VALUES ('Navette ENIAD', 'navette eniad', 1, 'user_correction', '2026-12-01T10:00:00.000')
            ''');
          },
        );
        await v5Db.close();

        await DatabaseHelper.instance.resetForTest(dbPath: testDbPath);
        final v6Db = await DatabaseHelper.instance.database;

        final migratedExamples = await v6Db.query('exemples_classification');
        expect(migratedExamples.length, 1);
        expect(migratedExamples.first['description'], 'Navette ENIAD');
        expect(migratedExamples.first['texte_normalise'], 'navette eniad');

        final oldTable = await v6Db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table' AND name='classification_examples'",
        );
        expect(oldTable, isEmpty);

        final rules = await v6Db.query('regles_categorisation');
        final keywords = rules.map((r) => r['mot_cle']).toSet();
        expect(keywords.contains('taxi'), isFalse);
        expect(keywords.contains('faculte'), isFalse);
        expect(keywords.contains('famille'), isTrue);
        expect(keywords.contains('clinique'), isTrue);
        expect(keywords.contains('universite'), isTrue);

        await DatabaseHelper.instance.resetForTest();
        await databaseFactory.deleteDatabase(testDbPath);
      },
    );
  });
}