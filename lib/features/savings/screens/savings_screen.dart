
import 'package:flutter/material.dart';
import '../widgets/add_savings_dialog.dart';
import '../../../utils/app_colors.dart';
import '../models/savings_goal_model.dart';
import '../models/savings_challenge_model.dart';
import '../models/savings_challenge_participation_model.dart';
import '../repositories/savings_repository.dart';
import '../models/savings_contribution_model.dart';
import '../widgets/add_contribution_dialog.dart';
import '../widgets/contribution_history_dialog.dart';

class SavingsScreen extends StatefulWidget {
  final VoidCallback? onBack;

  const SavingsScreen({
    super.key,
    this.onBack,
  });

  @override
  State<SavingsScreen> createState() => _SavingsScreenState();
}

class _SavingsScreenState extends State<SavingsScreen> {
  final SavingsRepository _repository = SavingsRepository();
  int _selectedSection = 0;
  int _selectedChallengeSection = 0;
  late Future<_SavingsData> _dataFuture;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() {
    _dataFuture = _fetchData();
  }

  Future<_SavingsData> _fetchData() async {
    final results = await Future.wait([
      _repository.getAllGoals(activeOnly: true),
      _repository.getAllChallenges(),
      _repository.getAllParticipations(),
    ]);

    return _SavingsData(
      goals: results[0] as List<SavingsGoal>,
      challenges: results[1] as List<SavingsChallenge>,
      participations: results[2] as List<SavingsChallengeParticipation>,
    );
  }

  Future<void> _refresh() async {
    setState(_loadData);
    await _dataFuture;
  }

  double _getTotalSaved(List<SavingsGoal> goals) {
    return goals.fold(0, (total, goal) => total + goal.savedAmount);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }


  Future<void> _showAddGoalDialog() async {
    final goal = await showDialog<SavingsGoal>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => const AddSavingsDialog(),
    );

    if (!mounted || goal == null) return;

