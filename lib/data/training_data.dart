import '../ml/naive_bayes_classifier.dart';

/// Petit corpus fictif conçu pour l'entraînement local du projet universitaire.
/// Ces exemples ne prétendent pas représenter les habitudes réelles de tous les étudiants.
/// La catégorie "Autres" est volontairement exclue pour éviter qu'elle n'absorbe les inconnus.
const List<TrainingSample> trainingExamples = [
  // Transport (10)
  TrainingSample(description: 'Course petit taxi centre ville', categoryName: 'Transport'),
  TrainingSample(description: 'Trajet grand taxi gare routiere', categoryName: 'Transport'),
  TrainingSample(description: 'Ticket bus urbain alsa matin', categoryName: 'Transport'),
  TrainingSample(description: 'Abonnement mensuel tramway rabat', categoryName: 'Transport'),
  TrainingSample(description: 'Billet train oncf aller retour', categoryName: 'Transport'),
  TrainingSample(description: 'Carburant essence station service', categoryName: 'Transport'),
  TrainingSample(description: 'Trajet voiture indrive retour campus', categoryName: 'Transport'),
  TrainingSample(description: 'Billet autocar voyage interurbain', categoryName: 'Transport'),
  TrainingSample(description: 'Recharge carte navette etudiante', categoryName: 'Transport'),
  TrainingSample(description: 'Ticket peage autoroute parking', categoryName: 'Transport'),

  // Alimentation (10)
  TrainingSample(description: 'Courses semaine supermarche marjane', categoryName: 'Alimentation'),
  TrainingSample(description: 'Panier produits carrefour market', categoryName: 'Alimentation'),
  TrainingSample(description: 'Pain lait fromage hanout quartier', categoryName: 'Alimentation'),
  TrainingSample(description: 'Commande repas tacos glovo soir', categoryName: 'Alimentation'),
  TrainingSample(description: 'Dejeuner sandwich snack campus', categoryName: 'Alimentation'),
  TrainingSample(description: 'Repas restaurant tajine midi', categoryName: 'Alimentation'),
  TrainingSample(description: 'Petit dejeuner cafe boulangerie', categoryName: 'Alimentation'),
  TrainingSample(description: 'Achat fruits legumes marche', categoryName: 'Alimentation'),
  TrainingSample(description: 'Menu burger pizza entre camarades', categoryName: 'Alimentation'),
  TrainingSample(description: 'Buvette cantine bouteille eau minerale', categoryName: 'Alimentation'),

  // Logement (10)
  TrainingSample(description: 'Paiement loyer mensuel appartement', categoryName: 'Logement'),
  TrainingSample(description: 'Part colocation chambre etudiante', categoryName: 'Logement'),
  TrainingSample(description: 'Frais mensuels syndic residence', categoryName: 'Logement'),
  TrainingSample(description: 'Mensualite cite universitaire chambre', categoryName: 'Logement'),
  TrainingSample(description: 'Intervention plombier fuite evier', categoryName: 'Logement'),
  TrainingSample(description: 'Reparation prise electricien logement', categoryName: 'Logement'),
  TrainingSample(description: 'Achat bureau meuble rangement', categoryName: 'Logement'),
  TrainingSample(description: 'Double cle serrurier porte entree', categoryName: 'Logement'),
  TrainingSample(description: 'Caution studio contrat location', categoryName: 'Logement'),
  TrainingSample(description: 'Peinture decoration chambre internat', categoryName: 'Logement'),

  // Santé (10)
  TrainingSample(description: 'Boite medicaments ordonnance pharmacie', categoryName: 'Santé'),
  TrainingSample(description: 'Consultation medecin generaliste cabinet', categoryName: 'Santé'),
  TrainingSample(description: 'Soins dentaire visite dentiste', categoryName: 'Santé'),
  TrainingSample(description: 'Analyse sanguine bilan laboratoire', categoryName: 'Santé'),
  TrainingSample(description: 'Passage urgences clinique hopital', categoryName: 'Santé'),
  TrainingSample(description: 'Paire lunettes vue optique', categoryName: 'Santé'),
  TrainingSample(description: 'Radio controle radiographie medicale', categoryName: 'Santé'),
  TrainingSample(description: 'Cotisation mutuelle sante amo', categoryName: 'Santé'),
  TrainingSample(description: 'Injection vaccin centre sante', categoryName: 'Santé'),
  TrainingSample(description: 'Sirop vitamine docteur pharmacie', categoryName: 'Santé'),

  // Études (10)
  TrainingSample(description: 'Achat cahier stylo fourniture scolaire', categoryName: 'Études'),
  TrainingSample(description: 'Manuel livre algorithmique programmation', categoryName: 'Études'),
  TrainingSample(description: 'Impression polycopie cours faculte', categoryName: 'Études'),
  TrainingSample(description: 'Photocopie dossier examen universite', categoryName: 'Études'),
  TrainingSample(description: 'Frais inscription semestre ecole', categoryName: 'Études'),
  TrainingSample(description: 'Calculatrice scientifique concours prepas', categoryName: 'Études'),
  TrainingSample(description: 'Formation certification en ligne dart', categoryName: 'Études'),
  TrainingSample(description: 'Cartouche encre feuilles impression', categoryName: 'Études'),
  TrainingSample(description: 'Carnet notes crayon trousse', categoryName: 'Études'),
  TrainingSample(description: 'Frais scolarite bibliotheque campus', categoryName: 'Études'),

  // Shopping (10)
  TrainingSample(description: 'Pantalon chemise vetement zara', categoryName: 'Shopping'),
  TrainingSample(description: 'Paire chaussures basket sport', categoryName: 'Shopping'),
  TrainingSample(description: 'Commande sac dos jumia', categoryName: 'Shopping'),
  TrainingSample(description: 'Veste pull hiver magasin lc waikiki', categoryName: 'Shopping'),
  TrainingSample(description: 'Tenue equipement decathlon', categoryName: 'Shopping'),
  TrainingSample(description: 'Flacon parfum cadeau anniversaire', categoryName: 'Shopping'),
  TrainingSample(description: 'Montre accessoire mode boutique', categoryName: 'Shopping'),
  TrainingSample(description: 'Robe veste coton centre commercial', categoryName: 'Shopping'),
  TrainingSample(description: 'Produit cosmetique maquillage offre', categoryName: 'Shopping'),
  TrainingSample(description: 'Achat chaussures toile ete', categoryName: 'Shopping'),

  // Factures et services (10)
  TrainingSample(description: 'Facture eau electricite lydec', categoryName: 'Factures et services'),
  TrainingSample(description: 'Reglement facture redal amendis', categoryName: 'Factures et services'),
  TrainingSample(description: 'Facture electricite onee compteur', categoryName: 'Factures et services'),
  TrainingSample(description: 'Abonnement internet fibre optique wifi', categoryName: 'Factures et services'),
  TrainingSample(description: 'Recharge telephone forfait inwi', categoryName: 'Factures et services'),
  TrainingSample(description: 'Forfait mobile internet maroc telecom', categoryName: 'Factures et services'),
  TrainingSample(description: 'Recharge carte orange adsl', categoryName: 'Factures et services'),
  TrainingSample(description: 'Bouteille gaz butane cuisine', categoryName: 'Factures et services'),
  TrainingSample(description: 'Frais bancaires tenue compte', categoryName: 'Factures et services'),
  TrainingSample(description: 'Facture mensuelle telephone operateur', categoryName: 'Factures et services'),

  // Loisirs (10)
  TrainingSample(description: 'Place film cinema weekend', categoryName: 'Loisirs'),
  TrainingSample(description: 'Abonnement mensuel salle de sport', categoryName: 'Loisirs'),
  TrainingSample(description: 'Location terrain foot match amis', categoryName: 'Loisirs'),
  TrainingSample(description: 'Jeu video manette playstation', categoryName: 'Loisirs'),
  TrainingSample(description: 'Partie bowling sortie detente', categoryName: 'Loisirs'),
  TrainingSample(description: 'Billet concert musique festival', categoryName: 'Loisirs'),
  TrainingSample(description: 'Week end plage camping hotel', categoryName: 'Loisirs'),
  TrainingSample(description: 'Billet avion voyage vacances', categoryName: 'Loisirs'),
  TrainingSample(description: 'Tournoi football club sportif', categoryName: 'Loisirs'),
  TrainingSample(description: 'Sortie parc soiree loisirs', categoryName: 'Loisirs'),

  // Abonnements (10)
  TrainingSample(description: 'Abonnement mensuel streaming netflix', categoryName: 'Abonnements'),
  TrainingSample(description: 'Compte musique etudiant spotify', categoryName: 'Abonnements'),
  TrainingSample(description: 'Forfait video youtube premium', categoryName: 'Abonnements'),
  TrainingSample(description: 'Musique streaming apple music deezer', categoryName: 'Abonnements'),
  TrainingSample(description: 'Stockage cloud icloud google one', categoryName: 'Abonnements'),
  TrainingSample(description: 'Abonnement logiciel ia chatgpt', categoryName: 'Abonnements'),
  TrainingSample(description: 'Licence design graphique canva', categoryName: 'Abonnements'),
  TrainingSample(description: 'Suite bureautique microsoft 365', categoryName: 'Abonnements'),
  TrainingSample(description: 'Plateforme series disney plus shahid', categoryName: 'Abonnements'),
  TrainingSample(description: 'Renouvellement amazon prime logiciel', categoryName: 'Abonnements'),

  // Soins personnels (10)
  TrainingSample(description: 'Coupe cheveux coiffeur coiffure', categoryName: 'Soins personnels'),
  TrainingSample(description: 'Rasage barbe salon barbier', categoryName: 'Soins personnels'),
  TrainingSample(description: 'Entree seance hammam traditionnel', categoryName: 'Soins personnels'),
  TrainingSample(description: 'Flacon shampoing gel douche savon', categoryName: 'Soins personnels'),
  TrainingSample(description: 'Tube dentifrice brosse a dents', categoryName: 'Soins personnels'),
  TrainingSample(description: 'Creme hydratante deodorant pharmacie', categoryName: 'Soins personnels'),
  TrainingSample(description: 'Lames rasoir mousse rasage', categoryName: 'Soins personnels'),
  TrainingSample(description: 'Soin visage manucure salon de beaute', categoryName: 'Soins personnels'),
  TrainingSample(description: 'Savon corps soin quotidien hygiene', categoryName: 'Soins personnels'),
  TrainingSample(description: 'Shampoing anti pelliculaire coiffure', categoryName: 'Soins personnels'),

  // Famille (10)
  TrainingSample(description: 'Envoi argent aide familiale parents', categoryName: 'Famille'),
  TrainingSample(description: 'Transfert famille mensualite maman', categoryName: 'Famille'),
  TrainingSample(description: 'Cadeau fete papa mere famille', categoryName: 'Famille'),
  TrainingSample(description: 'Soutien financier frere etudes', categoryName: 'Famille'),
  TrainingSample(description: 'Participation courses maison parents', categoryName: 'Famille'),
  TrainingSample(description: 'Aide transport soeur rentree', categoryName: 'Famille'),
  TrainingSample(description: 'Mandat transfert argent famille', categoryName: 'Famille'),
  TrainingSample(description: 'Achat cadeau fete maman', categoryName: 'Famille'),
  TrainingSample(description: 'Contribution charges foyer parents', categoryName: 'Famille'),
  TrainingSample(description: 'Envoi colis depannage frere soeur', categoryName: 'Famille'),
];

