import 'package:flutter/material.dart';

/// La colonne `icone` de la table categories contient un NOM (texte).
/// Cette fonction le transforme en vraie icône Flutter.
IconData iconFromName(String? name) {
  switch (name) {
    case 'directions_bus':
      return Icons.directions_bus;
    case 'restaurant':
      return Icons.restaurant;
    case 'school':
      return Icons.school;
    case 'home':
      return Icons.home;
    case 'medical_services':
      return Icons.medical_services;
    case 'sports_esports':
      return Icons.sports_esports;
    default:
      return Icons.category;
  }
}