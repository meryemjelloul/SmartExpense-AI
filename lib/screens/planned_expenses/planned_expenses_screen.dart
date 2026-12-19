
import 'dart:async';

import 'package:flutter/material.dart';

import '../../database/database_helper.dart';
import '../../models/planned_expense.dart';
import '../../services/planned_expense_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/category_icons.dart';
import 'planned_expense_form_screen.dart';

class PlannedExpensesScreen extends StatefulWidget {
  const PlannedExpensesScreen({super.key});

  @override
  State<PlannedExpensesScreen> createState() =>
      _PlannedExpensesScreenState();
}

class _PlannedExpensesScreenState extends State<PlannedExpensesScreen> {
  final PlannedExpenseService _plannedExpenseService =
  PlannedExpenseService();

  final TextEditingController _searchController = TextEditingController();

  Timer? _debounce;

  List<PlannedExpense> _expenses = [];
  List<Map<String, dynamic>> _categories = [];

  bool _loading = true;
  String? _error;

  // Filtre du statut : tous, à payer ou payées.
  String _statusFilter = 'tous';

  // Filtre catégorie.
  int? _categoryId;
  String? _categoryName;

  // Tri : false = date la plus récente en premier.
  bool _ascending = false;

  // Indique si une opération est en cours.
  bool _processing = false;

  bool get _hasFilters =>
      _statusFilter != 'tous' || _categoryId != null || _ascending;

  List<PlannedExpense> get _filteredExpenses {
    List<PlannedExpense> result = List.from(_expenses);

    // Recherche par description.
    final query = _searchController.text.trim().toLowerCase();

    if (query.isNotEmpty) {
      result = result.where((expense) {
        return expense.description.toLowerCase().contains(query);
      }).toList();
    }

    // Filtre par statut.
    if (_statusFilter == 'a_payer') {
      result = result.where((e) => e.estAPayer).toList();
    } else if (_statusFilter == 'payee') {
      result = result.where((e) => e.estPayee).toList();
    }

    // Filtre par catégorie.
    if (_categoryId != null) {
      result = result
          .where((e) => e.idCategorie == _categoryId)
          .toList();
    }

    // Tri par date prévue.
    result.sort((a, b) {
      final dateA = DateTime.tryParse(a.datePrevue) ?? DateTime(2000);
      final dateB = DateTime.tryParse(b.datePrevue) ?? DateTime(2000);

      return _ascending
          ? dateA.compareTo(dateB)
          : dateB.compareTo(dateA);
    });

    return result;
  }

  double get _totalPending {
    return _expenses
        .where((e) => e.estAPayer)
        .fold(0.0, (sum, e) => sum + e.montant);
  }

  int get _pendingCount =>
      _expenses.where((e) => e.estAPayer).length;

  int get _paidCount =>
      _expenses.where((e) => e.estPayee).length;

  @override
  void initState() {
    super.initState();

    DatabaseHelper.dataVersion.addListener(_onDatabaseChanged);

    _loadExpenses();
  }

