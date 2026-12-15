import 'package:flutter/material.dart';
import '../models/expense.dart';
import '../utils/app_colors.dart';

/// ÉCRAN PROVISOIRE - bouton « + » (ajouter / modifier une dépense).
/// Membre 1 : remplace le contenu de ce fichier. Garde :
///  - le nom de la classe AddExpenseScreen
///  - le paramètre optionnel `expense` (null = ajout, non null = modification)
///  - à la fin : DatabaseHelper.notifyChange();  puis  Navigator.pop(context, true);
class AddExpenseScreen extends StatelessWidget {
  final Expense? expense;

  const AddExpenseScreen({super.key, this.expense});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        title: Text(expense == null ? 'Ajouter une dépense' : 'Modifier la dépense'),
      ),
      body: Center(
        child: FilledButton(
          // Test du retour : renvoie true comme le vrai formulaire le fera.
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Retour (écran provisoire du Membre 1)'),
        ),
      ),
    );
  }
}