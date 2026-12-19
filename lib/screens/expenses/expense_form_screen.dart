import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/category.dart';
import '../../models/classification_result.dart';
import '../../models/expense.dart';
import '../../services/category_service.dart';
import '../../services/classification_service.dart';
import '../../services/learning_service.dart';
import '../../services/preferences_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/category_icons.dart';
import '../../utils/text_normalizer.dart';
import '../../widgets/category_picker.dart';
import '../../widgets/category_suggestion_card.dart';

class ExpenseFormScreen extends StatefulWidget {
  final Expense? expense;
  final Future<void> Function(Expense expense)? onPersist;

  const ExpenseFormScreen({super.key, this.expense, this.onPersist});

  @override
  State<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends State<ExpenseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _amountController = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  int? _selectedCategoryId;
  bool _categoryModified = false;
  ClassificationResult? _classificationResult;
  ClassificationResult? _initialProposal;
  bool _isLoadingCategories = true;
  bool _isClassifying = false;
  bool _isSaving = false;
  String _initialDescription = '';
  int _classificationRequestId = 0;
  Timer? _debounceTimer;

  final ClassificationService _classificationService = ClassificationService();
  final CategoryService _categoryService = CategoryService();

  List<Category> _categories = [];

  static const List<String> _quickIcons = [
    'category',
    'restaurant',
    'directions_bus',
    'school',
    'shopping_bag',
    'medical_services',
    'sports_esports',
    'flight',
    'home',
    'subscriptions',
    'spa',
    'family_restroom',
  ];

  static const List<String> _quickColors = [
    '#2878F0',
    '#00CFA5',
    '#F5A623',
    '#08B9D5',
    '#F45B69',
    '#8B5CF6',
    '#EC4899',
    '#14B8A6',
  ];

  @override
  void initState() {
    super.initState();

    if (widget.expense != null) {
      _initialDescription = widget.expense!.description.trim();
      _descriptionController.text = widget.expense!.description;
      _amountController.text = widget.expense!.montant.toString();
      _selectedDate = DateTime.parse(widget.expense!.dateDepense);
      _selectedCategoryId = widget.expense!.idCategorie;
      _categoryModified = widget.expense!.categorieModifiee;
    }

    _descriptionController.addListener(_onDescriptionChanged);
    _loadCategories();
  }

