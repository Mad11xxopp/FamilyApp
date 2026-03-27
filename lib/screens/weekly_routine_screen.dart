import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../models/routine.dart';
import '../widgets/service_scope.dart';

class WeeklyRoutineScreen extends StatefulWidget {
  const WeeklyRoutineScreen({super.key});

  @override
  State<WeeklyRoutineScreen> createState() => _WeeklyRoutineScreenState();
}

class _WeeklyRoutineScreenState extends State<WeeklyRoutineScreen> {
  static const _days = [
    "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"
  ];

  Map<String, String> _localizedDays(AppLocalizations l) => {
    'Monday': l.monday,
    'Tuesday': l.tuesday,
    'Wednesday': l.wednesday,
    'Thursday': l.thursday,
    'Friday': l.friday,
    'Saturday': l.saturday,
    'Sunday': l.sunday,
  };

  Map<String, List<Routine>> _routinesByDay = {};
  bool _loading = true;

  final _activityController = TextEditingController();
  final _timeController = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load() async {
    final loc = ServiceScope.of(context);
    var all = await loc.routineRepo.getAll();

    if (all.isEmpty) {
      final defaults = {
        "Monday": ["School", "Homework", "Sleep"],
        "Tuesday": ["School", "Football", "Sleep"],
        "Wednesday": ["School", "Free Time", "Sleep"],
        "Thursday": ["School", "Art Class", "Sleep"],
        "Friday": ["School", "Family Time", "Sleep"],
        "Saturday": ["Sports", "Free Time", "Sleep"],
        "Sunday": ["Rest", "Groceries", "Sleep"],
      };
      for (final entry in defaults.entries) {
        for (final act in entry.value) {
          await loc.routineRepo.add(Routine(dayOfWeek: entry.key, activity: act));
        }
      }
      all = await loc.routineRepo.getAll();
    }

    final grouped = <String, List<Routine>>{};
    for (final r in all) {
      grouped.putIfAbsent(r.dayOfWeek, () => []).add(r);
    }
    if (mounted) setState(() { _routinesByDay = grouped; _loading = false; });
  }

  void _showAddDialog(String day) {
    _activityController.clear();
    _timeController.clear();
    final l = AppLocalizations.of(context)!;
    final localizedDay = _localizedDays(l)[day] ?? day;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(l.addActivityDay(localizedDay)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: _activityController, decoration: InputDecoration(labelText: l.activity)),
            TextField(controller: _timeController, decoration: InputDecoration(labelText: l.timeOptional)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
          ElevatedButton(
            onPressed: () async {
              if (_activityController.text.isEmpty) return;
              final loc = ServiceScope.of(context);
              await loc.routineRepo.add(Routine(
                dayOfWeek: day,
                activity: _activityController.text,
                time: _timeController.text.isNotEmpty ? _timeController.text : null,
              ));
              if (mounted) Navigator.pop(context);
              _load();
            },
            child: Text(l.add),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final dayNames = _localizedDays(l);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.weeklyRoutine),
        backgroundColor: Colors.teal,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
        padding: const EdgeInsets.all(16),
        children: _days.map((day) {
          final activities = _routinesByDay[day] ?? [];
          return Card(
            elevation: 4,
            margin: const EdgeInsets.only(bottom: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(dayNames[day] ?? day, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline, color: Colors.teal),
                        onPressed: () => _showAddDialog(day),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...activities.map((r) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle, size: 18, color: Colors.teal),
                        const SizedBox(width: 8),
                        Expanded(child: Text(r.time != null ? "${r.activity} (${r.time})" : r.activity)),
                        IconButton(
                          icon: const Icon(Icons.close, size: 16),
                          onPressed: () async {
                            final loc = ServiceScope.of(context);
                            await loc.routineRepo.delete(r.id!);
                            _load();
                          },
                        ),
                      ],
                    ),
                  )),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
