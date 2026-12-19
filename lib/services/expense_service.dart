import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../models/expense.dart';

class ExpenseService {
  // Afficher toutes les dépenses.
  Future<List<Expense>> getExpenses() async {
    final Database db = await DatabaseHelper.instance.database;

    final List<Map<String, Object?>> result = await db.rawQuery('''
      SELECT depenses.*,
             categories.nom_categorie,
             categories.icone,
             categories.couleur
      FROM depenses
      INNER JOIN categories
      ON depenses.id_categorie = categories.id_categorie
      ORDER BY date_depense DESC, id_depense DESC
    ''');

    return result.map((e) => Expense.fromMap(e)).toList();
  }

  // Ajouter une dépense et notifier les écrans abonnés.
  Future<int> addExpense(Expense expense) async {
    final db = await DatabaseHelper.instance.database;

    final insertedId = await db.insert('depenses', expense.toMap());
    DatabaseHelper.notifyChange();
    return insertedId;
  }

  // Modifier une dépense.
  Future<void> updateExpense(Expense expense) async {
    final Database db = await DatabaseHelper.instance.database;

    await db.update(
      'depenses',
      expense.toMap(),
      where: 'id_depense = ?',
      whereArgs: [expense.idDepense],
    );

    DatabaseHelper.notifyChange();
  }

  // Supprimer une dépense.
  Future<void> deleteExpense(int id) async {
    final Database db = await DatabaseHelper.instance.database;

    await db.delete('depenses', where: 'id_depense = ?', whereArgs: [id]);

    DatabaseHelper.notifyChange();
  }

  // Exporter toutes les dépenses au format CSV (RFC 4180).
  Future<String> exportExpensesToCsv() async {
    final expenses = await getExpenses();
    final buffer = StringBuffer()
      ..writeln(
        'id_depense,date_depense,description,montant,categorie,categorie_modifiee',
      );

    for (final e in expenses) {
      buffer.writeln(
        [
          e.idDepense?.toString() ?? '',
          _csvCell(e.dateDepense),
          _csvCell(e.description),
          e.montant.toStringAsFixed(2),
          _csvCell(e.nomCategorie ?? 'Autres'),
          e.categorieModifiee ? '1' : '0',
        ].join(','),
      );
    }

    return buffer.toString();
  }

  String _csvCell(String value) {
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }
}