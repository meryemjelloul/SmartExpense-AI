import 'package:flutter/material.dart';

/// La colonne `icone` de la table categories contient un NOM (texte).
/// Cette fonction le transforme en vraie icône Flutter.
IconData iconFromName(String? name) {
  switch (name) {
    case 'directions_bus':
    case 'directions_bus_rounded':
      return Icons.directions_bus_rounded;
    case 'restaurant':
    case 'restaurant_rounded':
      return Icons.restaurant_rounded;
    case 'school':
    case 'school_rounded':
      return Icons.school_rounded;
    case 'home':
    case 'home_rounded':
      return Icons.home_rounded;
    case 'medical_services':
    case 'medical_services_rounded':
      return Icons.medical_services_rounded;
    case 'sports_esports':
    case 'sports_esports_rounded':
      return Icons.sports_esports_rounded;
    case 'shopping_bag':
      return Icons.shopping_bag_rounded;
    case 'receipt_long':
      return Icons.receipt_long_rounded;
    case 'flight':
      return Icons.flight_rounded;
    case 'subscriptions':
      return Icons.subscriptions_rounded;
    case 'spa':
      return Icons.spa_rounded;
    case 'family_restroom':
      return Icons.family_restroom_rounded;  
    default:
      return Icons.category_rounded;
  }
}
