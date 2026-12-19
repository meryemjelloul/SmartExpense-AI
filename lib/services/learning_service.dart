import 'package:flutter/foundation.dart';

import '../data/training_data.dart';
import '../database/database_helper.dart';
import '../ml/naive_bayes_classifier.dart';
import '../utils/text_normalizer.dart';
import 'category_service.dart';

/// Exemple enregistré dans la table `exemples_classification`.
class ClassificationExample {
  final int? idExemple;
  final String description;
  final String texteNormalise;
  final int idCategorie;
  final String source;
  final String dateCreation;
  final String? nomCategorie;

  const ClassificationExample({
    this.idExemple,
    required this.description,
    required this.texteNormalise,
    required this.idCategorie,
    required this.source,
    required this.dateCreation,
    this.nomCategorie,
  });

  factory ClassificationExample.fromMap(Map<String, Object?> map) {
    return ClassificationExample(
      idExemple: map['id_exemple'] as int?,
      description: map['description'] as String,
      texteNormalise: map['texte_normalise'] as String,
      idCategorie: map['id_categorie'] as int,
      source: map['source'] as String? ?? 'correction_utilisateur',
      dateCreation: map['date_creation'] as String,
      nomCategorie: map['nom_categorie'] as String?,
    );
  }
}

/// Service partagé d'apprentissage local (exemples SQLite + Naive Bayes).
class LearningService {
  LearningService._();
  static final LearningService shared = LearningService._();

  final DatabaseHelper _helper = DatabaseHelper.instance;
  final CategoryService _categoryService = CategoryService();
  final NaiveBayesClassifier _classifier = NaiveBayesClassifier();
  bool _isTrained = false;

  NaiveBayesClassifier get classifier => _classifier;

  static const Set<String> _stopWords = {
    'a',
    'achat',
    'achats',
    'au',
    'aux',
    'avec',
    'ce',
    'ces',
    'cet',
    'cette',
    'chez',
    'd',
    'dans',
    'de',
    'depense',
    'depenses',
    'des',
    'dh',
    'dhs',
    'du',
    'en',
    'et',
    'frais',
    'jour',
    'l',
    'la',
    'le',
    'les',
    'ma',
    'mad',
    'mes',
    'mois',
    'mon',
    'paiement',
    'par',
    'payer',
    'pour',
    'reglement',
    'sa',
    'ses',
    'son',
    'sur',
    'un',
    'une',
    'vers',
  };

  @visibleForTesting
  void resetForTest() {
    _isTrained = false;
  }

  /// Extrait de la description les mots candidats (mots inconnus en priorité).
  Future<List<String>> extractCandidateKeywords(String description) async {
    final normalized = normalizeText(description);
    if (normalized.isEmpty) return const [];

    final tokens = normalized
        .split(' ')
        .where(
          (w) =>
              w.length >= 3 &&
              !_stopWords.contains(w) &&
              !RegExp(r'^\d+$').hasMatch(w),
        )
        .toList();

    if (tokens.isEmpty) return const [];

    final uniqueTokens = <String>[];
    for (final token in tokens) {
      if (!uniqueTokens.contains(token)) {
        uniqueTokens.add(token);
      }
    }

    final existingRules = await _categoryService.getRules();
    final knownWords = <String>{};
    for (final rule in existingRules) {
      for (final word in normalizeText(rule.motCle).split(' ')) {
        if (word.isNotEmpty) knownWords.add(word);
      }
    }

    final unknownFirst = uniqueTokens
        .where((word) => !knownWords.contains(word))
        .toList();
    final alreadyKnown = uniqueTokens
        .where((word) => knownWords.contains(word))
        .toList();

    return [...unknownFirst, ...alreadyKnown];
  }

  /// Récupère tous les exemples de correction enregistrés en SQLite.
  Future<List<ClassificationExample>> getSavedExamples() async {
    final db = await _helper.database;
    final rows = await db.rawQuery('''
      SELECT e.id_exemple,
             e.description,
             e.texte_normalise,
             e.id_categorie,
             e.source,
             e.date_creation,
             c.nom_categorie
      FROM exemples_classification e
      INNER JOIN categories c ON c.id_categorie = e.id_categorie
      ORDER BY e.id_exemple DESC
    ''');
    return rows.map(ClassificationExample.fromMap).toList();
  }

  /// Recherche une correction exacte enregistrée en SQLite pour [description].
  Future<ClassificationExample?> findExactCorrection(String description) async {
    final normalized = normalizeText(description);
    if (normalized.isEmpty) return null;

    final db = await _helper.database;
    final rows = await db.rawQuery(
      '''
      SELECT e.id_exemple,
             e.description,
             e.texte_normalise,
             e.id_categorie,
             e.source,
             e.date_creation,
             c.nom_categorie
      FROM exemples_classification e
      INNER JOIN categories c ON c.id_categorie = e.id_categorie
      WHERE e.texte_normalise = ? AND c.active = 1
      ORDER BY e.id_exemple DESC
      LIMIT 1
      ''',
      [normalized],
    );

    if (rows.isEmpty) return null;
    return ClassificationExample.fromMap(rows.first);
  }

  /// Enregistre une correction dans `exemples_classification`, crée une règle
  /// si un mot-clé est accepté et relance l'entraînement du modèle local.
  Future<bool> saveCorrection({
    required String description,
    required int idCategorie,
    String? selectedKeyword,
    String source = 'correction_utilisateur',
  }) async {
    final cleanDescription = description.trim();
    final normalizedDescription = normalizeText(cleanDescription);
    if (normalizedDescription.isEmpty) return false;

    final db = await _helper.database;
    bool insertedExample = false;

    await db.transaction((txn) async {
      final duplicate = await txn.query(
        'exemples_classification',
        columns: ['id_exemple'],
        where: 'texte_normalise = ? AND id_categorie = ?',
        whereArgs: [normalizedDescription, idCategorie],
        limit: 1,
      );

      if (duplicate.isEmpty) {
        await txn.insert('exemples_classification', {
          'description': cleanDescription,
          'texte_normalise': normalizedDescription,
          'id_categorie': idCategorie,
          'source': source,
          'date_creation': DateTime.now().toIso8601String(),
        });
        insertedExample = true;
      }
    });

    if (selectedKeyword != null) {
      final normalizedKeyword = normalizeText(selectedKeyword);
      if (normalizedKeyword.length >= 2) {
        await _categoryService.learnFromCorrection(
          description: normalizedKeyword,
          idCategorie: idCategorie,
        );
      }
    }

    if (insertedExample) {
      DatabaseHelper.notifyChange();
    }

    await train();
    return insertedExample;
  }

  /// Entraîne le modèle Naive Bayes sur le corpus de base + corrections SQLite.
  Future<void> train() async {
    final saved = await getSavedExamples();
    final samples = <TrainingSample>[
      ...trainingExamples,
      for (final ex in saved)
        if (ex.nomCategorie != null &&
            ex.nomCategorie!.toLowerCase() != 'autres')
          TrainingSample(
            description: ex.description,
            categoryName: ex.nomCategorie!,
          ),
    ];

    _classifier.train(samples);
    _isTrained = _classifier.isTrained;
  }

  /// Prédit via Naive Bayes en limitant aux catégories actives en base.
  Future<NaiveBayesPrediction?> predictWithMl(
    String description, {
    Set<String>? allowedCategories,
  }) async {
    if (!_isTrained) {
      await train();
    }
    return _classifier.predict(
      description,
      allowedCategories: allowedCategories,
    );
  }
}