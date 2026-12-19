import 'package:flutter/material.dart';

import '../services/budget_service.dart';
import '../utils/app_colors.dart';
import '../utils/format.dart';
import 'gradient_button.dart';

/// Paramétrage du budget mensuel (créer, modifier ou réinitialiser avec confirmation).
/// Retourne true si le budget a été modifié ou réinitialisé.
Future<bool> showEditBudgetDialog(
  BuildContext context, {
  required String mois,
  double? current,
}) async {
  FocusManager.instance.primaryFocus?.unfocus();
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
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final isDark = theme.brightness == Brightness.dark;
      final titleColor = isDark ? theme.colorScheme.onSurface : AppColors.navy;
      final mutedColor = isDark
          ? theme.colorScheme.onSurfaceVariant
          : AppColors.textSecondary;

      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Budget de ${monthLabel(mois)}',
          style: TextStyle(
            color: titleColor,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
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
              final normalized = v
                  .trim()
                  .replaceAll(' ', '')
                  .replaceAll(',', '.');
              final n = double.tryParse(normalized);
              if (n == null || !n.isFinite) return 'Entrez un nombre valide';
              if (n <= 0) return 'Le montant doit être strictement positif';
              return null;
            },
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          if (current != null)
            TextButton(
              onPressed: () async {
                FocusManager.instance.primaryFocus?.unfocus();
                final confirmed = await showDialog<bool>(
                  context: ctx,
                  builder: (confirmCtx) => AlertDialog(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    title: const Text('Réinitialiser le budget ?'),
                    content: Text(
                      'Voulez-vous vraiment supprimer le budget de ${monthLabel(mois)} ?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(confirmCtx, false),
                        child: const Text('Annuler'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.expense,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => Navigator.pop(confirmCtx, true),
                        child: const Text('Réinitialiser'),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) {
                  await BudgetService.deleteBudget(mois);
                  if (ctx.mounted) Navigator.pop(ctx, true);
                }
              },
              child: const Text(
                'Réinitialiser',
                style: TextStyle(color: AppColors.expense),
              ),
            ),
          TextButton(
            onPressed: () {
              FocusManager.instance.primaryFocus?.unfocus();
              Navigator.pop(ctx, false);
            },
            child: Text('Annuler', style: TextStyle(color: mutedColor)),
          ),
          GradientButton(
            label: 'Enregistrer',
            icon: Icons.save,
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              FocusManager.instance.primaryFocus?.unfocus();
              final normalized = controller.text
                  .trim()
                  .replaceAll(' ', '')
                  .replaceAll(',', '.');
              final n = double.parse(normalized);
              await BudgetService.saveBudget(mois, n);
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
          ),
        ],
      );
    },
  );
  controller.dispose();
  return saved ?? false;
}