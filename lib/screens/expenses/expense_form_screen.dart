
import 'package:flutter/material.dart';

import '../../models/expense.dart';
import '../../models/category.dart';
import '../../services/category_service.dart';
import '../../services/classification_service.dart';
import '../../utils/category_icons.dart';
import '../../utils/app_colors.dart';
import '../../services/expense_service.dart';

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

  final ExpenseService _expenseService = ExpenseService();
  bool _isSaving = false;

  DateTime _selectedDate = DateTime.now();
  int? _selectedCategoryId;
  bool _categoryModified = false;

  final List<Map<String, dynamic>> _categories = [];

  final CategoryService _categoryService = CategoryService();
  final ClassificationService _classificationService =
      ClassificationService();

  bool _isLoadingCategories = true;

  Future<void> _loadCategories() async {
    final rows = await _categoryService.getCategories();

    final categories = rows.map((row) {
      final category = Category.fromMap(row);

      return {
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

    if (!_categories.any(
      (c) => c['id'] == _selectedCategoryId,
    )) {
      final autres = _categories.where(
        (c) => c['name'] == 'Autres',
      );

      _selectedCategoryId = autres.isNotEmpty
          ? autres.first['id'] as int
          : (_categories.isNotEmpty
              ? _categories.first['id'] as int
              : null);
    }

    _isLoadingCategories = false;
  });
}

int _parseColor(String? hex) {
  if (hex == null || hex.isEmpty) {
    return 0xFF718096;
  }

  return int.parse(hex.replaceFirst('#', ''), radix: 16) |
      0xFF000000;
}

  @override
  void initState() {
    super.initState();

    // Si on modifie une dépense, on récupère ses anciennes valeurs.
    if (widget.expense != null) {
      _descriptionController.text = widget.expense!.description;
      _amountController.text = widget.expense!.montant.toString();
      _selectedDate = DateTime.parse(widget.expense!.dateDepense);
      _selectedCategoryId = widget.expense!.idCategorie;
      _categoryModified = widget.expense!.categorieModifiee;
    }
    
    _descriptionController.addListener(_suggestCategory);
    _loadCategories();    
  }

  // Suggestion simple de catégorie selon la description.
  Future<void> _suggestCategory() async {
  if (_categoryModified || _categories.isEmpty) {
    return;
  }

  final description = _descriptionController.text.trim();

  if (description.isEmpty) return;

  final result = await _classificationService.classify(description);

  if (!mounted) return;

  // Éviter d'appliquer un ancien résultat si le texte a changé.
  if (_descriptionController.text.trim() != description) {
    return;
  }

  if (result == null) return;

  final categoryExists = _categories.any(
    (category) => category['id'] == result.idCategorie,
  );

  if (!categoryExists) return;

  setState(() {
    _selectedCategoryId = result.idCategorie;
  });
}

  // Afficher le calendrier.
  Future<void> _selectDate() async {
    DateTime today = DateTime.now();

    DateTime initialDate = _selectedDate;

    // Le calendrier ne doit pas recevoir une date future.
    if (initialDate.isAfter(today)) {
      initialDate = today;
    }

    DateTime? date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: today,
      helpText: 'Choisir la date de la dépense',
      cancelText: 'Annuler',
      confirmText: 'Confirmer',
    );

    if (date != null) {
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

  // Récupérer la catégorie sélectionnée.
  Map<String, dynamic> get _selectedCategory {
    return _categories.firstWhere(
          (category) => category['id'] == _selectedCategoryId,
      orElse: () => _categories.last,
    );
  }

  // Validation de la description.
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

  // Validation du montant.
  String? _validateAmount(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Veuillez saisir un montant';
    }

    String montant = value.trim().replaceAll(',', '.');

    // Accepter uniquement un nombre avec maximum 2 décimales.
    RegExp regex = RegExp(r'^\d+(\.\d{1,2})?$');

    if (!regex.hasMatch(montant)) {
      return 'Montant invalide (exemple : 25.50)';
    }

    double? amount = double.tryParse(montant);

    if (amount == null || !amount.isFinite) {
      return 'Veuillez saisir un montant valide';
    }

    if (amount <= 0) {
      return 'Le montant doit être supérieur à zéro';
    }

    return null;
  }

  // Vérifier la date.
  String? _validateDate() {
    DateTime today = DateTime.now();

    if (_selectedDate.isAfter(today)) {
      return 'La date ne peut pas être dans le futur';
    }

    return null;
  }

  // Enregistrer la dépense.
  
Future<void> _saveExpense() async {
  // Éviter les doubles enregistrements.
  if (_isSaving) return;

  // Vérifier les champs.
  if (!_formKey.currentState!.validate()) {
    return;
  }

  // Vérifier la date.
  final String? dateError = _validateDate();

  if (dateError != null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(dateError)),
    );
    return;
  }

  // Vérifier la catégorie.
  final bool categoryExists = _categories.any(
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
    final montantText =
        _amountController.text.trim().replaceAll(',', '.');

    final montant = double.parse(montantText);

    // Construire la dépense.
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

    // Enregistrer ou modifier dans SQLite.
    if (widget.expense == null) {
      await _expenseService.addExpense(expense);
    } else {
      await _expenseService.updateExpense(expense);
    }

    if (!mounted) return;

    // Signaler que l'enregistrement a réussi.
    Navigator.pop(context, true);

  } catch (e) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Erreur lors de l’enregistrement : $e'),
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


  @override
  void dispose() {
    _descriptionController.removeListener(_suggestCategory);
    _descriptionController.dispose();
    _amountController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    bool isEditing = widget.expense != null;

    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          isEditing ? 'Modifier la dépense' : 'Ajouter une dépense',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),

          child: Form(
            key: _formKey,

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Logo
                Center(
                  child: Image.asset(
                    'assets/images/icon2.png',
                    height: 100,
                    width: 200,
                    fit: BoxFit.contain,
                  ),
                ),

                const SizedBox(height: 18),

                Center(
                  child: Text(
                    isEditing
                        ? 'Modifiez les informations'
                        : 'Enregistrez votre dépense',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.navy,
                    ),
                  ),
                ),

                const SizedBox(height: 28),

                // DESCRIPTION
                const Text(
                  'Description',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),

                const SizedBox(height: 9),

                TextFormField(
                  controller: _descriptionController,
                  maxLength: 100,
                  decoration: _inputDecoration(
                    'Ex : Taxi vers ENIAD',
                    Icons.edit_note,
                  ),
                  validator: _validateDescription,
                ),

                const SizedBox(height: 15),

                // MONTANT
                const Text(
                  'Montant',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),

                const SizedBox(height: 9),

                TextFormField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: _inputDecoration(
                    'Ex : 25.00',
                    Icons.payments_outlined,
                  ).copyWith(
                    suffixText: 'MAD',
                  ),
                  validator: _validateAmount,
                ),

                const SizedBox(height: 22),

                // DATE
                const Text(
                  'Date de la dépense',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),

                const SizedBox(height: 9),

                InkWell(
                  onTap: _selectDate,
                  borderRadius: BorderRadius.circular(14),

                  child: Container(
                    padding: const EdgeInsets.all(17),

                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),

                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_month,
                          color: AppColors.cyan,
                        ),

                        const SizedBox(width: 12),

                        Text(
                          _formatDate(_selectedDate),
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),

                        const Spacer(),

                        const Icon(
                          Icons.keyboard_arrow_down,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 25),

                // CATEGORIE SUGGEREE
                const Text(
                  'Catégorie suggérée',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),

                const SizedBox(height: 10),

                Container(
                  padding: const EdgeInsets.all(15),

                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),

                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Color(
                          _selectedCategory['color'] as int,
                        ).withOpacity(0.12),

                        child: Icon(
                          _selectedCategory['icon'] as IconData,
                          color: Color(
                            _selectedCategory['color'] as int,
                          ),
                        ),
                      ),

                      const SizedBox(width: 12),

                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _selectedCategory['name'] as String,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.navy,
                              ),
                            ),

                            const SizedBox(height: 4),

                            const Text(
                              'Suggestion automatique',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const Icon(
                        Icons.auto_awesome,
                        color: AppColors.electricBlue,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 15),

                // CHANGER LA CATEGORIE
                const Text(
                  'Changer la catégorie',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),

                const SizedBox(height: 9),

                DropdownButtonFormField<int>(
                  initialValue: _selectedCategoryId,

                  decoration: _inputDecoration(
                    'Sélectionner une catégorie',
                    Icons.category_outlined,
                  ),

                  items: _categories.map((category) {
                    return DropdownMenuItem<int>(
                      value: category['id'] as int,
                      child: Text(category['name'] as String),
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

                    bool exists = _categories.any(
                          (category) => category['id'] == value,
                    );

                    if (!exists) {
                      return 'Catégorie invalide';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 32),

                // BOUTON ENREGISTRER
                Container(
                  width: double.infinity,
                  height: 55,

                  decoration: BoxDecoration(
                    gradient: AppColors.mainGradient,
                    borderRadius: BorderRadius.circular(15),
                  ),

                  child: ElevatedButton.icon(
                    onPressed: _saveExpense,

                    icon: Icon(
                      isEditing ? Icons.save_outlined : Icons.add,
                    ),

                    label: Text(
                      isEditing
                          ? 'Enregistrer les modifications'
                          : 'Enregistrer',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      foregroundColor: Colors.white,

                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 15),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Style commun des champs.
  InputDecoration _inputDecoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,

      prefixIcon: Icon(
        icon,
        color: AppColors.cyan,
      ),

      filled: true,
      fillColor: Colors.white,

      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 17,
      ),

      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: AppColors.cyan,
          width: 1.5,
        ),
      ),
    );
  }
}
