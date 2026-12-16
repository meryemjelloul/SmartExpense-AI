/// Une dÃ©pense telle que renvoyÃ©e par la jointure depenses + categories.
class Expense {
  final int? id;
  final String description;
  final double amount;
  final DateTime date;
  final int categoryId;
  final bool categoryModified;
  final String categoryName;
  final String? icon;
  final String? color;

  const Expense({
    this.id,
    required this.description,
    required this.amount,
    required this.date,
    required this.categoryId,
    this.categoryModified = false,
    required this.categoryName,
    this.icon,
    this.color,
  });

  factory Expense.fromMap(Map<String, dynamic> map) {
    return Expense(
      id: map['id_depense'] as int?,
      description: map['description'] as String,
      amount: (map['montant'] as num).toDouble(),
      date: DateTime.parse(map['date_depense'] as String),
      categoryId: map['id_categorie'] as int,
      categoryModified: (map['categorie_modifiee'] ?? 0) == 1,
      categoryName: (map['nom_categorie'] ?? 'Autres') as String,
      icon: map['icone'] as String?,
      color: map['couleur'] as String?,
    );
  }
}

