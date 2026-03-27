import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/schedule_event.dart';

/// A reusable card that displays a [ScheduleEvent] with edit and delete actions.
///
/// Shows the event title, description, formatted date/time, participants,
/// category badge, and a colored side stripe based on category.
///
/// ```dart
/// ScheduleEventCard(
///   event: myEvent,
///   onEdit: () => _editEvent(myEvent),
///   onDelete: () => _deleteEvent(myEvent),
/// )
/// ```
class ScheduleEventCard extends StatelessWidget {
  const ScheduleEventCard({
    super.key,
    required this.event,
    this.onEdit,
    this.onDelete,
    this.onTap,
  });

  final ScheduleEvent event;

  /// Called when the user taps the edit button.
  final VoidCallback? onEdit;

  /// Called when the user taps the delete button.
  final VoidCallback? onDelete;

  /// Called when the user taps the card body itself.
  final VoidCallback? onTap;

  // ─── Category helpers ────────────────────────────────────────────────────

  static Color categoryColor(String? category) {
    switch (category) {
      case 'school':
        return Colors.blue;
      case 'sport':
        return Colors.green;
      case 'family':
        return Colors.orange;
      case 'medical':
        return Colors.red;
      case 'shopping':
        return Colors.purple;
      default:
        return Colors.teal;
    }
  }

  static IconData categoryIcon(String? category) {
    switch (category) {
      case 'school':
        return Icons.school;
      case 'sport':
        return Icons.sports_soccer;
      case 'family':
        return Icons.family_restroom;
      case 'medical':
        return Icons.medical_services;
      case 'shopping':
        return Icons.shopping_cart;
      default:
        return Icons.event;
    }
  }

  // ─── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final color = categoryColor(event.category);

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap ?? onEdit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Top row: stripe + icon + title + actions ──────────────
            Row(
              children: [
                Container(width: 5, height: 80, color: color),
                const SizedBox(width: 12),
                CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.12),
                  child: Icon(categoryIcon(event.category),
                      color: color, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          event.title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _dateTimeLine(context),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.primary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
                if (onEdit != null)
                  IconButton(
                    icon: Icon(Icons.edit_outlined,
                        size: 20, color: colorScheme.primary),
                    tooltip: 'Edit event',
                    onPressed: onEdit,
                  ),
                if (onDelete != null)
                  IconButton(
                    icon: Icon(Icons.delete_outline,
                        size: 20, color: colorScheme.error),
                    tooltip: 'Delete event',
                    onPressed: onDelete,
                  ),
                const SizedBox(width: 4),
              ],
            ),

            // ── Description ──────────────────────────────────────────
            if (_hasDescription)
              Padding(
                padding: const EdgeInsets.fromLTRB(61, 0, 16, 8),
                child: Text(
                  event.description!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),

            // ── Participants chips ───────────────────────────────────
            if (_participantNames.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(61, 0, 16, 12),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: _participantNames.map((name) {
                    return Chip(
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      avatar: CircleAvatar(
                        radius: 10,
                        child: Text(
                          name[0].toUpperCase(),
                          style: const TextStyle(fontSize: 10),
                        ),
                      ),
                      label: Text(name, style: const TextStyle(fontSize: 12)),
                      padding: EdgeInsets.zero,
                    );
                  }).toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ─── Private helpers ─────────────────────────────────────────────────────

  bool get _hasDescription =>
      event.description != null && event.description!.isNotEmpty;

  /// Merge participants from both legacy [childName] and new [participants].
  List<String> get _participantNames {
    final raw = <String>[];
    if (event.participants != null && event.participants!.isNotEmpty) {
      raw.addAll(event.participants!.split(','));
    } else if (event.childName != null && event.childName!.isNotEmpty) {
      raw.addAll(event.childName!.split(','));
    }
    return raw.map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  }

  String _dateTimeLine(BuildContext context) {
    final date = DateFormat.yMMMd().format(event.date);
    if (event.time != null && event.time!.isNotEmpty) {
      return '$date · ${event.time}';
    }
    return '$date · All day';
  }
}
