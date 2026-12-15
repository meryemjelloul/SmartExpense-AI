/// Table `regles_categorisation` (mot-clé -> catégorie).
class CategoryRule {
  final int? idRegle;
  final String motCle;
  final int idCategorie;

  const CategoryRule({this.idRegle, required this.motCle, required this.idCategorie});

  factory CategoryRule.fromMap(Map<String, Object?> m) => CategoryRule(
    idRegle: m['id_regle'] as int?,
    motCle: m['mot_cle'] as String,
    idCategorie: m['id_categorie'] as int,
  );

  Map<String, Object?> toMap() => {
    if (idRegle != null) 'id_regle': idRegle,
    'mot_cle': motCle,
    'id_categorie': idCategorie,
  };
}