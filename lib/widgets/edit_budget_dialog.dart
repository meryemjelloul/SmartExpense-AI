import 'package:flutter/material.dart';

import '../services/budget_service.dart';
import '../utils/app_colors.dart';
import '../utils/format.dart';
import 'gradient_button.dart';

Future<bool> showEditBudgetDialog(
    BuildContext context, {
      required String mois,
      double? current,
    }) async {
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _EditBudgetDialog(
      mois: mois,
      current: current,
    ),
  );

  return saved ?? false;
}

class _EditBudgetDialog extends StatefulWidget {
  final String mois;
  final double? current;

  const _EditBudgetDialog({
    required this.mois,
    this.current,
  });

  @override
  State<_EditBudgetDialog> createState() => _EditBudgetDialogState();
}

class _EditBudgetDialogState extends State<_EditBudgetDialog> {
  late final TextEditingController controller;
  final formKey = GlobalKey<FormState>();

  bool isSaving = false;

  @override
  void initState() {
    super.initState();

    final current = widget.current;

    controller = TextEditingController(
      text: current == null
          ? ''
          : current.toStringAsFixed(
        current.truncateToDouble() == current ? 0 : 2,
      ),
    );
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> saveBudget() async {
    if (!formKey.currentState!.validate()) return;

    setState(() {
      isSaving = true;
    });

    try {
      final montant = double.parse(
        controller.text.trim().replaceAll(',', '.'),
      );

      await BudgetService.saveBudget(widget.mois, montant);

      if (!mounted) return;

      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de l’enregistrement : $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      title: Text(
        'Budget de ${monthLabel(widget.mois)}',
        style: const TextStyle(
          color: AppColors.navy,
          fontWeight: FontWeight.bold,
          fontSize: 18,
        ),
      ),
      content: Form(
        key: formKey,
        child: TextFormField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
          ),
          style: const TextStyle(
            color: Colors.black,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            labelText: 'Montant limite *',
            labelStyle: const TextStyle(
              color: Colors.black,
            ),
            suffixText: 'MAD',
            suffixStyle: const TextStyle(
              color: Colors.black,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: AppColors.border,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: AppColors.emerald,
                width: 2,
              ),
            ),
          ),
          validator: (v) {
            if (v == null || v.trim().isEmpty) {
              return 'Le montant est obligatoire';
            }

            final n = double.tryParse(
              v.trim().replaceAll(',', '.'),
            );

            if (n == null) {
              return 'Entrez un nombre valide';
            }

            if (n <= 0) {
              return 'Le montant doit être strictement positif';
            }

            return null;
          },
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: isSaving
              ? null
              : () => Navigator.of(context).pop(false),
          child: const Text(
            'Annuler',
            style: TextStyle(
              color: AppColors.textSecondary,
            ),
          ),
        ),
        GradientButton(
          label: 'Enregistrer',
          icon: Icons.save,
          onPressed: isSaving ? () {} : saveBudget,
        ),
      ],
    );
  }
}