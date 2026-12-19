import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../data/category_rules.dart';

/// Base SQLite commune de SmartExpense AI.
class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  /// Compteur incrémenté à chaque modification (ajout/modif/suppression de
  /// dépense, changement de budget, catégories, règles, épargne...).
  static final ValueNotifier<int> dataVersion = ValueNotifier<int>(0);

  static void notifyChange() => dataVersion.value++;

  Database? _db;
  Future<Database>? _opening;
  String? _overridePath;

  Future<void> _insertRulesList(
    Database db,
    List<Map<String, String>> rules,
  ) async {
    final batch = db.batch();

    for (final rule in rules) {
      final keyword = rule['mot_cle']!;
      final category = rule['categorie']!;
      batch.rawInsert(
        '''
      INSERT OR IGNORE INTO regles_categorisation
        (mot_cle, id_categorie, origine)
      SELECT ?, id_categorie, 'defaut'
      FROM categories
      WHERE nom_categorie = ?
        AND NOT EXISTS (
          SELECT 1
          FROM regles_supprimees
          WHERE mot_cle = ?
        )
      ''',
        [keyword, category, keyword],
      );
    }

    await batch.commit(noResult: true);
  }

  Future<void> _insertDefaultRules(Database db) =>
      _insertRulesList(db, initialCategoryRules);

  /// Permet d'isoler la base de données dans les tests unitaires/widgets.
  @visibleForTesting
  Future<void> resetForTest({String? dbPath}) async {
    if (_opening != null) {
      try {
        await _opening;
      } catch (_) {}
    }
    if (_db != null && _db!.isOpen) {
      await _db!.close();
    }
    _db = null;
    _opening = null;
    _overridePath = dbPath;
  }

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    _opening ??= _open().then(
      (db) {
        _db = db;
        _opening = null;
        return db;
      },
      onError: (Object error) {
        _opening = null;
        throw error;
      },
    );
    return _opening!;
  }

  // ============================================================
  // 1. INITIALISATION DE LA BASE DE DONNÉES
  // ============================================================

  Future<Database> _open() async {
    final path =
        _overridePath ?? join(await getDatabasesPath(), 'smart_expense.db');

    return openDatabase(
      path,
      version: 8,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: (db, oldVersion, newVersion) async {
        // Migration version 1 -> 2
        if (oldVersion < 2) {
          await db.execute('''
          UPDATE categories
          SET nom_categorie = 'Études'
          WHERE nom_categorie = 'Etudes'
        ''');

          await db.execute('''
          UPDATE categories
          SET nom_categorie = 'Santé'
          WHERE nom_categorie = 'Sante'
        ''');

          await db.execute('''
          INSERT OR IGNORE INTO regles_categorisation
            (mot_cle, id_categorie)
          SELECT 'pharmacie', id_categorie
          FROM categories WHERE nom_categorie = 'Santé'
          UNION ALL
          SELECT 'medicament', id_categorie
          FROM categories WHERE nom_categorie = 'Santé'
        ''');
        }

        // Migration version 3 -> 4 : catégories manquantes.
        if (oldVersion < 4) {
          await db.execute('''
          INSERT OR IGNORE INTO categories
            (nom_categorie, icone, couleur, active)
          VALUES
            ('Shopping','shopping_bag','#EC4899',1),
            ('Factures et services','receipt_long','#0EA5E9',1),
            ('Abonnements','subscriptions','#8B5CF6',1),
            ('Soins personnels','spa','#F97316',1),
            ('Famille','family_restroom','#14B8A6',1)
        ''');
        }

        // Migration version 4 -> 5 : origine + tombstones.
        if (oldVersion < 5) {
          final cols = await db.rawQuery(
            'PRAGMA table_info(regles_categorisation)',
          );
          final hasOrigin = cols.any((c) => c['name'] == 'origine');
          if (!hasOrigin) {
            await db.execute('''
            ALTER TABLE regles_categorisation
            ADD COLUMN origine TEXT NOT NULL DEFAULT 'defaut'
          ''');
          }

          await db.execute('''
          CREATE TABLE IF NOT EXISTS regles_supprimees (
            id_suppression INTEGER PRIMARY KEY AUTOINCREMENT,
            mot_cle TEXT NOT NULL COLLATE NOCASE UNIQUE,
            date_suppression TEXT NOT NULL
          )
        ''');

          await _insertDefaultRules(db);
        }

        // Migration version 5 -> 6 : exemples_classification + règles v6.
        if (oldVersion < 6) {
          await db.execute('''
          CREATE TABLE IF NOT EXISTS exemples_classification (
            id_exemple INTEGER PRIMARY KEY AUTOINCREMENT,
            description TEXT NOT NULL,
            texte_normalise TEXT NOT NULL,
            id_categorie INTEGER NOT NULL,
            source TEXT NOT NULL DEFAULT 'correction_utilisateur',
            date_creation TEXT NOT NULL,
            FOREIGN KEY (id_categorie)
              REFERENCES categories(id_categorie)
              ON UPDATE CASCADE ON DELETE RESTRICT
          )
        ''');

          final legacyTables = await db.rawQuery('''
          SELECT name FROM sqlite_master
          WHERE type = 'table' AND name = 'classification_examples'
        ''');
          if (legacyTables.isNotEmpty) {
            await db.execute('''
            INSERT INTO exemples_classification
              (description, texte_normalise, id_categorie, source, date_creation)
            SELECT description, normalized_text, id_categorie, source, created_at
            FROM classification_examples
          ''');
            await db.execute('DROP TABLE classification_examples');
          }

          await db.execute('''
          INSERT OR IGNORE INTO categories
            (nom_categorie, icone, couleur, active)
          VALUES
            ('Transport','directions_bus','#2878F0',1),
            ('Alimentation','restaurant','#F5A623',1),
            ('Études','school','#08B9D5',1),
            ('Logement','home','#00CFA5',1),
            ('Santé','medical_services','#F45B69',1),
            ('Loisirs','sports_esports','#8B5CF6',1),
            ('Shopping','shopping_bag','#EC4899',1),
            ('Factures et services','receipt_long','#0EA5E9',1),
            ('Abonnements','subscriptions','#8B5CF6',1),
            ('Soins personnels','spa','#F97316',1),
            ('Famille','family_restroom','#14B8A6',1),
            ('Autres','category','#718096',1)
        ''');

          await _insertRulesList(db, v6MigrationRules);
        }

        // Migration version 6 -> 7 : retire 'facture' générique.
        if (oldVersion < 7) {
          await db.delete(
            'regles_categorisation',
            where: 'mot_cle = ? AND origine = ?',
            whereArgs: ['facture', 'defaut'],
          );
          await _insertRulesList(db, v6MigrationRules);
        }

        // Migration version 7 -> 8 : tables épargne et dépenses planifiées de l'équipe.
        if (oldVersion < 8) {
          await _createPlannedExpensesTable(db);
          await _createSavingsTables(db);
        }
      },
    );
  }

  // ============================================================
  // 2. CRÉATION DES TABLES PRINCIPALES
  // ============================================================

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS categories (
        id_categorie INTEGER PRIMARY KEY AUTOINCREMENT,
        nom_categorie TEXT NOT NULL UNIQUE,
        icone TEXT,
        couleur TEXT,
        active INTEGER NOT NULL DEFAULT 1
          CHECK (active IN (0, 1))
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS budgets (
        id_budget INTEGER PRIMARY KEY AUTOINCREMENT,
        mois TEXT NOT NULL UNIQUE,
        montant_limite REAL NOT NULL
          CHECK (montant_limite > 0)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS depenses (
        id_depense INTEGER PRIMARY KEY AUTOINCREMENT,
        description TEXT NOT NULL
          CHECK (length(trim(description)) > 0),
        montant REAL NOT NULL CHECK (montant > 0),
        date_depense TEXT NOT NULL,
        id_categorie INTEGER NOT NULL,
        categorie_modifiee INTEGER NOT NULL DEFAULT 0
          CHECK (categorie_modifiee IN (0, 1)),
        FOREIGN KEY (id_categorie)
          REFERENCES categories(id_categorie)
          ON UPDATE CASCADE ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS regles_categorisation (
        id_regle INTEGER PRIMARY KEY AUTOINCREMENT,
        mot_cle TEXT NOT NULL COLLATE NOCASE UNIQUE,
        id_categorie INTEGER NOT NULL,
        origine TEXT NOT NULL DEFAULT 'defaut',
        FOREIGN KEY (id_categorie)
          REFERENCES categories(id_categorie)
          ON UPDATE CASCADE ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS regles_supprimees (
        id_suppression INTEGER PRIMARY KEY AUTOINCREMENT,
        mot_cle TEXT NOT NULL COLLATE NOCASE UNIQUE,
        date_suppression TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS exemples_classification (
        id_exemple INTEGER PRIMARY KEY AUTOINCREMENT,
        description TEXT NOT NULL,
        texte_normalise TEXT NOT NULL,
        id_categorie INTEGER NOT NULL,
        source TEXT NOT NULL DEFAULT 'correction_utilisateur',
        date_creation TEXT NOT NULL,
        FOREIGN KEY (id_categorie)
          REFERENCES categories(id_categorie)
          ON UPDATE CASCADE ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      INSERT OR IGNORE INTO categories (nom_categorie, icone, couleur, active) VALUES
      ('Transport','directions_bus','#2878F0',1),
      ('Alimentation','restaurant','#F5A623',1),
      ('Études','school','#08B9D5',1),
      ('Logement','home','#00CFA5',1),
      ('Santé','medical_services','#F45B69',1),
      ('Loisirs','sports_esports','#8B5CF6',1),
      ('Shopping','shopping_bag','#EC4899',1),
      ('Factures et services','receipt_long','#0EA5E9',1),
      ('Abonnements','subscriptions','#8B5CF6',1),
      ('Soins personnels','spa','#F97316',1),
      ('Famille','family_restroom','#14B8A6',1),
      ('Autres','category','#718096',1)
    ''');

    await db.execute('''
      INSERT OR IGNORE INTO budgets (mois, montant_limite) VALUES
      ('2026-12',1500),('2027-01',1800),('2027-02',1600)
    ''');

    await db.execute('''
      INSERT INTO depenses (description, montant, date_depense, id_categorie) VALUES
      ('Taxi vers ENIAD',25,'2026-12-09',(SELECT id_categorie FROM categories WHERE nom_categorie='Transport')),
      ('Restaurant',40,'2026-12-08',(SELECT id_categorie FROM categories WHERE nom_categorie='Alimentation')),
      ('Livre Python',80,'2026-12-07',(SELECT id_categorie FROM categories WHERE nom_categorie='Études')),
      ('Abonnement transport',100,'2026-12-06',(SELECT id_categorie FROM categories WHERE nom_categorie='Transport')),
      ('Achat de pharmacie',120,'2026-12-02',(SELECT id_categorie FROM categories WHERE nom_categorie='Santé')),
      ('Cinéma',60,'2026-12-05',(SELECT id_categorie FROM categories WHERE nom_categorie='Loisirs'))
    ''');

    await _insertDefaultRules(db);
    await _createPlannedExpensesTable(db);
    await _createSavingsTables(db);
  }

  // ============================================================
  // 3. TABLE DES DÉPENSES PLANIFIÉES
  // ============================================================

  Future<void> _createPlannedExpensesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS depenses_planifiees (
        id_planification INTEGER PRIMARY KEY AUTOINCREMENT,
        description TEXT NOT NULL,
        montant REAL NOT NULL
          CHECK (montant > 0),
        date_prevue TEXT NOT NULL,
        date_notification TEXT,
        statut TEXT NOT NULL DEFAULT 'a_payer'
          CHECK (statut IN ('a_payer', 'payee')),
        id_categorie INTEGER NOT NULL,
        FOREIGN KEY (id_categorie)
          REFERENCES categories(id_categorie)
          ON UPDATE CASCADE ON DELETE RESTRICT
      )
    ''');
  }

  // ============================================================
  // 4. TABLES DE LA FONCTIONNALITÉ ÉPARGNE
  // ============================================================

  Future<void> _createSavingsTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS objectifs_epargne (
        id_objectif INTEGER PRIMARY KEY AUTOINCREMENT,
        nom TEXT NOT NULL,
        description TEXT,
        montant_cible REAL NOT NULL
          CHECK (montant_cible > 0),
        date_limite TEXT,
        date_creation TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        actif INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS contributions_epargne (
        id_contribution INTEGER PRIMARY KEY AUTOINCREMENT,
        id_objectif INTEGER NOT NULL,
        montant REAL NOT NULL
          CHECK (montant > 0),
        date_contribution TEXT NOT NULL,
        note TEXT,
        FOREIGN KEY (id_objectif)
          REFERENCES objectifs_epargne(id_objectif)
          ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS defis_epargne (
        id_defi INTEGER PRIMARY KEY AUTOINCREMENT,
        titre TEXT NOT NULL UNIQUE,
        description TEXT NOT NULL,
        type_defi TEXT NOT NULL
          CHECK (type_defi IN ('epargne', 'limite_depenses')),
        valeur_cible REAL NOT NULL
          CHECK (valeur_cible > 0),
        duree_jours INTEGER NOT NULL
          CHECK (duree_jours > 0),
        id_categorie INTEGER,
        actif INTEGER NOT NULL DEFAULT 1,
        FOREIGN KEY (id_categorie)
          REFERENCES categories(id_categorie)
          ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS participations_defis (
        id_participation INTEGER PRIMARY KEY AUTOINCREMENT,
        id_defi INTEGER NOT NULL,
        date_debut TEXT NOT NULL,
        date_fin TEXT NOT NULL,
        statut TEXT NOT NULL DEFAULT 'en_cours'
          CHECK (statut IN ('en_cours', 'termine', 'abandonne')),
        FOREIGN KEY (id_defi)
          REFERENCES defis_epargne(id_defi)
          ON DELETE CASCADE
      )
    ''');

    await _insertInitialChallenges(db);
  }

  // ============================================================
  // 5. INSERTION DES DÉFIS INITIAUX
  // ============================================================

  Future<void> _insertInitialChallenges(Database db) async {
    await db.insert(
      'defis_epargne',
      {
        'titre': 'Mon premier defi epargne',
        'description': 'Economiser 100 MAD pendant 30 jours.',
        'type_defi': 'epargne',
        'valeur_cible': 100,
        'duree_jours': 30,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    await db.insert(
      'defis_epargne',
      {
        'titre': 'Epargne reguliere',
        'description': 'Economiser 300 MAD pendant 30 jours.',
        'type_defi': 'epargne',
        'valeur_cible': 300,
        'duree_jours': 30,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    await db.insert(
      'defis_epargne',
      {
        'titre': 'Objectif 500 MAD',
        'description': 'Reussir a economiser 500 MAD pendant 60 jours.',
        'type_defi': 'epargne',
        'valeur_cible': 500,
        'duree_jours': 60,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }
}