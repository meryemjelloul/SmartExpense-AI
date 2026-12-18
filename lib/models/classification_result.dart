class ClassificationResult {
  final int? idCategorie;
  final String nomCategorie;
  final String? motCle;
  final bool isAutomatic;
  final double confidence;

  /// regle, correction, ml, repli ou aucune.
  final String source;

  final String explanation;

  const ClassificationResult({
    required this.idCategorie,
    required this.nomCategorie,
    this.motCle,
    required this.isAutomatic,
    this.confidence = 0.0,
    required this.source,
    required this.explanation,
  });
}
