class SavingsGoal {
  final int? id;
  final String name;
  final String? description;
  final double targetAmount;
  final DateTime? deadline;
  final DateTime createdAt;
  final bool active;

  // Montant calculÃ© Ã  partir des contributions SQLite
  final double savedAmount;

  SavingsGoal({
    this.id,
    required this.name,
    this.description,
    required this.targetAmount,
    this.deadline,
    DateTime? createdAt,
    this.active = true,
    this.savedAmount = 0,
  }) : createdAt = createdAt ?? DateTime.now();

  double get progress {
    if (targetAmount <= 0) return 0;
    return (savedAmount / targetAmount).clamp(0.0, 1.0);
  }

  double get remainingAmount {
    return (targetAmount - savedAmount).clamp(0.0, double.infinity);
  }

  bool get isCompleted => savedAmount >= targetAmount;

  Map<String, dynamic> toMap() {
    return {
      'nom': name,
      'description': description,
      'montant_cible': targetAmount,
      'date_limite': deadline?.toIso8601String().split('T').first,
      'date_creation': createdAt.toIso8601String(),
      'actif': active ? 1 : 0,
    };
  }

  factory SavingsGoal.fromMap(Map<String, dynamic> map) {
    return SavingsGoal(
      id: map['id_objectif'] as int?,
      name: map['nom'] as String,
      description: map['description'] as String?,
      targetAmount: (map['montant_cible'] as num).toDouble(),
      deadline: map['date_limite'] == null
          ? null
          : DateTime.parse(map['date_limite'].toString()),
      createdAt: DateTime.parse(map['date_creation'] as String),
      active: (map['actif'] as int) == 1,
      savedAmount: (map['saved_amount'] as num?)?.toDouble() ?? 0,
    );
  }
}

