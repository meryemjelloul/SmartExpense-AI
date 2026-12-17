
import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../models/expense.dart';
import '../models/planned_expense.dart';
import '../services/budget_service.dart';
import '../services/planned_expense_service.dart';
import '../utils/app_colors.dart';
import '../utils/category_icons.dart';
import '../utils/format.dart';
import '../widgets/budget_card.dart';
import '../widgets/edit_budget_dialog.dart';
import '../widgets/header_waves.dart';
import '../widgets/week_card.dart';
import 'planned_expenses/planned_expenses_screen.dart';

// Écran Accueil : budget, dépenses planifiées et transactions récentes.
class DashboardScreen extends StatefulWidget {
  final VoidCallback? onSeeAllTransactions;
  final VoidCallback? onSeeAllCategories;
  final VoidCallback? onOpenSavings;

  const DashboardScreen({
    super.key,
    this.onSeeAllTransactions,
    this.onSeeAllCategories,
    this.onOpenSavings,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  DashboardData? data;

  final PlannedExpenseService _plannedExpenseService =
  PlannedExpenseService();

  List<PlannedExpense> plannedExpenses = [];

  bool isLoadingPlannedExpenses = true;

  @override
  void initState() {
    super.initState();

    loadData();

    DatabaseHelper.dataVersion.addListener(loadData);
  }

  @override
  void dispose() {
    DatabaseHelper.dataVersion.removeListener(loadData);
    super.dispose();
  }

  // ---------- Chargement des données ----------

  Future<void> loadData() async {
    try {
      final mois = BudgetService.monthKey(DateTime.now());

      final results = await Future.wait([
        BudgetService.loadDashboard(mois),
        _plannedExpenseService.getPending(),
      ]);

      if (!mounted) return;

      setState(() {
        data = results[0] as DashboardData;
        plannedExpenses = results[1] as List<PlannedExpense>;
        isLoadingPlannedExpenses = false;
      });
    } catch (e) {
      debugPrint('Erreur chargement Dashboard : $e');

      if (!mounted) return;

      setState(() {
        isLoadingPlannedExpenses = false;
      });
    }
  }

  // ==================================================
  // RAPPELS DES DEPENSES PLANIFIEES
  // ==================================================

  // Cette liste contient uniquement les dépenses :
  // 1. Dont le statut est a_payer.
  // 2. Dont la dateNotification est arrivée ou dépassée.
  //
  // IMPORTANT :
  // datePrevue n'est jamais utilisée ici.

  List<PlannedExpense> get _expensesToRemind {
    final today = DateUtils.dateOnly(DateTime.now());

    return plannedExpenses.where((expense) {
      // Ne pas rappeler une dépense déjà payée.
      if (expense.statut != 'a_payer') {
        return false;
      }

      // Récupérer uniquement la date de notification.
      final notificationDate =
      DateTime.tryParse(expense.dateNotification ?? '');

      // Sans date de notification, aucun rappel.
      if (notificationDate == null) {
        return false;
      }

      final reminderDay = DateUtils.dateOnly(notificationDate);

      // Rappel actif si sa date est aujourd'hui ou passée.
      return !reminderDay.isAfter(today);
    }).toList();
  }

  // ---------- Fenêtre des rappels ----------

  void _showPlannedExpenseReminders() {
    final reminders = _expensesToRemind;

    if (reminders.isEmpty) return;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.notifications_active_rounded,
                color: AppColors.expense,
                size: 25,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Dépenses à payer',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.expense.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${reminders.length}',
                  style: const TextStyle(
                    color: AppColors.expense,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),

          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Vous avez des paiements à effectuer.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxHeight: 320,
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: reminders.length,
                    separatorBuilder: (_, __) =>
                    const Divider(
                      color: AppColors.border,
                      height: 18,
                    ),
                    itemBuilder: (context, index) {
                      final expense = reminders[index];

                      final date = DateTime.tryParse(
                        expense.dateNotification ?? '',
                      );

                      final formattedDate = date == null
                          ? ''
                          : '${date.day.toString().padLeft(2, '0')}/'
                          '${date.month.toString().padLeft(2, '0')}/'
                          '${date.year}';

                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppColors.expense.withValues(
                                alpha: 0.10,
                              ),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.warning_amber_rounded,
                              color: AppColors.expense,
                              size: 21,
                            ),
                          ),

                          const SizedBox(width: 10),

                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                              CrossAxisAlignment.start,
                              children: [
                                Text(
                                  expense.description,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),

                                const SizedBox(height: 4),

                                Text(
                                  '${expense.montant.toStringAsFixed(2)} MAD',
                                  style: const TextStyle(
                                    color: AppColors.expense,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),

                                const SizedBox(height: 3),

                                Text(
                                  'Date du rappel : $formattedDate',
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text(
                'Fermer',
                style: TextStyle(
                  color: AppColors.textSecondary,
                ),
              ),
            ),

            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navy,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () {
                Navigator.pop(dialogContext);
                _openPlannedExpenses();
              },
              child: const Text('Voir les dépenses'),
            ),
          ],
        );
      },
    );
  }

  // ---------- Interface principale ----------

  @override
  Widget build(BuildContext context) {
    final d = data;

    if (d == null) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(
            color: AppColors.emerald,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        color: AppColors.emerald,
        onRefresh: loadData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            buildHeader(d),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BudgetCard(
                    data: d,
                    onEdit: () async {
                      final saved = await showEditBudgetDialog(
                        context,
                        mois: d.mois,
                        current: d.budget?.montantLimite,
                      );

                      if (!mounted) return;

                      if (saved) {
                        await loadData();
                      }
                    },
                  ),

                  BudgetAlertBanner(data: d),

                  WeekCard(data: d),

                  if (widget.onOpenSavings != null) ...[
                    const SizedBox(height: 18),
                    _buildSavingsCard(),
                  ],

                  const SizedBox(height: 18),
                  _buildPlannedExpensesCard(),

                  const SizedBox(height: 22),
                  buildRecent(d),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Carte Mon épargne ----------

  Widget _buildSavingsCard() {
    return InkWell(
      onTap: widget.onOpenSavings,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 12, 18, 12),
        decoration: BoxDecoration(
          gradient: AppColors.mainGradient,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: AppColors.navy.withValues(alpha: 0.12),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            Image.asset(
              'lib/assets/images/im_big.png',
              width: 92,
              height: 92,
              fit: BoxFit.contain,
            ),

            const SizedBox(width: 10),

            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mon épargne',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  SizedBox(height: 5),

                  Text(
                    'Gérez vos objectifs et vos défis',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            const Icon(
              Icons.arrow_forward_ios_rounded,
              color: Colors.white,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Carte Dépenses planifiées ----------

  Widget _buildPlannedExpensesCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.border,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14061B49),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Dépenses planifiées',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              GestureDetector(
                onTap: _openPlannedExpenses,
                child: const Text(
                  'Voir tout →',
                  style: TextStyle(
                    color: AppColors.cyan,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          if (isLoadingPlannedExpenses)
            const Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(
                color: AppColors.emerald,
              ),
            )
          else if (plannedExpenses.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Aucune dépense planifiée',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
            )
          else
            ...plannedExpenses
                .take(3)
                .map(_buildPlannedExpenseTile),
        ],
      ),
    );
  }

  // ---------- Ouvrir la page des dépenses planifiées ----------

  Future<void> _openPlannedExpenses() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const PlannedExpensesScreen(),
      ),
    );

    if (!mounted) return;

    await loadData();
  }

  // ---------- Une ligne de dépense planifiée ----------

  Widget _buildPlannedExpenseTile(PlannedExpense expense) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.border,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor:
            AppColors.cyan.withValues(alpha: 0.12),
            child: const Icon(
              Icons.event_note_rounded,
              color: AppColors.cyan,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  expense.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  'À payer le ${formatDate(expense.datePrevue)}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          Text(
            formatMad(expense.montant),
            style: const TextStyle(
              color: AppColors.warning,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // ==================================================
  // EN-TETE ET CLOCHE DE NOTIFICATION
  // ==================================================

  Widget buildHeader(DashboardData d) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        gradient: AppColors.mainGradient,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(28),
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: HeaderWaves(),
          ),

          Positioned(
            right: 14,
            bottom: 12,
            child: Image.asset(
              'lib/assets/images/im_wallet.png',
              width: 96,
            ),
          ),

          Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.of(context).padding.top + 12,
              20,
              55,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.account_balance_wallet,
                      color: Colors.white,
                      size: 30,
                    ),

                    const SizedBox(width: 8),

                    const Text(
                      'SmartExpense AI',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const Spacer(),

                    IconButton(
                      tooltip: 'Notifications',

                      onPressed: () {
                        if (_expensesToRemind.isNotEmpty) {
                          _showPlannedExpenseReminders();
                        } else {
                          showAlerts(d);
                        }
                      },

                      style: IconButton.styleFrom(
                        backgroundColor: couleurCloche(d),
                      ),

                      icon: _buildNotificationBell(),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                const Text(
                  'Bonjour 👋',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 4),

                const Padding(
                  padding: EdgeInsets.only(right: 100),
                  child: Text(
                    'Gérez intelligemment vos finances !',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Icône avec point rouge ----------



  Widget _buildNotificationBell() {
    final hasReminders = _expensesToRemind.isNotEmpty;

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: Colors.transparent,
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white70,
          width: 2,
        ),
      ),
      child: Center(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const Icon(
              Icons.notifications_none_rounded,
              color: Colors.white,
              size: 30,
            ),

            if (hasReminders)
              Positioned(
                right: -2,
                top: -2,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    color: AppColors.navy,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }



  // ---------- Couleur de la cloche ----------


  Color couleurCloche(DashboardData d) {
    return Colors.transparent;
  }


  // ---------- Fenêtre des alertes de budget ----------

  void showAlerts(DashboardData d) {
    final alerte = d.alerte;

    final color = alerte == null
        ? AppColors.emerald
        : budgetStatusColor(d);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Row(
          children: [
            Icon(
              alerte == null
                  ? Icons.check_circle
                  : Icons.error,
              color: color,
            ),

            const SizedBox(width: 10),

            const Text(
              'Notifications',
              style: TextStyle(
                color: AppColors.navy,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),

        content: Text(
          alerte ?? 'Votre budget est sous contrôle.',
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 15,
          ),
        ),

        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Fermer',
              style: TextStyle(
                color: AppColors.navy,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Transactions récentes ----------

  Widget buildRecentTitle() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'Transactions récentes',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),

        if (widget.onSeeAllTransactions != null)
          GestureDetector(
            onTap: widget.onSeeAllTransactions,
            child: const Text(
              'Voir plus →',
              style: TextStyle(
                color: AppColors.cyan,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  // ---------- Cadre blanc des transactions récentes ----------

  Widget buildRecent(DashboardData d) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.border,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14061B49),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          buildRecentTitle(),

          const SizedBox(height: 12),

          if (d.recentes.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Aucune transaction',
                style: TextStyle(
                  color: AppColors.textSecondary,
                ),
              ),
            )
          else
            ...d.recentes.map(buildExpenseTile),
        ],
      ),
    );
  }

  // ---------- Une ligne de transaction ----------

  Widget buildExpenseTile(Expense e) {
    final color = AppColors.fromHex(e.couleur);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.border,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.15),
            child: Icon(
              iconFromName(e.icone),
              color: color,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                Text(
                  '${formatDate(e.dateDepense)} • ${e.nomCategorie ?? ''}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          Text(
            '- ${formatMad(e.montant)}',
            style: const TextStyle(
              color: AppColors.expense,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
