
import '../database/database_helper.dart';

class ClassificationResult {
  final int idCategorie;
  final String nomCategorie;
  final String? motCle;
  final bool isAutomatic;

  const ClassificationResult({
    required this.idCategorie,
    required this.nomCategorie,
    this.motCle,
    required this.isAutomatic,
  });
}

class ClassificationService {
  final DatabaseHelper _helper = DatabaseHelper.instance;

  // Normaliser un texte : minuscules, sans accents.
  String _normalize(String text) {
    return text
        .toLowerCase()
        .trim()
        .replaceAll('à', 'a')
        .replaceAll('â', 'a')
        .replaceAll('ä', 'a')
        .replaceAll('é', 'e')
        .replaceAll('è', 'e')
        .replaceAll('ê', 'e')
        .replaceAll('ë', 'e')
        .replaceAll('î', 'i')
        .replaceAll('ï', 'i')
        .replaceAll('ô', 'o')
        .replaceAll('ö', 'o')
        .replaceAll('ù', 'u')
        .replaceAll('û', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('ç', 'c')
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  // Classifier une dépense à partir de sa description.
  Future<ClassificationResult?> classify(String description) async {
    if (description.trim().isEmpty) {
      return null;
    }

    final db = await _helper.database;

    // Charger les règles avec leurs catégories actives.
    final rules = List<Map<String, Object?>>.from( await db.rawQuery('''
      SELECT
        r.id_regle,
        r.mot_cle,
        r.id_categorie,
        c.nom_categorie
      FROM regles_categorisation r
      INNER JOIN categories c
        ON r.id_categorie = c.id_categorie
      WHERE c.active = 1
    '''));

    final normalizedDescription = _normalize(description);

    // Les mots-clés les plus longs sont prioritaires.
    rules.sort((a, b) {
      final keywordA = _normalize(a['mot_cle'] as String);
      final keywordB = _normalize(b['mot_cle'] as String);
      return keywordB.length.compareTo(keywordA.length);
    });

    for (final rule in rules) {
      final keyword = _normalize(rule['mot_cle'] as String);

      if (keyword.isEmpty) continue;

      // Recherche du mot ou de l'expression entière.
      final pattern = RegExp(
        '(^| )${RegExp.escape(keyword)}( |\$)',
      );

      if (pattern.hasMatch(normalizedDescription)) {
        return ClassificationResult(
          idCategorie: rule['id_categorie'] as int,
          nomCategorie: rule['nom_categorie'] as String,
          motCle: rule['mot_cle'] as String,
          isAutomatic: true,
        );
      }
    }

    // Aucune règle trouvée : proposer Autres.
    final fallback = await db.query(
      'categories',
      columns: ['id_categorie', 'nom_categorie'],
      where: 'nom_categorie = ? AND active = ?',
      whereArgs: ['Autres', 1],
      limit: 1,
    );

    if (fallback.isEmpty) {
      return null;
    }

    return ClassificationResult(
      idCategorie: fallback.first['id_categorie'] as int,
      nomCategorie: fallback.first['nom_categorie'] as String,
      motCle: null,
      isAutomatic: false,
    );
  }
}
