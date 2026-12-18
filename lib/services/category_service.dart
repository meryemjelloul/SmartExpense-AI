import 'package:sqflite/sqflite.dart';

import '../data/category_rules.dart';
import '../database/database_helper.dart';
import '../models/category.dart';
import '../models/category_rule.dart';

/// Règle enrichie avec les informations de sa catégorie associée.
class RuleDetail {
  final CategoryRule rule;
  final String nomCategorie;
  final String? icone;
  final String? couleur;
  final bool categoryActive;

  const RuleDetail({
    required this.rule,
    required this.nomCategorie,
    this.icone,
    this.couleur,
    required this.categoryActive,
  });

  factory RuleDetail.fromMap(Map<String, Object?> m) => RuleDetail(
    rule: CategoryRule.fromMap(m),
    nomCategorie: m['nom_categorie'] as String,
    icone: m['icone'] as String?,
    couleur: m['couleur'] as String?,
    categoryActive: (m['active'] as int? ?? 1) == 1,
  );
}

class CategoryService {
  final DatabaseHelper _helper = DatabaseHelper.instance;

  /// Récupérer les catégories actives (format Map brut pour compatibilité).
  Future<List<Map<String, Object?>>> getCategories() async {
    final db = await _helper.database;

    return db.query(
      'categories',
      where: 'active = ?',
      whereArgs: [1],
      orderBy: 'nom_categorie ASC',
    );
  }

  /// Récupérer les catégories actives sous forme de modèles typés.
  Future<List<Category>> getActiveCategories() async {
    final rows = await getCategories();
    return rows.map(Category.fromMap).toList();
  }

  /// Récupérer toutes les catégories (actives et inactives).
  Future<List<Category>> getAllCategories() async {
    final db = await _helper.database;
    final rows = await db.query(
      'categories',
      orderBy: 'active DESC, nom_categorie ASC',
    );
    return rows.map(Category.fromMap).toList();
  }

  /// Ajouter une catégorie.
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

    final id = await db.insert('categories', {
      'nom_categorie': name,
      'icone': icone ?? 'category',
      'couleur': couleur ?? '#718096',
      'active': 1,
    }, conflictAlgorithm: ConflictAlgorithm.abort);

