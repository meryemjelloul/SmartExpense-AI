
import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../models/planned_expense.dart';

class PlannedExpenseService {
  final DatabaseHelper _databaseHelper = DatabaseHelper.instance;

  // 1. Ajouter une dépense planifiée.
  Future<int> ajouter(PlannedExpense expense) async {
    final db = await _databaseHelper.database;

    if (expense.statut != 'a_payer') {
      throw ArgumentError(
        'Une nouvelle dépense planifiée doit avoir le statut a_payer.',
      );
    }

    final id = await db.insert(
      'depenses_planifiees',
      {
        'description': expense.description.trim(),
        'montant': expense.montant,
        'date_prevue': expense.datePrevue,
        'date_notification': expense.dateNotification,
        'statut': 'a_payer',
        'id_categorie': expense.idCategorie,
      },
    );

    DatabaseHelper.notifyChange();

    return id;
  }

  // 2. Récupérer toutes les dépenses planifiées.
  Future<List<PlannedExpense>> getAll() async {
    final db = await _databaseHelper.database;

    final result = await db.query(
      'depenses_planifiees',
      orderBy: 'date_prevue ASC',
    );

    return result.map((map) => PlannedExpense.fromMap(map)).toList();
  }

  // 3. Récupérer uniquement les dépenses à payer.
  Future<List<PlannedExpense>> getPending() async {
    final db = await _databaseHelper.database;

    final result = await db.query(
      'depenses_planifiees',
      where: 'statut = ?',
      whereArgs: ['a_payer'],
      orderBy: 'date_prevue ASC',
    );

    return result.map((map) => PlannedExpense.fromMap(map)).toList();
  }

  // 4. Récupérer les dépenses déjà payées.
  Future<List<PlannedExpense>> getPaid() async {
    final db = await _databaseHelper.database;

    final result = await db.query(
      'depenses_planifiees',
      where: 'statut = ?',
      whereArgs: ['payee'],
      orderBy: 'date_prevue DESC',
    );

    return result.map((map) => PlannedExpense.fromMap(map)).toList();
  }

  // 5. Modifier une dépense planifiée.
  Future<int> modifier(PlannedExpense expense) async {
    if (expense.idPlanification == null) {
      throw ArgumentError('Identifiant de planification manquant.');
    }

    if (expense.statut != 'a_payer') {
      throw StateError(
        'Seules les dépenses non payées peuvent être modifiées.',
      );
    }

    final db = await _databaseHelper.database;

    final count = await db.update(
      'depenses_planifiees',
      {
        'description': expense.description.trim(),
        'montant': expense.montant,
        'date_prevue': expense.datePrevue,
        'date_notification': expense.dateNotification,
        'id_categorie': expense.idCategorie,
      },
      where: 'id_planification = ? AND statut = ?',
      whereArgs: [expense.idPlanification, 'a_payer'],
    );

    if (count > 0) {
      DatabaseHelper.notifyChange();
    }

    return count;
  }

  // 6. Supprimer une dépense planifiée non payée.
  Future<int> supprimer(int id) async {
    final db = await _databaseHelper.database;

    final count = await db.delete(
      'depenses_planifiees',
      where: 'id_planification = ? AND statut = ?',
      whereArgs: [id, 'a_payer'],
    );

    if (count > 0) {
      DatabaseHelper.notifyChange();
    }

    return count;
  }

  // 7. Confirmer le paiement.
  // La dépense est ajoutée à la table depenses
  // et son statut devient payee dans la même transaction.
  Future<void> confirmerPaiement(int id) async {
    final db = await _databaseHelper.database;

    await db.transaction((txn) async {
      // Vérifier que la planification existe et n'est pas déjà payée.
      final results = await txn.query(
        'depenses_planifiees',
        where: 'id_planification = ? AND statut = ?',
        whereArgs: [id, 'a_payer'],
        limit: 1,
      );

      if (results.isEmpty) {
        throw StateError(
          'Cette dépense est introuvable ou déjà payée.',
        );
      }

      final plannedExpense = PlannedExpense.fromMap(results.first);

      // Insérer dans la table des dépenses réelles.
      await txn.insert(
        'depenses',
        {
          'description': plannedExpense.description,
          'montant': plannedExpense.montant,
          'date_depense': DateTime.now().toIso8601String().substring(0, 10),
          'id_categorie': plannedExpense.idCategorie,
          'categorie_modifiee': 0,
        },
      );

      // Marquer la planification comme payée.
      await txn.update(
        'depenses_planifiees',
        {'statut': 'payee'},
        where: 'id_planification = ? AND statut = ?',
        whereArgs: [id, 'a_payer'],
      );
    });

    DatabaseHelper.notifyChange();
  }

  // 8. Calculer le montant total restant à payer.
  Future<double> getTotalPending() async {
    final db = await _databaseHelper.database;

    final result = await db.rawQuery('''
      SELECT COALESCE(SUM(montant), 0) AS total
      FROM depenses_planifiees
      WHERE statut = 'a_payer'
    ''');

    return (result.first['total'] as num).toDouble();
  }
}
