import 'package:flutter/material.dart';

import '../../database/database_helper.dart';
import '../../models/category.dart';
import '../../services/category_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/category_icons.dart';

/// Écran de gestion des catégories (ajout, modification, activation/désactivation).
class CategoriesManagementScreen extends StatefulWidget {
  const CategoriesManagementScreen({super.key});

  @override
  State<CategoriesManagementScreen> createState() =>
      _CategoriesManagementScreenState();
}

class _CategoriesManagementScreenState
    extends State<CategoriesManagementScreen> {
  final CategoryService _categoryService = CategoryService();
  List<Category> _categories = [];
  bool _isLoading = true;

  static const List<String> _availableIcons = [
    'directions_bus',
    'restaurant',
    'school',
    'home',
    'medical_services',
    'sports_esports',
    'shopping_bag',
    'receipt_long',
    'subscriptions',
    'spa',
    'family_restroom',
    'flight',
    'category',
  ];

  static const List<String> _availableColors = [
    '#2878F0',
    '#F5A623',
    '#08B9D5',
    '#00CFA5',
    '#F45B69',
    '#8B5CF6',
    '#16A675',
    '#718096',
  ];

  @override
  void initState() {
    super.initState();
    _loadCategories();
    DatabaseHelper.dataVersion.addListener(_loadCategories);
  }

  @override
  void dispose() {
    DatabaseHelper.dataVersion.removeListener(_loadCategories);
    super.dispose();
  }

  Future<void> _loadCategories() async {
    final cats = await _categoryService.getAllCategories();
    if (!mounted) return;
    setState(() {
      _categories = cats;
      _isLoading = false;
    });
  }

  Future<void> _openCategoryDialog({Category? existing}) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final nameController = TextEditingController(
      text: existing?.nomCategorie ?? '',
    );
    String selectedIcon = existing?.icone ?? _availableIcons.last;
    if (!_availableIcons.contains(selectedIcon)) {
      selectedIcon = _availableIcons.last;
    }
    String selectedColor = existing?.couleur ?? _availableColors.first;
    if (!_availableColors.contains(selectedColor)) {
      selectedColor = _availableColors.first;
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
            existing == null ? 'Nouvelle catégorie' : 'Modifier la catégorie',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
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
                  const SizedBox(height: 16),
                  const Text(
                    'Icône',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _availableIcons.map((iconName) {
                      final selected = selectedIcon == iconName;
                      final color = AppColors.fromHex(selectedColor);
                      return InkWell(
                        onTap: () =>
                            setDialogState(() => selectedIcon = iconName),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: selected
                                ? color.withValues(alpha: 0.18)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: selected ? color : AppColors.border,
                              width: selected ? 2 : 1,
                            ),
                          ),
                          child: Icon(
                            iconFromName(iconName),
                            color: selected ? color : AppColors.textSecondary,
                            size: 20,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Couleur',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: _availableColors.map((hex) {
                      final selected = selectedColor == hex;
                      final color = AppColors.fromHex(hex);
                      return GestureDetector(
                        onTap: () => setDialogState(() => selectedColor = hex),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: selected
                                  ? AppColors.navy
                                  : Colors.transparent,
                              width: 3,
                            ),
                          ),
                          child: selected
                              ? const Icon(
                                  Icons.check,
                                  color: Colors.white,
                                  size: 16,
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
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
                    await _categoryService.addCategory(
                      nom: nameController.text,
                      icone: selectedIcon,
                      couleur: selectedColor,
                    );
                  } else {
                    await _categoryService.updateCategory(
                      idCategorie: existing.idCategorie!,
                      nom: nameController.text,
                      icone: selectedIcon,
                      couleur: selectedColor,
                    );
                  }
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
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();

    if (saved == true && mounted) {
      await _loadCategories();
    }
  }

  Future<void> _toggleActive(Category category, bool value) async {
    if (category.idCategorie == null) return;
    try {
      await _categoryService.setCategoryActive(category.idCategorie!, value);
      await _loadCategories();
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

    return Scaffold(
      backgroundColor: AppColors.headerEnd,
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: Container(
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
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                      itemCount: _categories.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final cat = _categories[index];
                        final color = AppColors.fromHex(cat.couleur);

                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: color.withValues(alpha: 0.14),
                                child: Icon(
                                  iconFromName(cat.icone),
                                  color: color,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cat.nomCategorie,
                                      style: TextStyle(
                                        color: cat.active
                                            ? textPrimary
                                            : textSecondary,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        decoration: cat.active
                                            ? null
                                            : TextDecoration.lineThrough,
                                      ),
                                    ),
                                    Text(
                                      cat.active ? 'Active' : 'Désactivée',
                                      style: TextStyle(
                                        color: textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Modifier',
                                onPressed: () =>
                                    _openCategoryDialog(existing: cat),
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  color: AppColors.electricBlue,
                                ),
                              ),
                              Switch(
                                value: cat.active,
                                activeThumbColor: AppColors.emerald,
                                onChanged: (v) => _toggleActive(cat, v),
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
        onPressed: () => _openCategoryDialog(),
        backgroundColor: AppColors.emerald,
        foregroundColor: AppColors.navy,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Nouvelle catégorie',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.navy, AppColors.headerEnd],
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
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 22),
              child: Row(
                children: [
                  const BackButton(color: AppColors.white),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.category_rounded,
                    color: AppColors.white,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Catégories',
                      style: TextStyle(
                        color: AppColors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Actualiser',
                    onPressed: _loadCategories,
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: AppColors.white,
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
}