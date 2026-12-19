class SavingsChallengeParticipation {
  final int? id;
  final int challengeId;
  final DateTime startDate;
  final DateTime endDate;

  // en_cours, termine ou abandonne
  final String status;

  SavingsChallengeParticipation({
    this.id,
    required this.challengeId,
    required this.startDate,
    required this.endDate,
    this.status = 'en_cours',
  });

  bool get isInProgress => status == 'en_cours';

  bool get isCompleted => status == 'termine';

  Map<String, dynamic> toMap() {
    return {
      'id_defi': challengeId,
      'date_debut': startDate.toIso8601String().split('T').first,
      'date_fin': endDate.toIso8601String().split('T').first,
      'statut': status,
    };
  }

  factory SavingsChallengeParticipation.fromMap(Map<String, dynamic> map) {
    return SavingsChallengeParticipation(
      id: map['id_participation'] as int?,
      challengeId: map['id_defi'] as int,
      startDate: DateTime.parse(map['date_debut'] as String),
      endDate: DateTime.parse(map['date_fin'] as String),
      status: map['statut'] as String,
    );
  }
}

