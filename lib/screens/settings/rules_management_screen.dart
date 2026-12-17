
import 'package:flutter/material.dart';

import '../../database/database_helper.dart';
import '../../models/category.dart';
import '../../models/category_rule.dart';
import '../../services/category_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/category_icons.dart';

/// Écran de gestion des règles mot-clé -> catégorie.
class RulesManagementScreen extends StatefulWidget {
  const RulesManagementScreen({super.key});

  @override
  State<RulesManagementScreen> createState() =>
      _RulesManagementScreenState();
}

class _RulesManagementScreenState
    extends State<RulesManagementScreen> {
  final CategoryService _categoryService = CategoryService();
  final TextEditingController _searchController =
  TextEditingController();

  List<RuleDetail> _rules = [];
  List<Category> _activeCategories = [];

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

  /// Recharge les données lorsque SQLite change.
  void _onDataChanged() {
    if (!mounted || _isRuleDialogOpen) return;
    _loadData();
  }

  /// Charge les règles et les catégories.
  Future<void> _loadData() async {
    final request = ++_loadRequest;

    try {
      final rules =
      await _categoryService.getRulesWithCategory();

      final categories =
      await _categoryService.getActiveCategories();

      if (!mounted || request != _loadRequest) return;

      setState(() {
        _rules = rules;
        _activeCategories = categories;
        _isLoading = false;
      });
    } catch (e, stackTrace) {
      debugPrint('Erreur chargement des règles : $e');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted || request != _loadRequest) return;

      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors du chargement : $e'),
          backgroundColor: AppColors.expense,
        ),
      );
    }
  }

  /// Filtre les règles selon le mot-clé ou la catégorie.
  List<RuleDetail> get _filteredRules {
    final query = _searchController.text.trim().toLowerCase();

    if (query.isEmpty) return _rules;

    return _rules.where((rule) {
      return rule.rule.motCle.toLowerCase().contains(query) ||
          rule.nomCategorie.toLowerCase().contains(query);
    }).toList();
  }

  /// Ouvre le formulaire d'ajout ou de modification.
  Future<void> _openRuleDialog({
    RuleDetail? existing,
  }) async {
    if (_isRuleDialogOpen) return;

    if (_activeCategories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Aucune catégorie active disponible.',
          ),
        ),
      );
      return;
    }

    _isRuleDialogOpen = true;

    try {
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return RuleDialog(
            categories: List<Category>.of(_activeCategories),
            existing: existing,
            categoryService: _categoryService,
          );
        },
      );

      if (!mounted) return;

      if (saved == true) {
        await _loadData();
      }
    } finally {
      if (mounted) {
        _isRuleDialogOpen = false;
      }
    }
  }

  /// Supprime une règle.
  Future<void> _deleteRule(RuleDetail detail) async {
    if (_isDeleting) return;

    final id = detail.rule.idRegle;
    if (id == null) return;

    setState(() {
      _isDeleting = true;
    });

    try {
      await _categoryService.deleteRule(id);

      if (!mounted) return;

      await _loadData();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Règle "${detail.rule.motCle}" supprimée',
          ),
          backgroundColor: AppColors.emerald,
        ),
      );
    } catch (e, stackTrace) {
      debugPrint('Erreur suppression règle : $e');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur de suppression : $e'),
          backgroundColor: AppColors.expense,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isDeleting = false;
        });
      }
    }
  }

  /// Restaure les règles par défaut.
  Future<void> _restoreDefaults() async {
    if (_isRestoring) return;

    setState(() {
      _isRestoring = true;
    });

    try {
      await _categoryService.initializeDefaultRules();

      if (!mounted) return;

      await _loadData();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Règles par défaut vérifiées'),
          backgroundColor: AppColors.emerald,
        ),
      );
    } catch (e, stackTrace) {
      debugPrint('Erreur restauration règles : $e');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur de restauration : $e'),
          backgroundColor: AppColors.expense,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isRestoring = false;
        });
      }
    }
  }

  /// Barre de recherche intégrée dans le header.
  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      onChanged: (_) {
        if (mounted) {
          setState(() {});
        }
      },
      style: const TextStyle(
        color: AppColors.textPrimary,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        hintText: 'Rechercher un mot-clé ou une catégorie...',
        hintStyle: TextStyle(
          color: AppColors.textSecondary.withValues(alpha: 0.85),
          fontSize: 13,
        ),
        prefixIcon: const Icon(
          Icons.search_rounded,
          color: AppColors.cyan,
          size: 22,
        ),
        filled: true,
        fillColor: AppColors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: AppColors.white.withValues(alpha: 0.35),
          ),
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

  /// Header avec le même design que l'écran History.
  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.navy,
            AppColors.headerEnd,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          // Halo lumineux décoratif.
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
              padding: const EdgeInsets.fromLTRB(
                20,
                12,
                20,
                22,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Retour',
                        onPressed: () {
                          if (Navigator.canPop(context)) {
                            Navigator.pop(context);
                          }
                        },
                        icon: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: AppColors.white,
                          size: 21,
                        ),
                      ),

                      const SizedBox(width: 4),
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: AppColors.white.withValues(
                            alpha: 0.12,
                          ),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: AppColors.white.withValues(
                              alpha: 0.15,
                            ),
                          ),
                        ),
                        child: const Icon(
                          Icons.rule_folder_rounded,
                          color: AppColors.emerald,
                          size: 25,
                        ),
                      ),

                      const SizedBox(width: 13),

                      const Expanded(
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Règles de classification',
                              style: TextStyle(
                                color: AppColors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 3),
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

                      Material(
                        color: AppColors.white.withValues(
                          alpha: 0.12,
                        ),
                        borderRadius: BorderRadius.circular(13),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(13),
                          onTap: _isRestoring
                              ? null
                              : _restoreDefaults,
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: Center(
                              child: _isRestoring
                                  ? const SizedBox(
                                width: 20,
                                height: 20,
                                child:
                                CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.white,
                                ),
                              )
                                  : const Icon(
                                Icons.restore_rounded,
                                color: AppColors.white,
                                size: 23,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),

                  _buildSearchField(),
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
    final filtered = _filteredRules;

    return Scaffold(
      backgroundColor: AppColors.headerEnd,
      body: Column(
        children: [
          _buildHeader(),

          Expanded(
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
              ),
              child: _isLoading
                  ? const Center(
                child: CircularProgressIndicator(
                  color: AppColors.emerald,
                ),
              )
                  : filtered.isEmpty
                  ? const Center(
                child: Text(
                  'Aucune règle trouvée',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                  ),
                ),
              )
                  : ListView.separated(
                padding: const EdgeInsets.fromLTRB(
                  16,
                  20,
                  16,
                  90,
                ),
                itemCount: filtered.length,
                separatorBuilder: (_, __) =>
                const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final item = filtered[index];
                  final color =
                  AppColors.fromHex(item.couleur);

                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius:
                      BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor:
                          color.withValues(alpha: 0.14),
                          child: Icon(
                            iconFromName(item.icone),
                            color: color,
                            size: 18,
                          ),
                        ),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.rule.motCle,
                                style: const TextStyle(
                                  color:
                                  AppColors.textPrimary,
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
                            ],
                          ),
                        ),

                        IconButton(
                          tooltip: 'Modifier',
                          onPressed: () {
                            _openRuleDialog(
                              existing: item,
                            );
                          },
                          icon: const Icon(
                            Icons.edit_outlined,
                            color:
                            AppColors.electricBlue,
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
                          ),
                        ),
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
        onPressed: _isLoading
            ? null
            : () => _openRuleDialog(),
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

/// Dialogue indépendant pour ajouter ou modifier une règle.
class RuleDialog extends StatefulWidget {
  final List<Category> categories;
  final RuleDetail? existing;
  final CategoryService categoryService;

  const RuleDialog({
    super.key,
    required this.categories,
    required this.categoryService,
    this.existing,
  });

  @override
  State<RuleDialog> createState() => _RuleDialogState();
}

class _RuleDialogState extends State<RuleDialog> {
  final GlobalKey<FormState> _formKey =
  GlobalKey<FormState>();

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

    final categoryExists = widget.categories.any(
          (category) =>
      category.idCategorie == _selectedCategoryId,
    );

    if (!categoryExists) {
      _selectedCategoryId =
      widget.categories.first.idCategorie!;
    }
  }

  @override
  void dispose() {
    _keywordController.dispose();
    super.dispose();
  }

  /// Enregistre la nouvelle règle ou les modifications.
  Future<void> _saveRule() async {
    if (_saving) return;

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
    });

    try {
      final keyword = _keywordController.text.trim();

      if (widget.existing == null) {
        await widget.categoryService.addRule(
          CategoryRule(
            motCle: keyword,
            idCategorie: _selectedCategoryId,
          ),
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
    } catch (e, stackTrace) {
      debugPrint('Erreur sauvegarde règle : $e');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() {
        _saving = false;
      });

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Erreur lors de l’enregistrement : $e',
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
      backgroundColor: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),

      title: Text(
        widget.existing == null
            ? 'Nouvelle règle'
            : 'Modifier la règle',
        style: const TextStyle(
          color: AppColors.navy,
          fontWeight: FontWeight.bold,
          fontSize: 18,
        ),
      ),

      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _keywordController,
              autofocus: true,
              enabled: !_saving,
              style: const TextStyle(
                color: Colors.black,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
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
                final color =
                AppColors.fromHex(category.couleur);

                return DropdownMenuItem<int>(
                  value: category.idCategorie,
                  child: Row(
                    children: [
                      Icon(
                        iconFromName(category.icone),
                        color: color,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          category.nomCategorie,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.black,
                          ),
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
                  setState(() {
                    _selectedCategoryId = value;
                  });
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
              : () => Navigator.of(context).pop(false),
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
