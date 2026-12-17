
import 'package:sqflite/sqflite.dart';

import '../models/category.dart';
import '../models/category_rule.dart';
import '../database/database_helper.dart';
import '../data/category_rules.dart';

/// Exception déclenchée lorsqu'un mot-clé existe déjà.
class DuplicateRuleException implements Exception {
  final String message;

  const DuplicateRuleException(this.message);

  @override
  String toString() => message;
}

/// Détails d'une règle avec sa catégorie.
class RuleDetail {
  final CategoryRule rule;
  final String nomCategorie;
  final String? icone;
  final String? couleur;

  const RuleDetail({
    required this.rule,
    required this.nomCategorie,
    this.icone,
    this.couleur,
  });
}

class CategoryService {
  final DatabaseHelper _helper = DatabaseHelper.instance;

  // --------------------------------------------------
  // NORMALISATION DES MOTS-CLÉS
  // --------------------------------------------------

  String _normalizeKeyword(String keyword) {
    return keyword.trim().toLowerCase();
  }

  // --------------------------------------------------
  // VÉRIFICATION DES DOUBLONS
  // --------------------------------------------------

  Future<bool> _ruleExists(
      Database db,
      String keyword, {
        int? excludeId,
      }) async {
    final rows = await db.query(
      'regles_categorisation',
      columns: ['id_regle'],
      where: excludeId == null
          ? 'mot_cle = ?'
          : 'mot_cle = ? AND id_regle != ?',
      whereArgs: excludeId == null
          ? [keyword]
          : [keyword, excludeId],
      limit: 1,
    );

    return rows.isNotEmpty;
  }

  // --------------------------------------------------
  // CATÉGORIES
  // --------------------------------------------------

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

  // Récupérer les catégories actives sous forme de modèles.
  Future<List<Category>> getActiveCategories() async {
    final rows = await getCategories();

    return rows.map(Category.fromMap).toList();
  }

  // Récupérer toutes les catégories.
  Future<List<Category>> getAllCategories() async {
    final db = await _helper.database;

    final rows = await db.query(
      'categories',
      orderBy: 'active DESC, nom_categorie ASC',
    );

    return rows.map(Category.fromMap).toList();
  }

  // --------------------------------------------------
  // RÈGLES DE CATÉGORISATION
  // --------------------------------------------------

  // Récupérer toutes les règles.
  Future<List<CategoryRule>> getRules() async {
    final db = await _helper.database;

    final result = await db.query(
      'regles_categorisation',
      orderBy: 'mot_cle ASC',
    );

    return result
        .map((e) => CategoryRule.fromMap(e))
        .toList();
  }

  // Récupérer les règles avec le nom de leur catégorie.
  Future<List<RuleDetail>> getRulesWithCategory() async {
    final db = await _helper.database;

    final rows = await db.rawQuery('''
      SELECT
        r.id_regle,
        r.mot_cle,
        r.id_categorie,
        c.nom_categorie,
        c.icone,
        c.couleur
      FROM regles_categorisation r
      LEFT JOIN categories c
        ON r.id_categorie = c.id_categorie
      ORDER BY r.mot_cle ASC
    ''');

    return rows.map((row) {
      final rule = CategoryRule(
        idRegle: row['id_regle'] as int?,
        motCle: row['mot_cle'] as String,
        idCategorie: row['id_categorie'] as int,
      );

      return RuleDetail(
        rule: rule,
        nomCategorie:
        row['nom_categorie'] as String? ??
            'Catégorie inconnue',
        icone: row['icone'] as String?,
        couleur: row['couleur'] as String?,
      );
    }).toList();
  }

  // Ajouter une nouvelle règle.
  Future<int> addRule(CategoryRule rule) async {
    final db = await _helper.database;

    final keyword = _normalizeKeyword(rule.motCle);

    if (keyword.isEmpty) {
      throw ArgumentError(
        'Le mot-clé ne peut pas être vide.',
      );
    }

    // Vérification préalable du doublon.
    final exists = await _ruleExists(db, keyword);

    if (exists) {
      throw const DuplicateRuleException(
        'Ce mot-clé existe déjà. '
            'Veuillez modifier la règle existante.',
      );
    }

    try {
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
    } on DatabaseException catch (e) {
      // Protection supplémentaire contre deux insertions
      // simultanées du même mot-clé.
      if (e.toString().contains('UNIQUE constraint failed')) {
        throw const DuplicateRuleException(
          'Ce mot-clé existe déjà. '
              'Veuillez modifier la règle existante.',
        );
      }

      rethrow;
    }
  }

  // Modifier une règle existante.
  Future<int> updateRule(CategoryRule rule) async {
    if (rule.idRegle == null) {
      throw ArgumentError(
        'Identifiant de règle manquant.',
      );
    }

    final db = await _helper.database;

    final keyword = _normalizeKeyword(rule.motCle);

    if (keyword.isEmpty) {
      throw ArgumentError(
        'Le mot-clé ne peut pas être vide.',
      );
    }

    // Vérifier si le mot-clé appartient à une AUTRE règle.
    final exists = await _ruleExists(
      db,
      keyword,
      excludeId: rule.idRegle,
    );

    if (exists) {
      throw const DuplicateRuleException(
        'Ce mot-clé est déjà utilisé par une autre règle.',
      );
    }

    try {
      final count = await db.update(
        'regles_categorisation',
        {
          'mot_cle': keyword,
          'id_categorie': rule.idCategorie,
        },
        where: 'id_regle = ?',
        whereArgs: [rule.idRegle],
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

      if (count > 0) {
        DatabaseHelper.notifyChange();
      }

      return count;
    } on DatabaseException catch (e) {
      if (e.toString().contains('UNIQUE constraint failed')) {
        throw const DuplicateRuleException(
          'Ce mot-clé est déjà utilisé par une autre règle.',
        );
      }

      rethrow;
    }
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

      final idCategorie =
      categories.first['id_categorie'] as int;

      final id = await db.insert(
        'regles_categorisation',
        {
          'mot_cle': _normalizeKeyword(rule['mot_cle']!),
          'id_categorie': idCategorie,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

      if (id > 0) {
        changed = true;
      }
    }

    if (changed) {
      DatabaseHelper.notifyChange();
    }
  }

  // --------------------------------------------------
  // GESTION DES CATÉGORIES
  // --------------------------------------------------

  // Ajouter une catégorie.
  Future<int> addCategory({
    required String nom,
    String? icone,
    String? couleur,
  }) async {
    final db = await _helper.database;

    final name = nom.trim();

    if (name.isEmpty) {
      throw ArgumentError(
        'Le nom de catégorie est obligatoire.',
      );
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

  // Modifier une catégorie existante.
  Future<int> updateCategory({
    required int idCategorie,
    required String nom,
    String? icone,
    String? couleur,
  }) async {
    final db = await _helper.database;

    final name = nom.trim();

    if (name.isEmpty) {
      throw ArgumentError(
        'Le nom de catégorie est obligatoire.',
      );
    }

    final count = await db.update(
      'categories',
      {
        'nom_categorie': name,
        'icone': icone,
        'couleur': couleur,
      },
      where: 'id_categorie = ?',
      whereArgs: [idCategorie],
      conflictAlgorithm: ConflictAlgorithm.abort,
    );

    if (count > 0) {
      DatabaseHelper.notifyChange();
    }

    return count;
  }

  // Activer ou désactiver une catégorie.
  Future<int> setCategoryActive(
      int idCategorie,
      bool active,
      ) async {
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
          (rows.first['nom_categorie'] as String)
              .toLowerCase() ==
              'autres') {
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
}
