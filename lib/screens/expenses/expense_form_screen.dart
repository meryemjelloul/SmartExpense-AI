
import 'package:flutter/material.dart';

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
      'icon': Icons.directions_bus,
      'color': 0xFF2878F0,
    },
    {
      'id': 2,
      'name': 'Alimentation',
      'icon': Icons.restaurant,
      'color': 0xFFF5A623,
    },
    {
      'id': 3,
      'name': 'Etudes',
      'icon': Icons.school,
      'color': 0xFF08B9D5,
    },
    {
      'id': 4,
      'name': 'Logement',
      'icon': Icons.home,
      'color': 0xFF00CFA5,
    },
    {
      'id': 5,
      'name': 'Sante',
      'icon': Icons.medical_services,
      'color': 0xFFF45B69,
    },
    {
      'id': 6,
      'name': 'Loisirs',
      'icon': Icons.sports_esports,
      'color': 0xFF8B5CF6,
    },
    {
      'id': 7,
      'name': 'Autres',
      'icon': Icons.category,
      'color': 0xFF718096,
    },
  ];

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
    } else {
      _selectedCategoryId = 7;
    }

    _descriptionController.addListener(_suggestCategory);
  }

  // Suggestion simple de catégorie selon la description.
  void _suggestCategory() {
    if (widget.expense != null || _categoryModified) {
      return;
    }

    String description =
    _descriptionController.text.toLowerCase().trim();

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
        description.contains('école')) {
      suggestedId = 3;
    } else if (description.contains('loyer') ||
        description.contains('electricite') ||
        description.contains('électricité')) {
      suggestedId = 4;
    } else if (description.contains('pharmacie') ||
        description.contains('medicament') ||
        description.contains('médicament')) {
      suggestedId = 5;
    } else if (description.contains('cinema') ||
        description.contains('cinéma') ||
        description.contains('jeu') ||
        description.contains('sortie')) {
      suggestedId = 6;
    }

    setState(() {
      _selectedCategoryId = suggestedId;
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
  void _saveExpense() {
    // Vérifier tous les champs du formulaire.
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // Vérifier la date.
    String? dateError = _validateDate();

    if (dateError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(dateError)),
      );
      return;
    }

    // Vérifier la catégorie.
    bool categoryExists = _categories.any(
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

    String montantText =
    _amountController.text.trim().replaceAll(',', '.');

    double montant = double.parse(montantText);

    // Construire la dépense.
    Expense expense = Expense(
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

    // Retourner la dépense à l'écran précédent.
    Navigator.pop(context, expense);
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
