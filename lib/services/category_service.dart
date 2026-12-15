// Quelques explications :
// - db.query() récupère des lignes.
// - db.insert() ajoute une ligne.
// - db.update() modifie une ligne.
// - db.delete() supprime une ligne.
// - ConflictAlgorithm.ignore évite de réinsérer 
// un mot-clé déjà existant.

// Nous utilisons aussi DatabaseHelper.notifyChange() 
// pour prévenir les autres composants de l'application 
// qu'une modification a eu lieu.

// **Remarque** : ce service est une première version. 
// Nous pourrons ensuite ajouter la modification 
// et la désactivation des catégories, ainsi 
// que la validation plus complète des mots-clés.

import 'package:sqflite/sqflite.dart';

import '../models/category_rule.dart';
import '../database/database_helper.dart';
import '../data/category_rules.dart';

class CategoryService {
  final DatabaseHelper _helper = DatabaseHelper.instance;

  // Récupérer les catégories actives.
  Future<List<Map<String, Object?>>> getCategories() async {
    final db = await _helper.database;

    return db.query(
      'categories',
      where: 'active = ?',
      whereArgs: [1],
      orderBy: 'nom_categorie ASC',
    );
  }

  // Récupérer toutes les règles avec le nom de leur catégorie.
  Future<List<CategoryRule>> getRules() async {
    final db = await _helper.database;

    final result = await db.query(
      'regles_categorisation',
      orderBy: 'mot_cle ASC',
    );

    return result.map((e) => CategoryRule.fromMap(e)).toList();
  }

  // Ajouter une nouvelle règle.
  Future<int> addRule(CategoryRule rule) async {
    final db = await _helper.database;

    final keyword = rule.motCle.trim().toLowerCase();

    if (keyword.isEmpty) {
      throw ArgumentError('Le mot-clé ne peut pas être vide.');
    }

    final id = await db.insert(
      'regles_categorisation',
      {
        'mot_cle': keyword,
        'id_categorie': rule.idCategorie,
      },
      conflictAlgorithm: ConflictAlgorithm.abort,
    );

    DatabaseHelper.notifyChange();
    return id;
  }

  // Modifier une règle existante.
  Future<int> updateRule(CategoryRule rule) async {
    if (rule.idRegle == null) {
      throw ArgumentError('Identifiant de règle manquant.');
    }

    final db = await _helper.database;

    final count = await db.update(
      'regles_categorisation',
      {
        'mot_cle': rule.motCle.trim().toLowerCase(),
        'id_categorie': rule.idCategorie,
      },
      where: 'id_regle = ?',
      whereArgs: [rule.idRegle],
    );

    if (count > 0) {
      DatabaseHelper.notifyChange();
    }

    return count;
  }

  // Supprimer une règle.
  Future<int> deleteRule(int idRegle) async {
    final db = await _helper.database;

    final count = await db.delete(
      'regles_categorisation',
      where: 'id_regle = ?',
      whereArgs: [idRegle],
    );

    if (count > 0) {
      DatabaseHelper.notifyChange();
    }

    return count;
  }

  // Ajouter les règles initiales qui ne sont pas encore présentes.
  Future<void> initializeDefaultRules() async {
    final db = await _helper.database;
    bool changed = false;

    for (final rule in initialCategoryRules) {
      final categories = await db.query(
        'categories',
        columns: ['id_categorie'],
        where: 'nom_categorie = ? AND active = ?',
        whereArgs: [rule['categorie'], 1],
        limit: 1,
      );

      if (categories.isEmpty) continue;

      final idCategorie = categories.first['id_categorie'] as int;

      final id = await db.insert(
        'regles_categorisation',
        {
          'mot_cle': rule['mot_cle']!,
          'id_categorie': idCategorie,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

      if (id > 0) changed = true;
    }

    if (changed) {
      DatabaseHelper.notifyChange();
    }
  }

  // Ajouter une catégorie.
  Future<int> addCategory({
    required String nom,
    String? icone,
    String? couleur,
  }) async {
    final db = await _helper.database;

    final name = nom.trim();

    if (name.isEmpty) {
      throw ArgumentError('Le nom de catégorie est obligatoire.');
    }

    final id = await db.insert(
      'categories',
      {
        'nom_categorie': name,
        'icone': icone,
        'couleur': couleur,
        'active': 1,
      },
      conflictAlgorithm: ConflictAlgorithm.abort,
    );

    DatabaseHelper.notifyChange();
    return id;
  }
}
