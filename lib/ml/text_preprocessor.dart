import '../utils/text_normalizer.dart';

/// Prétraitement linguistique local pour le classificateur Naive Bayes.
class TextPreprocessor {
  static const Set<String> stopWords = {
    'a',
    'achat',
    'achats',
    'acheter',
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
    'il',
    'je',
    'jour',
    'l',
    'la',
    'le',
    'les',
    'leur',
    'ma',
    'mad',
    'mes',
    'moi',
    'mois',
    'mon',
    'nos',
    'notre',
    'ou',
    'paiement',
    'par',
    'pas',
    'payer',
    'pour',
    'reglement',
    'sa',
    'se',
    'ses',
    'son',
    'sur',
    'ta',
    'tes',
    'ton',
    'un',
    'une',
    'vers',
    'vos',
    'votre',
  };

  /// Normalise une description (minuscules, sans accents ni ponctuation).
  String normalize(String text) => normalizeText(text);

  /// Découpe en tokens utiles en retirant les mots vides et montants isolés.
  List<String> tokenize(String text) {
    final normalized = normalize(text);
    if (normalized.isEmpty) return const [];

    return normalized
        .split(' ')
        .where(
          (token) =>
              token.length >= 2 &&
              !stopWords.contains(token) &&
              !RegExp(r'^\d+$').hasMatch(token),
        )
        .toList();
  }

  /// Sépare les tokens entre mots connus du vocabulaire et mots inconnus.
  ({List<String> known, List<String> unknown}) partitionVocabulary(
    List<String> tokens,
    Set<String> vocabulary,
  ) {
    final known = <String>[];
    final unknown = <String>[];
    for (final token in tokens) {
      if (vocabulary.contains(token)) {
        known.add(token);
      } else {
        unknown.add(token);
      }
    }
    return (known: known, unknown: unknown);
  }
}