    try {
      await _repository.addGoal(goal);

      if (!mounted) return;

      setState(() {
        _dataFuture = _fetchData();
      });

      _showMessage('Objectif ajouté avec succès.');
    } catch (e) {
      if (!mounted) return;

      _showMessage('Erreur lors de l’ajout de l’objectif : $e');
    }
  }

  Future<void> _showEditGoalDialog(SavingsGoal goal) async {
    final updatedGoal = await showDialog<SavingsGoal>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AddSavingsDialog(
        initialGoal: goal,
      ),
    );

    if (!mounted || updatedGoal == null) return;

    try {
      await _repository.updateGoal(updatedGoal);

      if (!mounted) return;

      await _refresh();

      if (!mounted) return;

      _showMessage('Objectif modifié avec succès.');
    } catch (e) {
      if (!mounted) return;

      _showMessage('Erreur lors de la modification : $e');
    }
  }

  Future<void> _confirmDeleteGoal(SavingsGoal goal) async {
    if (goal.id == null) {
      _showMessage('Impossible d’identifier cet objectif.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFFFFFFFF),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: const Text(
          'Supprimer cet objectif ?',
          style: TextStyle(
            color: AppColors.navy,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Voulez-vous vraiment supprimer "${goal.name}" ?\n\n'
              'Toutes les contributions associées à cet objectif '
              'seront également supprimées. Cette action est irréversible.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Supprimer'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) return;

    try {
      await _repository.deleteGoal(goal.id!);

      if (!mounted) return;

      await _refresh();

      if (!mounted) return;

      _showMessage('Objectif supprimé avec succès.');
    } catch (e) {
      if (!mounted) return;

      _showMessage('Erreur lors de la suppression : $e');
    }
  }


  Future<void> _showAddContributionDialog(SavingsGoal goal) async {
    if (goal.id == null) {
      _showMessage('Impossible d’identifier cet objectif.');
      return;
    }

    final contribution = await showDialog<SavingsContribution>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AddContributionDialog(
        goalId: goal.id!,
        goalName: goal.name,
      ),
    );

    if (!mounted || contribution == null) return;

    try {
      await _repository.addContribution(contribution);

      if (!mounted) return;

      setState(() {
        _dataFuture = _fetchData();
      });

      _showMessage('Contribution ajoutée avec succès.');
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Erreur lors de l’ajout de la contribution : $e',
      );
    }
  }
  Future<void> _showContributionHistory(SavingsGoal goal) async {
    if (goal.id == null) {
      _showMessage('Impossible d’identifier cet objectif.');
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => ContributionHistoryDialog(
        goalId: goal.id!,
        goalName: goal.name,
      ),
    );

    if (!mounted) return;

    _refresh();

    if (!mounted) return;

    // Actualiser les objectifs après la fermeture de l'historique.
    setState(() {
      _dataFuture = _fetchData();
    });
  }

  InputDecoration _goalInputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: AppColors.emerald, size: 20),
      filled: true,
      fillColor: AppColors.white,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 14,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: AppColors.emerald,
          width: 1.5,
        ),
      ),
    );
  }

  Future<void> _joinChallenge(int challengeId) async {
    try {
      await _repository.joinChallenge(challengeId);

      if (!mounted) return;

      setState(_loadData);
      _showMessage('Vous participez maintenant à ce défi !');
    } catch (e) {
      if (!mounted) return;

      _showMessage(e.toString().replaceFirst('Exception: ', ''));
    }
  }
  Future<void> _confirmLeaveChallenge(
      SavingsChallengeParticipation participation,
      String challengeTitle,
      ) async {
    if (participation.id == null) {
      _showMessage('Impossible d’identifier cette participation.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: const Text(
          'Abandonner ce défi ?',
          style: TextStyle(
            color: AppColors.navy,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Voulez-vous vraiment abandonner le défi "$challengeTitle" ?\n\n'
              'Votre participation sera conservée dans votre historique.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            child: const Text('Abandonner'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) return;

    try {
      await _repository.updateParticipationStatus(
        participation.id!,
        'abandonne',
      );

      if (!mounted) return;

      await _refresh();

      if (!mounted) return;

      _showMessage('Vous avez abandonné ce défi.');
    } catch (e) {
      if (!mounted) return;

      _showMessage('Erreur lors de l’abandon du défi : $e');
    }
  }
  String _formatAmount(double amount) {
    return '${amount.toStringAsFixed(2)} MAD';
  }
  Widget _buildSectionSelector(
      int goalsCount,
      int challengesCount,
      double averageProgress,
      ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        children: [
          Expanded(
            child: _sectionButton(
              index: 0,
              title: 'Mes objectifs',
              count: goalsCount,
              icon: Icons.savings_outlined,
              percentage: '${(averageProgress * 100).round()}%',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _sectionButton(
              index: 1,
              title: 'Défis d’épargne',
              count: challengesCount,
              icon: Icons.emoji_events_outlined,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChallengeSubsectionSelector(
      int challengesCount,
      int historyCount,
      ) {
    return Padding(
      padding: const EdgeInsets.only(top: 0, bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: _challengeSubsectionButton(
              index: 0,
              title: 'Défis',
              count: challengesCount,
              icon: Icons.emoji_events_outlined,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _challengeSubsectionButton(
              index: 1,
              title: 'Historique',
              count: historyCount,
              icon: Icons.history_rounded,
            ),
          ),
        ],
      ),
    );
  }

  Widget _challengeSubsectionButton({
    required int index,
    required String title,
    required int count,
    required IconData icon,
  }) {
    final selected = _selectedChallengeSection == index;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        setState(() {
          _selectedChallengeSection = index;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 13,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.navy : AppColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.navy : AppColors.border,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: selected ? AppColors.white : AppColors.textSecondary,
              size: 21,
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: TextStyle(
                color: selected ? AppColors.white : AppColors.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '$count élément${count > 1 ? 's' : ''}',
              style: TextStyle(
                color: selected
                    ? AppColors.white.withValues(alpha: 0.8)
                    : AppColors.textSecondary,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }


  Widget _sectionButton({
    required int index,
    required String title,
    required int count,
    required IconData icon,
    String? percentage,
  }) {
    final selected = _selectedSection == index;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        setState(() {
          _selectedSection = index;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 13,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.navy : AppColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.navy : AppColors.border,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: selected ? AppColors.white : AppColors.textSecondary,
              size: 21,
            ),
            const SizedBox(height: 6),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected ? AppColors.white : AppColors.textPrimary,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '$count disponible${count > 1 ? 's' : ''}',
              style: TextStyle(
                color: selected
                    ? AppColors.white.withValues(alpha: 0.8)
                    : AppColors.textSecondary,
                fontSize: 10,
              ),
            ),

          ],
        ),
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.headerEnd,
      body: FutureBuilder<_SavingsData>(
        future: _dataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                color: AppColors.emerald,
              ),
            );
          }

          if (snapshot.hasError) {
            return _buildError(snapshot.error.toString());
          }

          final data = snapshot.data!;
          final averageProgress = data.goals.isEmpty
              ? 0.0
              : data.goals.fold<double>(
            0,
                (total, goal) => total + goal.progress,
          ) / data.goals.length;

          return Column(
            children: [
              _buildHeader(
                _getTotalSaved(data.goals),
                data.goals.length,
              ),

              Expanded(
                child: Container(
                  decoration: const BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildSectionSelector(
                        data.goals.length,
                        data.challenges.length,
                        averageProgress,
                      ),

                      Expanded(
                        child: RefreshIndicator(
                          color: AppColors.emerald,
                          onRefresh: _refresh,
                          child: CustomScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            slivers: [
                              if (_selectedSection == 0)
                                SliverToBoxAdapter(
                                  child: _buildGoalsSection(data.goals),
                                )
                              else
                                SliverToBoxAdapter(
                                  child: _buildChallengesSection(
                                    data.challenges,
                                    data.participations,
                                  ),
                                ),

                              const SliverToBoxAdapter(
                                child: SizedBox(height: 30),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // =====================================================
  // HEADER - MÊME STYLE QUE HISTORY
  // =====================================================

  Widget _buildHeader(double totalSaved, int goalsCount) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.navy,
            AppColors.headerEnd,
          ],
        ),
      ),
      child: Stack(
        children: [
          // Halo turquoise décoratif
          Positioned(
            right: -60,
            top: -40,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.emerald.withValues(alpha: 0.35),
                    AppColors.emerald.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),

          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Titre et actualisation
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Retour à l’accueil',
                        onPressed: widget.onBack,
                        icon: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: AppColors.white,
                          size: 21,
                        ),
                      ),
                      const Icon(
                        Icons.savings_outlined,
                        color: AppColors.white,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Mon épargne',
                          style: TextStyle(
                            color: AppColors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Actualiser',
                        onPressed: _refresh,
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: AppColors.white,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Carte récapitulative
                  _buildSavingsSummary(totalSaved, goalsCount),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSavingsSummary(double totalSaved, int goalsCount) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.white.withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                color: AppColors.emerald,
                size: 19,
              ),
              SizedBox(width: 8),
              Text(
                'TOTAL ÉCONOMISÉ',
                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Text(
            _formatAmount(totalSaved),
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 25,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              const Icon(
                Icons.flag_outlined,
                color: AppColors.emerald,
                size: 16,
              ),
              const SizedBox(width: 7),
              Text(
                '$goalsCount objectif${goalsCount > 1 ? 's' : ''} actif${goalsCount > 1 ? 's' : ''}',
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =====================================================
  // OBJECTIFS
  // =====================================================

  Widget _buildGoalsSection(List<SavingsGoal> goals) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Mes objectifs',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _showAddGoalDialog,
                icon: const Icon(Icons.add, size: 19),
                label: const Text('Ajouter'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.emerald,
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 5),

          if (goals.isEmpty)
            _buildEmptyState(
              icon: Icons.savings_outlined,
              title: 'Aucun objectif pour le moment',
              description:
              'Créez votre premier objectif et commencez à économiser.',
            )
          else
            ...goals.map(_buildGoalCard),
        ],
      ),
    );
  }


  Widget _buildGoalCard(SavingsGoal goal) {
    final percentage = (goal.progress * 100).round();

    // Déterminer le statut de l'objectif.
    final now = DateTime.now();
    final deadline = goal.deadline;

    final bool isExpired = !goal.isCompleted &&
        deadline != null &&
        DateTime(deadline.year, deadline.month, deadline.day)
            .isBefore(DateTime(now.year, now.month, now.day));

    final String status;
    final Color statusColor;
    final Color statusBackground;
    final IconData statusIcon;

    if (goal.isCompleted) {
      status = 'Objectif atteint';
      statusColor = AppColors.emerald;
      statusBackground = AppColors.emerald.withValues(alpha: 0.10);
      statusIcon = Icons.check_circle_outline;
    } else if (isExpired) {
      status = 'Délai dépassé';
      statusColor = Colors.red;
      statusBackground = Colors.red.withValues(alpha: 0.08);
      statusIcon = Icons.warning_amber_rounded;
    } else {
      status = 'En cours';
      statusColor = AppColors.navy;
      statusBackground = AppColors.navy.withValues(alpha: 0.07);
      statusIcon = Icons.timelapse;
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 13),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.035),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 14,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  deadline == null
                      ? 'Sans date limite'
                      : 'Échéance : ${_formatDate(deadline)}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ),
              PopupMenuButton<String>(
                color: Colors.white,
                surfaceTintColor: Colors.transparent,
                elevation: 8,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.border),
                ),
                icon: const Icon(
                  Icons.more_vert,
                  color: AppColors.textSecondary,
                ),
                tooltip: 'Options de l’objectif',
                onSelected: (value) {
                  if (value == 'edit') {
                    _showEditGoalDialog(goal);
                  } else if (value == 'delete') {
                    _confirmDeleteGoal(goal);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem<String>(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 19),
                        SizedBox(width: 10),
                        Text('Modifier'),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                          size: 19,
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          'Supprimer',
                          style: TextStyle(color: Colors.red),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Badge du statut
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: statusBackground,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(statusIcon, size: 14, color: statusColor),
                const SizedBox(width: 5),
                Text(
                  status,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Progression',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '$percentage%',
                style: const TextStyle(
                  color: AppColors.emerald,
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: goal.progress,
              minHeight: 9,
              backgroundColor: AppColors.border,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.emerald,
              ),
            ),
          ),

          const SizedBox(height: 13),

          _amountRow(
            'Économisé',
            _formatAmount(goal.savedAmount),
            bold: true,
          ),

          const SizedBox(height: 5),

          _amountRow(
            'Objectif',
            _formatAmount(goal.targetAmount),
          ),

          const SizedBox(height: 15),

          const Divider(color: AppColors.border, height: 1),

          const SizedBox(height: 13),

          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: () => _showAddContributionDialog(goal),
                  icon: const Icon(
                    Icons.add_circle_outline,
                    size: 17,
                  ),
                  label: const Text('Ajouter une somme'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.emerald,
                    padding: EdgeInsets.zero,
                    textStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: TextButton.icon(
                  onPressed: () => _showContributionHistory(goal),
                  icon: const Icon(
                    Icons.history,
                    size: 17,
                  ),
                  label: const Text('Voir l’historique'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.navy,
                    padding: EdgeInsets.zero,
                    textStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }


  Widget _amountRow(String label, String amount, {bool bold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
          ),
        ),
        Text(
          amount,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 12,
            fontWeight: bold ? FontWeight.bold : FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // =====================================================
  // DÉFIS
  // =====================================================


  Widget _buildChallengesSection(
      List<SavingsChallenge> challenges,
      List<SavingsChallengeParticipation> participations,
      ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Les deux boutons restent toujours visibles
          _buildChallengeSubsectionSelector(
            challenges.length,
            participations.length,
          ),

          const SizedBox(height: 12),

          // CONTENU DU BOUTON DÉFIS
          if (_selectedChallengeSection == 0) ...[
            const Row(
              children: [
                Icon(
                  Icons.emoji_events_outlined,
                  color: AppColors.warning,
                  size: 22,
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (challenges.isEmpty)
              _buildEmptyState(
                icon: Icons.emoji_events_outlined,
                title: 'Aucun défi disponible',
                description: 'De nouveaux défis seront bientôt proposés.',
              )
            else
              ...challenges.map((challenge) {
                final activeParticipation = participations
                    .where(
                      (p) =>
                  p.challengeId == challenge.id &&
                      p.status == 'en_cours',
                )
                    .firstOrNull;

                return _buildChallengeCard(
                  challenge,
                  activeParticipation,
                );
              }),
          ]

          // CONTENU DU BOUTON HISTORIQUE
          else ...[


            const SizedBox(height: 16),

            _buildChallengeHistory(challenges, participations),
          ],
        ],
      ),
    );
  }


  Widget _buildChallengeHistory(
      List<SavingsChallenge> challenges,
      List<SavingsChallengeParticipation> participations,
      ) {
    final history = participations.toList()
      ..sort((a, b) => b.startDate.compareTo(a.startDate));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(
              Icons.history_rounded,
              color: AppColors.emerald,
              size: 22,
            ),
          ],
        ),

        const SizedBox(height: 12),

        if (history.isEmpty)
          _buildEmptyState(
            icon: Icons.history_rounded,
            title: 'Aucune participation',
            description:
            'Vos participations aux défis apparaîtront ici.',
          )
        else
          ...history.map((participation) {
            final challenge = challenges
                .where((c) => c.id == participation.challengeId)
                .firstOrNull;

            final title = challenge?.title ?? 'Défi indisponible';

            Color statusColor;
            String statusLabel;
            IconData statusIcon;

            switch (participation.status) {
              case 'en_cours':
                statusColor = AppColors.success;
                statusLabel = 'En cours';
                statusIcon = Icons.timelapse_rounded;
                break;

              case 'termine':
                statusColor = AppColors.emerald;
                statusLabel = 'Terminé';
                statusIcon = Icons.check_circle_outline;
                break;

              case 'abandonne':
                statusColor = Colors.red.shade700;
                statusLabel = 'Abandonné';
                statusIcon = Icons.cancel_outlined;
                break;

              default:
                statusColor = AppColors.textSecondary;
                statusLabel = 'Inconnu';
                statusIcon = Icons.help_outline;
            }

            return Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              statusIcon,
                              color: statusColor,
                              size: 13,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              statusLabel,
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_outlined,
                        color: AppColors.textSecondary,
                        size: 14,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        'Début : ${_formatDate(participation.startDate)}',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 6),

                  Row(
                    children: [
                      const Icon(
                        Icons.event_outlined,
                        color: AppColors.textSecondary,
                        size: 14,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        'Fin : ${_formatDate(participation.endDate)}',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildChallengeCard(
      SavingsChallenge challenge,
      SavingsChallengeParticipation? participation,
      ) {
    final isParticipating = participation != null;

    return Container(
      margin: const EdgeInsets.only(top: 13),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.035),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.emoji_events_outlined,
                  color: AppColors.warning,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  challenge.title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (isParticipating)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'En cours',
                    style: TextStyle(
                      color: AppColors.success,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 13),

          Text(
            challenge.description,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 14),

          Row(
            children: [
              _challengeInfo(
                Icons.flag_outlined,
                _formatAmount(challenge.targetValue),
              ),
              const SizedBox(width: 18),
              _challengeInfo(
                Icons.schedule_outlined,
                '${challenge.durationDays} jours',
              ),
            ],
          ),

          const SizedBox(height: 15),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: isParticipating
                  ? () => _confirmLeaveChallenge(
                participation,
                challenge.title,
              )
                  : () => _joinChallenge(challenge.id!),
              style: ElevatedButton.styleFrom(
                backgroundColor:
                isParticipating ? Colors.red.shade50 : AppColors.navy,
                foregroundColor:
                isParticipating ? Colors.red.shade700 : AppColors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isParticipating ? Icons.exit_to_app : Icons.flag_outlined,
                    size: 17,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isParticipating
                        ? 'Abandonner le défi'
                        : 'Participer au défi',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _challengeInfo(IconData icon, String text) {
    return Row(
      children: [
        Icon(
          icon,
          color: AppColors.emerald,
          size: 15,
        ),
        const SizedBox(width: 5),
        Text(
          text,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // =====================================================
  // ÉTAT VIDE
  // =====================================================

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 13),
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            color: AppColors.textSecondary.withValues(alpha: 0.6),
            size: 36,
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // ERREUR
  // =====================================================

  Widget _buildError(String error) {
    return Container(
      color: AppColors.background,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                color: AppColors.expense,
                size: 42,
              ),
              const SizedBox(height: 12),
              const Text(
                'Impossible de charger les données',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                error,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 15),
              ElevatedButton(
                onPressed: () {
                  setState(_loadData);
                },
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================================
  // DATE
  // =====================================================

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }
}

// =======================================================
// DONNÉES DE L'ÉCRAN
// =======================================================

class _SavingsData {
  final List<SavingsGoal> goals;
  final List<SavingsChallenge> challenges;
  final List<SavingsChallengeParticipation> participations;

  const _SavingsData({
    required this.goals,
    required this.challenges,
    required this.participations,
  });
}

