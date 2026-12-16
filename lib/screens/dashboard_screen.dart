import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../models/expense.dart';
import '../services/budget_service.dart';
import '../utils/app_colors.dart';
import '../utils/category_icons.dart';
import '../utils/format.dart';
import '../widgets/budget_card.dart';
import '../widgets/edit_budget_dialog.dart';
import '../widgets/week_card.dart';

/// Écran « Accueil » : budget du mois, total dépensé, reste estimé,
/// catégories principales, alerte de dépassement.
class DashboardScreen extends StatefulWidget {
  /// « Voir plus » des transactions : MainScreen ouvre l'historique.
  final VoidCallback? onSeeAllTransactions;

  /// « Voir tout » des catégories (section gardée en réserve, voir build()).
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
  DashboardData? data; // null tant que les données ne sont pas chargées

  @override
  void initState() {
    super.initState();
    loadData();
    // Quand un autre écran modifie la base (ajout d'une dépense...),
    // dataVersion change et on recharge (ValueNotifier, séance 8).
    DatabaseHelper.dataVersion.addListener(loadData);
  }

  @override
  void dispose() {
    DatabaseHelper.dataVersion.removeListener(loadData);
    super.dispose();
  }

  Future<void> loadData() async {
    final mois = BudgetService.monthKey(DateTime.now());
    final result = await BudgetService.loadDashboard(mois);
    if (!mounted) return;
    setState(() {
      data = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: AppColors.emerald),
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
                    onEdit: () {
                      showEditBudgetDialog(
                        context,
                        mois: d.mois,
                        current: d.budget?.montantLimite,
                      );
                    },
                  ),
                  BudgetAlertBanner(data: d),
                  WeekCard(data: d),

                  if (widget.onOpenSavings != null) ...[
                    const SizedBox(height: 18),
                    _buildSavingsCard(),
                  ],

                  const SizedBox(height: 22),
                  buildRecent(d),

                  const SizedBox(height: 22),
                  buildCategoriesTitle(),

                  const SizedBox(height: 10),
                  buildCategories(d),
                  // Pour remettre les catégories principales, ajoutez ici :
                  //   const SizedBox(height: 22),
                  //   buildCategoriesTitle(),
                  //   const SizedBox(height: 10),
                  //   buildCategories(d),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSavingsCard() {
    return InkWell(
      onTap: widget.onOpenSavings,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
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
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Icon(
                Icons.savings_rounded,
                color: Colors.white,
                size: 29,
              ),
            ),
            const SizedBox(width: 14),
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
                    style: TextStyle(color: Colors.white70, fontSize: 12),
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

  // ---------- En-tête : logo, cloche, bienvenue ----------
  Widget buildHeader(DashboardData d) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.of(context).padding.top + 12,
        20,
        24,
      ),
      decoration: const BoxDecoration(
        gradient: AppColors.mainGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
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
                onPressed: () => showAlerts(d),
                // Fond rouge (dépassé), orange (proche de la limite) ou rien.
                style: IconButton.styleFrom(backgroundColor: couleurCloche(d)),
                icon: Icon(
                  d.alerte == null
                      ? Icons.notifications_none
                      : Icons.notifications_active,
                  color: Colors.white,
                  size: 28,
                ),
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
          const Text(
            'Gérez intelligemment vos finances !',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
        ],
      ),
    );
  }

  // ---------- Cloche ----------
  /// Couleur de fond de la cloche : rouge si budget dépassé,
  /// orange si on approche de la limite (80 %), sinon transparent.
  Color couleurCloche(DashboardData d) {
    if (d.depasse) return AppColors.expense;
    if (d.proche) return AppColors.warning;
    return Colors.transparent;
  }

  /// Ouvre une fenêtre AU MILIEU de l'écran avec le message de la cloche.
  void showAlerts(DashboardData d) {
    final alerte = d.alerte;
    final color = alerte == null ? AppColors.emerald : budgetStatusColor(d);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(
              alerte == null ? Icons.check_circle : Icons.error,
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
          alerte ?? 'votre budget est sous contrôle.',
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 15),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Fermer',
              style: TextStyle(color: AppColors.navy),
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
        const Text('Transactions récentes',
            style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.bold)),
        if (widget.onSeeAllTransactions != null)
          GestureDetector(
            onTap: widget.onSeeAllTransactions,
            child: const Text('Voir plus →',
                style: TextStyle(
                    color: AppColors.cyan, fontWeight: FontWeight.w600)),
          ),
      ],
    );
  }

  /// Grand cadre blanc : titre + « Voir plus » + les 3 transactions.
  Widget buildRecent(DashboardData d) {
    return Container(
      // bas = 8 car chaque ligne a déjà 8 de marge en dessous (8 + 8 = 16)
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
              color: Color(0x14061B49), blurRadius: 16, offset: Offset(0, 6)),
        ],
      ),
      child: Column(
        children: [
          buildRecentTitle(),
          const SizedBox(height: 12),
          if (d.recentes.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('Aucune transaction',
                  style: TextStyle(color: AppColors.textSecondary)),
            )
          else
            ...d.recentes.map(buildExpenseTile),
        ],
      ),
    );
  }

  /// Une ligne : icône de catégorie, description, date • catégorie, montant.
  Widget buildExpenseTile(Expense e) {
    final color = AppColors.fromHex(e.couleur);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background, // gris clair : visible dans le cadre blanc
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withOpacity(0.15),
            child: Icon(iconFromName(e.icone), color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600)),
                Text('${formatDate(e.dateDepense)} • ${e.nomCategorie ?? ''}',
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 12)),
              ],
            ),
          ),
          Text('- ${formatMad(e.montant)}',
              style: const TextStyle(
                  color: AppColors.expense, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  // ---------- Catégories principales ----------
  Widget buildCategoriesTitle() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'Catégories principales',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (widget.onSeeAllCategories != null)
          GestureDetector(
            onTap: widget.onSeeAllCategories,
            child: const Text(
              'Voir tout →',
              style: TextStyle(
                color: AppColors.cyan,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  Widget buildCategories(DashboardData d) {
    if (d.topCategories.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: const Text(
          'Aucune dépense ce mois-ci',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }

    return SizedBox(
      height: 112,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: d.topCategories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final c = d.topCategories[index];
          final color = AppColors.fromHex(c.couleur);
          return Container(
            width: 104,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: color.withOpacity(0.15),
                  child: Icon(iconFromName(c.icone), color: color),
                ),
                const SizedBox(height: 8),
                Text(
                  c.nom,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                Text(
                  formatMad(c.total),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
