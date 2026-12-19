<!-- # smart_expense_ai

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference. -->

# SmartExpense AI

Application mobile **Flutter** intelligente de gestion des dépenses personnelles destinée aux étudiants (**ENIAD Berkane — Filière Informatique et Intelligence Artificielle**).

L'application fonctionne **100 % localement, hors ligne et gratuitement**, sans API payante ni dépendance cloud.

---

## Objectifs

- Permettre aux étudiants d'enregistrer, rechercher, filtrer et analyser leurs dépenses quotidiennes.
- Automatiser la catégorisation des dépenses grâce à un moteur hybride **règles locales + Machine Learning (Multinomial Naive Bayes)** et un apprentissage continu à partir des corrections de l'utilisateur.
- Fournir des analyses financières locales exploitables : suivi budgétaire, détection d'anomalies, recommandations personnalisées et prévision de fin de mois.

---

## Fonctionnalités principales

- **Gestion complète des dépenses** : ajout, modification, suppression avec confirmation, validation stricte des montants (> 0, virgules décimales acceptées) et des dates (pas de date future), export CSV RFC 4180.
- **Recherche et filtres avancés** : recherche textuelle, filtres par catégorie, par mois ou par plage de dates personnalisée, tri chronologique/montant, affichage et réinitialisation des filtres actifs.
- **Classification automatique hybride** :
  1. Catégorie choisie manuellement.
  2. Corrections apprises par l'utilisateur (`exemples_classification` et règles `apprentissage`).
  3. Règles personnalisées (`utilisateur`).
  4. Règles par défaut françaises et marocaines (`defaut`, 12 catégories).
  5. Modèle local **Multinomial Naive Bayes** en Dart (`useMl = true`).
  6. Repli explicite vers *Catégorie à confirmer* / *Autres* en cas d'incertitude ou de conflit.
- **Apprentissage à partir des corrections** : proposition post-enregistrement d'un mot-clé issu de la description, stockage dans `exemples_classification`, création d'une règle d'apprentissage sans doublons et réentraînement immédiat du modèle Naive Bayes.
- **Gestion des budgets et alertes** : budget mensuel persistant, reste estimé, suivi hebdomadaire, alerte visuelle à 80 %, alerte de dépassement et réinitialisation avec confirmation.
- **Statistiques visuelles (`fl_chart`)** : total, moyenne, maximum, catégorie dominante, comparaison mensuelle, graphique circulaire, évolution sur 6 mois et dépenses journalières.
- **Intelligence locale hors ligne** : détection d'anomalies (score Z), recommandations chiffrées et prévision de fin de mois avec fourchette d'incertitude.
- **Thèmes & Accessibilité** : Material 3 avec support des thèmes **Clair**, **Sombre** et **Système**.

---

## Technologies utilisées

- **Flutter / Dart** (`sdk: ^3.13.2`, Material 3)
- **SQLite** (`sqflite: ^2.4.2`, `sqflite_common_ffi: ^2.4.8` pour les tests PC)
- **Graphiques** (`fl_chart: ^0.71.0`)
- **Préférences locales** (`shared_preferences: ^2.5.3`)
- **Machine Learning & NLP embarqués** : implémentation pure Dart (sans dépendance externe)

---

## Installation et exécution

### Prérequis
- Flutter SDK installé (compatible Dart `^3.13.2`).
- Émulateur Android / iOS ou appareil physique connecté.

### Commandes
```powershell
git clone <url-du-depot>
cd SmartExpense-AI
flutter pub get
flutter run