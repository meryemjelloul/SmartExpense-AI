/// Dictionnaire de départ : catégorie -> mots-clés.
/// Les expressions longues sont prioritaires sur les mots courts.
const Map<String, List<String>> _dictionary = {
  'Transport': [
    'taxi', 'grand taxi', 'petit taxi', 'bus', 'tram', 'tramway', 'train',
    'oncf', 'autocar', 'alsa', 'essence', 'gasoil', 'diesel', 'carburant',
    'station service', 'parking', 'peage', 'autoroute', 'vidange', 'garage',
    'assurance auto', 'assurance automobile', 'location voiture', 'vtc',
    'uber', 'careem', 'indrive', 'abonnement transport',
  ],
  'Alimentation': [
    'courses', 'supermarche', 'marjane', 'carrefour', 'acima', 'label vie',
    'aswak assalam', 'epicerie', 'hanout', 'boulangerie', 'patisserie',
    'restaurant', 'resto', 'cafe', 'cafeteria', 'snack', 'pizza', 'sandwich',
    'burger', 'tacos', 'glovo', 'livraison repas', 'buvette', 'cantine',
    'dejeuner', 'diner', 'fruits', 'legumes', 'viande', 'poulet', 'poisson',
    'lait', 'pain', 'eau minerale',
  ],
  'Logement': [
    'loyer', 'syndic', 'meuble', 'decoration', 'plomberie', 'plombier',
    'electricien', 'peinture', 'menuiserie', 'serrurier',
    'residence universitaire', 'cite universitaire',
  ],
  'Sante': [
    'pharmacie', 'medicament', 'medecin', 'docteur', 'clinique',
    'laboratoire', 'analyse medicale', 'hopital', 'dentiste', 'consultation',
    'radiographie', 'ordonnance', 'optique', 'lunettes', 'vaccin', 'mutuelle',
  ],
  'Etudes': [
    'livre', 'cahier', 'carnet', 'stylo', 'crayon', 'feuille', 'cours',
    'photocopie', 'impression', 'inscription', 'formation', 'fournitures',
    'calculatrice', 'scolarite', 'concours', 'universite', 'ecole',
    'bibliotheque', 'manuel', 'cartouche',
  ],
  'Shopping': [
    'vetement', 'chaussure', 'sac', 'accessoire', 'cosmetique', 'maquillage',
    'parfum', 'jumia', 'zara', 'robe', 'pantalon', 'chemise', 'veste',
    'basket', 'montre', 'cadeau',
  ],
  'Factures et services': [
    'facture', 'eau', 'electricite', 'lydec', 'redal', 'amendis', 'onee',
    'gaz', 'butane', 'internet', 'wifi', 'fibre', 'telephone', 'forfait',
    'maroc telecom', 'inwi', 'recharge telephone', 'recharge internet',
    'frais bancaires',
  ],
  'Loisirs': [
    'cinema', 'jeu', 'sortie', 'sport', 'salle de sport', 'foot', 'football',
    'voyage', 'concert', 'plage', 'playstation', 'bowling', 'camping',
    'hotel', 'billet avion',
  ],
  'Abonnements': [
    'abonnement', 'netflix', 'spotify', 'youtube premium', 'apple music',
    'deezer', 'icloud', 'google one', 'disney plus', 'shahid', 'chatgpt',
    'canva', 'microsoft 365', 'logiciel',
  ],
  'Soins personnels': [
    'coiffeur', 'coiffure', 'barbier', 'hammam', 'shampoing', 'savon',
    'deodorant', 'creme', 'rasoir', 'dentifrice', 'brosse a dents',
    'manucure', 'salon de beaute', 'gel douche',
  ],
};

/// Même format qu'avant : utilisé par CategoryService et DatabaseHelper.
final List<Map<String, String>> initialCategoryRules = [
  for (final entry in _dictionary.entries)
    for (final keyword in entry.value)
      {'mot_cle': keyword, 'categorie': entry.key},
];