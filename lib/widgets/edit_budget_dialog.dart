import 'package:flutter/material.dart';

import '../services/budget_service.dart';
import '../utils/app_colors.dart';
import '../utils/format.dart';
import 'gradient_button.dart';

/// Paramétrage du budget mensuel (créer ou modifier).
/// Le membre « Paramètres » peut aussi l'appeler depuis sa page.
/// Retourne true si le budget a été enregistré.
Future<bool> showEditBudgetDialog(
  BuildContext context, {
  required String mois,
  double? current,
}) async {
  final controller = TextEditingController(
    text: current == null
        ? ''
        : current.toStringAsFixed(
            current.truncateToDouble() == current ? 0 : 2,
          ),
  );
  final formKey = GlobalKey<FormState>();

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        'Budget de ${monthLabel(mois)}',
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
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Montant limite *',
            suffixText: 'MAD',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.emerald, width: 2),
            ),
          ),
          validator: (v) {
            if (v == null || v.trim().isEmpty){
              return 'Le montant est obligatoire';
            }
            final n = double.tryParse(v.trim().replaceAll(',', '.'));
            if (n == null) return 'Entrez un nombre valide';
            if (n <= 0) return 'Le montant doit être strictement positif';
            return null;
          },
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text(
            'Annuler',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
        GradientButton(
          label: 'Enregistrer',
          icon: Icons.save,
          onPressed: () async {
            if (!formKey.currentState!.validate()) return;
            final n = double.parse(controller.text.trim().replaceAll(',', '.'));
            await BudgetService.saveBudget(mois, n);
            if (ctx.mounted) Navigator.pop(ctx, true);
          },
        ),
      ],
    ),
  );
  controller.dispose();
  return saved ?? false;
}
