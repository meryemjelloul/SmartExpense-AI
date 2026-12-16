
import 'package:flutter/material.dart';

import '../../../utils/app_colors.dart';
import '../models/savings_contribution_model.dart';
import '../repositories/savings_repository.dart';

class ContributionHistoryDialog extends StatefulWidget {
  final int goalId;
  final String goalName;

  const ContributionHistoryDialog({
    super.key,
    required this.goalId,
    required this.goalName,
  });

  @override
  State<ContributionHistoryDialog> createState() =>
      _ContributionHistoryDialogState();
}

class _ContributionHistoryDialogState
    extends State<ContributionHistoryDialog> {
  final SavingsRepository _repository = SavingsRepository();

  late Future<List<SavingsContribution>> _contributionsFuture;

  @override
  void initState() {
    super.initState();
    _loadContributions();
  }

  void _loadContributions() {
    _contributionsFuture =
        _repository.getContributionsByGoal(widget.goalId);
  }

  void _refresh() {
    setState(() {
      _loadContributions();
    });
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Future<void> _editContribution(
      SavingsContribution contribution,
      ) async {
    final updatedContribution =
    await showDialog<SavingsContribution>(
      context: context,
      builder: (context) => _EditContributionDialog(
        contribution: contribution,
      ),
    );

    if (!mounted || updatedContribution == null) return;

    try {
      await _repository.updateContribution(updatedContribution);

      if (!mounted) return;

      _refresh();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Contribution modifiÃ©e avec succÃ¨s.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur : $e')),
      );
    }
  }

  Future<void> _deleteContribution(
      SavingsContribution contribution,
      ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('Supprimer la contribution ?'),
        content: const Text(
          'Voulez-vous vraiment supprimer cette contribution ? '
              'Cette action est irrÃ©versible.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true || contribution.id == null) {
      return;
    }

    try {
      await _repository.deleteContribution(contribution.id!);

      if (!mounted) return;

      _refresh();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Contribution supprimÃ©e avec succÃ¨s.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur : $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Historique des contributions',
            style: TextStyle(
              color: AppColors.navy,
              fontWeight: FontWeight.bold,
              fontSize: 19,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            widget.goalName,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 13,
              fontWeight: FontWeight.normal,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 450,
        child: FutureBuilder<List<SavingsContribution>>(
          future: _contributionsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 120,
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.emerald,
                  ),
                ),
              );
            }

            if (snapshot.hasError) {
              return const Text(
                'Impossible de charger les contributions.',
              );
            }

            final contributions = snapshot.data ?? [];

            if (contributions.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 25),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.savings_outlined,
                      size: 45,
                      color: Colors.grey,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Aucune contribution pour le moment.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              );
            }

            return SizedBox(
              height: 350,
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: contributions.length,
                separatorBuilder: (_, _) =>
                const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final contribution = contributions[index];

                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F9FA),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: Colors.grey.shade200,
                      ),
                    ),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          backgroundColor: Color(0xFFE0F2F1),
                          child: Icon(
                            Icons.savings,
                            color: AppColors.emerald,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${contribution.amount.toStringAsFixed(2)} MAD',
                                style: const TextStyle(
                                  color: AppColors.navy,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _formatDate(contribution.date),
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 12,
                                ),
                              ),
                              if (contribution.note != null &&
                                  contribution.note!.trim().isNotEmpty)
                                Text(
                                  contribution.note!,
                                  style: const TextStyle(
                                    color: Colors.black54,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Modifier',
                          onPressed: () =>
                              _editContribution(contribution),
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: AppColors.emerald,
                            size: 21,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Supprimer',
                          onPressed: () =>
                              _deleteContribution(contribution),
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                            size: 21,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'Fermer',
            style: TextStyle(color: AppColors.navy),
          ),
        ),
      ],
    );
  }
}


class _EditContributionDialog extends StatefulWidget {
  final SavingsContribution contribution;

  const _EditContributionDialog({
    required this.contribution,
  });

  @override
  State<_EditContributionDialog> createState() =>
      _EditContributionDialogState();
}

class _EditContributionDialogState
    extends State<_EditContributionDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _amountController;
  late final TextEditingController _noteController;

  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();

    _amountController = TextEditingController(
      text: widget.contribution.amount.toString(),
    );

    _noteController = TextEditingController(
      text: widget.contribution.note ?? '',
    );

    // Conserver la date actuelle de la contribution.
    _selectedDate = widget.contribution.date;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }

  Future<void> _selectDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
      helpText: 'Choisir la date de contribution',
      cancelText: 'Annuler',
      confirmText: 'Confirmer',
    );

    if (pickedDate == null || !mounted) return;

    setState(() {
      _selectedDate = pickedDate;
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final amount = double.parse(
      _amountController.text.trim().replaceAll(',', '.'),
    );

    final note = _noteController.text.trim();

    final updatedContribution = SavingsContribution(
      id: widget.contribution.id,
      goalId: widget.contribution.goalId,
      amount: amount,
      date: _selectedDate,
      note: note.isEmpty ? null : note,
    );

    Navigator.pop(context, updatedContribution);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      title: const Text(
        'Modifier la contribution',
        style: TextStyle(
          color: AppColors.navy,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Montant
              TextFormField(
                controller: _amountController,
                keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Montant (MAD)',
                  prefixIcon: const Icon(
                    Icons.payments_outlined,
                    color: AppColors.emerald,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: (value) {
                  final amount = double.tryParse(
                    (value ?? '').trim().replaceAll(',', '.'),
                  );

                  if (amount == null || amount <= 0) {
                    return 'Saisissez un montant valide.';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 15),

              // Date
              InkWell(
                onTap: _selectDate,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Date de contribution',
                    prefixIcon: const Icon(
                      Icons.calendar_month_outlined,
                      color: AppColors.emerald,
                    ),
                    suffixIcon: const Icon(
                      Icons.edit_calendar_outlined,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    _formatDate(_selectedDate),
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 15),

              // Note
              TextFormField(
                controller: _noteController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Note (facultative)',
                  prefixIcon: const Icon(
                    Icons.notes,
                    color: AppColors.emerald,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'Annuler',
            style: TextStyle(color: Colors.grey),
          ),
        ),
        ElevatedButton(
          onPressed: _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.emerald,
            foregroundColor: Colors.white,
          ),
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}




