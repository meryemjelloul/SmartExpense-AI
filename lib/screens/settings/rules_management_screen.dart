import 'package:flutter/material.dart';

import '../../database/database_helper.dart';
import '../../models/category.dart';
import '../../models/category_rule.dart';
import '../../services/category_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/category_icons.dart';

/// Écran de gestion des règles regroupées par catégorie, avec ajout/activation
/// de catégorie et restauration confirmée des règles par défaut.
class RulesManagementScreen extends StatefulWidget {
  const RulesManagementScreen({super.key});

  @override
  State<RulesManagementScreen> createState() => _RulesManagementScreenState();
}

class _RulesManagementScreenState extends State<RulesManagementScreen> {
  final CategoryService _categoryService = CategoryService();
  final TextEditingController _searchController = TextEditingController();

  List<RuleDetail> _rules = [];
  List<Category> _allCategories = [];

  bool _isLoading = true;
  bool _isDeleting = false;
  bool _isRestoring = false;
  bool _isRuleDialogOpen = false;
  int _loadRequest = 0;

  @override
  void initState() {
    super.initState();
    DatabaseHelper.dataVersion.addListener(_onDataChanged);
    _loadData();
  }

  @override
  void dispose() {
    DatabaseHelper.dataVersion.removeListener(_onDataChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onDataChanged() {
    if (!mounted || _isRuleDialogOpen) return;
    _loadData();
  }

  Future<void> _loadData() async {
    final request = ++_loadRequest;
    try {
      final rules = await _categoryService.getRulesWithCategory();
      final cats = await _categoryService.getAllCategories();

      if (!mounted || request != _loadRequest) return;
      setState(() {
        _rules = rules;
        _allCategories = cats;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || request != _loadRequest) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors du chargement : $e'),
          backgroundColor: AppColors.expense,
        ),
      );
    }
  }

  List<Category> get _activeCategories =>
      _allCategories.where((c) => c.active).toList();

  List<RuleDetail> get _filteredRules {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return _rules;
    return _rules.where((r) {
      return r.rule.motCle.toLowerCase().contains(q) ||
          r.nomCategorie.toLowerCase().contains(q);
    }).toList();
  }

  Map<Category, List<RuleDetail>> _groupedRules(List<RuleDetail> filtered) {
    final byCategoryId = <int, List<RuleDetail>>{};
    for (final rule in filtered) {
      byCategoryId.putIfAbsent(rule.rule.idCategorie, () => []).add(rule);
    }

    final result = <Category, List<RuleDetail>>{};
    final query = _searchController.text.trim().toLowerCase();

    for (final cat in _allCategories) {
      final catRules = byCategoryId[cat.idCategorie] ?? const [];
      if (catRules.isNotEmpty ||
          (query.isNotEmpty && cat.nomCategorie.toLowerCase().contains(query))) {
        result[cat] = catRules;
      }
    }
    return result;
  }

  Future<void> _openAddCategoryDialog() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final nameController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Nouvelle catégorie',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: nameController,
            decoration: InputDecoration(
              labelText: 'Nom de la catégorie *',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) {
                return 'Le nom est obligatoire';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              FocusManager.instance.primaryFocus?.unfocus();
              Navigator.pop(ctx, false);
            },
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.navy,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              FocusManager.instance.primaryFocus?.unfocus();
              try {
                await _categoryService.addCategory(nom: nameController.text);
                if (ctx.mounted) Navigator.pop(ctx, true);
              } catch (e) {
                if (!ctx.mounted) return;
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(
                    content: Text('Erreur : $e'),
                    backgroundColor: AppColors.expense,
                  ),
                );
              }
            },
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
    nameController.dispose();

    if (created == true && mounted) {
      await _loadData();
    }
  }

  Future<void> _toggleCategoryActive(Category cat, bool value) async {
    if (cat.idCategorie == null) return;
    try {
      await _categoryService.setCategoryActive(cat.idCategorie!, value);
      await _loadData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Invalid argument(s): ', '')),
          backgroundColor: AppColors.expense,
        ),
      );
    }
  }

  Future<void> _openRuleDialog({RuleDetail? existing}) async {
    if (_isRuleDialogOpen) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final activeCats = _activeCategories;
    if (activeCats.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aucune catégorie active disponible.')),
      );
      return;
    }

    _isRuleDialogOpen = true;
    try {
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _RuleDialog(
          categories: List<Category>.of(activeCats),
          existing: existing,
          categoryService: _categoryService,
        ),
      );
      if (saved == true && mounted) {
        await _loadData();
      }
    } finally {
      if (mounted) {
        _isRuleDialogOpen = false;
      }
    }
  }

  Future<void> _deleteRule(RuleDetail detail) async {
    if (_isDeleting) return;
    final id = detail.rule.idRegle;
    if (id == null) return;

    setState(() => _isDeleting = true);
    try {
      await _categoryService.deleteRule(id);
      if (!mounted) return;
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Règle "${detail.rule.motCle}" supprimée'),
          backgroundColor: AppColors.emerald,
        ),
      );
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  Future<void> _restoreDefaults() async {
    if (_isRestoring) return;
    FocusManager.instance.primaryFocus?.unfocus();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Restaurer les règles par défaut ?'),
        content: const Text(
          'Les règles par défaut supprimées seront rétablies. '
          'Vos règles personnalisées et apprises seront conservées.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.navy,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restaurer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isRestoring = true);
    try {
      await _categoryService.restoreDefaultRules();
      if (!mounted) return;
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Règles par défaut restaurées'),
          backgroundColor: AppColors.emerald,
        ),
      );
    } finally {
      if (mounted) setState(() => _isRestoring = false);
    }
  }

  Widget _buildSearchField(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final fillColor = isDark ? theme.colorScheme.surface : AppColors.white;
    final hintColor = isDark
        ? theme.colorScheme.onSurfaceVariant
        : AppColors.textSecondary.withValues(alpha: 0.85);

    return TextField(
      controller: _searchController,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: 'Rechercher un mot-clé ou une catégorie...',
        hintStyle: TextStyle(color: hintColor, fontSize: 13),
        prefixIcon: const Icon(
          Icons.search_rounded,
          color: AppColors.cyan,
          size: 22,
        ),
        filled: true,
        fillColor: fillColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.navy, AppColors.headerEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -75,
            right: -55,
            child: Container(
              width: 210,
              height: 210,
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
              padding: const EdgeInsets.fromLTRB(12, 12, 16, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const BackButton(color: AppColors.white),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Règles de classification',
                              style: TextStyle(
                                color: AppColors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Gérez vos règles automatiques',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Nouvelle catégorie',
                        onPressed: _openAddCategoryDialog,
                        icon: const Icon(
                          Icons.create_new_folder_outlined,
                          color: AppColors.white,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Restaurer les règles par défaut',
                        onPressed: _isRestoring ? null : _restoreDefaults,
                        icon: _isRestoring
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.white,
                                ),
                              )
                            : const Icon(
                                Icons.restore_rounded,
                                color: AppColors.white,
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: _buildSearchField(context),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark
        ? theme.scaffoldBackgroundColor
        : AppColors.background;
    final cardColor = isDark ? theme.colorScheme.surface : AppColors.white;
    final borderColor = isDark
        ? theme.colorScheme.outlineVariant
        : AppColors.border;
    final textPrimary = isDark
        ? theme.colorScheme.onSurface
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? theme.colorScheme.onSurfaceVariant
        : AppColors.textSecondary;

    final filtered = _filteredRules;
    final grouped = _groupedRules(filtered);
    final entries = grouped.entries.toList();

    return Scaffold(
      backgroundColor: AppColors.headerEnd,
      body: Column(
        children: [
          _buildHeader(context),
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
              ),
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.emerald,
                      ),
                    )
                  : entries.isEmpty
                  ? Center(
                      child: Text(
                        'Aucune règle trouvée',
                        style: TextStyle(color: textSecondary),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 90),
                      itemCount: entries.length,
                      itemBuilder: (context, groupIndex) {
                        final category = entries[groupIndex].key;
                        final catRules = entries[groupIndex].value;
                        final catColor = AppColors.fromHex(category.couleur);

                        return Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  10,
                                  8,
                                  10,
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 17,
                                      backgroundColor: catColor.withValues(
                                        alpha: 0.14,
                                      ),
                                      child: Icon(
                                        iconFromName(category.icone),
                                        color: catColor,
                                        size: 18,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            category.nomCategorie,
                                            style: TextStyle(
                                              color: textPrimary,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                          ),
                                          Text(
                                            '${catRules.length} règle(s) · ${category.active ? 'Active' : 'Désactivée'}',
                                            style: TextStyle(
                                              color: textSecondary,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Switch(
                                      value: category.active,
                                      activeThumbColor: AppColors.emerald,
                                      onChanged: (v) =>
                                          _toggleCategoryActive(category, v),
                                    ),
                                  ],
                                ),
                              ),
                              if (catRules.isNotEmpty)
                                Divider(height: 1, color: borderColor),
                              ...catRules.map((item) {
                                final originLabel = switch (item.rule.origine) {
                                  'defaut' => 'Règle par défaut',
                                  'utilisateur' => 'Règle personnalisée',
                                  'apprentissage' => 'Apprise après correction',
                                  _ => 'Autre origine',
                                };
                                return ListTile(
                                  dense: true,
                                  title: Text(
                                    item.rule.motCle,
                                    style: TextStyle(
                                      color: textPrimary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                  subtitle: Text(
                                    originLabel,
                                    style: TextStyle(
                                      color: textSecondary,
                                      fontSize: 11,
                                    ),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Modifier',
                                        onPressed: () =>
                                            _openRuleDialog(existing: item),
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          color: AppColors.electricBlue,
                                          size: 20,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Supprimer',
                                        onPressed: _isDeleting
                                            ? null
                                            : () => _deleteRule(item),
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          color: AppColors.expense,
                                          size: 20,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isLoading ? null : () => _openRuleDialog(),
        backgroundColor: AppColors.emerald,
        foregroundColor: AppColors.navy,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Nouvelle règle',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

class _RuleDialog extends StatefulWidget {
  final List<Category> categories;
  final RuleDetail? existing;
  final CategoryService categoryService;

  const _RuleDialog({
    required this.categories,
    required this.categoryService,
    this.existing,
  });

  @override
  State<_RuleDialog> createState() => _RuleDialogState();
}

class _RuleDialogState extends State<_RuleDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _keywordController;
  late int _selectedCategoryId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _keywordController = TextEditingController(
      text: widget.existing?.rule.motCle ?? '',
    );
    _selectedCategoryId =
        widget.existing?.rule.idCategorie ??
        widget.categories.first.idCategorie!;
    if (!widget.categories.any((c) => c.idCategorie == _selectedCategoryId)) {
      _selectedCategoryId = widget.categories.first.idCategorie!;
    }
  }

  @override
  void dispose() {
    _keywordController.dispose();
    super.dispose();
  }

  Future<void> _saveRule() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();

    setState(() => _saving = true);

    try {
      final keyword = _keywordController.text.trim();
      if (widget.existing == null) {
        await widget.categoryService.addRule(
          CategoryRule(motCle: keyword, idCategorie: _selectedCategoryId),
        );
      } else {
        await widget.categoryService.updateRule(
          CategoryRule(
            idRegle: widget.existing!.rule.idRegle,
            motCle: keyword,
            idCategorie: _selectedCategoryId,
          ),
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              e.toString().replaceFirst('Invalid argument(s): ', ''),
            ),
            backgroundColor: AppColors.expense,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        widget.existing == null ? 'Nouvelle règle' : 'Modifier la règle',
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _keywordController,
              enabled: !_saving,
              decoration: InputDecoration(
                labelText: 'Mot-clé *',
                hintText: 'Ex : supermarche, uber, loyer',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Le mot-clé est obligatoire';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<int>(
              initialValue: _selectedCategoryId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Catégorie cible',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              items: widget.categories.map((category) {
                final color = AppColors.fromHex(category.couleur);
                return DropdownMenuItem<int>(
                  value: category.idCategorie,
                  child: Row(
                    children: [
                      Icon(iconFromName(category.icone), color: color, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          category.nomCategorie,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
              onChanged: _saving
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() => _selectedCategoryId = value);
                      }
                    },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving
              ? null
              : () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  Navigator.of(context).pop(false);
                },
          child: const Text('Annuler'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.navy,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: _saving ? null : _saveRule,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Enregistrer'),
        ),
      ],
    );
  }
}