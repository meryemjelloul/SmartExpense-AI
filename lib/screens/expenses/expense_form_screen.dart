
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/expense.dart';
import '../../models/category.dart';
import '../../services/category_service.dart';
import '../../services/classification_service.dart';
import '../../services/expense_service.dart';
import '../../services/preferences_service.dart';
import '../../utils/category_icons.dart';
import '../../utils/app_colors.dart';

class ExpenseFormScreen extends StatefulWidget {
  final Expense? expense;

  const ExpenseFormScreen({
    super.key,
    this.expense,
  });

  @override
  State<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends State<ExpenseFormScreen> {
  final _formKey = GlobalKey<FormState>();

  bool _isAutoClassifyEnabled = true;

  final _descriptionController = TextEditingController();
  final _amountController = TextEditingController();

  final ExpenseService _expenseService = ExpenseService();
  final CategoryService _categoryService = CategoryService();
  final ClassificationService _classificationService =
  ClassificationService();

  final List<Map<String, dynamic>> _categories = [];

  DateTime _selectedDate = DateTime.now();

  int? _selectedCategoryId;

  bool _categoryModified = false;
  bool _isLoadingCategories = true;
  bool _isClassifying = false;
  bool _isSaving = false;

  String? _suggestedKeyword;
  String? _loadingError;

  int _classificationRequest = 0;

  // --------------------------------------------------
  // INITIALISATION
  // --------------------------------------------------

  @override
  void initState() {
    super.initState();

    if (widget.expense != null) {
      _descriptionController.text = widget.expense!.description;
      _amountController.text = widget.expense!.montant.toString();

      _selectedDate = DateTime.parse(
        widget.expense!.dateDepense,
      );

      _selectedCategoryId = widget.expense!.idCategorie;
      _categoryModified = widget.expense!.categorieModifiee;
    }

    _descriptionController.addListener(_suggestCategory);

    _loadCategories();
  }

  @override
  void dispose() {
    _classificationRequest++;

    _descriptionController.removeListener(_suggestCategory);
    _descriptionController.dispose();
    _amountController.dispose();

    super.dispose();
  }

  // --------------------------------------------------
  // CHARGEMENT DES CATEGORIES DEPUIS SQLITE
  // --------------------------------------------------

  Future<void> _loadCategories() async {
    try {
      final autoClassifyEnabled =
      await PreferencesService.isAutoClassifyEnabled();

      await _categoryService.initializeDefaultRules();

      final rows = await _categoryService.getCategories();

      final categories = rows.map((row) {
        final category = Category.fromMap(row);

        return <String, dynamic>{
          'id': category.idCategorie!,
          'name': category.nomCategorie,
          'icon': iconFromName(category.icone),
          'color': _parseColor(category.couleur),
        };
      }).toList();

      if (!mounted) return;

      setState(() {
        _categories
          ..clear()
          ..addAll(categories);

        _isAutoClassifyEnabled = autoClassifyEnabled;

        final selectedExists = _categories.any(
              (category) => category['id'] == _selectedCategoryId,
        );

        if (!selectedExists) {
          _selectedCategoryId = _getDefaultCategoryId();
        }

        _isLoadingCategories = false;
        _loadingError = null;
      });

      if (widget.expense == null &&
          _descriptionController.text.trim().isNotEmpty) {
        _suggestCategory();
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoadingCategories = false;
        _loadingError = 'Impossible de charger les catégories.';
      });

      debugPrint('Erreur chargement catégories : $e');
    }
  }

  int? _getDefaultCategoryId() {
    final autres = _categories.where(
          (category) =>
      (category['name'] as String).toLowerCase() == 'autres',
    );

    if (autres.isNotEmpty) {
      return autres.first['id'] as int;
    }

    if (_categories.isNotEmpty) {
      return _categories.first['id'] as int;
    }

    return null;
  }

  // --------------------------------------------------
  // COULEURS
  // --------------------------------------------------

