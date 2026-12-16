import '../../../database/database_helper.dart';
import '../models/savings_goal_model.dart';
import '../models/savings_contribution_model.dart';
import '../models/savings_challenge_model.dart';
import '../models/savings_challenge_participation_model.dart';

class SavingsRepository {
  // =====================================================
  // OBJECTIFS D'EPARGNE
  // =====================================================

  // Récupérer tous les objectifs avec le montant économisé
  Future<List<SavingsGoal>> getAllGoals({bool activeOnly = false}) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.rawQuery('''
      SELECT
        o.*,
        COALESCE(SUM(c.montant), 0) AS saved_amount
      FROM objectifs_epargne o
      LEFT JOIN contributions_epargne c
        ON o.id_objectif = c.id_objectif
      ${activeOnly ? 'WHERE o.actif = 1' : ''}
      GROUP BY o.id_objectif
      ORDER BY o.date_creation DESC
    ''');

    return result.map((map) => SavingsGoal.fromMap(map)).toList();
  }

  // Récupérer un objectif par son ID
  Future<SavingsGoal?> getGoalById(int id) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.rawQuery(
      '''
      SELECT
        o.*,
        COALESCE(SUM(c.montant), 0) AS saved_amount
      FROM objectifs_epargne o
      LEFT JOIN contributions_epargne c
        ON o.id_objectif = c.id_objectif
      WHERE o.id_objectif = ?
      GROUP BY o.id_objectif
    ''',
      [id],
    );

    if (result.isEmpty) return null;

    return SavingsGoal.fromMap(result.first);
  }

  // Ajouter un objectif
  Future<int> addGoal(SavingsGoal goal) async {
    final db = await DatabaseHelper.instance.database;

    return await db.insert('objectifs_epargne', goal.toMap());
  }

  // Modifier un objectif
  Future<int> updateGoal(SavingsGoal goal) async {
    if (goal.id == null) {
      throw ArgumentError('L\'ID de l\'objectif est obligatoire.');
    }

    final db = await DatabaseHelper.instance.database;

    return await db.update(
      'objectifs_epargne',
      goal.toMap(),
      where: 'id_objectif = ?',
      whereArgs: [goal.id],
    );
  }

  // Supprimer un objectif
  // Ses contributions seront supprimées automatiquement
  // grâce à ON DELETE CASCADE.
  Future<int> deleteGoal(int id) async {
    final db = await DatabaseHelper.instance.database;

    return await db.delete(
      'objectifs_epargne',
      where: 'id_objectif = ?',
      whereArgs: [id],
    );
  }

  // =====================================================
  // CONTRIBUTIONS D'EPARGNE
  // =====================================================

  // Ajouter une somme à un objectif
  Future<int> addContribution(SavingsContribution contribution) async {
    if (contribution.amount <= 0) {
      throw ArgumentError('Le montant doit être supérieur à zéro.');
    }

    final db = await DatabaseHelper.instance.database;

    return await db.insert('contributions_epargne', contribution.toMap());
  }

  // Récupérer les contributions d'un objectif
  Future<List<SavingsContribution>> getContributionsByGoal(int goalId) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.query(
      'contributions_epargne',
      where: 'id_objectif = ?',
      whereArgs: [goalId],
      orderBy: 'date_contribution DESC, id_contribution DESC',
    );

    return result.map((map) => SavingsContribution.fromMap(map)).toList();
  }

  // Modifier une contribution
  Future<int> updateContribution(SavingsContribution contribution) async {
    if (contribution.id == null) {
      throw ArgumentError('L\'ID de la contribution est obligatoire.');
    }

    if (contribution.amount <= 0) {
      throw ArgumentError('Le montant doit être supérieur à zéro.');
    }

    final db = await DatabaseHelper.instance.database;

    return await db.update(
      'contributions_epargne',
      contribution.toMap(),
      where: 'id_contribution = ?',
      whereArgs: [contribution.id],
    );
  }

  // Supprimer une contribution
  Future<int> deleteContribution(int id) async {
    final db = await DatabaseHelper.instance.database;

    return await db.delete(
      'contributions_epargne',
      where: 'id_contribution = ?',
      whereArgs: [id],
    );
  }

  // =====================================================
  // DEFIS D'EPARGNE
  // =====================================================

  // Récupérer les défis disponibles
  Future<List<SavingsChallenge>> getAllChallenges({
    bool activeOnly = true,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.query(
      'defis_epargne',
      where: activeOnly ? 'actif = ?' : null,
      whereArgs: activeOnly ? [1] : null,
      orderBy: 'id_defi ASC',
    );

    return result.map((map) => SavingsChallenge.fromMap(map)).toList();
  }

  // Récupérer un défi par son ID
  Future<SavingsChallenge?> getChallengeById(int id) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.query(
      'defis_epargne',
      where: 'id_defi = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return SavingsChallenge.fromMap(result.first);
  }

  // Ajouter un défi
  Future<int> addChallenge(SavingsChallenge challenge) async {
    final db = await DatabaseHelper.instance.database;

    return await db.insert('defis_epargne', challenge.toMap());
  }

  // Modifier un défi
  Future<int> updateChallenge(SavingsChallenge challenge) async {
    if (challenge.id == null) {
      throw ArgumentError('L\'ID du défi est obligatoire.');
    }

    final db = await DatabaseHelper.instance.database;

    return await db.update(
      'defis_epargne',
      challenge.toMap(),
      where: 'id_defi = ?',
      whereArgs: [challenge.id],
    );
  }

  // Supprimer un défi
  Future<int> deleteChallenge(int id) async {
    final db = await DatabaseHelper.instance.database;

    return await db.delete(
      'defis_epargne',
      where: 'id_defi = ?',
      whereArgs: [id],
    );
  }

  // =====================================================
  // PARTICIPATIONS AUX DEFIS
  // =====================================================

  // Participer à un défi
  Future<int> joinChallenge(int challengeId) async {
    final db = await DatabaseHelper.instance.database;

    final challenge = await getChallengeById(challengeId);

    if (challenge == null || !challenge.active) {
      throw Exception('Ce défi n\'est pas disponible.');
    }

    // Vérifier si une participation est déjà en cours
    final existing = await db.query(
      'participations_defis',
      where: 'id_defi = ? AND statut = ?',
      whereArgs: [challengeId, 'en_cours'],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      throw Exception('Vous participez déjà à ce défi.');
    }

    final startDate = DateTime.now();
    final endDate = startDate.add(Duration(days: challenge.durationDays - 1));

    final participation = SavingsChallengeParticipation(
      challengeId: challengeId,
      startDate: startDate,
      endDate: endDate,
    );

    return await db.insert('participations_defis', participation.toMap());
  }

  // Récupérer toutes les participations
  Future<List<SavingsChallengeParticipation>> getAllParticipations() async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.query(
      'participations_defis',
      orderBy: 'date_debut DESC',
    );

    return result
        .map((map) => SavingsChallengeParticipation.fromMap(map))
        .toList();
  }

  // Récupérer les participations d'un défi
  Future<List<SavingsChallengeParticipation>> getParticipationsByChallenge(
    int challengeId,
  ) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.query(
      'participations_defis',
      where: 'id_defi = ?',
      whereArgs: [challengeId],
      orderBy: 'date_debut DESC',
    );

    return result
        .map((map) => SavingsChallengeParticipation.fromMap(map))
        .toList();
  }

  // Modifier le statut d'une participation
  Future<int> updateParticipationStatus(
    int participationId,
    String status,
  ) async {
    const allowedStatuses = ['en_cours', 'termine', 'abandonne'];

    if (!allowedStatuses.contains(status)) {
      throw ArgumentError('Statut de participation invalide.');
    }

    final db = await DatabaseHelper.instance.database;

    return await db.update(
      'participations_defis',
      {'statut': status},
      where: 'id_participation = ?',
      whereArgs: [participationId],
    );
  }

  // Quitter / supprimer une participation
  Future<int> deleteParticipation(int id) async {
    final db = await DatabaseHelper.instance.database;

    return await db.delete(
      'participations_defis',
      where: 'id_participation = ?',
      whereArgs: [id],
    );
  }
}

