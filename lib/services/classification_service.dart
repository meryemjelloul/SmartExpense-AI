import '../database/database_helper.dart';
import '../models/classification_result.dart';

class ClassificationService {
  final DatabaseHelper _helper = DatabaseHelper.instance;

  /// Normalise le texte pour faciliter les comparaisons.
  String normalize(String text) {
    return text
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'[àâäáãå]'), 'a')
        .replaceAll(RegExp(r'[éèêë]'), 'e')
        .replaceAll(RegExp(r'[îïí]'), 'i')
        .replaceAll(RegExp(r'[ôöóõ]'), 'o')
        .replaceAll(RegExp(r'[ùûüú]'), 'u')
        .replaceAll('ç', 'c')
        .replaceAll('œ', 'oe')
        .replaceAll('æ', 'ae')
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  bool _containsKeyword(String description, String keyword) {
    if (keyword.isEmpty) return false;

    final pattern = RegExp('(^| )${RegExp.escape(keyword)}[sx]?( |\$)');

    return pattern.hasMatch(description);
  }

  /// Catégorie de repli lorsqu'aucune règle fiable ne correspond.
  Future<ClassificationResult?> _getFallback({
    required String explanation,
  }) async {
    final db = await _helper.database;

    final categories = await db.query(
      'categories',
      columns: ['id_categorie', 'nom_categorie'],
      where: 'nom_categorie = ? AND active = ?',
      whereArgs: ['Autres', 1],
      limit: 1,
    );

    if (categories.isEmpty) return null;

    return ClassificationResult(
      idCategorie: categories.first['id_categorie'] as int,
      nomCategorie: categories.first['nom_categorie'] as String,
      motCle: null,
      isAutomatic: false,
      confidence: 0.0,
      source: 'repli',
      explanation: explanation,
    );
  }

  /// Classe une dépense à partir des règles locales SQLite.
  Future<ClassificationResult?> classify(String description) async {
    final normalizedDescription = normalize(description);

    if (normalizedDescription.isEmpty) return null;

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

      matches.add({...rule, 'normalized_keyword': keyword});
    }

    if (matches.isEmpty) {
      return _getFallback(
        explanation: 'Aucune règle connue ne correspond à cette dépense.',
      );
    }

    // Les expressions les plus précises sont prioritaires.
    matches.sort((a, b) {
      final keywordA = a['normalized_keyword'] as String;
      final keywordB = b['normalized_keyword'] as String;

      final wordsA = keywordA.split(' ').length;
      final wordsB = keywordB.split(' ').length;

      final wordComparison = wordsB.compareTo(wordsA);

      if (wordComparison != 0) return wordComparison;

      return keywordB.length.compareTo(keywordA.length);
    });

    final best = matches.first;
    final bestKeyword = best['normalized_keyword'] as String;

    final bestWordCount = bestKeyword.split(' ').length;
    final bestLength = bestKeyword.length;

    final equallySpecificMatches = matches.where((rule) {
      final keyword = rule['normalized_keyword'] as String;

      return keyword.split(' ').length == bestWordCount &&
          keyword.length == bestLength;
    }).toList();

    final categoryIds = equallySpecificMatches
        .map((rule) => rule['id_categorie'] as int)
        .toSet();

    if (categoryIds.length > 1) {
      return _getFallback(
        explanation: 'Plusieurs catégories correspondent avec le même niveau de précision.',
      );
    }

    final keyword = best['mot_cle'] as String;
    final categoryName = best['nom_categorie'] as String;
    final origin = best['origine'] as String;

    final source = origin == 'apprentissage' ? 'correction' : 'regle';

    // Score indicatif de précision, et non probabilité issue d'un modèle ML.
    final confidence = bestWordCount >= 2 ? 0.95 : 0.85;

    return ClassificationResult(
      idCategorie: best['id_categorie'] as int,
      nomCategorie: categoryName,
      motCle: keyword,
      isAutomatic: true,
      confidence: confidence,
      source: source,
      explanation:
          'Catégorie "$categoryName" choisie grâce au mot-clé "$keyword".',
    );
  }
}
