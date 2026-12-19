
class PlannedExpense {
  final int? idPlanification;
  final String description;
  final double montant;
  final String datePrevue;
  final String? dateNotification;
  final String statut;
  final int idCategorie;

  const PlannedExpense({
    this.idPlanification,
    required this.description,
    required this.montant,
    required this.datePrevue,
    this.dateNotification,
    this.statut = 'a_payer',
    required this.idCategorie,
  });

  // Conversion de l'objet en Map pour SQLite.
  Map<String, dynamic> toMap() {
    return {
      'id_planification': idPlanification,
      'description': description,
      'montant': montant,
      'date_prevue': datePrevue,
      'date_notification': dateNotification,
      'statut': statut,
      'id_categorie': idCategorie,
    };
  }

  // Création d'un objet à partir des données SQLite.
  factory PlannedExpense.fromMap(Map<String, dynamic> map) {
    return PlannedExpense(
      idPlanification: map['id_planification'] as int?,
      description: map['description'] as String,
      montant: (map['montant'] as num).toDouble(),
      datePrevue: map['date_prevue'] as String,
      dateNotification: map['date_notification'] as String?,
      statut: map['statut'] as String,
      idCategorie: map['id_categorie'] as int,
    );
  }

  // Création d'une copie avec des valeurs modifiées.
  PlannedExpense copyWith({
    int? idPlanification,
    String? description,
    double? montant,
    String? datePrevue,
    String? dateNotification,
    bool clearDateNotification = false,
    String? statut,
    int? idCategorie,
  }) {
    return PlannedExpense(
      idPlanification: idPlanification ?? this.idPlanification,
      description: description ?? this.description,
      montant: montant ?? this.montant,
      datePrevue: datePrevue ?? this.datePrevue,
      dateNotification: clearDateNotification
          ? null
          : dateNotification ?? this.dateNotification,
      statut: statut ?? this.statut,
      idCategorie: idCategorie ?? this.idCategorie,
    );
  }

  bool get estPayee => statut == 'payee';

  bool get estAPayer => statut == 'a_payer';
}