    DatabaseHelper.notifyChange();
    return id;
  }

  /// Modifier une catégorie existante.

  /// Modifier une catégorie existante.
  Future<int> updateCategory({
    required int idCategorie,
    required String nom,
    String? icone,
    String? couleur,
  }) async {
    final db = await _helper.database;
    final name = nom.trim();

    if (name.isEmpty) {
      throw ArgumentError('Le nom de catégorie est obligatoire.');
    }

    // Ne modifier les champs facultatifs que s'ils sont fournis.
    final values = <String, Object?>{'nom_categorie': name};

    if (icone != null) {
      values['icone'] = icone;
    }

    if (couleur != null) {
      values['couleur'] = couleur;
    }

    final count = await db.update(
      'categories',
      values,
      where: 'id_categorie = ?',
      whereArgs: [idCategorie],
      conflictAlgorithm: ConflictAlgorithm.abort,
    );

    if (count > 0) {
      DatabaseHelper.notifyChange();
    }

    return count;
  }

  /// Activer ou désactiver une catégorie (sans supprimer l'historique).
  Future<int> setCategoryActive(int idCategorie, bool active) async {
    final db = await _helper.database;

    if (!active) {
      final rows = await db.query(
        'categories',
        columns: ['nom_categorie'],
        where: 'id_categorie = ?',
        whereArgs: [idCategorie],
        limit: 1,
      );
      if (rows.isNotEmpty &&
          (rows.first['nom_categorie'] as String).toLowerCase() == 'autres') {
        throw ArgumentError(
          'La catégorie "Autres" ne peut pas être désactivée.',
        );
      }
    }

    final count = await db.update(
      'categories',
      {'active': active ? 1 : 0},
      where: 'id_categorie = ?',
      whereArgs: [idCategorie],
    );

    if (count > 0) {
      DatabaseHelper.notifyChange();
    }
    return count;
  }

  /// Récupérer toutes les règles.
  Future<List<CategoryRule>> getRules() async {
    final db = await _helper.database;

    final result = await db.query(
      'regles_categorisation',
      orderBy: 'mot_cle ASC',
    );

    return result.map(CategoryRule.fromMap).toList();
  }

  /// Récupérer toutes les règles avec les détails de leur catégorie.
  Future<List<RuleDetail>> getRulesWithCategory() async {
    final db = await _helper.database;
    final result = await db.rawQuery('''
      SELECT r.id_regle,
             r.mot_cle,
             r.id_categorie,
             r.origine,
             c.nom_categorie,
             c.icone,
             c.couleur,
             c.active
      FROM regles_categorisation r
      INNER JOIN categories c ON c.id_categorie = r.id_categorie
      ORDER BY r.mot_cle ASC
    ''');
    return result.map(RuleDetail.fromMap).toList();
  }

  /// Ajouter une nouvelle règle.
  Future<int> addRule(CategoryRule rule) async {
    final db = await _helper.database;
    final keyword = rule.motCle.trim().toLowerCase();

    if (keyword.isEmpty) {
      throw ArgumentError('Le mot-clé ne peut pas être vide.');
    }

    final id = await db.insert('regles_categorisation', {
      'mot_cle': keyword,
      'id_categorie': rule.idCategorie,
      'origine': 'utilisateur',
    }, conflictAlgorithm: ConflictAlgorithm.abort);

    // Une règle recréée volontairement n'est plus considérée comme supprimée.
    await db.delete(
      'regles_supprimees',
      where: 'mot_cle = ?',
      whereArgs: [keyword],
    );

    DatabaseHelper.notifyChange();
    return id;
  }

  /// Modifier une règle existante.
  Future<int> updateRule(CategoryRule rule) async {
    if (rule.idRegle == null) {
      throw ArgumentError('Identifiant de règle manquant.');
    }

    final keyword = rule.motCle.trim().toLowerCase();

    if (keyword.isEmpty) {
      throw ArgumentError('Le mot-clé ne peut pas être vide.');
    }

    final db = await _helper.database;

    return db.transaction((txn) async {
      final existing = await txn.query(
        'regles_categorisation',
        columns: ['mot_cle', 'origine'],
        where: 'id_regle = ?',
        whereArgs: [rule.idRegle],
        limit: 1,
      );

      if (existing.isEmpty) return 0;

      final oldKeyword = existing.first['mot_cle'] as String;
      final oldOrigin = existing.first['origine'] as String;

      if (oldOrigin == 'defaut' && oldKeyword != keyword) {
        await txn.insert('regles_supprimees', {
          'mot_cle': oldKeyword,
          'date_suppression': DateTime.now().toIso8601String(),
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }

      final count = await txn.update(
        'regles_categorisation',
        {
          'mot_cle': keyword,
          'id_categorie': rule.idCategorie,
          'origine': 'utilisateur',
        },
        where: 'id_regle = ?',
        whereArgs: [rule.idRegle],
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

      await txn.delete(
        'regles_supprimees',
        where: 'mot_cle = ?',
        whereArgs: [keyword],
      );

      if (count > 0) DatabaseHelper.notifyChange();
      return count;
    });
  }

  /// Supprimer une règle.
  Future<int> deleteRule(int idRegle) async {
    final db = await _helper.database;

    return db.transaction((txn) async {
      final rows = await txn.query(
        'regles_categorisation',
        columns: ['mot_cle', 'origine'],
        where: 'id_regle = ?',
        whereArgs: [idRegle],
        limit: 1,
      );

      if (rows.isEmpty) return 0;

      final keyword = rows.first['mot_cle'] as String;
      final origin = rows.first['origine'] as String;

      if (origin == 'defaut') {
        await txn.insert('regles_supprimees', {
          'mot_cle': keyword,
          'date_suppression': DateTime.now().toIso8601String(),
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }

      final count = await txn.delete(
        'regles_categorisation',
        where: 'id_regle = ?',
        whereArgs: [idRegle],
      );

      if (count > 0) DatabaseHelper.notifyChange();
      return count;
    });
  }

  /// Ajouter les règles initiales qui ne sont pas encore présentes.

  Future<void> initializeDefaultRules() async {
    final db = await _helper.database;

    final categories = await db.query(
      'categories',
      columns: ['id_categorie', 'nom_categorie'],
      where: 'active = ?',
      whereArgs: [1],
    );

    final categoryIds = <String, int>{
      for (final category in categories)
        category['nom_categorie'] as String: category['id_categorie'] as int,
    };

    bool changed = false;

    for (final rule in initialCategoryRules) {
      final keyword = rule['mot_cle']!.trim().toLowerCase();
      final categoryName = rule['categorie']!;
      final categoryId = categoryIds[categoryName];

      if (keyword.isEmpty || categoryId == null) continue;

      final deleted = await db.query(
        'regles_supprimees',
        columns: ['id_suppression'],
        where: 'mot_cle = ?',
        whereArgs: [keyword],
        limit: 1,
      );

      if (deleted.isNotEmpty) continue;

      final id = await db.insert('regles_categorisation', {
        'mot_cle': keyword,
        'id_categorie': categoryId,
        'origine': 'defaut',
      }, conflictAlgorithm: ConflictAlgorithm.ignore);

      if (id > 0) changed = true;
    }

    if (changed) DatabaseHelper.notifyChange();
  }

  /// Restaurer explicitement les règles par défaut supprimées.
Future<void> restoreDefaultRules() async {
  final db = await _helper.database;

  await db.transaction((txn) async {
    await txn.delete('regles_supprimees');
  });

  await initializeDefaultRules();
}

/// Apprendre une règle à partir d'une correction manuelle.
Future<void> learnFromCorrection({
  required String description,
  required int idCategorie,
}) async {
  final db = await _helper.database;
  final keyword = description.trim().toLowerCase();

  if (keyword.length < 2) return;

  await db.insert(
    'regles_categorisation',
    {
      'mot_cle': keyword,
      'id_categorie': idCategorie,
      'origine': 'apprentissage',
    },
    conflictAlgorithm: ConflictAlgorithm.replace,
  );

  DatabaseHelper.notifyChange();
}

}