  int _parseColor(String? hex) {
    if (hex == null || hex.trim().isEmpty) {
      return 0xFF718096;
    }

    String value = hex.trim().replaceAll('#', '');

    if (value.startsWith('0x')) {
      value = value.substring(2);
    }

    final parsed = int.tryParse(value, radix: 16);

    if (parsed == null) {
      return 0xFF718096;
    }

    if (value.length == 6) {
      return 0xFF000000 | parsed;
    }

    return parsed;
  }

  // --------------------------------------------------
  // CATEGORISATION AUTOMATIQUE
  // --------------------------------------------------

  Future<void> _suggestCategory() async {
    if (widget.expense != null) return;
    if (_categoryModified) return;
    if (_categories.isEmpty) return;

    // Vérifier si la classification automatique est activée.
    if (!_isAutoClassifyEnabled) {
      _classificationRequest++;

      if (!mounted) return;

      setState(() {
        _isClassifying = false;
        _suggestedKeyword = null;
        _selectedCategoryId = _getDefaultCategoryId();
      });

      return;
    }

    final request = ++_classificationRequest;
    final description = _descriptionController.text.trim();

    if (description.isEmpty) {
      if (!mounted) return;

      setState(() {
        _isClassifying = false;
        _suggestedKeyword = null;
        _selectedCategoryId = _getDefaultCategoryId();
      });

      return;
    }

    setState(() {
      _isClassifying = true;
    });

    try {
      final result = await _classificationService.classify(
        description,
      );

      if (!mounted) return;
      if (request != _classificationRequest) return;

      if (_descriptionController.text.trim() != description) {
        return;
      }

      if (result == null) {
        setState(() {
          _isClassifying = false;
        });

        return;
      }

      final categoryExists = _categories.any(
            (category) => category['id'] == result.idCategorie,
      );

      if (!categoryExists) {
        setState(() {
          _isClassifying = false;
        });

        return;
      }

      setState(() {
        _selectedCategoryId = result.idCategorie;
        _suggestedKeyword = result.motCle;
        _isClassifying = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (request != _classificationRequest) return;

      setState(() {
        _isClassifying = false;
      });

      debugPrint('Erreur classification : $e');
    }
  }

  // --------------------------------------------------
  // CATEGORIE SELECTIONNEE
  // --------------------------------------------------

  Map<String, dynamic> get _selectedCategory {
    if (_categories.isEmpty) {
      return {
        'id': -1,
        'name': 'Aucune catégorie',
        'icon': Icons.category_rounded,
        'color': 0xFF718096,
      };
    }

    return _categories.firstWhere(
          (category) => category['id'] == _selectedCategoryId,
      orElse: () => _categories.first,
    );
  }

  // --------------------------------------------------
  // CALENDRIER
  // --------------------------------------------------

  Future<void> _selectDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final firstDate = DateTime(2000);

    DateTime initialDate = DateUtils.dateOnly(_selectedDate);

    if (initialDate.isAfter(today)) {
      initialDate = today;
    }

    if (initialDate.isBefore(firstDate)) {
      initialDate = firstDate;
    }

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
              primary: AppColors.navy,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (date != null && mounted) {
      setState(() {
        _selectedDate = date;
      });
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  // --------------------------------------------------
  // VALIDATION
  // --------------------------------------------------

  String? _validateDescription(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Veuillez saisir une description';
    }

    if (value.trim().length < 2) {
      return 'La description doit contenir au moins 2 caractères';
    }

    if (value.trim().length > 100) {
      return 'La description ne doit pas dépasser 100 caractères';
    }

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
    final today = DateUtils.dateOnly(DateTime.now());
    final selectedDate = DateUtils.dateOnly(_selectedDate);

    if (selectedDate.isAfter(today)) {
      return 'La date ne peut pas être dans le futur';
    }

    return null;
  }

  // --------------------------------------------------
  // ENREGISTREMENT SQLITE
  // --------------------------------------------------

  Future<void> _saveExpense() async {
    if (_isSaving) return;

    if (_isLoadingCategories) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chargement des catégories en cours...'),
        ),
      );

      return;
    }

    if (!_formKey.currentState!.validate()) return;

