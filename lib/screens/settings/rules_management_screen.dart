import 'package:flutter/material.dart';

import '../../database/database_helper.dart';
import '../../models/category.dart';
import '../../models/category_rule.dart';
import '../../services/category_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/category_icons.dart';

/// Écran de gestion des règles mot-clé -> catégorie pour ClassificationService.
class RulesManagementScreen extends StatefulWidget {
  const RulesManagementScreen({super.key});

  @override
  State<RulesManagementScreen> createState() => _RulesManagementScreenState();
}

class _RulesManagementScreenState extends State<RulesManagementScreen> {
  final CategoryService _categoryService = CategoryService();
  final TextEditingController _searchController = TextEditingController();

  List<RuleDetail> _rules = [];
  List<Category> _activeCategories = [];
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
    final cats = await _categoryService.getActiveCategories();
    if (!mounted) return;
    setState(() {
      _rules = rules;
      _activeCategories = cats;
      _isLoading = false;
    });
  }

  List<RuleDetail> get _filteredRules {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return _rules;
    return _rules.where((r) {
      return r.rule.motCle.toLowerCase().contains(q) ||
          r.nomCategorie.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _openRuleDialog({RuleDetail? existing}) async {
    if (_activeCategories.isEmpty) return;

    final keywordController = TextEditingController(
      text: existing?.rule.motCle ?? '',
    );
    int selectedCategoryId =
        existing?.rule.idCategorie ?? _activeCategories.first.idCategorie!;
    if (!_activeCategories.any((c) => c.idCategorie == selectedCategoryId)) {
      selectedCategoryId = _activeCategories.first.idCategorie!;
    }
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            existing == null ? 'Nouvelle règle' : 'Modifier la règle',
            style: const TextStyle(
              color: AppColors.navy,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),

        

          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: keywordController,
                  autofocus: true,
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
                  items: _activeCategories.map((c) {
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
              onPressed: () => Navigator.pop(ctx, false),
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
                      content: Text('Erreur (mot-clé déjà existant ?) : $e'),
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
    await _categoryService.restoreDefaultRules();
    if (!mounted) return;
    await _loadData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Règles par défaut vérifiées'),
        backgroundColor: AppColors.emerald,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredRules;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        title: const Text('Règles de classification'),
        actions: [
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
                fillColor: AppColors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.emerald),
                  )
                : filtered.isEmpty
                ? const Center(
                    child: Text(
                      'Aucune règle trouvée',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      final color = AppColors.fromHex(item.couleur);
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: color.withValues(alpha: 0.14),
                              child: Icon(
                                iconFromName(item.icone),
                                color: color,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.rule.motCle,
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                  Text(
                                    item.nomCategorie,
                                    style: TextStyle(
                                      color: color,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    switch (item.rule.origine) {
                                      'defaut' => 'Règle par défaut',
                                      'utilisateur' => 'Règle personnalisée',
                                      'apprentissage' => 'Apprise après correction',
                                      _ => 'Autre origine',
                                    },
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 10,
                                    ),
                                  ),

                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Modifier',
                              onPressed: () => _openRuleDialog(existing: item),
                              icon: const Icon(
                                Icons.edit_outlined,
                                color: AppColors.electricBlue,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Supprimer',
                              onPressed: () => _deleteRule(item),
                              icon: const Icon(
                                Icons.delete_outline,
                                color: AppColors.expense,
                              ),
                            ),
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
