import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/category.dart';
import '../../models/expense.dart';
import '../../services/category_service.dart';
import '../../services/classification_service.dart';
import '../../services/preferences_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/category_icons.dart';

class ExpenseFormScreen extends StatefulWidget {
  final Expense? expense;

  const ExpenseFormScreen({super.key, this.expense});

  @override
  State<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends State<ExpenseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _amountController = TextEditingController();

  String? _classificationExplanation;

  DateTime _selectedDate = DateTime.now();
  int? _selectedCategoryId;
  bool _categoryModified = false;
  bool _isAutoClassified = false;
  String? _matchedKeyword;
  bool _isLoadingCategories = true;
  String _initialDescription = '';
  Timer? _debounceTimer;

  final ClassificationService _classificationService = ClassificationService();
  final CategoryService _categoryService = CategoryService();

  static const Color navy = Color(0xFF061B49);
  static const Color emerald = Color(0xFF00CFA5);
  static const Color cyan = Color(0xFF08B9D5);
  static const Color blue = Color(0xFF2878F0);
  static const Color background = Color(0xFFF5F7FB);
  static const Color textPrimary = Color(0xFF172B4D);
  static const Color textSecondary = Color(0xFF718096);
  static const Color borderColor = Color(0xFFE5EAF2);

  List<Category> _categories = [];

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
      _isAutoClassified = !widget.expense!.categorieModifiee;
    }

    _descriptionController.addListener(_onDescriptionChanged);
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      final loaded = await _categoryService.getActiveCategories();
      final categories = List<Category>.from(loaded);

      // Si une dépense existante référence une catégorie désactivée, on la conserve.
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
        if (_selectedCategoryId == null && categories.isNotEmpty) {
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
          backgroundColor: Colors.redAccent,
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
    _debounceTimer = Timer(const Duration(milliseconds: 150), () {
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

    if (description.isEmpty) {
      final fallbackId = _defaultCategoryId(_categories);
      if (!mounted) return;
      setState(() {
        if (fallbackId != null) _selectedCategoryId = fallbackId;
        _isAutoClassified = false;
        _matchedKeyword = null;
        _classificationExplanation = null;
      });
      return;
    }

    final result = await _classificationService.classify(description);
    if (!mounted || _categoryModified) return;

    // Ignorer un résultat périmé si le texte a changé entre-temps.
    if (_descriptionController.text.trim() != description) return;
    if (result == null) return;

    // Ignorer une catégorie absente de la liste du formulaire.
    final exists = _categories.any((c) => c.idCategorie == result.idCategorie);
    if (!exists) return;

    setState(() {
      _selectedCategoryId = result.idCategorie;
      _isAutoClassified = result.isAutomatic;
      _matchedKeyword = result.motCle;
    });
  }

  Future<void> _reclassifyManually() async {
    setState(() => _categoryModified = false);
    await _classifyDescription(_descriptionController.text.trim(), force: true);
  }

  Future<void> _selectDate() async {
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
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: navy,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: textPrimary,
            ),
          ),
          child: child!,
        );
      },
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

    final montant = value.trim().replaceAll(',', '.');
    final regex = RegExp(r'^\d+(\.\d{1,2})?$');

    if (!regex.hasMatch(montant)) {
      return 'Montant invalide (exemple : 25.50)';
    }

    final amount = double.tryParse(montant);
    if (amount == null || !amount.isFinite || amount <= 0) {
      return 'Le montant doit être supérieur à zéro';
    }
    return null;
  }

  String? _validateDate() {
    if (DateUtils.dateOnly(_selectedDate)
        .isAfter(DateUtils.dateOnly(DateTime.now()))) {
      return 'La date ne peut pas être dans le futur';
    }
    return null;
  }

  void _saveExpense() {
    if (!_formKey.currentState!.validate()) return;

    final dateError = _validateDate();
    if (dateError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(dateError), backgroundColor: Colors.redAccent),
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
      _amountController.text.trim().replaceAll(',', '.'),
    );

    final expense = Expense(
      idDepense: widget.expense?.idDepense,
      description: _descriptionController.text.trim(),
      montant: montant,
      dateDepense:
          '${_selectedDate.year}-'
          '${_selectedDate.month.toString().padLeft(2, '0')}-'
          '${_selectedDate.day.toString().padLeft(2, '0')}',
      idCategorie: _selectedCategoryId!,
      categorieModifiee: _categoryModified,
    );

    Navigator.pop(context, expense);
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
          colors: [navy, Color(0xFF123C70), emerald],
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

  Widget _sectionLabel(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 19, color: blue),
          const SizedBox(width: 9),
          Text(
            title,
            style: const TextStyle(
              color: textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFFA0AEC0), fontSize: 14),
      prefixIcon: Icon(icon, color: cyan, size: 22),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 19),
      errorStyle: const TextStyle(fontSize: 11),
      counterStyle: const TextStyle(color: textSecondary, fontSize: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(color: cyan, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }

  Widget _buildDateField() {
    return InkWell(
      onTap: _selectDate,
      borderRadius: BorderRadius.circular(17),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Container(
              height: 42,
              width: 42,
              decoration: BoxDecoration(
                color: cyan.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(Icons.calendar_month_rounded, color: cyan),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _formatDate(_selectedDate),
                    style: const TextStyle(
                      color: textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Appuyez pour modifier la date',
                    style: TextStyle(color: textSecondary, fontSize: 11),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: textSecondary,
              size: 25,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSuggestionCard() {
    final category = _selectedCategory;
    if (category == null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: borderColor),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: cyan),
            ),
            SizedBox(width: 12),
            Text(
              'Chargement des catégories...',
              style: TextStyle(color: textSecondary, fontSize: 13),
            ),
          ],
        ),
      );
    }

    final categoryColor = AppColors.fromHex(category.couleur);
    final String subtitle;
    if (_categoryModified) {
      subtitle = 'Catégorie choisie manuellement';
    } else if (_isAutoClassified && _matchedKeyword != null) {
      subtitle = 'Détectée automatiquement (mot-clé : $_matchedKeyword)';
    } else if (_isAutoClassified) {
      subtitle = 'Catégorie détectée automatiquement';
    } else {
      subtitle = 'Catégorie par défaut';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: navy.withValues(alpha: 0.035),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 51,
            width: 51,
            decoration: BoxDecoration(
              color: categoryColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              iconFromName(category.icone),
              color: categoryColor,
              size: 25,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  category.nomCategorie,
                  style: const TextStyle(
                    color: navy,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: const TextStyle(color: textSecondary, fontSize: 11),
                ),
              ],
            ),
          ),
          if (_categoryModified)
            IconButton(
              tooltip: 'Reclassifier automatiquement',
              onPressed: _reclassifyManually,
              icon: const Icon(Icons.auto_fix_high_rounded, color: blue),
            )
          else
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [blue, cyan]),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSaveButton(bool isEditing) {
    return Container(
      width: double.infinity,
      height: 58,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [navy, Color(0xFF087D88), emerald],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: emerald.withValues(alpha: 0.23),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _saveExpense,
          borderRadius: BorderRadius.circular(18),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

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
        backgroundColor: background,
        body: Column(
          children: [
            _buildHeader(isEditing),
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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
                        _sectionLabel('Description', Icons.edit_note_rounded),
                        TextFormField(
                          controller: _descriptionController,
                          maxLength: 100,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.next,
                          decoration: _inputDecoration(
                            'Ex : Taxi vers ENIAD',
                            Icons.description_outlined,
                          ),
                          validator: _validateDescription,
                        ),
                        const SizedBox(height: 21),
                        _sectionLabel('Montant', Icons.payments_outlined),
                        TextFormField(
                          controller: _amountController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.done,
                          decoration:
                              _inputDecoration(
                                'Ex : 25.00',
                                Icons.account_balance_wallet_outlined,
                              ).copyWith(
                                suffixIcon: const Padding(
                                  padding: EdgeInsets.only(right: 15),
                                  child: Center(
                                    widthFactor: 1,
                                    child: Text(
                                      'MAD',
                                      style: TextStyle(
                                        color: emerald,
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
                        ),
                        _buildDateField(),
                        const SizedBox(height: 25),
                        Row(
                          children: [
                            Expanded(
                              child: _sectionLabel(
                                'Catégorie suggérée',
                                Icons.auto_awesome_rounded,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: blue.withValues(alpha: 0.09),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                'SMART AI',
                                style: TextStyle(
                                  color: blue,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 10,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        _buildSuggestionCard(),
                        const SizedBox(height: 24),
                        _sectionLabel(
                          'Changer la catégorie',
                          Icons.category_outlined,
                        ),
                        if (_isLoadingCategories)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: CircularProgressIndicator(color: emerald),
                            ),
                          )
                        else
                          DropdownButtonFormField<int>(
                            key: ValueKey(_selectedCategoryId),
                            initialValue: _selectedCategoryId,
                            isExpanded: true,
                            icon: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: textSecondary,
                            ),
                            decoration: _inputDecoration(
                              'Sélectionner une catégorie',
                              Icons.grid_view_rounded,
                            ),
                            items: _categories.map((category) {
                              final color = AppColors.fromHex(category.couleur);
                              return DropdownMenuItem<int>(
                                value: category.idCategorie,
                                child: Row(
                                  children: [
                                    Icon(
                                      iconFromName(category.icone),
                                      color: color,
                                      size: 21,
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      category.nomCategorie,
                                      style: const TextStyle(
                                        color: textPrimary,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() {
                                  _selectedCategoryId = value;
                                  _categoryModified = true;
                                  _isAutoClassified = false;
                                  _matchedKeyword = null;
                                });
                              }
                            },
                            validator: (value) {
                              if (value == null) {
                                return 'Choisissez une catégorie';
                              }
                              return null;
                            },
                          ),
                        const SizedBox(height: 32),
                        _buildSaveButton(isEditing),
                        const SizedBox(height: 16),
                        Center(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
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