    final dateError = _validateDate();

    if (dateError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(dateError),
          backgroundColor: Colors.redAccent,
        ),
      );

      return;
    }

    final categoryExists = _categories.any(
          (category) => category['id'] == _selectedCategoryId,
    );

    if (!categoryExists || _selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez choisir une catégorie valide'),
        ),
      );

      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final montantText = _amountController.text
          .trim()
          .replaceAll(',', '.');

      final montant = double.parse(montantText);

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

      if (widget.expense == null) {
        await _expenseService.addExpense(expense);
      } else {
        await _expenseService.updateExpense(expense);
      }

      if (!mounted) return;

      // Retourner la dépense enregistrée à la page précédente.
      Navigator.pop<Expense>(context, expense);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de l’enregistrement : $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // --------------------------------------------------
  // EN-TETE
  // --------------------------------------------------

  Widget _buildHeader(bool isEditing) {
    return Container(
      width: double.infinity,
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
        clipBehavior: Clip.none,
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
                    AppColors.emerald.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                        ),
                        child: IconButton(
                          onPressed: () => Navigator.pop(context),
                          padding: EdgeInsets.zero,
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
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Container(
                        width: 48,
                        height: 48,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.15),
                          ),
                        ),
                        child: Image.asset(
                          'assets/images/icon3.png',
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
                  Text(
                    isEditing
                        ? 'Modifiez les informations de votre dépense.'
                        : 'Enregistrez et suivez vos dépenses.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.82),
                      fontSize: 13,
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

  // --------------------------------------------------
  // TITRES DES SECTIONS
  // --------------------------------------------------

  Widget _sectionLabel(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(
            icon,
            size: 19,
            color: AppColors.cyan,
          ),
          const SizedBox(width: 9),
          Text(
            title,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // STYLE DES CHAMPS
  // --------------------------------------------------

  InputDecoration _inputDecoration(
      String hint,
      IconData icon,
      ) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: Color(0xFFA0AEC0),
        fontSize: 14,
      ),
      prefixIcon: Icon(
        icon,
        color: AppColors.cyan,
        size: 22,
      ),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 19,
      ),
      errorStyle: const TextStyle(fontSize: 11),
      counterStyle: const TextStyle(
        color: AppColors.textSecondary,
        fontSize: 11,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: AppColors.cyan,
          width: 1.6,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: Colors.redAccent,
          width: 1.5,
        ),
      ),
    );
  }

  // --------------------------------------------------
  // CHAMP DATE
  // --------------------------------------------------

  Widget _buildDateField() {
    return InkWell(
      onTap: _selectDate,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 17,
          vertical: 16,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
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
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Appuyez pour modifier la date',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppColors.textSecondary,
              size: 25,
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // CARTE DE SUGGESTION INTELLIGENTE
  // --------------------------------------------------

  Widget _buildSuggestionCard() {
    final category = _selectedCategory;
    final categoryColor = Color(category['color'] as int);

    String statusText;

    if (_isLoadingCategories) {
      statusText = 'Chargement des catégories...';
    } else if (_isClassifying) {
      statusText = 'Analyse de votre description...';
    } else if (_categoryModified) {
      statusText = 'Catégorie choisie manuellement';
    } else if (_suggestedKeyword != null) {
      statusText = 'Mot-clé détecté : $_suggestedKeyword';
    } else {
      statusText = 'Catégorie proposée par défaut';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.035),
            blurRadius: 12,
            offset: const Offset(0, 4),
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
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              category['icon'] as IconData,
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
                  category['name'] as String,
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  statusText,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          if (_isClassifying || _isLoadingCategories)
            const SizedBox(
              height: 22,
              width: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.3,
                color: AppColors.electricBlue,
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                gradient: AppColors.aiGradient,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                _categoryModified
                    ? Icons.check_rounded
                    : Icons.auto_awesome_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // BOUTON ENREGISTRER
  // --------------------------------------------------

  Widget _buildSaveButton(bool isEditing) {
    return Container(
      width: double.infinity,
      height: 58,
      decoration: BoxDecoration(
        gradient: AppColors.mainGradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.emerald.withValues(alpha: 0.20),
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
                  height: 20,
                  width: 20,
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
                _isSaving
                    ? 'Enregistrement...'
                    : isEditing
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

  // --------------------------------------------------
  // CONTENU DU FORMULAIRE
  // --------------------------------------------------

  Widget _buildFormContent(bool isEditing) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // DESCRIPTION
          _sectionLabel(
            'Description',
            Icons.edit_note_rounded,
          ),
          TextFormField(
            controller: _descriptionController,
            style: const TextStyle(
              color: Colors.black,
              fontSize: 14,
            ),
            cursorColor: AppColors.navy,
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

          // MONTANT
          _sectionLabel(
            'Montant',
            Icons.payments_outlined,
          ),
          TextFormField(
            controller: _amountController,
            style: const TextStyle(
              color: Colors.black,
              fontSize: 14,
            ),
            cursorColor: AppColors.navy,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
            ),
            textInputAction: TextInputAction.done,
            decoration: _inputDecoration(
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

          // DATE
          _sectionLabel(
            'Date de la dépense',
            Icons.calendar_month_rounded,
          ),
          _buildDateField(),

          const SizedBox(height: 25),

          // CATEGORIE SUGGEREE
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
                  color: AppColors.cyan.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'SMART AI',
                  style: TextStyle(
                    color: AppColors.cyan,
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

          // CHANGER LA CATEGORIE
          _sectionLabel(
            'Changer la catégorie',
            Icons.category_outlined,
          ),

          DropdownButtonFormField<int>(
            key: ValueKey(_selectedCategoryId),
            initialValue: _categories.any(
                  (category) => category['id'] == _selectedCategoryId,
            )
                ? _selectedCategoryId
                : null,
            isExpanded: true,
            dropdownColor: Colors.white,
            style: const TextStyle(
              color: Colors.black,
              fontSize: 14,
            ),
            icon: const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppColors.textSecondary,
            ),
            decoration: _inputDecoration(
              'Sélectionner une catégorie',
              Icons.grid_view_rounded,
            ),
            items: _categories.map((category) {
              final color = Color(
                category['color'] as int,
              );

              return DropdownMenuItem<int>(
                value: category['id'] as int,
                child: Row(
                  children: [
                    Icon(
                      category['icon'] as IconData,
                      color: color,
                      size: 21,
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        category['name'] as String,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
            onChanged: _isLoadingCategories
                ? null
                : (value) {
              if (value == null) return;

              setState(() {
                _classificationRequest++;

                _selectedCategoryId = value;
                _categoryModified = true;

                _isClassifying = false;
                _suggestedKeyword = null;
              });
            },
            validator: (value) {
              if (value == null) {
                return 'Choisissez une catégorie';
              }

              final exists = _categories.any(
                    (category) => category['id'] == value,
              );

              if (!exists) {
                return 'Catégorie invalide';
              }

              return null;
            },
          ),

          if (_loadingError != null) ...[
            const SizedBox(height: 10),
            Text(
              _loadingError!,
              style: const TextStyle(
                color: Colors.redAccent,
                fontSize: 12,
              ),
            ),
            TextButton.icon(
              onPressed: _loadCategories,
              icon: const Icon(Icons.refresh),
              label: const Text('Réessayer'),
            ),
          ],

          const SizedBox(height: 32),

          // ENREGISTRER
          _buildSaveButton(isEditing),

          const SizedBox(height: 16),

          Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 14,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Vos informations financières restent privées.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10,
                      color: AppColors.textSecondary.withValues(alpha: 0.9),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // BUILD
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.expense != null;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: AppColors.background,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AppColors.headerEnd,
        resizeToAvoidBottomInset: true,
        body: Column(
          children: [
            _buildHeader(isEditing),
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.fromLTRB(
                        20,
                        24,
                        20,
                        MediaQuery.of(context).viewInsets.bottom + 30,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight - 54,
                        ),
                        child: _buildFormContent(isEditing),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
