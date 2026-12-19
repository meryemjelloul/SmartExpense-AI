/// Normalisation homogène du texte (catégories, règles, classification).
String normalizeText(String text) {
  return text
      .toLowerCase()
      .trim()
      .replaceAll(RegExp(r'[àâäáãå]'), 'a')
      .replaceAll(RegExp(r'[éèêë]'), 'e')
      .replaceAll(RegExp(r'[îïí]'), 'i')
      .replaceAll(RegExp(r'[ôöóõ]'), 'o')
      .replaceAll(RegExp(r'[ùûüú]'), 'u')
      .replaceAll(RegExp(r'[ýÿ]'), 'y')
      .replaceAll('ç', 'c')
      .replaceAll('ñ', 'n')
      .replaceAll('œ', 'oe')
      .replaceAll('æ', 'ae')
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}