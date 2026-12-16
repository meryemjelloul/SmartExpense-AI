import 'package:flutter/foundation.dart';

import '../../../database/database_helper.dart';
import '../models/expense_model.dart';

class HistoryRepository {
  /// Signal partagÃ© : quand un membre ajoute, modifie ou supprime une dÃ©pense,
  /// il appelle HistoryRepository.notifyChanged() et l'historique se recharge.
  static ValueNotifier<int> get changes => DatabaseHelper.dataVersion;

  static void notifyChanged() => DatabaseHelper.notifyChange();


  static const String _select = '''
    SELECT
      d.id_depense,
      d.description,
      d.montant,
      d.date_depense,
      d.id_categorie,
      d.categorie_modifiee,
      c.nom_categorie,
      c.icone,
      c.couleur
    FROM depenses d
    INNER JOIN categories c
      ON d.id_categorie = c.id_categorie
  ''';

  String _day(DateTime date) => date.toIso8601String().substring(0, 10);

  /// Recherche + filtres combinÃ©s (catÃ©gorie, pÃ©riode) + tri par date.
  Future<List<Expense>> getExpenses({
    String query = '',
    DateTime? startDate,
    DateTime? endDate,
    int? categoryId,
    bool ascending = false,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final conditions = <String>[];
    final arguments = <Object>[];

    if (query.trim().isNotEmpty) {
      conditions.add('d.description LIKE ?');
      arguments.add('%${query.trim()}%');
    }
    if (startDate != null) {
      conditions.add('d.date_depense >= ?');
      arguments.add(_day(startDate));
    }
    if (endDate != null) {
      conditions.add('d.date_depense <= ?');
      arguments.add(_day(endDate));
    }
    if (categoryId != null) {
      conditions.add('d.id_categorie = ?');
      arguments.add(categoryId);
    }

    final where =
    conditions.isEmpty ? '' : 'WHERE ${conditions.join(' AND ')}';
    final order = ascending ? 'ASC' : 'DESC';

    final result = await db.rawQuery(
      '$_select $where ORDER BY d.date_depense $order, d.id_depense $order',
      arguments,
    );
    return result.map((map) => Expense.fromMap(map)).toList();
  }

  // MÃ©thodes existantes conservÃ©es pour ne rien casser.
  Future<List<Expense>> getAllExpenses() => getExpenses();

  Future<List<Expense>> searchExpenses(String query) =>
      getExpenses(query: query);

  Future<List<Expense>> filterExpenses({
    DateTime? startDate,
    DateTime? endDate,
    int? categoryId,
    bool ascending = false,
  }) =>
      getExpenses(
        startDate: startDate,
        endDate: endDate,
        categoryId: categoryId,
        ascending: ascending,
      );

  Future<List<Map<String, dynamic>>> getCategories() async {
    final db = await DatabaseHelper.instance.database;
    return db.query(
      'categories',
      columns: ['id_categorie', 'nom_categorie', 'icone', 'couleur'],
      where: 'active = ?',
      whereArgs: [1],
      orderBy: 'nom_categorie ASC',
    );
  }

  // 5. Calculer les dÃ©penses totales par catÃ©gorie
  Future<List<Map<String, dynamic>>> getExpensesByCategory({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final conditions = <String>[];
    final arguments = <Object>[];

    if (startDate != null) {
      conditions.add('d.date_depense >= ?');
      arguments.add(startDate.toIso8601String().substring(0, 10));
    }

    if (endDate != null) {
      conditions.add('d.date_depense <= ?');
      arguments.add(endDate.toIso8601String().substring(0, 10));
    }

    final whereClause = conditions.isEmpty
        ? ''
        : 'WHERE ${conditions.join(' AND ')}';

    return await db.rawQuery('''
      SELECT
        c.id_categorie,
        c.nom_categorie,
        c.icone,
        c.couleur,
        SUM(d.montant) AS total,
        COUNT(d.id_depense) AS nombre_depenses
      FROM depenses d
      INNER JOIN categories c
        ON d.id_categorie = c.id_categorie
      $whereClause
      GROUP BY c.id_categorie, c.nom_categorie, c.icone, c.couleur
      ORDER BY total DESC
    ''', arguments);
  }

  // 6. Calculer le total d'une pÃ©riode
  Future<double> getPeriodTotal({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final result = await db.rawQuery('''
      SELECT COALESCE(SUM(montant), 0) AS total
      FROM depenses
      WHERE date_depense >= ?
      AND date_depense <= ?
    ''', [
      startDate.toIso8601String().substring(0, 10),
      endDate.toIso8601String().substring(0, 10),
    ]);

    return (result.first['total'] as num).toDouble();
  }

  // 7. Comparer deux pÃ©riodes
  Future<Map<String, double>> comparePeriods({
    required DateTime firstStart,
    required DateTime firstEnd,
    required DateTime secondStart,
    required DateTime secondEnd,
  }) async {
    final firstTotal = await getPeriodTotal(
      startDate: firstStart,
      endDate: firstEnd,
    );

    final secondTotal = await getPeriodTotal(
      startDate: secondStart,
      endDate: secondEnd,
    );

    final difference = secondTotal - firstTotal;

    final percentage = firstTotal == 0
        ? 0.0
        : (difference / firstTotal) * 100;

    return {
      'firstTotal': firstTotal,
      'secondTotal': secondTotal,
      'difference': difference,
      'percentage': percentage,
    };
  }

}

