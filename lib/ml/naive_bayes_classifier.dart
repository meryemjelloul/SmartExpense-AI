import 'dart:math' as math;

import 'text_preprocessor.dart';

/// Exemple étiqueté utilisé pour entraîner ou évaluer le modèle.
class TrainingSample {
  final String description;
  final String categoryName;

  const TrainingSample({
    required this.description,
    required this.categoryName,
  });
}

/// Prédiction probabiliste renvoyée par le modèle Naive Bayes local.
class NaiveBayesPrediction {
  final String categoryName;
  final double confidence;
  final List<String> recognizedWords;
  final Map<String, double> logScores;
  final Map<String, double> probabilities;

  const NaiveBayesPrediction({
    required this.categoryName,
    required this.confidence,
    required this.recognizedWords,
    required this.logScores,
    required this.probabilities,
  });
}

/// Classificateur Multinomial Naive Bayes exécuté localement en Dart.
class NaiveBayesClassifier {
  final TextPreprocessor preprocessor;
  final double alpha;
  final double confidenceThreshold;

  bool _isTrained = false;
  final Set<String> _vocabulary = <String>{};
  final Map<String, double> _logPriors = <String, double>{};
  final Map<String, Map<String, double>> _logLikelihoods =
      <String, Map<String, double>>{};
  final Map<String, double> _unseenWordLogLikelihood = <String, double>{};
  final List<String> _categories = <String>[];

  NaiveBayesClassifier({
    TextPreprocessor? preprocessor,
    this.alpha = 1.0,
    this.confidenceThreshold = 0.25,
  }) : preprocessor = preprocessor ?? TextPreprocessor();

  bool get isTrained => _isTrained;
  Set<String> get vocabulary => Set.unmodifiable(_vocabulary);
  List<String> get categories => List.unmodifiable(_categories);

  /// Entraîne le modèle avec lissage de Laplace et probabilités logarithmiques.
  void train(List<TrainingSample> samples) {
    _vocabulary.clear();
    _logPriors.clear();
    _logLikelihoods.clear();
    _unseenWordLogLikelihood.clear();
    _categories.clear();
    _isTrained = false;

    if (samples.isEmpty) return;

    final docCounts = <String, int>{};
    final wordCountsByClass = <String, Map<String, int>>{};
    final totalTokensByClass = <String, int>{};

    for (final sample in samples) {
      final tokens = preprocessor.tokenize(sample.description);
      if (tokens.isEmpty) continue;

      final cat = sample.categoryName;
      docCounts[cat] = (docCounts[cat] ?? 0) + 1;
      final classWords = wordCountsByClass.putIfAbsent(cat, () => <String, int>{});

      for (final token in tokens) {
        _vocabulary.add(token);
        classWords[token] = (classWords[token] ?? 0) + 1;
        totalTokensByClass[cat] = (totalTokensByClass[cat] ?? 0) + 1;
      }
    }

    final totalDocs = docCounts.values.fold<int>(0, (sum, c) => sum + c);
    if (totalDocs == 0 || _vocabulary.isEmpty) return;

    final vocabSize = _vocabulary.length;
    _categories.addAll(docCounts.keys.toList()..sort());

    for (final cat in _categories) {
      _logPriors[cat] = math.log(docCounts[cat]! / totalDocs);

      final totalClassTokens = totalTokensByClass[cat] ?? 0;
      final denominator = totalClassTokens + alpha * vocabSize;
      final classCounts = wordCountsByClass[cat] ?? const <String, int>{};

      final likelihoods = <String, double>{};
      for (final word in _vocabulary) {
        final count = classCounts[word] ?? 0;
        likelihoods[word] = math.log((count + alpha) / denominator);
      }

      _logLikelihoods[cat] = likelihoods;
      _unseenWordLogLikelihood[cat] = math.log(alpha / denominator);
    }

    _isTrained = true;
  }

  /// Prédit une catégorie ou retourne null si aucun mot connu ou confiance insuffisante.
  NaiveBayesPrediction? predict(
    String description, {
    double? threshold,
    Set<String>? allowedCategories,
  }) {
    if (!_isTrained || _vocabulary.isEmpty) return null;

    final candidateCategories = allowedCategories == null
        ? _categories
        : _categories.where(allowedCategories.contains).toList();
    if (candidateCategories.isEmpty) return null;

    final tokens = preprocessor.tokenize(description);
    if (tokens.isEmpty) return null;

    final partition = preprocessor.partitionVocabulary(tokens, _vocabulary);
    if (partition.known.isEmpty) {
      // Aucun mot reconnu dans le vocabulaire : ne pas inventer de catégorie.
      return null;
    }

    final recognizedUnique = <String>[];
    for (final word in partition.known) {
      if (!recognizedUnique.contains(word)) {
        recognizedUnique.add(word);
      }
    }

    final logScores = <String, double>{};
    for (final cat in candidateCategories) {
      var score = _logPriors[cat]!;
      final classLikelihoods = _logLikelihoods[cat]!;
      final fallbackLog = _unseenWordLogLikelihood[cat]!;

      for (final token in partition.known) {
        score += classLikelihoods[token] ?? fallbackLog;
      }
      logScores[cat] = score;
    }

    // Normalisation softmax numériquement stable depuis l'espace logarithmique.
    final maxLog = logScores.values.reduce(math.max);
    final expScores = <String, double>{};
    double sumExp = 0.0;
    for (final entry in logScores.entries) {
      final val = math.exp(entry.value - maxLog);
      expScores[entry.key] = val;
      sumExp += val;
    }

    if (sumExp <= 0 || !sumExp.isFinite) return null;

    final probabilities = <String, double>{
      for (final entry in expScores.entries) entry.key: entry.value / sumExp,
    };

    String? bestCategory;
    double bestProb = -1.0;
    for (final entry in probabilities.entries) {
      if (entry.value > bestProb) {
        bestProb = entry.value;
        bestCategory = entry.key;
      }
    }

    if (bestCategory == null) return null;

    final effectiveThreshold = threshold ?? confidenceThreshold;
    if (bestProb < effectiveThreshold) {
      return null;
    }

    return NaiveBayesPrediction(
      categoryName: bestCategory,
      confidence: bestProb,
      recognizedWords: recognizedUnique,
      logScores: logScores,
      probabilities: probabilities,
    );
  }
}