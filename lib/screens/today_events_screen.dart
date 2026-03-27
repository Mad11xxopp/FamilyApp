import 'package:flutter/material.dart';
import '../models/event.dart';
import '../l10n/app_localizations.dart';
import '../widgets/service_scope.dart';

class TodayEventsScreen extends StatefulWidget {
  const TodayEventsScreen({super.key});

  @override
  State<TodayEventsScreen> createState() => _TodayEventsScreenState();
}

class _TodayEventsScreenState extends State<TodayEventsScreen> {
  List<Event> _events = [];
  bool _loading = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load() async {
    final loc = ServiceScope.of(context);
    final events = await loc.eventRepo.getByDate(DateTime.now());
    if (mounted) setState(() { _events = events; _loading = false; });
  }

  IconData _iconFor(String? category) {
    switch (category) {
      case 'school': return Icons.school;
      case 'medical': return Icons.local_hospital;
      case 'shopping': return Icons.shopping_cart;
      case 'sport': return Icons.sports_soccer;
      case 'family': return Icons.family_restroom;
      default: return Icons.event;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l.todayEvents), backgroundColor: Colors.teal),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _events.isEmpty
              ? Center(child: Text(l.noEventsToday))
              : ListView.builder(
                  itemCount: _events.length,
                  itemBuilder: (context, index) {
                    final event = _events[index];
                    return ListTile(
                      leading: Icon(_iconFor(event.category)),
                      title: Text(event.title),
                      subtitle: Text(event.time ?? ''),
                    );
                  },
                ),
    );
  }
}