/// Jeu d'évaluation strictement disjoint du corpus d'entraînement (44 descriptions).
const List<TrainingSample> evaluationExamples = [
  // Transport (4)
  TrainingSample(description: 'Aller simple tram matin faculte', categoryName: 'Transport'),
  TrainingSample(description: 'Deplacement rapide taxi soiree', categoryName: 'Transport'),
  TrainingSample(description: 'Voyage train rapide rabat casablanca', categoryName: 'Transport'),
  TrainingSample(description: 'Plein essence station autoroute', categoryName: 'Transport'),

  // Alimentation (4)
  TrainingSample(description: 'Courses fruits legumes dimanche', categoryName: 'Alimentation'),
  TrainingSample(description: 'Pizza burger livraison soir', categoryName: 'Alimentation'),
  TrainingSample(description: 'Boulangerie cafe pain matin', categoryName: 'Alimentation'),
  TrainingSample(description: 'Sandwich snack pause midi', categoryName: 'Alimentation'),

  // Logement (4)
  TrainingSample(description: 'Mensualite loyer studio etudiant', categoryName: 'Logement'),
  TrainingSample(description: 'Frais colocation appartement centre', categoryName: 'Logement'),
  TrainingSample(description: 'Visite plombier reparation robinet', categoryName: 'Logement'),
  TrainingSample(description: 'Charge syndic mensuelle immeuble', categoryName: 'Logement'),

  // Santé (4)
  TrainingSample(description: 'Ordonnance medicaments fievre', categoryName: 'Santé'),
  TrainingSample(description: 'Rendez vous dentiste controle', categoryName: 'Santé'),
  TrainingSample(description: 'Prise sang bilan laboratoire', categoryName: 'Santé'),
  TrainingSample(description: 'Achat lunettes opticien optique', categoryName: 'Santé'),

  // Études (4)
  TrainingSample(description: 'Impression polycopie memoire pfe', categoryName: 'Études'),
  TrainingSample(description: 'Cahier carnet stylo rentree', categoryName: 'Études'),
  TrainingSample(description: 'Livre manuel mathematiques appliquees', categoryName: 'Études'),
  TrainingSample(description: 'Frais inscription concours ecole', categoryName: 'Études'),

  // Shopping (4)
  TrainingSample(description: 'Chaussures basket sport promo', categoryName: 'Shopping'),
  TrainingSample(description: 'Chemise pantalon boutique zara', categoryName: 'Shopping'),
  TrainingSample(description: 'Sac ordinateur commande jumia', categoryName: 'Shopping'),
  TrainingSample(description: 'Veste hiver magasin decathlon', categoryName: 'Shopping'),

  // Factures et services (4)
  TrainingSample(description: 'Reglement lydec eau electricite', categoryName: 'Factures et services'),
  TrainingSample(description: 'Wifi fibre optique facture mensuelle', categoryName: 'Factures et services'),
  TrainingSample(description: 'Recharge forfait mobile inwi', categoryName: 'Factures et services'),
  TrainingSample(description: 'Recharge carte internet orange', categoryName: 'Factures et services'),

  // Loisirs (4)
  TrainingSample(description: 'Seance cinema film samedi', categoryName: 'Loisirs'),
  TrainingSample(description: 'Entree salle de sport fitness', categoryName: 'Loisirs'),
  TrainingSample(description: 'Match foot terrain amis', categoryName: 'Loisirs'),
  TrainingSample(description: 'Sortie concert weekend', categoryName: 'Loisirs'),

  // Abonnements (4)
  TrainingSample(description: 'Renouvellement mensuel netflix', categoryName: 'Abonnements'),
  TrainingSample(description: 'Streaming musique etudiant spotify', categoryName: 'Abonnements'),
  TrainingSample(description: 'Stockage cloud google one icloud', categoryName: 'Abonnements'),
  TrainingSample(description: 'Licence logicielle microsoft 365', categoryName: 'Abonnements'),

  // Soins personnels (4)
  TrainingSample(description: 'Coiffeur coupe coiffure homme', categoryName: 'Soins personnels'),
  TrainingSample(description: 'Gel douche shampoing savon', categoryName: 'Soins personnels'),
  TrainingSample(description: 'Dentifrice brosse a dents matin', categoryName: 'Soins personnels'),
  TrainingSample(description: 'Seance hammam barbier quartier', categoryName: 'Soins personnels'),

  // Famille (4)
  TrainingSample(description: 'Aide familiale parents mois', categoryName: 'Famille'),
  TrainingSample(description: 'Transfert argent maman maison', categoryName: 'Famille'),
  TrainingSample(description: 'Cadeau anniversaire papa famille', categoryName: 'Famille'),
  TrainingSample(description: 'Soutien frere soeur rentree', categoryName: 'Famille'),
];