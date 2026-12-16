// Pourquoi utiliser les noms des catégories au lieu 
// de leurs identifiants ?

// Parce que les identifiants SQLite sont générés 
// automatiquement. On ne doit
//  pas supposer que Transport aura toujours 
//  l'identifiant 1.

// **IMP**
// DatabaseHelper insère déjà sept règles lors de 
// la création de la base. 
// Notre méthode d'initialisation utilisera 
// INSERT OR IGNORE pour éviter les doublons.

const List<Map<String, String>> initialCategoryRules = [
  // Transport
  {'mot_cle': 'taxi', 'categorie': 'Transport'},
  {'mot_cle': 'bus', 'categorie': 'Transport'},
  {'mot_cle': 'train', 'categorie': 'Transport'},
  {'mot_cle': 'tramway', 'categorie': 'Transport'},
  {'mot_cle': 'essence', 'categorie': 'Transport'},
  {'mot_cle': 'carburant', 'categorie': 'Transport'},

  // Alimentation
  {'mot_cle': 'restaurant', 'categorie': 'Alimentation'},
  {'mot_cle': 'cafe', 'categorie': 'Alimentation'},
  {'mot_cle': 'supermarche', 'categorie': 'Alimentation'},
  {'mot_cle': 'courses', 'categorie': 'Alimentation'},
  {'mot_cle': 'epicerie', 'categorie': 'Alimentation'},

  // Études
  {'mot_cle': 'livre', 'categorie': 'Études'},
  {'mot_cle': 'formation', 'categorie': 'Études'},
  {'mot_cle': 'universite', 'categorie': 'Études'},
  {'mot_cle': 'fournitures', 'categorie': 'Études'},

  // Logement
  {'mot_cle': 'loyer', 'categorie': 'Logement'},
  {'mot_cle': 'electricite', 'categorie': 'Logement'},
  {'mot_cle': 'eau', 'categorie': 'Logement'},

  // Santé
  {'mot_cle': 'pharmacie', 'categorie': 'Santé'},
  {'mot_cle': 'medecin', 'categorie': 'Santé'},
  {'mot_cle': 'hopital', 'categorie': 'Santé'},

  // Loisirs
  {'mot_cle': 'cinema', 'categorie': 'Loisirs'},
  {'mot_cle': 'jeu', 'categorie': 'Loisirs'},
  {'mot_cle': 'concert', 'categorie': 'Loisirs'},
];
