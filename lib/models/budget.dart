/// Table `budgets` : UN seul budget par mois (mois = 'YYYY-MM').
class Budget {
  final int? idBudget;
  final String mois;
  final double montantLimite;

  const Budget({
    this.idBudget,
    required this.mois,
    required this.montantLimite,
  });

  factory Budget.fromMap(Map<String, Object?> m) => Budget(
    idBudget: m['id_budget'] as int?,
    mois: m['mois'] as String,
    montantLimite: (m['montant_limite'] as num).toDouble(),
  );

  Map<String, Object?> toMap() => {
    if (idBudget != null) 'id_budget': idBudget,
    'mois': mois,
    'montant_limite': montantLimite,
  };
}
