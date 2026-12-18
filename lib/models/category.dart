/// Table `categories`.
class Category {
  final int? idCategorie;
  final String nomCategorie;
  final String? icone;
  final String? couleur;
  final bool active;

  const Category({
    this.idCategorie,
    required this.nomCategorie,
    this.icone,
    this.couleur,
    this.active = true,
  });

  factory Category.fromMap(Map<String, Object?> m) => Category(
    idCategorie: m['id_categorie'] as int?,
    nomCategorie: m['nom_categorie'] as String,
    icone: m['icone'] as String?,
    couleur: m['couleur'] as String?,
    active: (m['active'] as int? ?? 1) == 1,
  );

  Map<String, Object?> toMap() => {
    if (idCategorie != null) 'id_categorie': idCategorie,
    'nom_categorie': nomCategorie,
    'icone': icone,
    'couleur': couleur,
    'active': active ? 1 : 0,
  };
}
