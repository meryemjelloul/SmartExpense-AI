
import '../../../database/database_helper.dart';
import '../models/expense_model.dart';
import 'history_repository.dart';

class ExpenseRepository {
  // Formater la date au format SQLite : YYYY-MM-DD
  String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  // Ajouter une dÃ©pense
  Future<int> addExpense(Expense expense) async {
    final db = await DatabaseHelper.instance.database;
    final id = await db.insert(
      'depenses',
      {
        'description': expense.description,
        'montant': expense.amount,
        'date_depense': _formatDate(expense.date),
        'id_categorie': expense.categoryId,
        'categorie_modifiee': expense.categoryModified ? 1 : 0,
      },
    );

    // Actualiser l'historique et les statistiques
    HistoryRepository.changes.value++;

    return id;
  }

  // Modifier une dÃ©pense
  Future<int> updateExpense(Expense expense) async {
    if (expense.id == null) {
      throw ArgumentError('Impossible de modifier une dÃ©pense sans identifiant.');
    }

    final db = await DatabaseHelper.instance.database;
    final count = await db.update(
      'depenses',
      {
        'description': expense.description,
        'montant': expense.amount,
        'date_depense': _formatDate(expense.date),
        'id_categorie': expense.categoryId,
        'categorie_modifiee': expense.categoryModified ? 1 : 0,
      },
      where: 'id_depense = ?',
      whereArgs: [expense.id],
    );

    if (count > 0) {
      HistoryRepository.changes.value++;
    }

    return count;
  }

  // Supprimer une dÃ©pense
  Future<int> deleteExpense(int id) async {
    final db = await DatabaseHelper.instance.database;

    final count = await db.delete(
      'depenses',
      where: 'id_depense = ?',
      whereArgs: [id],
    );

    if (count > 0) {
      HistoryRepository.changes.value++;
    }

    return count;
  }
}