  @override
  void dispose() {
    DatabaseHelper.dataVersion.removeListener(_onDatabaseChanged);
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onDatabaseChanged() {
    _loadExpenses();
  }

  // --------------------------------------------------
  // CHARGEMENT DES DONNÉES
  // --------------------------------------------------

  Future<void> _loadExpenses() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final expenses = await _plannedExpenseService.getAll();

      // Chargement des catégories pour afficher leurs noms,
      // leurs icônes et leurs couleurs.
      final db = await DatabaseHelper.instance.database;

      final categories = await db.query(
        'categories',
        columns: [
          'id_categorie',
          'nom_categorie',
          'icone',
          'couleur',
        ],
      );

      if (!mounted) return;

      setState(() {
        _expenses = expenses;
        _categories = categories;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  // --------------------------------------------------
  // RECHERCHE
  // --------------------------------------------------

  void _onSearchChanged(String value) {
    setState(() {});

    _debounce?.cancel();

    _debounce = Timer(
      const Duration(milliseconds: 350),
          () {
        if (mounted) setState(() {});
      },
    );
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {});
  }

  // --------------------------------------------------
  // FILTRES
  // --------------------------------------------------

  void _clearFilters() {
    setState(() {
      _statusFilter = 'tous';
      _categoryId = null;
      _categoryName = null;
      _ascending = false;
    });
  }

  void _toggleSort() {
    setState(() {
      _ascending = !_ascending;
    });
  }

  void _changeStatus(String status) {
    setState(() {
      _statusFilter = status;
    });
  }

  Future<void> _pickCategory() async {
    const all = -1;

    final selected = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight:
              MediaQuery.of(sheetContext).size.height * 0.7,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Filtrer par catégorie',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: 12),
                    children: [
                      _categoryTile(
                        sheetContext,
                        all,
                        'Toutes les catégories',
                        Icons.apps_rounded,
                        AppColors.navy,
                      ),
                      ..._categories.map((category) {
                        return _categoryTile(
                          sheetContext,
                          category['id_categorie'] as int,
                          category['nom_categorie'] as String,
                          _categoryIcon(
                            category['icone'] as String?,
                          ),
                          _categoryColor(
                            category['couleur'] as String?,
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (selected == null || !mounted) return;

    setState(() {
      if (selected == all) {
        _categoryId = null;
        _categoryName = null;
      } else {
        _categoryId = selected;

        final category = _categories.firstWhere(
              (c) => c['id_categorie'] == selected,
        );

        _categoryName = category['nom_categorie'] as String;
      }
    });
  }

  Widget _categoryTile(
      BuildContext sheetContext,
      int id,
      String name,
      IconData icon,
      Color color,
      ) {
    final isSelected = id == (_categoryId ?? -1);

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color, size: 22),
      ),
      title: Text(
        name,
        style: TextStyle(
          fontWeight:
          isSelected ? FontWeight.w700 : FontWeight.w500,
          color: AppColors.textPrimary,
        ),
      ),
      trailing: isSelected
          ? const Icon(
        Icons.check_circle_rounded,
        color: AppColors.emerald,
      )
          : null,
      onTap: () => Navigator.pop(sheetContext, id),
    );
  }

  // --------------------------------------------------
  // AJOUT D'UNE DÉPENSE PLANIFIÉE
  // --------------------------------------------------

  Future<void> _addPlannedExpense() async {
    final result = await Navigator.push<PlannedExpense>(
      context,
      MaterialPageRoute(
        builder: (_) => const PlannedExpenseFormScreen(),
      ),
    );

    if (result == null || !mounted) return;

    await _loadExpenses();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Dépense planifiée ajoutée avec succès'),
      ),
    );
  }

  // --------------------------------------------------
  // MODIFICATION
  // --------------------------------------------------

  Future<void> _editPlannedExpense(
      PlannedExpense expense,
      ) async {
    if (expense.idPlanification == null || expense.estPayee) {
      return;
    }

    final result = await Navigator.push<PlannedExpense>(
      context,
      MaterialPageRoute(
        builder: (_) => PlannedExpenseFormScreen(
          plannedExpense: expense,
        ),
      ),
    );

    if (result == null || !mounted) return;

    try {
      await _plannedExpenseService.modifier(result);

      if (!mounted) return;

      await _loadExpenses();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dépense planifiée modifiée avec succès'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de la modification : $e'),
        ),
      );
    }
  }

  // --------------------------------------------------
  // SUPPRESSION
  // --------------------------------------------------

  Future<void> _deletePlannedExpense(
      PlannedExpense expense,
      ) async {
    if (expense.idPlanification == null || expense.estPayee) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Supprimer cette planification ?',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Text(
            'Voulez-vous vraiment supprimer '
                '« ${expense.description} » ? '
                'Cette action est irréversible.',
            style: const TextStyle(
              color: AppColors.textSecondary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              child: const Text(
                'Annuler',
                style: TextStyle(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.expense,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () =>
                  Navigator.pop(dialogContext, true),
              child: const Text('Supprimer'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      await _plannedExpenseService.supprimer(
        expense.idPlanification!,
      );

      if (!mounted) return;

      await _loadExpenses();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dépense planifiée supprimée'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de la suppression : $e'),
        ),
      );
    }
  }

  // --------------------------------------------------
  // CONFIRMATION DU PAIEMENT
  // --------------------------------------------------

  Future<void> _confirmPayment(
      PlannedExpense expense,
      ) async {
    if (expense.idPlanification == null || expense.estPayee) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Confirmer le paiement ?',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Text(
            'Confirmez-vous que « ${expense.description} » '
                'a été payée pour un montant de '
                '${expense.montant.toStringAsFixed(2)} MAD ?\n\n'
                'Cette opération ajoutera automatiquement cette '
                'dépense à votre historique.',
            style: const TextStyle(
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              child: const Text(
                'Annuler',
                style: TextStyle(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.emerald,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () =>
                  Navigator.pop(dialogContext, true),
              icon: const Icon(Icons.check_rounded),
              label: const Text('Confirmer'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _processing = true;
    });

    try {
      // Cette méthode effectue le transfert dans une transaction SQLite :
      // ajout dans depenses + changement du statut en payee.
      await _plannedExpenseService.confirmerPaiement(
        expense.idPlanification!,
      );

      if (!mounted) return;

      await _loadExpenses();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Paiement confirmé ! La dépense a été ajoutée à l’historique.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de la confirmation : $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _processing = false;
        });
      }
    }
  }

  // --------------------------------------------------
  // OUTILS D'AFFICHAGE
  // --------------------------------------------------

  String _formatDate(String date) {
    final parsed = DateTime.tryParse(date);

    if (parsed == null) return date;

    final day = parsed.day.toString().padLeft(2, '0');
    final month = parsed.month.toString().padLeft(2, '0');

    return '$day/$month/${parsed.year}';
  }

  String _formatMad(double amount) {
    return '${amount.toStringAsFixed(2)} MAD';
  }

  Map<String, dynamic>? _getCategory(int id) {
    for (final category in _categories) {
      if (category['id_categorie'] == id) {
        return category;
      }
    }

    return null;
  }

  String _getCategoryName(int id) {
    final category = _getCategory(id);

    return category?['nom_categorie'] as String? ?? 'Autres';
  }

  IconData _categoryIcon(String? name) {
    return iconFromName(name);
  }

  Color _categoryColor(String? value) {
    if (value == null || value.isEmpty) {
      return AppColors.cyan;
    }

    try {
      String hex = value.replaceAll('#', '');

      if (hex.length == 6) {
        hex = 'FF$hex';
      }

      return Color(int.parse(hex, radix: 16));
    } catch (_) {
      return AppColors.cyan;
    }
  }

  Color _getExpenseCategoryColor(int id) {
    final category = _getCategory(id);

    return _categoryColor(
      category?['couleur'] as String?,
    );
  }

  IconData _getExpenseCategoryIcon(int id) {
    final category = _getCategory(id);

    return _categoryIcon(
      category?['icone'] as String?,
    );
  }

  // --------------------------------------------------
  // INTERFACE PRINCIPALE
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.headerEnd,
      body: Column(
        children: [
          _buildHeader(),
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      20,
                      20,
                      20,
                      12,
                    ),
                    child: _buildFilters(),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      20,
                      0,
                      20,
                      12,
                    ),
                    child: _buildSummary(),
                  ),
                  Expanded(
                    child: _buildBody(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _processing ? null : _addPlannedExpense,
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        elevation: 4,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Planifier',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // HEADER
  // --------------------------------------------------

  Widget _buildHeader() {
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
              padding: const EdgeInsets.fromLTRB(
                20,
                12,
                12,
                22,
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Retour',
                        onPressed: () {
                        Navigator.pop(context);
                         },
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: AppColors.white,
                          size: 26,
                        ),
                      ),

                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Dépenses planifiées',
                          style: TextStyle(
                            color: AppColors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Actualiser',
                        onPressed: _processing ? null : _loadExpenses,
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: AppColors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _buildSearchField(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      onChanged: _onSearchChanged,
      textInputAction: TextInputAction.search,
      style: const TextStyle(
        color: AppColors.textPrimary,
        fontSize: 15,
      ),
      decoration: InputDecoration(
        hintText: 'Rechercher une dépense planifiée...',
        hintStyle: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 13,
        ),
        prefixIcon: const Icon(
          Icons.search_rounded,
          color: AppColors.textPrimary,
        ),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
          icon: const Icon(
            Icons.close_rounded,
            color: AppColors.textSecondary,
          ),
          onPressed: _clearSearch,
        ),
        filled: true,
        fillColor: AppColors.white,
        contentPadding: const EdgeInsets.symmetric(
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: AppColors.emerald,
            width: 1.5,
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // FILTRES VISUELS
  // --------------------------------------------------

  Widget _buildFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _statusChip(
                label: 'Toutes',
                value: 'tous',
                icon: Icons.apps_rounded,
              ),
              const SizedBox(width: 8),
              _statusChip(
                label: 'À payer',
                value: 'a_payer',
                icon: Icons.schedule_rounded,
              ),
              const SizedBox(width: 8),
              _statusChip(
                label: 'Payées',
                value: 'payee',
                icon: Icons.check_circle_outline_rounded,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _filterButton(
                icon: Icons.category_rounded,
                label: _categoryName ?? 'Catégorie',
                active: _categoryId != null,
                onTap: _pickCategory,
              ),
            ),
            const SizedBox(width: 8),
            _filterButton(
              icon: _ascending
                  ? Icons.arrow_upward_rounded
                  : Icons.arrow_downward_rounded,
              label: _ascending ? 'Anciennes' : 'Récentes',
              active: _ascending,
              onTap: _toggleSort,
            ),
            if (_hasFilters) ...[
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Effacer les filtres',
                onPressed: _clearFilters,
                icon: const Icon(
                  Icons.filter_alt_off_rounded,
                  color: AppColors.expense,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _statusChip({
    required String label,
    required String value,
    required IconData icon,
  }) {
    final selected = _statusFilter == value;

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => _changeStatus(value),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 13,
          vertical: 9,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.navy : AppColors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.navy : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected
                  ? AppColors.white
                  : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected
                    ? AppColors.white
                    : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterButton({
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: active
              ? AppColors.emerald.withValues(alpha: 0.12)
              : AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? AppColors.emerald : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 17,
              color: active
                  ? AppColors.success
                  : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: active
                      ? AppColors.success
                      : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // CARTE RÉCAPITULATIVE
  // --------------------------------------------------

  Widget _buildSummary() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.expense.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: AppColors.expense,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total restant à payer',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatMad(_totalPending),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.emerald.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$_pendingCount à payer',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.success,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 12),
          Row(
            children: [
              _summarySmallItem(
                icon: Icons.schedule_rounded,
                label: 'À payer',
                count: _pendingCount,
                color: AppColors.expense,
              ),
              const SizedBox(width: 20),
              _summarySmallItem(
                icon: Icons.check_circle_rounded,
                label: 'Payées',
                count: _paidCount,
                color: AppColors.success,
              ),
              const Spacer(),
              Text(
                '${_expenses.length} au total',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summarySmallItem({
    required IconData icon,
    required String label,
    required int count,
    required Color color,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 5),
        Text(
          '$count $label',
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // CORPS DE LA LISTE
  // --------------------------------------------------

  Widget _buildBody() {
    if (_loading && _expenses.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(
          color: AppColors.emerald,
        ),
      );
    }

    if (_error != null) {
      return _buildMessage(
        icon: Icons.error_outline_rounded,
        color: AppColors.expense,
        title: 'Impossible de charger les planifications',
        message: _error!,
      );
    }

    final expenses = _filteredExpenses;

    if (expenses.isEmpty) {
      final filtered =
          _hasFilters || _searchController.text.isNotEmpty;

      return _buildMessage(
        icon: Icons.event_note_rounded,
        color: AppColors.cyan,
        title: 'Aucune dépense planifiée trouvée',
        message: filtered
            ? 'Essayez de modifier la recherche ou les filtres.'
            : 'Les dépenses que vous planifiez apparaîtront ici.',
      );
    }

    return RefreshIndicator(
      color: AppColors.emerald,
      onRefresh: _loadExpenses,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
        itemCount: expenses.length,
        itemBuilder: (context, index) {
          final expense = expenses[index];

          return _buildPlannedExpenseItem(expense);
        },
      ),
    );
  }

  Widget _buildMessage({
    required IconData icon,
    required Color color,
    required String title,
    required String message,
  }) {
    return RefreshIndicator(
      color: AppColors.emerald,
      onRefresh: _loadExpenses,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(
          horizontal: 32,
          vertical: 40,
        ),
        children: [
          Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 40, color: color),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // CARTE D'UNE DÉPENSE PLANIFIÉE
  // --------------------------------------------------

  Widget _buildPlannedExpenseItem(PlannedExpense expense) {
    final isPaid = expense.estPayee;

    final categoryColor =
    _getExpenseCategoryColor(expense.idCategorie);

    final categoryIcon =
    _getExpenseCategoryIcon(expense.idCategorie);

    final categoryName =
    _getCategoryName(expense.idCategorie);

    final date = DateTime.tryParse(expense.datePrevue);
    final isOverdue = !isPaid &&
        date != null &&
        DateTime(date.year, date.month, date.day).isBefore(
          DateTime.now().subtract(
            Duration(
              hours: DateTime.now().hour,
              minutes: DateTime.now().minute,
              seconds: DateTime.now().second,
              milliseconds: DateTime.now().millisecond,
            ),
          ),
        );

    final statusColor =
    isPaid ? AppColors.success : AppColors.expense;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isPaid
              ? AppColors.success.withValues(alpha: 0.25)
              : AppColors.border,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.035),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: categoryColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  categoryIcon,
                  color: categoryColor,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      expense.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      categoryName,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Icon(
                          Icons.event_rounded,
                          size: 14,
                          color: isOverdue
                              ? AppColors.expense
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'Prévue le ${_formatDate(expense.datePrevue)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isOverdue
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isOverdue
                                  ? AppColors.expense
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (expense.dateNotification != null &&
                        expense.dateNotification!.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          const Icon(
                            Icons.notifications_active_outlined,
                            size: 14,
                            color: AppColors.cyan,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Rappel : ${_formatDate(expense.dateNotification!)}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _formatMad(expense.montant),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isPaid
                              ? Icons.check_circle_rounded
                              : Icons.schedule_rounded,
                          size: 12,
                          color: statusColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isPaid ? 'Payée' : 'À payer',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),

          if (isOverdue) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: AppColors.expense.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: AppColors.expense,
                  ),
                  SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Date prévue dépassée : paiement toujours en attente.',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.expense,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 8),

          if (isPaid)
            Row(
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 15,
                  color: AppColors.success,
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Paiement confirmé',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.success,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: null,
                  child: Text(
                    'Terminée',
                    style: TextStyle(
                      color: AppColors.success.withValues(alpha: 0.7),
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: _actionButton(
                    icon: Icons.check_circle_outline_rounded,
                    label: 'Payée',
                    color: AppColors.success,
                    onTap: _processing
                        ? null
                        : () => _confirmPayment(expense),
                    filled: true,
                  ),
                ),
                const SizedBox(width: 8),
                _iconAction(
                  icon: Icons.edit_outlined,
                  color: AppColors.navy,
                  onTap: _processing
                      ? null
                      : () => _editPlannedExpense(expense),
                ),
                const SizedBox(width: 6),
                _iconAction(
                  icon: Icons.delete_outline_rounded,
                  color: AppColors.expense,
                  onTap: _processing
                      ? null
                      : () => _deletePlannedExpense(expense),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback? onTap,
    bool filled = false,
  }) {
    return SizedBox(
      height: 38,
      child: ElevatedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 17),
        label: Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor:
          filled ? color : color.withValues(alpha: 0.10),
          foregroundColor: filled ? Colors.white : color,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
      ),
    );
  }

  Widget _iconAction({
    required IconData icon,
    required Color color,
    required VoidCallback? onTap,
  }) {
    return SizedBox(
      width: 38,
      height: 38,
      child: IconButton(
        onPressed: onTap,
        tooltip: icon == Icons.edit_outlined
            ? 'Modifier'
            : 'Supprimer',
        padding: EdgeInsets.zero,
        icon: Icon(icon, size: 20, color: color),
        style: IconButton.styleFrom(
          backgroundColor: color.withValues(alpha: 0.09),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }
}
