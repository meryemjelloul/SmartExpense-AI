import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/expense.dart';
import '../services/budget_service.dart';
import '../utils/app_colors.dart';
import '../utils/category_icons.dart';
import '../utils/format.dart';
import '../widgets/budget_card.dart';
import '../widgets/edit_budget_dialog.dart';

/// Écran « Accueil » : budget du mois, total dépensé, reste, catégories
/// principales, alerte de dépassement. (Membre : Dashboard et budget)
class DashboardScreen extends StatefulWidget {
  final String userName;

  /// Branchés par la personne qui assemble la navigation (main.dart).
  final VoidCallback? onSeeAllExpenses;
  final VoidCallback? onSeeAllCategories;

  const DashboardScreen({
    super.key,
    this.userName = 'Chaymae',
    this.onSeeAllExpenses,
    this.onSeeAllCategories,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<DashboardData> _future;

  String get _mois => BudgetService.monthKey(DateTime.now());

  @override
  void initState() {
    super.initState();
    _future = BudgetService.loadDashboard(_mois);
    // Se recharge dès qu'une dépense/un budget change n'importe où dans l'app.
    DatabaseHelper.dataVersion.addListener(_reload);
  }

  @override
  void dispose() {
    DatabaseHelper.dataVersion.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (!mounted) return;
    setState(() => _future = BudgetService.loadDashboard(_mois));
  }

  Future<void> _editBudget(DashboardData data) async {
    await showEditBudgetDialog(context,
        mois: data.mois, current: data.budget?.montantLimite);
    // Pas besoin de recharger ici : saveBudget() appelle notifyChange().
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: FutureBuilder<DashboardData>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(
                child: CircularProgressIndicator(color: AppColors.emerald));
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Erreur de chargement : ${snap.error}',
                    textAlign: TextAlign.center),
              ),
            );
          }
          final data = snap.data!;
          return RefreshIndicator(
            color: AppColors.emerald,
            onRefresh: () async {
              _reload();
              await _future;
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                _buildHeader(data),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BudgetCard(data: data, onEdit: () => _editBudget(data)),
                      BudgetAlertBanner(data: data),
                      const SizedBox(height: 22),
                      _sectionTitle('Catégories principales',
                          onSeeAll: widget.onSeeAllCategories),
                      const SizedBox(height: 10),
                      _buildCategories(data),
                      const SizedBox(height: 22),
                      _sectionTitle('Transactions récentes',
                          onSeeAll: widget.onSeeAllExpenses),
                      const SizedBox(height: 10),
                      _buildRecent(data),
                      const SizedBox(height: 22),
                      _buildAdvice(data),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ---------- En-tête : logo, cloche, message de bienvenue ----------
  Widget _buildHeader(DashboardData data) {
    final hasAlert = data.alerte != null;
    return Container(
      padding: EdgeInsets.fromLTRB(
          20, MediaQuery.of(context).padding.top + 12, 20, 24),
      decoration: const BoxDecoration(
        gradient: AppColors.mainGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.account_balance_wallet,
                  color: Colors.white, size: 30),
              const SizedBox(width: 8),
              const Text('SmartExpense AI',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold)),
              const Spacer(),
              Stack(
                children: [
                  IconButton(
                    tooltip: 'Notifications',
                    onPressed: () => _showAlerts(data),
                    icon: const Icon(Icons.notifications_none,
                        color: Colors.white, size: 28),
                  ),
                  if (hasAlert)
                    Positioned(
                      right: 10,
                      top: 10,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                            color: AppColors.expense, shape: BoxShape.circle),
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text('Bonjour ${widget.userName} 👋',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          const Text('Gérez intelligemment vos finances !',
              style: TextStyle(color: Colors.white70, fontSize: 14)),
        ],
      ),
    );
  }

  void _showAlerts(DashboardData data) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Notifications',
                style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 18,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 14),
            if (data.alerte == null)
              const Text('Aucune alerte : votre budget est sous contrôle ✅',
                  style: TextStyle(color: AppColors.textSecondary))
            else
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                    data.depasse ? Icons.error : Icons.warning_amber_rounded,
                    color: budgetStatusColor(data)),
                title: Text(data.alerte!,
                    style: const TextStyle(color: AppColors.textPrimary)),
                subtitle: Text(monthLabel(data.mois)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, {VoidCallback? onSeeAll}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title,
            style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.bold)),
        if (onSeeAll != null)
          GestureDetector(
            onTap: onSeeAll,
            child: const Text('Voir tout →',
                style: TextStyle(
                    color: AppColors.cyan, fontWeight: FontWeight.w600)),
          ),
      ],
    );
  }

  // ---------- Catégories principales ----------
  Widget _buildCategories(DashboardData data) {
    if (data.topCategories.isEmpty) {
      return _emptyState('Aucune dépense ce mois-ci');
    }
    return SizedBox(
      height: 112,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: data.topCategories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final c = data.topCategories[i];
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
                Text(c.nom,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13)),
                Text(formatMad(c.total),
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 12)),
              ],
            ),
          );
        },
      ),
    );
  }

  // ---------- Transactions récentes ----------
  Widget _buildRecent(DashboardData data) {
    if (data.recentes.isEmpty) return _emptyState('Aucune transaction');
    return Column(
      children: data.recentes.map(_expenseTile).toList(),
    );
  }

  Widget _expenseTile(Expense e) {
    final color = AppColors.fromHex(e.couleur);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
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

  // ---------- Conseil IA (simulation locale) ----------
  String _advice(DashboardData d) {
    if (!d.hasBudget) {
      return 'Définissez un budget mensuel pour recevoir des conseils.';
    }
    if (d.depasse) {
      return 'Budget dépassé : limitez les dépenses non essentielles.';
    }
    if (d.proche) {
      return 'Vous approchez de votre limite, ralentissez vos achats.';
    }
    if (d.topCategories.isNotEmpty && d.totalDepenses > 0) {
      final top = d.topCategories.first;
      final part = top.total / d.totalDepenses * 100;
      if (part > 50) {
        return '${top.nom} représente ${part.toStringAsFixed(0)}% de vos '
            'dépenses : surveillez cette catégorie.';
      }
    }
    return 'Vous êtes sur la bonne voie ! Continuez à bien gérer votre budget.';
  }

  Widget _buildAdvice(DashboardData data) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppColors.aiGradient,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(Icons.lightbulb, color: Colors.amber, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('Conseil IA',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16)),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text('Simulation locale',
                          style: TextStyle(color: Colors.white, fontSize: 11)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(_advice(data),
                    style: const TextStyle(color: Colors.white, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary)),
    );
  }
}