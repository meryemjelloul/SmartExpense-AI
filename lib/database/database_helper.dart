
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  static final ValueNotifier<int> dataVersion = ValueNotifier<int>(0);

  static void notifyChange() => dataVersion.value++;

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _open();
    return _db!;
  }

  // Initialisation de la base de données.
  Future<Database> _open() async {
    final path = join(
      await getDatabasesPath(),
      'smart_expense.db',
    );

    return openDatabase(
      path,
      version: 2,

      // Activation des clés étrangères.
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },

      // Création lors d'une nouvelle installation.
      onCreate: _onCreate,

      // Migration des bases existantes.
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createSavingsTables(db);
        }
      },
    );
  }

  // Création des tables principales.
  Future<void> _onCreate(Database db, int version) async {
    // 1. Catégories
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

    // 2. Budgets
    await db.execute('''
      CREATE TABLE IF NOT EXISTS budgets (
        id_budget INTEGER PRIMARY KEY AUTOINCREMENT,
        mois TEXT NOT NULL UNIQUE,
        montant_limite REAL NOT NULL CHECK (montant_limite > 0)
      )
    ''');

    // 3. Dépenses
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

    // 4. Règles de catégorisation
    await db.execute('''
      CREATE TABLE IF NOT EXISTS regles_categorisation (
        id_regle INTEGER PRIMARY KEY AUTOINCREMENT,
        mot_cle TEXT NOT NULL COLLATE NOCASE UNIQUE,
        id_categorie INTEGER NOT NULL,
        FOREIGN KEY (id_categorie)
          REFERENCES categories(id_categorie)
          ON UPDATE CASCADE ON DELETE RESTRICT
      )
    ''');

    // Catégories initiales.
    await db.execute('''
      INSERT OR IGNORE INTO categories
        (nom_categorie, icone, couleur, active)
      VALUES
        ('Transport','directions_bus','#2878F0',1),
        ('Alimentation','restaurant','#F5A623',1),
        ('Etudes','school','#08B9D5',1),
        ('Logement','home','#00CFA5',1),
        ('Sante','medical_services','#F45B69',1),
        ('Loisirs','sports_esports','#8B5CF6',1),
        ('Autres','category','#718096',1)
    ''');

    // Budgets initiaux.
    await db.execute('''
      INSERT OR IGNORE INTO budgets
        (mois, montant_limite)
      VALUES
        ('2026-12',1500),
        ('2027-01',1800),
        ('2027-02',1600)
    ''');

    // Règles initiales.
    await db.execute('''
      INSERT OR IGNORE INTO regles_categorisation
        (mot_cle, id_categorie)
      VALUES
        ('taxi',(SELECT id_categorie FROM categories
          WHERE nom_categorie='Transport')),
        ('bus',(SELECT id_categorie FROM categories
          WHERE nom_categorie='Transport')),
        ('train',(SELECT id_categorie FROM categories
          WHERE nom_categorie='Transport')),
        ('restaurant',(SELECT id_categorie FROM categories
          WHERE nom_categorie='Alimentation')),
        ('cafe',(SELECT id_categorie FROM categories
          WHERE nom_categorie='Alimentation')),
        ('livre',(SELECT id_categorie FROM categories
          WHERE nom_categorie='Etudes')),
        ('cinema',(SELECT id_categorie FROM categories
          WHERE nom_categorie='Loisirs'))
    ''');

    // Dépenses initiales.
    await db.execute('''
      INSERT INTO depenses
        (description, montant, date_depense, id_categorie)
      VALUES
        ('Taxi vers ENIAD',25,'2026-12-09',
          (SELECT id_categorie FROM categories
            WHERE nom_categorie='Transport')),
        ('Restaurant',40,'2026-12-08',
          (SELECT id_categorie FROM categories
            WHERE nom_categorie='Alimentation')),
        ('Livre Python',80,'2026-12-07',
          (SELECT id_categorie FROM categories
            WHERE nom_categorie='Etudes')),
        ('Abonnement transport',100,'2026-12-06',
          (SELECT id_categorie FROM categories
            WHERE nom_categorie='Transport')),
        ('Cinéma',60,'2026-12-05',
          (SELECT id_categorie FROM categories
            WHERE nom_categorie='Loisirs'))
    ''');

    // Tables Épargne pour une nouvelle installation.
    await _createSavingsTables(db);
  }

  // Création des quatre tables de la fonctionnalité Épargne.
  Future<void> _createSavingsTables(Database db) async {
    // 1. Objectifs d'épargne.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS objectifs_epargne (
        id_objectif INTEGER PRIMARY KEY AUTOINCREMENT,
        nom TEXT NOT NULL,
        description TEXT,
        montant_cible REAL NOT NULL CHECK(montant_cible > 0),
        date_limite TEXT,
        date_creation TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        actif INTEGER NOT NULL DEFAULT 1
      )
    ''');

    // 2. Contributions aux objectifs.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS contributions_epargne (
        id_contribution INTEGER PRIMARY KEY AUTOINCREMENT,
        id_objectif INTEGER NOT NULL,
        montant REAL NOT NULL CHECK(montant > 0),
        date_contribution TEXT NOT NULL,
        note TEXT,

        FOREIGN KEY (id_objectif)
          REFERENCES objectifs_epargne(id_objectif)
          ON DELETE CASCADE
      )
    ''');

    // 3. Défis d'épargne.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS defis_epargne (
        id_defi INTEGER PRIMARY KEY AUTOINCREMENT,
        titre TEXT NOT NULL UNIQUE,
        description TEXT NOT NULL,
        type_defi TEXT NOT NULL
          CHECK(type_defi IN ('epargne', 'limite_depenses')),
        valeur_cible REAL NOT NULL CHECK(valeur_cible > 0),
        duree_jours INTEGER NOT NULL CHECK(duree_jours > 0),
        id_categorie INTEGER,
        actif INTEGER NOT NULL DEFAULT 1,

        FOREIGN KEY (id_categorie)
          REFERENCES categories(id_categorie)
          ON DELETE SET NULL
      )
    ''');

    // 4. Participations aux défis.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS participations_defis (
        id_participation INTEGER PRIMARY KEY AUTOINCREMENT,
        id_defi INTEGER NOT NULL,
        date_debut TEXT NOT NULL,
        date_fin TEXT NOT NULL,
        statut TEXT NOT NULL DEFAULT 'en_cours'
          CHECK(statut IN ('en_cours', 'termine', 'abandonne')),

        FOREIGN KEY (id_defi)
          REFERENCES defis_epargne(id_defi)
          ON DELETE CASCADE
      )
    ''');

    // Ajouter les défis initiaux sans créer de doublons.
    await _insertInitialChallenges(db);
  }

  // Insertion des défis proposés par défaut.
  Future<void> _insertInitialChallenges(Database db) async {
    await db.insert(
      'defis_epargne',
      {
        'titre': 'Mon premier défi épargne',
        'description': 'Économiser 100 MAD pendant 30 jours.',
        'type_defi': 'epargne',
        'valeur_cible': 100,
        'duree_jours': 30,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    await db.insert(
      'defis_epargne',
      {
        'titre': 'Épargne régulière',
        'description': 'Économiser 300 MAD pendant 30 jours.',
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
        'description':
        'Réussir à économiser 500 MAD pendant 60 jours.',
        'type_defi': 'epargne',
        'valeur_cible': 500,
        'duree_jours': 60,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }
}
