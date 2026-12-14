// À retenir :
// - fromMap() : SQLite → Dart.
// - toMap() : Dart → SQLite.
// - idRegle est facultatif parce que SQLite 
// génère automatiquement son identifiant lors 
// de l'insertion.

class CategoryRule {
  final int? idRegle;
  final String motCle;
  final int idCategorie;

  const CategoryRule({
    this.idRegle,
    required this.motCle,
    required this.idCategorie,
  });

  // Convertir une ligne SQLite en objet Dart.
  factory CategoryRule.fromMap(Map<String, Object?> map) {
    return CategoryRule(
      idRegle: map['id_regle'] as int?,
      motCle: map['mot_cle'] as String,
      idCategorie: map['id_categorie'] as int,
    );
  }

  // Convertir un objet Dart en données SQLite.
  Map<String, Object?> toMap() {
    return {
      if (idRegle != null) 'id_regle': idRegle,
      'mot_cle': motCle,
      'id_categorie': idCategorie,
    };
  }
}
