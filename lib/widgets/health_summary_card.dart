import 'package:flutter/material.dart';
import '../models/child.dart';
import '../models/health_record.dart';
import '../services/health_service.dart';

/// A reusable card that displays a child's name, avatar, and a compact
/// summary of their allergies, medications, and recent doctor notes.
///
/// Designed to look consistent across any screen in the family health module.
/// Provide [onTap] to navigate to the child's full health detail page.
///
/// ```dart
/// HealthSummaryCard(
///   child: child,
///   summary: summary,
///   onTap: () => navigateToDetail(child.id!),
/// )
/// ```
class HealthSummaryCard extends StatelessWidget {
  /// The child whose health data is being summarised.
  final Child child;

  /// Pre-computed health summary (grouped record lists).
  final ChildHealthSummary summary;

  /// Called when the user taps anywhere on the card.
  final VoidCallback? onTap;

  /// Maximum number of allergy / medication chips to show before "+N more".
  final int maxChips;

  /// Maximum number of doctor-note entries to preview.
  final int maxNotes;

  const HealthSummaryCard({
    super.key,
    required this.child,
    required this.summary,
    this.onTap,
    this.maxChips = 4,
    this.maxNotes = 2,
  });

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),
              _buildAllergyRow(),
              const SizedBox(height: 8),
              _buildMedicationRow(),
              if (summary.doctorNotes.isNotEmpty) ...[
                const SizedBox(height: 8),
                _buildNotesRow(),
              ],
              const SizedBox(height: 10),
              _buildFooter(),
            ],
          ),
        ),
      ),
    );
  }

  // ── Header ─────────────────────────────────────────────────────────────────

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: 26,
          backgroundImage: AssetImage(child.photoUrl),
          backgroundColor: Colors.teal.withAlpha(30),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                child.name,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Age ${child.age}  ·  ${child.gender}',
                style: TextStyle(color: Colors.grey[600], fontSize: 13),
              ),
            ],
          ),
        ),
        // Sync status dot — visible only when the record set is pending.
        Icon(Icons.chevron_right_rounded, color: Colors.grey[400]),
      ],
    );
  }

  // ── Allergy row ────────────────────────────────────────────────────────────

  Widget _buildAllergyRow() {
    return _SummaryRow(
      icon: Icons.warning_amber_rounded,
      color: Colors.orange,
      label: 'Allergies',
      items: summary.allergies,
      maxChips: maxChips,
      emptyHint: 'None recorded',
    );
  }

  // ── Medication row ─────────────────────────────────────────────────────────

  Widget _buildMedicationRow() {
    final meds = summary.medications;
    if (meds.isEmpty) {
      return _SummaryRow(
        icon: Icons.medication,
        color: Colors.blue,
        label: 'Medications',
        items: const [],
        maxChips: maxChips,
        emptyHint: 'None recorded',
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.medication, size: 17, color: Colors.blue[600]),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Medications (${meds.length})',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: Colors.blue[700],
                ),
              ),
              const SizedBox(height: 4),
              ...meds.take(maxChips).map((med) {
                final info = MedicationInfo.parse(med.description);
                final sub = info.summary;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(
                    children: [
                      Text(
                        '• ${med.title}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (sub.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            sub,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }),
              if (meds.length > maxChips)
                Text(
                  '+${meds.length - maxChips} more',
                  style: TextStyle(color: Colors.blue[400], fontSize: 12),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Doctor notes row ───────────────────────────────────────────────────────

  Widget _buildNotesRow() {
    final sorted = List<HealthRecord>.from(summary.doctorNotes)
      ..sort((a, b) {
        final da = a.date ?? a.updatedAt;
        final db = b.date ?? b.updatedAt;
        return db.compareTo(da);
      });

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.purple.withAlpha(15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.purple.withAlpha(40)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.note_alt, size: 15, color: Colors.purple[600]),
              const SizedBox(width: 6),
              Text(
                'Recent Notes (${sorted.length})',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: Colors.purple[700],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ...sorted.take(maxNotes).map((note) {
            final dateStr =
                note.date != null ? _formatDateShort(note.date!) : null;
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding:
                        const EdgeInsets.only(top: 5, left: 4, right: 8),
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: Colors.purple.withAlpha(150),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                note.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: Colors.purple[800],
                                ),
                              ),
                            ),
                            if (dateStr != null) ...[
                              const SizedBox(width: 6),
                              Text(
                                dateStr,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.purple[400],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (note.description.isNotEmpty)
                          Text(
                            note.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
          if (sorted.length > maxNotes)
            Padding(
              padding: const EdgeInsets.only(left: 20, top: 2),
              child: Text(
                '+${sorted.length - maxNotes} more',
                style: TextStyle(color: Colors.purple[400], fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  // ── Footer ─────────────────────────────────────────────────────────────────

  Widget _buildFooter() {
    final total = summary.totalRecords;
    if (total == 0) {
      return Text(
        'No health records yet — tap to add.',
        style: TextStyle(
            color: Colors.grey[500], fontStyle: FontStyle.italic, fontSize: 13),
      );
    }
    return Text(
      '$total health record${total == 1 ? '' : 's'}  ·  Tap for details',
      style: TextStyle(
        color: Colors.teal[400],
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  static String _formatDateShort(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${d.day} ${months[(d.month - 1).clamp(0, 11)]} ${d.year}';
  }
}

// ── Reusable chip-based summary row ──────────────────────────────────────────

/// Displays a labelled row with coloured chips for each record title.
/// Shows [emptyHint] in grey when [items] is empty.
class _SummaryRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final List<HealthRecord> items;
  final int maxChips;
  final String emptyHint;

  const _SummaryRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.items,
    required this.maxChips,
    required this.emptyHint,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                items.isEmpty ? label : '$label (${items.length})',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: items.isEmpty ? Colors.grey[700] : color,
                ),
              ),
              const SizedBox(height: 4),
              if (items.isEmpty)
                Text(
                  emptyHint,
                  style: TextStyle(color: Colors.grey[400], fontSize: 13),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ...items.take(maxChips).map((r) => Tooltip(
                          message: r.description.isNotEmpty
                              ? r.description
                              : r.title,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: color.withAlpha(25),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: color.withAlpha(70)),
                            ),
                            child: Text(
                              r.title,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: color,
                              ),
                            ),
                          ),
                        )),
                    if (items.length > maxChips)
                      Text(
                        '+${items.length - maxChips} more',
                        style: TextStyle(color: color, fontSize: 12),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}
