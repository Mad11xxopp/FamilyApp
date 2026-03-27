import 'package:flutter/material.dart';

import '../models/budget_entry.dart';

/// A reusable card that displays a [BudgetEntry] with edit and delete actions.
///
/// Shows the entry title, formatted amount, category badge, and date.
/// A colored side stripe indicates the category at a glance.
///
/// ```dart
/// BudgetEntryCard(
///   entry: myEntry,
///   onEdit: () => _editEntry(myEntry),
///   onDelete: () => _deleteEntry(myEntry),
/// )
/// ```
class BudgetEntryCard extends StatelessWidget {
  const BudgetEntryCard({
    super.key,
    required this.entry,
    this.onEdit,
    this.onDelete,
    this.onTap,
    this.currency = '₸',
  });

  final BudgetEntry entry;

  /// Called when the user taps the edit button.
  final VoidCallback? onEdit;

  /// Called when the user taps the delete button.
  final VoidCallback? onDelete;

  /// Called when the user taps the card body itself.
  final VoidCallback? onTap;

  /// Currency symbol displayed next to the amount.
  final String currency;

  // ─── Category helpers ────────────────────────────────────────────────────

  static const _categoryColors = <String, Color>{
    'Food': Color(0xFFEF6C00), // orange[800]
    'Transport': Color(0xFF1976D2), // blue[700]
    'Entertainment': Color(0xFFEC407A), // pink[400]
    'Education': Color(0xFF7E57C2), // deepPurple[400]
    'Medical': Color(0xFFEF5350), // red[400]
  };

  static const _categoryIcons = <String, IconData>{
    'Food': Icons.restaurant,
    'Transport': Icons.directions_bus,
    'Entertainment': Icons.movie,
    'Education': Icons.school,
    'Medical': Icons.local_hospital,
  };

  static Color categoryColor(String category) =>
      _categoryColors[category] ?? Colors.teal;

  static IconData categoryIcon(String category) =>
      _categoryIcons[category] ?? Icons.receipt_long;

  // ─── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final color = categoryColor(entry.category);

    final dateStr =
        '${entry.date.year}-${_pad(entry.date.month)}-${_pad(entry.date.day)}';

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap ?? onEdit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Top row: stripe + icon + title/amount + actions ───────
            Row(
              children: [
                Container(width: 5, height: 80, color: color),
                const SizedBox(width: 12),
                CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.12),
                  child:
                      Icon(categoryIcon(entry.category), color: color, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${entry.allocatedAmount.toStringAsFixed(0)} $currency',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (onEdit != null)
                  IconButton(
                    icon: Icon(Icons.edit_outlined,
                        size: 20, color: colorScheme.primary),
                    tooltip: 'Edit entry',
                    onPressed: onEdit,
                  ),
                if (onDelete != null)
                  IconButton(
                    icon: Icon(Icons.delete_outline,
                        size: 20, color: colorScheme.error),
                    tooltip: 'Delete entry',
                    onPressed: onDelete,
                  ),
                const SizedBox(width: 4),
              ],
            ),

            // ── Bottom row: category chip + date ─────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(61, 0, 16, 12),
              child: Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      entry.category,
                      style: TextStyle(
                        color: color,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Icon(Icons.calendar_today,
                      size: 14, color: colorScheme.onSurfaceVariant),
                  const SizedBox(width: 4),
                  Text(
                    dateStr,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),

            // ── Notes (if present) ───────────────────────────────────
            if (entry.notes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(61, 0, 16, 12),
                child: Text(
                  entry.notes,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _pad(int n) => n.toString().padLeft(2, '0');
}
