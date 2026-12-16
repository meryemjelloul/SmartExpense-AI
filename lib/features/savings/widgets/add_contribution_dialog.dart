
import 'package:flutter/material.dart';

import '../models/savings_contribution_model.dart';

class AddContributionDialog extends StatefulWidget {
  final int goalId;
  final String goalName;

  const AddContributionDialog({
    super.key,
    required this.goalId,
    required this.goalName,
  });

  @override
  State<AddContributionDialog> createState() =>
      _AddContributionDialogState();
}

class _AddContributionDialogState
    extends State<AddContributionDialog> {
  final _formKey = GlobalKey<FormState>();

  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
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
      prefixIcon: Icon(
        icon,
        color: const Color(0xFF10706E),
      ),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 14,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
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

  void _saveContribution() {
    if (!_formKey.currentState!.validate()) return;

    final amount = double.tryParse(
      _amountController.text.trim().replaceAll(',', '.'),
    );

    if (amount == null || amount <= 0) return;

    final note = _noteController.text.trim();

    final contribution = SavingsContribution(
      goalId: widget.goalId,
      amount: amount,
      note: note.isEmpty ? null : note,
    );

    Navigator.of(context).pop(contribution);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      title: const Text(
        'Ajouter une contribution',
        style: TextStyle(
          color: Color(0xFF142D4E),
          fontWeight: FontWeight.bold,
          fontSize: 19,
        ),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.goalName,
                style: const TextStyle(
                  color: Color(0xFF10706E),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 18),

              TextFormField(
                controller: _amountController,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: _inputDecoration(
                  label: 'Montant (MAD)',
                  icon: Icons.account_balance_wallet_outlined,
                  hint: 'Ex. 200',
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

              TextFormField(
                controller: _noteController,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 2,
                decoration: _inputDecoration(
                  label: 'Note (facultative)',
                  icon: Icons.notes_outlined,
                  hint: 'Ex. Ã‰pargne de cette semaine',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Annuler',
            style: TextStyle(color: Color(0xFF64748B)),
          ),
        ),
        ElevatedButton.icon(
          onPressed: _saveContribution,
          icon: const Icon(Icons.check_circle_outline),
          label: const Text('Enregistrer'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF10706E),
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(11),
            ),
          ),
        ),
      ],
    );
  }
}

