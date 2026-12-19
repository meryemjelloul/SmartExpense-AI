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
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _EditBudgetDialog(mois: mois, current: current),
  );
  return saved ?? false;
}

class _EditBudgetDialog extends StatefulWidget {
  final String mois;
  final double? current;

  const _EditBudgetDialog({required this.mois, this.current});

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

  Future<void> _saveBudget() async {
    if (isSaving || !formKey.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();

    setState(() => isSaving = true);

    try {
      final normalized = controller.text
          .trim()
          .replaceAll(' ', '')
          .replaceAll(',', '.');
      final montant = double.parse(normalized);
      await BudgetService.saveBudget(widget.mois, montant);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de l’enregistrement : $e'),
          backgroundColor: AppColors.expense,
        ),
      );
    }
  }

  Future<void> _resetBudget() async {
    if (isSaving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (confirmCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Réinitialiser le budget ?'),
        content: Text(
          'Voulez-vous vraiment supprimer le budget de ${monthLabel(widget.mois)} ?',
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
      await BudgetService.deleteBudget(widget.mois);
      if (mounted) Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final titleColor = isDark ? theme.colorScheme.onSurface : AppColors.navy;
    final mutedColor = isDark
        ? theme.colorScheme.onSurfaceVariant
        : AppColors.textSecondary;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        'Budget de ${monthLabel(widget.mois)}',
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
          enabled: !isSaving,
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
        if (widget.current != null)
          TextButton(
            onPressed: isSaving ? null : _resetBudget,
            child: const Text(
              'Réinitialiser',
              style: TextStyle(color: AppColors.expense),
            ),
          ),
        TextButton(
          onPressed: isSaving
              ? null
              : () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  Navigator.of(context).pop(false);
                },
          child: Text('Annuler', style: TextStyle(color: mutedColor)),
        ),
        GradientButton(
          label: 'Enregistrer',
          icon: Icons.save,
          onPressed: isSaving ? null : _saveBudget,
        ),
      ],
    );
  }
}