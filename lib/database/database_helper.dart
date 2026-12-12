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

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'smart_expense.db');
    return openDatabase(
      path,
      version: 1,

      onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS categories (
        id_categorie INTEGER PRIMARY KEY AUTOINCREMENT,
        nom_categorie TEXT NOT NULL UNIQUE,
        icone TEXT,
        couleur TEXT,
        active INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1))
      )''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS budgets (
        id_budget INTEGER PRIMARY KEY AUTOINCREMENT,
        mois TEXT NOT NULL UNIQUE,
        montant_limite REAL NOT NULL CHECK (montant_limite > 0)
      )''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS depenses (
        id_depense INTEGER PRIMARY KEY AUTOINCREMENT,
        description TEXT NOT NULL CHECK (length(trim(description)) > 0),
        montant REAL NOT NULL CHECK (montant > 0),
        date_depense TEXT NOT NULL,
        id_categorie INTEGER NOT NULL,
        categorie_modifiee INTEGER NOT NULL DEFAULT 0
          CHECK (categorie_modifiee IN (0, 1)),
        FOREIGN KEY (id_categorie) REFERENCES categories(id_categorie)
          ON UPDATE CASCADE ON DELETE RESTRICT
      )''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS regles_categorisation (
        id_regle INTEGER PRIMARY KEY AUTOINCREMENT,
        mot_cle TEXT NOT NULL COLLATE NOCASE UNIQUE,
        id_categorie INTEGER NOT NULL,
        FOREIGN KEY (id_categorie) REFERENCES categories(id_categorie)
          ON UPDATE CASCADE ON DELETE RESTRICT
      )''');

    await db.execute('''
      INSERT OR IGNORE INTO categories (nom_categorie, icone, couleur, active) VALUES
      ('Transport','directions_bus','#2878F0',1),
      ('Alimentation','restaurant','#F5A623',1),
      ('Etudes','school','#08B9D5',1),
      ('Logement','home','#00CFA5',1),
      ('Sante','medical_services','#F45B69',1),
      ('Loisirs','sports_esports','#8B5CF6',1),
      ('Autres','category','#718096',1)''');

    await db.execute('''
      INSERT OR IGNORE INTO budgets (mois, montant_limite) VALUES
      ('2026-12',1500),('2027-01',1800),('2027-02',1600)''');


    await db.execute('''
      INSERT OR IGNORE INTO regles_categorisation (mot_cle, id_categorie) VALUES
      ('taxi',(SELECT id_categorie FROM categories WHERE nom_categorie='Transport')),
      ('bus',(SELECT id_categorie FROM categories WHERE nom_categorie='Transport')),
      ('train',(SELECT id_categorie FROM categories WHERE nom_categorie='Transport')),
      ('restaurant',(SELECT id_categorie FROM categories WHERE nom_categorie='Alimentation')),
      ('cafe',(SELECT id_categorie FROM categories WHERE nom_categorie='Alimentation')),
      ('livre',(SELECT id_categorie FROM categories WHERE nom_categorie='Etudes')),
      ('cinema',(SELECT id_categorie FROM categories WHERE nom_categorie='Loisirs'))''');

    await db.execute('''
      INSERT INTO depenses (description, montant, date_depense, id_categorie) VALUES
      ('Taxi vers ENIAD',25,'2026-12-09',(SELECT id_categorie FROM categories WHERE nom_categorie='Transport')),
      ('Restaurant',40,'2026-12-08',(SELECT id_categorie FROM categories WHERE nom_categorie='Alimentation')),
      ('Livre Python',80,'2026-12-07',(SELECT id_categorie FROM categories WHERE nom_categorie='Etudes')),
      ('Abonnement transport',100,'2026-12-06',(SELECT id_categorie FROM categories WHERE nom_categorie='Transport')),
      ('Cinéma',60,'2026-12-05',(SELECT id_categorie FROM categories WHERE nom_categorie='Loisirs'))''');
  }
}