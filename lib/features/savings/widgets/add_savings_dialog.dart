
import 'package:flutter/material.dart';

import '../models/savings_goal_model.dart';

class AddSavingsDialog extends StatefulWidget {
  final SavingsGoal? initialGoal;

  const AddSavingsDialog({
    super.key,
    this.initialGoal,
  });

  @override
  State<AddSavingsDialog> createState() => _AddSavingsDialogState();
}

class _AddSavingsDialogState extends State<AddSavingsDialog> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _amountController = TextEditingController();

  DateTime? _selectedDeadline;

  bool get _isEditing => widget.initialGoal != null;

  @override
  void initState() {
    super.initState();

    final goal = widget.initialGoal;

    if (goal != null) {
      _nameController.text = goal.name;
      _descriptionController.text = goal.description ?? '';
      _amountController.text = goal.targetAmount.toString();
      _selectedDeadline = goal.deadline;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    String? hint,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: Color(0xFF10706E),
          width: 1.5,
        ),
      ),
    );
  }

  Future<void> _selectDeadline() async {
    final now = DateTime.now();

    final selectedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDeadline ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 10),
      helpText: 'SÃ©lectionner une date limite',
      cancelText: 'Annuler',
      confirmText: 'Confirmer',
    );

    if (!mounted || selectedDate == null) return;

    setState(() {
      _selectedDeadline = selectedDate;
    });
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  void _saveGoal() {
    if (!_formKey.currentState!.validate()) return;

    final name = _nameController.text.trim();
    final description = _descriptionController.text.trim();

    final amount = double.tryParse(
      _amountController.text.trim().replaceAll(',', '.'),
    );

    if (amount == null || amount <= 0) return;

    final oldGoal = widget.initialGoal;

    final goal = SavingsGoal(
      id: oldGoal?.id,
      name: name,
      description: description.isEmpty ? null : description,
      targetAmount: amount,
      deadline: _selectedDeadline,
      createdAt: oldGoal?.createdAt ?? DateTime.now(),
      active: oldGoal?.active ?? true,
      savedAmount: oldGoal?.savedAmount ?? 0,
    );

    Navigator.of(context).pop(goal);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFFFFFFFF),
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      title: Text(
        _isEditing ? 'Modifier lâ€™objectif' : 'Nouvel objectif dâ€™Ã©pargne',
        style: const TextStyle(
          color: Color(0xFF142D4E),
          fontWeight: FontWeight.bold,
          fontSize: 20,
        ),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.sentences,
                decoration: _inputDecoration(
                  label: 'Nom de lâ€™objectif',
                  icon: Icons.flag_outlined,
                  hint: 'Ex. Acheter un ordinateur',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Veuillez saisir le nom de lâ€™objectif';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _descriptionController,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 2,
                decoration: _inputDecoration(
                  label: 'Description (facultative)',
                  icon: Icons.description_outlined,
                  hint: 'DÃ©crivez votre objectif',
                ),
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: _inputDecoration(
                  label: 'Montant cible (MAD)',
                  icon: Icons.account_balance_wallet_outlined,
                  hint: 'Ex. 3000',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Veuillez saisir un montant';
                  }

                  final amount = double.tryParse(
                    value.trim().replaceAll(',', '.'),
                  );

                  if (amount == null || amount <= 0) {
                    return 'Saisissez un montant supÃ©rieur Ã  0';
                  }

                  return null;
                },
              ),
              const SizedBox(height: 16),

              InkWell(
                onTap: _selectDeadline,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: _inputDecoration(
                    label: 'Date limite (facultative)',
                    icon: Icons.calendar_month_outlined,
                  ),
                  child: Text(
                    _selectedDeadline == null
                        ? 'Aucune date sÃ©lectionnÃ©e'
                        : _formatDate(_selectedDeadline!),
                    style: TextStyle(
                      color: _selectedDeadline == null
                          ? Colors.grey.shade600
                          : Colors.black87,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        ElevatedButton.icon(
          onPressed: _saveGoal,
          icon: Icon(
            _isEditing ? Icons.edit_outlined : Icons.save_outlined,
          ),
          label: Text(_isEditing ? 'Enregistrer' : 'Ajouter'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF10706E),
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}

