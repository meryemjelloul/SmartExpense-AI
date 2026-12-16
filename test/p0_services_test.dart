import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:smart_expense_ai/database/database_helper.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/services/category_service.dart';
import 'package:smart_expense_ai/services/expense_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('DatabaseHelper v1 -> v2 migration', () {
    test('upgrades Etudes and Sante cleanly and adds health rules', () async {
      final dbDir = await getDatabasesPath();
      final testDbPath = p.join(dbDir, 'test_migration_v1_v2.db');
      await databaseFactory.deleteDatabase(testDbPath);

      // Créer une base v1 sans accents sur Etudes / Sante.
      final v1Db = await openDatabase(
        testDbPath,
        version: 1,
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
              id_categorie INTEGER NOT NULL
            )''');
          await db.execute('''
            INSERT INTO categories (nom_categorie, icone, couleur, active) VALUES
            ('Etudes', 'school', '#08B9D5', 1),
            ('Sante', 'medical_services', '#F45B69', 1)
          ''');
        },
      );
      await v1Db.close();

      // Réouvrir via DatabaseHelper (version 2) : ne doit pas planter.
      await DatabaseHelper.instance.resetForTest(dbPath: testDbPath);
      final v2Db = await DatabaseHelper.instance.database;

      final cats = await v2Db.query('categories');
      final names = cats.map((c) => c['nom_categorie']).toList();
      expect(names, containsAll(['Études', 'Santé']));

      final rules = await v2Db.query('regles_categorisation');
      final keywords = rules.map((r) => r['mot_cle']).toList();
      expect(keywords, containsAll(['pharmacie', 'medicament']));

      await DatabaseHelper.instance.resetForTest();
      await databaseFactory.deleteDatabase(testDbPath);
    });
  });

  group('CategoryService & ExpenseService', () {
    setUp(() async {
      await DatabaseHelper.instance.resetForTest(dbPath: inMemoryDatabasePath);
    });

    tearDown(() async {
      await DatabaseHelper.instance.resetForTest();
    });

    test('getActiveCategories returns typed Category models', () async {
      final categories = await CategoryService().getActiveCategories();
      expect(categories.length, greaterThanOrEqualTo(7));
      expect(
        categories.map((c) => c.nomCategorie),
        containsAll(['Transport', 'Alimentation', 'Études', 'Santé', 'Autres']),
      );
    });

    test('ExpenseService CRUD updates SQLite and returns joined category info',
        () async {
      final service = ExpenseService();
      final categories = await CategoryService().getActiveCategories();
      final transport =
          categories.firstWhere((c) => c.nomCategorie == 'Transport');

      final initialCount = (await service.getExpenses()).length;

      await service.addExpense(
        Expense(
          description: 'Ticket tramway',
          montant: 12.0,
          dateDepense: '2026-12-10',
          idCategorie: transport.idCategorie!,
        ),
      );

      final afterAdd = await service.getExpenses();
      expect(afterAdd.length, initialCount + 1);
      final created = afterAdd.firstWhere((e) => e.description == 'Ticket tramway');
      expect(created.nomCategorie, 'Transport');

      await service.updateExpense(
        Expense(
          idDepense: created.idDepense,
          description: 'Ticket tramway modifié',
          montant: 15.0,
          dateDepense: '2026-12-10',
          idCategorie: transport.idCategorie!,
          categorieModifiee: true,
        ),
      );

      final afterUpdate = await service.getExpenses();
      final updated =
          afterUpdate.firstWhere((e) => e.idDepense == created.idDepense);
      expect(updated.description, 'Ticket tramway modifié');
      expect(updated.montant, 15.0);
      expect(updated.categorieModifiee, isTrue);

      await service.deleteExpense(created.idDepense!);
      final afterDelete = await service.getExpenses();
      expect(afterDelete.length, initialCount);
    });
  });
}
