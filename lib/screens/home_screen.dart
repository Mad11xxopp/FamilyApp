import 'package:flutter/material.dart';
import '../models/child.dart';
import '../models/event.dart';
import '../l10n/app_localizations.dart';
import '../widgets/service_scope.dart';
import 'child_profile_screen.dart';
import 'dashboard_screen.dart';

class HomeScreen extends StatefulWidget {
  final List<Child> children;
  final VoidCallback? onChanged;
  const HomeScreen({super.key, required this.children, this.onChanged});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Event> _todayEvents = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadTodayEvents();
  }

  Future<void> _loadTodayEvents() async {
    final locator = ServiceScope.of(context);
    final events = await locator.eventRepo.getByDate(DateTime.now());

    // Seed some default events if none exist.
    if (events.isEmpty) {
      final defaults = [
        Event(title: 'School', date: DateTime.now(), time: '08:30', childName: 'Ali', category: 'school'),
        Event(title: 'Doctor Appointment', date: DateTime.now(), time: '15:00', childName: 'Sara', category: 'medical'),
        Event(title: 'Buy Groceries', date: DateTime.now(), time: '18:00', description: 'Milk, Bread, Fruits', category: 'shopping'),
      ];
      for (final e in defaults) {
        await locator.eventRepo.add(e);
      }
      final seeded = await locator.eventRepo.getByDate(DateTime.now());
      if (mounted) setState(() => _todayEvents = seeded);
    } else {
      if (mounted) setState(() => _todayEvents = events);
    }
  }

  IconData _iconForCategory(String? category) {
    switch (category) {
      case 'school': return Icons.school;
      case 'medical': return Icons.medical_services;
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
      appBar: AppBar(
        title: Text(l.familyHub),
        backgroundColor: Colors.teal,
        elevation: 0,
      ),
      body: Container(
        color: Colors.teal[50],
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              l.myKids,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),

            ...widget.children.map((child) => GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          ChildProfileScreen(child: child)),
                );
              },
              child: Card(
                margin: const EdgeInsets.symmetric(vertical: 8),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
                elevation: 5,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 40,
                        backgroundImage: AssetImage(child.photoUrl),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              child.name,
                              style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold),
                            ),
                            Text(l.ageValue(child.age)),
                            Text(l.genderValue(child.gender)),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Icon(Icons.medication,
                                    size: 16,
                                    color: Colors.teal[700]),
                                const SizedBox(width: 4),
                                Text(l.medsCount(child.medications.length)),
                                const SizedBox(width: 12),
                                Icon(Icons.local_hospital,
                                    size: 16,
                                    color: Colors.red[400]),
                                const SizedBox(width: 4),
                                Text(l.illnessesCount(child.illnesses.length)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward_ios, size: 16),
                    ],
                  ),
                ),
              ),
            )),

            const SizedBox(height: 24),

            Text(
              l.todayEvents,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),

            ..._todayEvents.map((event) => _eventCard(
              icon: _iconForCategory(event.category),
              title: event.title,
              subtitle: event.childName != null
                  ? "${event.childName} — ${event.time ?? ''}"
                  : event.description ?? event.time ?? '',
            )),

            const SizedBox(height: 24),

            Text(
              l.dashboard,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),

            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const DashboardScreen()),
                );
              },
              child: Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
                elevation: 4,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.teal[100],
                    child: const Icon(Icons.dashboard, color: Colors.teal),
                  ),
                  title: Text(l.familyDashboard,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(l.scheduleBudgetHealthMore),
                  trailing:
                      const Icon(Icons.arrow_forward_ios, size: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _eventCard({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      elevation: 4,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.teal[100],
          child: Icon(icon, color: Colors.teal),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
      ),
    );
  }
}
