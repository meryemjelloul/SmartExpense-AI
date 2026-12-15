
/// Table `depenses`.
/// nomCategorie / icone / couleur viennent d'une jointure avec `categories`
/// (lecture seule, jamais écrits dans la table depenses).

class Expense {
  final int? idDepense;
  final String description;
  final double montant;
  final String dateDepense; // format YYYY-MM-DD
  final int idCategorie;
  final bool categorieModifiee;

  final String? nomCategorie;
  final String? icone;
  final String? couleur;

  const Expense({
    this.idDepense,
    required this.description,
    required this.montant,
    required this.dateDepense,
    required this.idCategorie,
    this.categorieModifiee = false,
    this.nomCategorie,
    this.icone,
    this.couleur,
  });

  factory Expense.fromMap(Map<String, Object?> m) => Expense(
    idDepense: m['id_depense'] as int?,
    description: m['description'] as String,
    montant: (m['montant'] as num).toDouble(),
    dateDepense: m['date_depense'] as String,
    idCategorie: m['id_categorie'] as int,
    categorieModifiee: (m['categorie_modifiee'] as int? ?? 0) == 1,
    nomCategorie: m['nom_categorie'] as String?,
    icone: m['icone'] as String?,
    couleur: m['couleur'] as String?,
  );

  Map<String, Object?> toMap() => {
    if (idDepense != null) 'id_depense': idDepense,
    'description': description,
    'montant': montant,
    'date_depense': dateDepense,
    'id_categorie': idCategorie,
    'categorie_modifiee': categorieModifiee ? 1 : 0,
  };
}