import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/expense.dart';
import '../../utils/app_colors.dart';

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

  DateTime _selectedDate = DateTime.now();
  int? _selectedCategoryId;
  bool _categoryModified = false;

  final List<Map<String, dynamic>> _categories = [
    {
      'id': 1,
      'name': 'Transport',
      'icon': Icons.directions_bus_rounded,
      'color': 0xFF2878F0,
    },
    {
      'id': 2,
      'name': 'Alimentation',
      'icon': Icons.restaurant_rounded,
      'color': 0xFFF5A623,
    },
    {
      'id': 3,
      'name': 'Études',
      'icon': Icons.school_rounded,
      'color': 0xFF08B9D5,
    },
    {
      'id': 4,
      'name': 'Logement',
      'icon': Icons.home_rounded,
      'color': 0xFF00CFA5,
    },
    {
      'id': 5,
      'name': 'Santé',
      'icon': Icons.medical_services_rounded,
      'color': 0xFFF45B69,
    },
    {
      'id': 6,
      'name': 'Loisirs',
      'icon': Icons.sports_esports_rounded,
      'color': 0xFF8B5CF6,
    },
    {
      'id': 7,
      'name': 'Autres',
      'icon': Icons.category_rounded,
      'color': 0xFF718096,
    },
  ];

  @override
  void initState() {
    super.initState();

    if (widget.expense != null) {
      _descriptionController.text = widget.expense!.description;
      _amountController.text = widget.expense!.montant.toString();
      _selectedDate = DateTime.parse(widget.expense!.dateDepense);
      _selectedCategoryId = widget.expense!.idCategorie;
      _categoryModified = widget.expense!.categorieModifiee;
    } else {
      _selectedCategoryId = 7;
    }

    _descriptionController.addListener(_suggestCategory);
  }

  void _suggestCategory() {
    if (widget.expense != null || _categoryModified) return;

    final description = _descriptionController.text.toLowerCase().trim();
    int suggestedId = 7;

    if (description.contains('taxi') ||
        description.contains('bus') ||
        description.contains('train') ||
        description.contains('transport')) {
      suggestedId = 1;
    } else if (description.contains('restaurant') ||
        description.contains('cafe') ||
        description.contains('café') ||
        description.contains('supermarche') ||
        description.contains('supermarché') ||
        description.contains('repas')) {
      suggestedId = 2;
    } else if (description.contains('livre') ||
        description.contains('formation') ||
        description.contains('ecole') ||
        description.contains('école') ||
        description.contains('universite') ||
        description.contains('université')) {
      suggestedId = 3;
    } else if (description.contains('loyer') ||
        description.contains('electricite') ||
        description.contains('électricité')) {
      suggestedId = 4;
    } else if (description.contains('pharmacie') ||
        description.contains('medicament') ||
        description.contains('médicament') ||
        description.contains('médecin')) {
      suggestedId = 5;
    } else if (description.contains('cinema') ||
        description.contains('cinéma') ||
        description.contains('jeu') ||
        description.contains('sortie')) {
      suggestedId = 6;
    }

    if (_selectedCategoryId != suggestedId && mounted) {
      setState(() => _selectedCategoryId = suggestedId);
    }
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
      setState(() => _selectedDate = date);
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  Map<String, dynamic> get _selectedCategory {
    return _categories.firstWhere(
      (category) => category['id'] == _selectedCategoryId,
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
      (category) => category['id'] == _selectedCategoryId,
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
    _descriptionController.removeListener(_suggestCategory);
    _descriptionController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  // En-tête harmonisé avec SavingsScreen.
  Widget _buildHeader(bool isEditing) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.navy, AppColors.headerEnd],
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
                          'lib/assets/images/icon3.png',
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

  Widget _sectionLabel(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 19, color: AppColors.cyan),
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

  InputDecoration _inputDecoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFFA0AEC0), fontSize: 14),
      prefixIcon: Icon(icon, color: AppColors.cyan, size: 22),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 19),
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
        borderSide: const BorderSide(color: AppColors.cyan, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }

  Widget _buildDateField() {
    return InkWell(
      onTap: _selectDate,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 16),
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

  Widget _buildSuggestionCard() {
    final category = _selectedCategory;
    final categoryColor = Color(category['color'] as int);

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
                const Text(
                  'Catégorie détectée automatiquement',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              gradient: AppColors.aiGradient,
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

  Widget _buildFormContent(bool isEditing) {
    return Form(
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
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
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

          _sectionLabel('Date de la dépense', Icons.calendar_month_rounded),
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

          _sectionLabel('Changer la catégorie', Icons.category_outlined),
          DropdownButtonFormField<int>(
            initialValue: _selectedCategoryId,
            isExpanded: true,
            icon: const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppColors.textSecondary,
            ),
            decoration: _inputDecoration(
              'Sélectionner une catégorie',
              Icons.grid_view_rounded,
            ),
            items: _categories.map((category) {
              final color = Color(category['color'] as int);

              return DropdownMenuItem<int>(
                value: category['id'] as int,
                child: Row(
                  children: [
                    Icon(category['icon'] as IconData, color: color, size: 21),
                    const SizedBox(width: 12),
                    Text(
                      category['name'] as String,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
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
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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