  Future<void> _loadCategories({int? selectCategoryId}) async {
    try {
      final loaded = await _categoryService.getActiveCategories();
      final categories = List<Category>.from(loaded);

      if (widget.expense != null &&
          !categories.any(
            (c) => c.idCategorie == widget.expense!.idCategorie,
          )) {
        categories.add(
          Category(
            idCategorie: widget.expense!.idCategorie,
            nomCategorie:
                widget.expense!.nomCategorie ??
                'Catégorie #${widget.expense!.idCategorie}',
            icone: widget.expense!.icone,
            couleur: widget.expense!.couleur,
            active: false,
          ),
        );
      }

      if (!mounted) return;

      setState(() {
        _categories = categories;
        _isLoadingCategories = false;
        if (selectCategoryId != null &&
            categories.any((c) => c.idCategorie == selectCategoryId)) {
          _selectedCategoryId = selectCategoryId;
          _categoryModified = true;
        } else if (_selectedCategoryId == null && categories.isNotEmpty) {
          _selectedCategoryId = _defaultCategoryId(categories);
        }
      });

      if (widget.expense == null &&
          !_categoryModified &&
          _descriptionController.text.trim().isNotEmpty) {
        await _classifyDescription(_descriptionController.text.trim());
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingCategories = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur de chargement des catégories : $e'),
          backgroundColor: AppColors.expense,
        ),
      );
    }
  }

  int? _defaultCategoryId(List<Category> categories) {
    for (final c in categories) {
      if (c.nomCategorie.toLowerCase() == 'autres') {
        return c.idCategorie;
      }
    }
    return categories.isNotEmpty ? categories.first.idCategorie : null;
  }

  void _onDescriptionChanged() {
    if (_categoryModified) return;

    final description = _descriptionController.text.trim();
    if (widget.expense != null && description == _initialDescription) {
      return;
    }

    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      _classifyDescription(description);
    });
  }

  Future<void> _classifyDescription(
    String description, {
    bool force = false,
  }) async {
    if (!mounted || _categoryModified) return;
    if (!force && !(await PreferencesService.isAutoClassifyEnabled())) return;
    if (!mounted || _categoryModified) return;

    final requestId = ++_classificationRequestId;

    if (description.isEmpty) {
      final fallbackId = _defaultCategoryId(_categories);
      if (!mounted) return;
      setState(() {
        if (fallbackId != null) _selectedCategoryId = fallbackId;
        _classificationResult = null;
        _initialProposal = null;
        _isClassifying = false;
      });
      return;
    }

    setState(() => _isClassifying = true);
    final result = await _classificationService.classify(description);
    if (!mounted ||
        _categoryModified ||
        requestId != _classificationRequestId ||
        _descriptionController.text.trim() != description) {
      return;
    }

    if (result == null) {
      setState(() => _isClassifying = false);
      return;
    }

    final resolvedId = _categories.any(
      (c) => c.idCategorie == result.idCategorie,
    )
        ? result.idCategorie
        : _defaultCategoryId(_categories);

    setState(() {
      if (resolvedId != null) _selectedCategoryId = resolvedId;
      _classificationResult = result;
      _initialProposal = result;
      _isClassifying = false;
    });
  }

  Future<void> _reclassifyManually() async {
    setState(() => _categoryModified = false);
    await _classifyDescription(_descriptionController.text.trim(), force: true);
  }

  Future<void> _createCategoryFromForm() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final nameController = TextEditingController();
    final dialogFormKey = GlobalKey<FormState>();
    String selectedIcon = _quickIcons.first;
    String selectedColor = _quickColors.first;

    final newId = await showDialog<int?>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Nouvelle catégorie',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          content: SingleChildScrollView(
            child: Form(
              key: dialogFormKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: nameController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: 'Nom de la catégorie *',
                      hintText: 'Ex : Voyages, Cadeaux...',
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
                  const SizedBox(height: 14),
                  const Text(
                    'Icône',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _quickIcons.map((iconName) {
                      final selected = selectedIcon == iconName;
                      final color = AppColors.fromHex(selectedColor);
                      return InkWell(
                        onTap: () =>
                            setDialogState(() => selectedIcon = iconName),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: selected
                                ? color.withValues(alpha: 0.16)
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
                  const SizedBox(height: 14),
                  const Text(
                    'Couleur',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: _quickColors.map((hex) {
                      final selected = selectedColor == hex;
                      final color = AppColors.fromHex(hex);
                      return GestureDetector(
                        onTap: () => setDialogState(() => selectedColor = hex),
                        child: Container(
                          width: 30,
                          height: 30,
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
                Navigator.pop(ctx, null);
              },
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navy,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                if (!dialogFormKey.currentState!.validate()) return;
                FocusManager.instance.primaryFocus?.unfocus();
                try {
                  final createdId = await _categoryService.addCategory(
                    nom: nameController.text,
                    icone: selectedIcon,
                    couleur: selectedColor,
                  );
                  if (ctx.mounted) Navigator.pop(ctx, createdId);
                } catch (e) {
                  if (!ctx.mounted) return;
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(
                      content: Text('Impossible d\'ajouter : $e'),
                      backgroundColor: AppColors.expense,
                    ),
                  );
                }
              },
              child: const Text('Créer'),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();

    if (newId != null && mounted) {
      await _loadCategories(selectCategoryId: newId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nouvelle catégorie créée et sélectionnée'),
          backgroundColor: AppColors.emerald,
        ),
      );
    }
  }

  Future<void> _selectDate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final today = DateUtils.dateOnly(DateTime.now());
    final firstDate = DateTime(2000);

    DateTime initialDate = DateUtils.dateOnly(_selectedDate);
    if (initialDate.isAfter(today)) initialDate = today;
    if (initialDate.isBefore(firstDate)) initialDate = firstDate;

    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: today,
      helpText: 'Choisir la date de la dépense',
      cancelText: 'Annuler',
      confirmText: 'Confirmer',
    );

    if (date != null && mounted) {
      setState(() => _selectedDate = date);
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  Category? get _selectedCategory {
    if (_categories.isEmpty) return null;
    return _categories.firstWhere(
      (category) => category.idCategorie == _selectedCategoryId,
      orElse: () => _categories.last,
    );
  }

  String? _validateDescription(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Veuillez saisir une description';
    }
    if (value.trim().length < 2) return 'Minimum 2 caractères';
    if (value.trim().length > 100) return 'Maximum 100 caractères';
    return null;
  }

  String? _validateAmount(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Veuillez saisir un montant';
    }

    final normalized = value.trim().replaceAll(' ', '').replaceAll(',', '.');
    final regex = RegExp(r'^\d+(\.\d{1,2})?$');

    if (!regex.hasMatch(normalized)) {
      return 'Montant invalide (exemple : 25,50)';
    }

    final amount = double.tryParse(normalized);
    if (amount == null || !amount.isFinite || amount <= 0) {
      return 'Le montant doit être strictement supérieur à zéro';
    }
    return null;
  }

  String? _validateDate() {
    if (DateUtils.dateOnly(_selectedDate).isAfter(
      DateUtils.dateOnly(DateTime.now()),
    )) {
      return 'La date ne peut pas être dans le futur';
    }
    return null;
  }

  Future<void> _promptLearningAfterSave({
    required String description,
    required Category finalCategory,
  }) async {
    final candidates = await LearningService.shared.extractCandidateKeywords(
      description,
    );
    if (!mounted) return;

    final normalizedDesc = normalizeText(description);
    final keywordController = TextEditingController(
      text: candidates.isNotEmpty ? candidates.first : '',
    );
    String? errorText;

    final chosenKeyword = await showDialog<String?>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Mémoriser cette correction ?',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Vous avez classé "$description" dans "${finalCategory.nomCategorie}". '
                  'Choisissez un mot-clé présent dans cette description pour le retenir :',
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 12),
                if (candidates.isNotEmpty) ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: candidates.map((word) {
                      final selected =
                          normalizeText(keywordController.text) == word;
                      return ChoiceChip(
                        label: Text(word),
                        selected: selected,
                        onSelected: (_) {
                          setDialogState(() {
                            keywordController.text = word;
                            errorText = null;
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                ] else
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Aucun nouveau mot-clé pertinent détecté. Vous pouvez néanmoins enregistrer la correction pour le modèle.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                TextField(
                  controller: keywordController,
                  decoration: InputDecoration(
                    labelText: 'Mot-clé issu de la description',
                    hintText: 'Ex : mot présent dans la description',
                    errorText: errorText,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                FocusManager.instance.primaryFocus?.unfocus();
                Navigator.pop(ctx, null);
              },
              child: const Text('Ignorer la règle'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navy,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                final kw = normalizeText(keywordController.text);
                if (kw.length < 2) {
                  setDialogState(
                    () => errorText =
                        'Saisissez un mot-clé d\'au moins 2 lettres',
                  );
                  return;
                }
                final inDesc = RegExp(
                  '(^| )${RegExp.escape(kw)}( |\$)',
                ).hasMatch(normalizedDesc);
                if (!inDesc) {
                  setDialogState(
                    () => errorText =
                        'Le mot-clé doit provenir de la description saisie',
                  );
                  return;
                }
                FocusManager.instance.primaryFocus?.unfocus();
                Navigator.pop(ctx, kw);
              },
              child: const Text('Mémoriser'),
            ),
          ],
        ),
      ),
    );
    keywordController.dispose();

    await LearningService.shared.saveCorrection(
      description: description,
      idCategorie: finalCategory.idCategorie!,
      selectedKeyword: chosenKeyword,
    );
  }

  Future<void> _saveExpense() async {
    if (_isSaving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (!_formKey.currentState!.validate()) return;

    final dateError = _validateDate();
    if (dateError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(dateError), backgroundColor: AppColors.expense),
      );
      return;
    }

    final categoryExists = _categories.any(
      (category) => category.idCategorie == _selectedCategoryId,
    );

    if (!categoryExists || _selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Veuillez choisir une catégorie valide')),
      );
      return;
    }

    final montant = double.parse(
      _amountController.text.trim().replaceAll(' ', '').replaceAll(',', '.'),
    );
    final cleanDescription = _descriptionController.text.trim();

    final expense = Expense(
      idDepense: widget.expense?.idDepense,
      description: cleanDescription,
      montant: montant,
      dateDepense:
          '${_selectedDate.year}-'
          '${_selectedDate.month.toString().padLeft(2, '0')}-'
          '${_selectedDate.day.toString().padLeft(2, '0')}',
      idCategorie: _selectedCategoryId!,
      categorieModifiee: _categoryModified,
    );

    if (widget.onPersist == null) {
      Navigator.pop(context, expense);
      return;
    }

    setState(() => _isSaving = true);
    try {
      await widget.onPersist!(expense);
      if (!mounted) return;

      final shouldLearn =
          _categoryModified &&
          _initialProposal != null &&
          _selectedCategoryId != _initialProposal!.idCategorie &&
          _selectedCategory != null;

      if (shouldLearn) {
        await _promptLearningAfterSave(
          description: cleanDescription,
          finalCategory: _selectedCategory!,
        );
      }

      if (!mounted) return;
      Navigator.pop(context, expense);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de l’enregistrement : $e'),
          backgroundColor: AppColors.expense,
        ),
      );
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _descriptionController.removeListener(_onDescriptionChanged);
    _descriptionController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Widget _buildHeader(bool isEditing) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.navy, Color(0xFF123C70), AppColors.emerald],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -60,
            top: -45,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Colors.white.withValues(alpha: 0.18),
                    Colors.white.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Text(
                          isEditing
                              ? 'Modifier une dépense'
                              : 'Nouvelle dépense',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Container(
                        width: 48,
                        height: 48,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Image.asset(
                          'assets/images/icon0.png',
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) {
                            return const Icon(
                              Icons.account_balance_wallet_rounded,
                              color: Colors.white,
                              size: 27,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 17),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      isEditing
                          ? 'Modifiez les informations de votre dépense.'
                          : 'Enregistrez et suivez vos dépenses.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.82),
                        fontSize: 13,
                      ),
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

  Widget _sectionLabel(String title, IconData icon, Color textColor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 19, color: AppColors.electricBlue),
          const SizedBox(width: 9),
          Text(
            title,
            style: TextStyle(
              color: textColor,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(
    BuildContext context,
    String hint,
    IconData icon,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final fillColor = isDark ? theme.colorScheme.surface : Colors.white;
    final borderColor = isDark
        ? theme.colorScheme.outlineVariant
        : AppColors.border;
    final secondaryColor = isDark
        ? theme.colorScheme.onSurfaceVariant
        : AppColors.textSecondary;

    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: secondaryColor.withValues(alpha: 0.75),
        fontSize: 14,
      ),
      prefixIcon: Icon(icon, color: AppColors.cyan, size: 22),
      filled: true,
      fillColor: fillColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 19),
      errorStyle: const TextStyle(fontSize: 11),
      counterStyle: TextStyle(color: secondaryColor, fontSize: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(color: AppColors.cyan, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(color: AppColors.expense),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(color: AppColors.expense, width: 1.5),
      ),
    );
  }

  Widget _buildDateField(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardColor = isDark ? theme.colorScheme.surface : Colors.white;
    final borderColor = isDark
        ? theme.colorScheme.outlineVariant
        : AppColors.border;
    final primaryColor = isDark
        ? theme.colorScheme.onSurface
        : AppColors.textPrimary;
    final secondaryColor = isDark
        ? theme.colorScheme.onSurfaceVariant
        : AppColors.textSecondary;

    return InkWell(
      onTap: _selectDate,
      borderRadius: BorderRadius.circular(17),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 16),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Container(
              height: 42,
              width: 42,
              decoration: BoxDecoration(
                color: AppColors.cyan.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(
                Icons.calendar_month_rounded,
                color: AppColors.cyan,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _formatDate(_selectedDate),
                    style: TextStyle(
                      color: primaryColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Appuyez pour modifier la date',
                    style: TextStyle(color: secondaryColor, fontSize: 11),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              color: secondaryColor,
              size: 25,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSaveButton(bool isEditing) {
    return Container(
      width: double.infinity,
      height: 58,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.navy, Color(0xFF087D88), AppColors.emerald],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.emerald.withValues(alpha: 0.23),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isSaving ? null : _saveExpense,
          borderRadius: BorderRadius.circular(18),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_isSaving)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              else
                Icon(
                  isEditing
                      ? Icons.save_rounded
                      : Icons.add_circle_outline_rounded,
                  color: Colors.white,
                  size: 23,
                ),
              const SizedBox(width: 11),
              Text(
                isEditing
                    ? 'Enregistrer les modifications'
                    : 'Enregistrer la dépense',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.expense != null;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? theme.scaffoldBackgroundColor : AppColors.background;
    final textPrimary = isDark
        ? theme.colorScheme.onSurface
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? theme.colorScheme.onSurfaceVariant
        : AppColors.textSecondary;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: isDark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: bgColor,
        body: Column(
          children: [
            _buildHeader(isEditing),
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                ),
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 30),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionLabel(
                          'Description',
                          Icons.edit_note_rounded,
                          textPrimary,
                        ),
                        TextFormField(
                          controller: _descriptionController,
                          maxLength: 100,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.next,
                          decoration: _inputDecoration(
                            context,
                            'Ex : Taxi vers ENIAD',
                            Icons.description_outlined,
                          ),
                          validator: _validateDescription,
                        ),
                        const SizedBox(height: 21),
                        _sectionLabel(
                          'Montant',
                          Icons.payments_outlined,
                          textPrimary,
                        ),
                        TextFormField(
                          controller: _amountController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.done,
                          decoration:
                              _inputDecoration(
                                context,
                                'Ex : 25,00',
                                Icons.account_balance_wallet_outlined,
                              ).copyWith(
                                suffixIcon: const Padding(
                                  padding: EdgeInsets.only(right: 15),
                                  child: Center(
                                    widthFactor: 1,
                                    child: Text(
                                      'MAD',
                                      style: TextStyle(
                                        color: AppColors.emerald,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          validator: _validateAmount,
                        ),
                        const SizedBox(height: 23),
                        _sectionLabel(
                          'Date de la dépense',
                          Icons.calendar_month_rounded,
                          textPrimary,
                        ),
                        _buildDateField(context),
                        const SizedBox(height: 25),
                        Row(
                          children: [
                            Expanded(
                              child: _sectionLabel(
                                'Catégorie suggérée',
                                Icons.auto_awesome_rounded,
                                textPrimary,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.electricBlue.withValues(
                                  alpha: 0.09,
                                ),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                'SMART AI',
                                style: TextStyle(
                                  color: AppColors.electricBlue,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 10,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        CategorySuggestionCard(
                          category: _selectedCategory,
                          result: _classificationResult,
                          isManualOverride: _categoryModified,
                          isLoading: _isLoadingCategories || _isClassifying,
                          onReclassify: _reclassifyManually,
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Expanded(
                              child: _sectionLabel(
                                'Changer la catégorie',
                                Icons.category_outlined,
                                textPrimary,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _isLoadingCategories
                                  ? null
                                  : _createCategoryFromForm,
                              icon: const Icon(
                                Icons.add_circle_outline_rounded,
                                size: 18,
                              ),
                              label: const Text('Nouvelle'),
                            ),
                          ],
                        ),
                        if (_isLoadingCategories)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: CircularProgressIndicator(
                                color: AppColors.emerald,
                              ),
                            ),
                          )
                        else
                          CategoryPicker(
                            categories: _categories,
                            selectedCategoryId: _selectedCategoryId,
                            decoration: _inputDecoration(
                              context,
                              'Sélectionner une catégorie',
                              Icons.grid_view_rounded,
                            ),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() {
                                  _selectedCategoryId = value;
                                  _categoryModified = true;
                                });
                              }
                            },
                          ),
                        const SizedBox(height: 32),
                        _buildSaveButton(isEditing),
                        const SizedBox(height: 16),
                        Center(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.lock_outline_rounded,
                                size: 14,
                                color: textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Vos informations financières restent privées.',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: textSecondary.withValues(alpha: 0.9),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}