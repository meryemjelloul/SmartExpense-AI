import 'naive_bayes_classifier.dart';

/// Métriques détaillées pour une catégorie donnée.
class CategoryClassificationMetrics {
  final String category;
  final int support;
  final int truePositives;
  final int falsePositives;
  final int falseNegatives;
  final double precision;
  final double recall;
  final double f1Score;

  const CategoryClassificationMetrics({
    required this.category,
    required this.support,
    required this.truePositives,
    required this.falsePositives,
    required this.falseNegatives,
    required this.precision,
    required this.recall,
    required this.f1Score,
  });
}

/// Rapport d'évaluation expérimentale du classificateur sur un jeu de test séparé.
class EvaluationReport {
  final int totalSamples;
  final int correctPredictions;
  final int rejectedPredictions;
  final double accuracy;
  final double macroPrecision;
  final double macroRecall;
  final double macroF1;
  final Map<String, CategoryClassificationMetrics> perCategory;
  final Map<String, Map<String, int>> confusionMatrix;

  const EvaluationReport({
    required this.totalSamples,
    required this.correctPredictions,
    required this.rejectedPredictions,
    required this.accuracy,
    required this.macroPrecision,
    required this.macroRecall,
    required this.macroF1,
    required this.perCategory,
    required this.confusionMatrix,
  });

  String formatSummary() {
    final buffer = StringBuffer()
      ..writeln('Évaluation expérimentale (petit corpus fictif) :')
      ..writeln('• Échantillons testés : $totalSamples')
      ..writeln(
        '• Accuracy : ${(accuracy * 100).toStringAsFixed(1)}% '
        '($correctPredictions/$totalSamples)',
      )
      ..writeln('• Rejets (confiance faible) : $rejectedPredictions')
      ..writeln(
        '• Macro Precision : ${(macroPrecision * 100).toStringAsFixed(1)}% | '
        'Recall : ${(macroRecall * 100).toStringAsFixed(1)}% | '
        'F1 : ${(macroF1 * 100).toStringAsFixed(1)}%',
      );

    for (final entry in perCategory.entries) {
      final m = entry.value;
      buffer.writeln(
        '  - ${m.category} (n=${m.support}) : '
        'P=${(m.precision * 100).toStringAsFixed(0)}% '
        'R=${(m.recall * 100).toStringAsFixed(0)}% '
        'F1=${(m.f1Score * 100).toStringAsFixed(0)}%',
      );
    }

    return buffer.toString();
  }
}

/// Calcule accuracy, precision, recall, F1-score et matrice de confusion.
class ClassificationMetrics {
  ClassificationMetrics._();

  static const String rejectedLabel = 'Non classé';

  static EvaluationReport evaluate(
    NaiveBayesClassifier classifier,
    List<TrainingSample> evaluationSamples,
  ) {
    final labels = <String>{
      for (final s in evaluationSamples) s.categoryName,
      ...classifier.categories,
    }.toList()..sort();

    final matrix = <String, Map<String, int>>{
      for (final expected in labels)
        expected: {
          for (final predicted in [...labels, rejectedLabel]) predicted: 0,
        },
    };

    int correct = 0;
    int rejected = 0;

    for (final sample in evaluationSamples) {
      final prediction = classifier.predict(sample.description);
      final predictedLabel = prediction?.categoryName ?? rejectedLabel;

      if (prediction == null) {
        rejected++;
      } else if (predictedLabel == sample.categoryName) {
        correct++;
      }

      matrix[sample.categoryName]![predictedLabel] =
          (matrix[sample.categoryName]![predictedLabel] ?? 0) + 1;
    }

    final perCategory = <String, CategoryClassificationMetrics>{};
    double sumPrecision = 0.0;
    double sumRecall = 0.0;
    double sumF1 = 0.0;
    int activeLabelsCount = 0;

    for (final label in labels) {
      final tp = matrix[label]![label] ?? 0;

      int fn = 0;
      for (final col in matrix[label]!.entries) {
        if (col.key != label) fn += col.value;
      }

      int fp = 0;
      for (final row in labels) {
        if (row != label) {
          fp += matrix[row]![label] ?? 0;
        }
      }

      final support = tp + fn;
      final precision = (tp + fp) > 0 ? tp / (tp + fp) : 0.0;
      final recall = (tp + fn) > 0 ? tp / (tp + fn) : 0.0;
      final f1 = (precision + recall) > 0
          ? 2 * precision * recall / (precision + recall)
          : 0.0;

      perCategory[label] = CategoryClassificationMetrics(
        category: label,
        support: support,
        truePositives: tp,
        falsePositives: fp,
        falseNegatives: fn,
        precision: precision,
        recall: recall,
        f1Score: f1,
      );

      if (support > 0) {
        sumPrecision += precision;
        sumRecall += recall;
        sumF1 += f1;
        activeLabelsCount++;
      }
    }

    final total = evaluationSamples.length;
    return EvaluationReport(
      totalSamples: total,
      correctPredictions: correct,
      rejectedPredictions: rejected,
      accuracy: total > 0 ? correct / total : 0.0,
      macroPrecision: activeLabelsCount > 0 ? sumPrecision / activeLabelsCount : 0.0,
      macroRecall: activeLabelsCount > 0 ? sumRecall / activeLabelsCount : 0.0,
      macroF1: activeLabelsCount > 0 ? sumF1 / activeLabelsCount : 0.0,
      perCategory: perCategory,
      confusionMatrix: matrix,
    );
  }
}