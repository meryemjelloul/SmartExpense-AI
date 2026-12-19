import '../database/database_helper.dart';
import '../models/classification_result.dart';
import '../utils/text_normalizer.dart';
import 'learning_service.dart';

const bool useMl = true;

class ClassificationService {
  final DatabaseHelper _helper = DatabaseHelper.instance;
  final bool enableMl;

  ClassificationService({this.enableMl = useMl});

  /// Normalise le texte pour faciliter les comparaisons.
  String normalize(String text) => normalizeText(text);

  String _wordPluralPattern(String word) {
    if (word.endsWith('s') || word.endsWith('x') || word.endsWith('z')) {
      return RegExp.escape(word);
    }
    if (word.length >= 4 && word.endsWith('al')) {
      final stem = RegExp.escape(word.substring(0, word.length - 2));
      return '(?:$stem(?:al|aux))';
    }
    return '${RegExp.escape(word)}[sx]?';
  }

  bool _containsKeyword(String description, String keyword) {
    if (keyword.isEmpty) return false;

    final words = keyword.split(' ').where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return false;

    final body = words.map(_wordPluralPattern).join(' ');
    final pattern = RegExp('(^| )$body( |\$)');

    return pattern.hasMatch(description);
  }

  int _originPriority(String origin) {
    switch (origin) {
      case 'apprentissage':
        return 3;
      case 'utilisateur':
        return 2;
      case 'defaut':
        return 1;
      default:
        return 0;
    }
  }

  /// Catégorie de repli lorsqu'aucune règle ni prédiction ML fiable ne correspond.
  Future<ClassificationResult?> _getFallback() async {
    final db = await _helper.database;

    final categories = await db.query(
      'categories',
      columns: ['id_categorie', 'nom_categorie'],
      where: 'nom_categorie = ? AND active = ?',
      whereArgs: ['Autres', 1],
      limit: 1,
    );

    if (categories.isEmpty) {
      return const ClassificationResult(
        idCategorie: null,
        nomCategorie: 'Catégorie à confirmer',
        motCle: null,
        isAutomatic: false,
        confidence: 0.0,
        source: 'aucune',
        explanation: 'Catégorie à confirmer',
      );
    }

    return ClassificationResult(
      idCategorie: categories.first['id_categorie'] as int,
      nomCategorie: categories.first['nom_categorie'] as String,
      motCle: null,
      isAutomatic: false,
      confidence: 0.0,
      source: 'repli',
      explanation: 'Catégorie à confirmer',
    );
  }

  /// Classe une dépense selon l'ordre de priorité :
  /// 1. Catégorie manuelle (gérée en amont par le formulaire)
  /// 2. Corrections utilisateur (exemples ou règles apprises)
  /// 3. Règles personnalisées
  /// 4. Règles par défaut
  /// 5. Naive Bayes local si activé (`useMl`)
  /// 6. Catégorie à confirmer (repli)
  Future<ClassificationResult?> classify(String description) async {
    final normalizedDescription = normalize(description);

    if (normalizedDescription.isEmpty) return null;

    // 2a. Correction exacte apprise depuis `exemples_classification`.
    final exactCorrection = await LearningService.shared.findExactCorrection(
      description,
    );
    if (exactCorrection != null && exactCorrection.nomCategorie != null) {
      return ClassificationResult(
        idCategorie: exactCorrection.idCategorie,
        nomCategorie: exactCorrection.nomCategorie!,
        motCle: null,
        isAutomatic: true,
        confidence: 1.0,
        source: 'correction',
        explanation: 'Appris de vos corrections · simulation locale',
      );
    }

    final db = await _helper.database;

    final rules = await db.rawQuery('''
      SELECT
        r.id_regle,
        r.mot_cle,
        r.id_categorie,
        r.origine,
        c.nom_categorie
      FROM regles_categorisation r
      INNER JOIN categories c
        ON r.id_categorie = c.id_categorie
      WHERE c.active = 1
    ''');

    final matches = <Map<String, Object?>>[];

    for (final rule in rules) {
      final originalKeyword = rule['mot_cle'] as String;
      final keyword = normalize(originalKeyword);

      if (!_containsKeyword(normalizedDescription, keyword)) {
        continue;
      }

      matches.add({
        ...rule,
        'normalized_keyword': keyword,
        'origin_priority': _originPriority(rule['origine'] as String? ?? ''),
        'word_count': keyword.split(' ').length,
      });
    }

    if (matches.isNotEmpty) {
      matches.sort((a, b) {
        final originCmp = (b['origin_priority'] as int).compareTo(
          a['origin_priority'] as int,
        );
        if (originCmp != 0) return originCmp;

        final wordCmp = (b['word_count'] as int).compareTo(
          a['word_count'] as int,
        );
        if (wordCmp != 0) return wordCmp;

        return (b['normalized_keyword'] as String).length.compareTo(
          (a['normalized_keyword'] as String).length,
        );
      });

      final best = matches.first;
      final bestOriginPriority = best['origin_priority'] as int;
      final bestWordCount = best['word_count'] as int;

      final equallyPrioritizedMatches = matches.where((rule) {
        return (rule['origin_priority'] as int) == bestOriginPriority &&
            (rule['word_count'] as int) == bestWordCount;
      }).toList();

      final categoryIds = equallyPrioritizedMatches
          .map((rule) => rule['id_categorie'] as int)
          .toSet();

      if (categoryIds.length > 1) {
        // Conflit ambigu entre catégories de même priorité : ne pas inventer.
        return _getFallback();
      }

      final keyword = best['mot_cle'] as String;
      final categoryName = best['nom_categorie'] as String;
      final origin = best['origine'] as String;

      final source = origin == 'apprentissage' ? 'correction' : 'regle';
      final confidence = bestWordCount >= 2 ? 0.95 : 0.85;
      final explanation = source == 'correction'
          ? 'Appris de vos corrections · simulation locale'
          : 'Règle utilisée : $keyword · simulation locale';

      return ClassificationResult(
        idCategorie: best['id_categorie'] as int,
        nomCategorie: categoryName,
        motCle: keyword,
        isAutomatic: true,
        confidence: confidence,
        source: source,
        explanation: explanation,
      );
    }

    // 5. Modèle ML local (Multinomial Naive Bayes).
    if (enableMl) {
      final activeCategoriesRows = await db.query(
        'categories',
        columns: ['id_categorie', 'nom_categorie'],
        where: 'active = ?',
        whereArgs: [1],
      );
      final activeByName = <String, int>{
        for (final row in activeCategoriesRows)
          row['nom_categorie'] as String: row['id_categorie'] as int,
      };

      final prediction = await LearningService.shared.predictWithMl(
        description,
        allowedCategories: activeByName.keys
            .where((name) => name.toLowerCase() != 'autres')
            .toSet(),
      );

      if (prediction != null && activeByName.containsKey(prediction.categoryName)) {
        final pct = (prediction.confidence * 100).round();
        final words = prediction.recognizedWords.join(', ');
        return ClassificationResult(
          idCategorie: activeByName[prediction.categoryName],
          nomCategorie: prediction.categoryName,
          motCle: null,
          isAutomatic: true,
          confidence: prediction.confidence,
          source: 'ml',
          explanation:
              'Prédiction du modèle local (Naive Bayes, données fictives) · '
              'résultat illustratif · confiance $pct % · mots reconnus : $words',
        );
      }
    }

    // 6. Catégorie à confirmer.
    return _getFallback();
  }
}