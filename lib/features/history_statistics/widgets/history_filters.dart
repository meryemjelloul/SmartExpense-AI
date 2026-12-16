import 'package:flutter/material.dart';

import '../../../utils/app_colors.dart';

/// RangÃ©e horizontale de filtres en pilules : catÃ©gorie, pÃ©riode, tri, effacer.
class HistoryFilters extends StatelessWidget {
  final String categoryLabel;
  final bool categoryActive;
  final String periodLabel;
  final bool periodActive;
  final bool ascending;
  final VoidCallback onCategoryTap;
  final VoidCallback onPeriodTap;
  final VoidCallback onSortTap;
  final VoidCallback? onClear;

  const HistoryFilters({
    super.key,
    required this.categoryLabel,
    required this.categoryActive,
    required this.periodLabel,
    required this.periodActive,
    required this.ascending,
    required this.onCategoryTap,
    required this.onPeriodTap,
    required this.onSortTap,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _FilterPill(
            icon: Icons.category_rounded,
            label: categoryLabel,
            active: categoryActive,
            onTap: onCategoryTap,
          ),
          const SizedBox(width: 8),
          _FilterPill(
            icon: Icons.date_range_rounded,
            label: periodLabel,
            active: periodActive,
            onTap: onPeriodTap,
          ),
          const SizedBox(width: 8),
          _FilterPill(
            icon: ascending
                ? Icons.arrow_upward_rounded
                : Icons.arrow_downward_rounded,
            label: ascending ? 'Plus ancien' : 'Plus rÃ©cent',
            active: ascending,
            onTap: onSortTap,
          ),
          if (onClear != null) ...[
            const SizedBox(width: 8),
            _FilterPill(
              icon: Icons.filter_alt_off_rounded,
              label: 'Effacer',
              active: false,
              accent: AppColors.expense,
              onTap: onClear!,
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final Color? accent;
  final VoidCallback onTap;

  const _FilterPill({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final foreground =
    active ? AppColors.white : (accent ?? AppColors.textPrimary);
    final iconColor = active ? AppColors.white : (accent ?? AppColors.navy);

    return Material(
      color: active ? AppColors.navy : AppColors.white,
      shape: StadiumBorder(
        side: BorderSide(color: active ? AppColors.navy : AppColors.border),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

