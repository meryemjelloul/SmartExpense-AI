
import 'package:sqflite/sqflite.dart';

import '../models/expense.dart';
import '../database/database_helper.dart';

class ExpenseService {

  // Afficher toutes les dépenses
  Future<List<Expense>> getExpenses() async {
    Database db = await DatabaseHelper.instance.database;

    List<Map<String, Object?>> result = await db.rawQuery('''
      SELECT depenses.*, 
             categories.nom_categorie,
             categories.icone,
             categories.couleur
      FROM depenses
      INNER JOIN categories
      ON depenses.id_categorie = categories.id_categorie
      ORDER BY date_depense DESC
    ''');

    return result.map((e) => Expense.fromMap(e)).toList();
  }

  // Ajouter une dépense
  Future<void> addExpense(Expense expense) async {
    Database db = await DatabaseHelper.instance.database;

    await db.insert('depenses', expense.toMap());

    DatabaseHelper.notifyChange();
  }

  // Modifier une dépense
  Future<void> updateExpense(Expense expense) async {
    Database db = await DatabaseHelper.instance.database;

    await db.update(
      'depenses',
      expense.toMap(),
      where: 'id_depense = ?',
      whereArgs: [expense.idDepense],
    );

    DatabaseHelper.notifyChange();
  }

  // Supprimer une dépense
  Future<void> deleteExpense(int id) async {
    Database db = await DatabaseHelper.instance.database;

    await db.delete(
      'depenses',
      where: 'id_depense = ?',
      whereArgs: [id],
    );

    DatabaseHelper.notifyChange();
  }
}
