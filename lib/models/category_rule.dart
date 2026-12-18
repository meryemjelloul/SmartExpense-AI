class CategoryRule {
  final int? idRegle;
  final String motCle;
  final int idCategorie;

  /// defaut, utilisateur ou apprentissage.
  final String origine;

  const CategoryRule({
    this.idRegle,
    required this.motCle,
    required this.idCategorie,
    this.origine = 'defaut',
  });

  factory CategoryRule.fromMap(Map<String, Object?> map) {
    return CategoryRule(
      idRegle: map['id_regle'] as int?,
      motCle: map['mot_cle'] as String,
      idCategorie: map['id_categorie'] as int,
      origine: map['origine'] as String? ?? 'defaut',
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (idRegle != null) 'id_regle': idRegle,
      'mot_cle': motCle,
      'id_categorie': idCategorie,
      'origine': origine,
    };
  }
}
