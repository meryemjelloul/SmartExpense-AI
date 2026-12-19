import 'package:flutter/material.dart';

import '../models/category.dart';
import '../utils/app_colors.dart';
import '../utils/category_icons.dart';

/// Sélecteur déroulant réutilisable pour choisir une catégorie depuis SQLite
/// sans détruire l'arbre de FormField lors des mises à jour automatiques.
class CategoryPicker extends StatelessWidget {
  final List<Category> categories;
  final int? selectedCategoryId;
  final ValueChanged<int?> onChanged;
  final InputDecoration decoration;

  const CategoryPicker({
    super.key,
    required this.categories,
    required this.selectedCategoryId,
    required this.onChanged,
    required this.decoration,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor = isDark
        ? theme.colorScheme.onSurface
        : AppColors.textPrimary;
    final iconMuted = isDark
        ? theme.colorScheme.onSurfaceVariant
        : AppColors.textSecondary;

    final int? safeValue = categories.any(
      (c) => c.idCategorie == selectedCategoryId,
    )
        ? selectedCategoryId
        : null;

    return InputDecorator(
      decoration: decoration.copyWith(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 6,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: safeValue,
          isExpanded: true,
          hint: const Text('Sélectionner une catégorie'),
          icon: Icon(Icons.keyboard_arrow_down_rounded, color: iconMuted),
          items: categories.map((category) {
            final color = AppColors.fromHex(category.couleur);
            return DropdownMenuItem<int>(
              value: category.idCategorie,
              child: Row(
                children: [
                  Icon(iconFromName(category.icone), color: color, size: 21),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      category.active
                          ? category.nomCategorie
                          : '${category.nomCategorie} (désactivée)',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: textColor, fontSize: 14),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}