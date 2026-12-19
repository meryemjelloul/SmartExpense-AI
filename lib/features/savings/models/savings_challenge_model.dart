class SavingsChallenge {
  final int? id;
  final String title;
  final String description;

  // epargne ou limite_depenses
  final String type;

  final double targetValue;
  final int durationDays;
  final int? categoryId;
  final bool active;

  SavingsChallenge({
    this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.targetValue,
    required this.durationDays,
    this.categoryId,
    this.active = true,
  });

  bool get isSavingsChallenge => type == 'epargne';

  bool get isExpenseLimitChallenge => type == 'limite_depenses';

  Map<String, dynamic> toMap() {
    return {
      'titre': title,
      'description': description,
      'type_defi': type,
      'valeur_cible': targetValue,
      'duree_jours': durationDays,
      'id_categorie': categoryId,
      'actif': active ? 1 : 0,
    };
  }

  factory SavingsChallenge.fromMap(Map<String, dynamic> map) {
    return SavingsChallenge(
      id: map['id_defi'] as int?,
      title: map['titre'] as String,
      description: map['description'] as String,
      type: map['type_defi'] as String,
      targetValue: (map['valeur_cible'] as num).toDouble(),
      durationDays: map['duree_jours'] as int,
      categoryId: map['id_categorie'] as int?,
      active: (map['actif'] as int) == 1,
    );
  }
}

