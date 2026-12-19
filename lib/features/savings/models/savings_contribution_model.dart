class SavingsContribution {
  final int? id;
  final int goalId;
  final double amount;
  final DateTime date;
  final String? note;

  SavingsContribution({
    this.id,
    required this.goalId,
    required this.amount,
    DateTime? date,
    this.note,
  }) : date = date ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id_objectif': goalId,
      'montant': amount,
      'date_contribution': date.toIso8601String().split('T').first,
      'note': note,
    };
  }

  factory SavingsContribution.fromMap(Map<String, dynamic> map) {
    return SavingsContribution(
      id: map['id_contribution'] as int?,
      goalId: map['id_objectif'] as int,
      amount: (map['montant'] as num).toDouble(),
      date: DateTime.parse(map['date_contribution'] as String),
      note: map['note'] as String?,
    );
  }
}

