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

  @override
  void initState() {
    super.initState();
    _loadData();
    DatabaseHelper.dataVersion.addListener(_loadData);
  }

  @override
  void dispose() {
    DatabaseHelper.dataVersion.removeListener(_loadData);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final rules = await _categoryService.getRulesWithCategory();
    final cats = await _categoryService.getAllCategories();
    if (!mounted) return;
    setState(() {
      _rules = rules;
      _allCategories = cats;
      _isLoading = false;
    });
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
    FocusManager.instance.primaryFocus?.unfocus();
    final activeCats = _activeCategories;
    if (activeCats.isEmpty) return;

    final keywordController = TextEditingController(
      text: existing?.rule.motCle ?? '',
    );
    int selectedCategoryId =
        existing?.rule.idCategorie ?? activeCats.first.idCategorie!;
    if (!activeCats.any((c) => c.idCategorie == selectedCategoryId)) {
      selectedCategoryId = activeCats.first.idCategorie!;
    }
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            existing == null ? 'Nouvelle règle' : 'Modifier la règle',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: keywordController,
                  decoration: InputDecoration(
                    labelText: 'Mot-clé *',
                    hintText: 'Ex : supermarche, uber, loyer',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Le mot-clé est obligatoire';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<int>(
                  initialValue: selectedCategoryId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Catégorie cible',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items: activeCats.map((c) {
                    final color = AppColors.fromHex(c.couleur);
                    return DropdownMenuItem<int>(
                      value: c.idCategorie,
                      child: Row(
                        children: [
                          Icon(iconFromName(c.icone), color: color, size: 18),
                          const SizedBox(width: 8),
                          Text(c.nomCategorie),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => selectedCategoryId = value);
                    }
                  },
                ),
              ],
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
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                FocusManager.instance.primaryFocus?.unfocus();
                try {
                  if (existing == null) {
                    await _categoryService.addRule(
                      CategoryRule(
                        motCle: keywordController.text,
                        idCategorie: selectedCategoryId,
                      ),
                    );
                  } else {
                    await _categoryService.updateRule(
                      CategoryRule(
                        idRegle: existing.rule.idRegle,
                        motCle: keywordController.text,
                        idCategorie: selectedCategoryId,
                      ),
                    );
                  }
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  if (!ctx.mounted) return;
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(
                      content: Text(
                        e.toString().replaceFirst('Invalid argument(s): ', ''),
                      ),
                      backgroundColor: AppColors.expense,
                    ),
                  );
                }
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    keywordController.dispose();

    if (saved == true && mounted) {
      await _loadData();
    }
  }

  Future<void> _deleteRule(RuleDetail detail) async {
    final id = detail.rule.idRegle;
    if (id == null) return;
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
  }

  Future<void> _restoreDefaults() async {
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
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        title: const Text('Règles de classification'),
        actions: [
          IconButton(
            tooltip: 'Nouvelle catégorie',
            onPressed: _openAddCategoryDialog,
            icon: const Icon(Icons.create_new_folder_outlined),
          ),
          IconButton(
            tooltip: 'Restaurer les règles par défaut',
            onPressed: _restoreDefaults,
            icon: const Icon(Icons.restore_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Rechercher un mot-clé ou une catégorie...',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppColors.cyan,
                ),
                filled: true,
                fillColor: cardColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: borderColor),
                ),
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.emerald),
                  )
                : entries.isEmpty
                ? Center(
                    child: Text(
                      'Aucune règle trouvée',
                      style: TextStyle(color: textSecondary),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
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
                              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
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
                                      onPressed: () => _deleteRule(item),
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
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openRuleDialog(),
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