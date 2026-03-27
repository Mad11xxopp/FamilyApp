import 'package:flutter/material.dart';
import '../models/child.dart';
import '../l10n/app_localizations.dart';

class ChildProfileScreen extends StatelessWidget {
  final Child child;
  const ChildProfileScreen({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(child.name),
          bottom: TabBar(
            tabs: [
              Tab(text: l.medications),
              Tab(text: l.illnesses),
            ],
          ),
        ),
        body: Column(
          children: [
            Container(
              color: Colors.teal[50],
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(radius: 40, backgroundImage: AssetImage(child.photoUrl)),
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.nameValue(child.name), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      Text(l.ageValue(child.age), style: const TextStyle(fontSize: 16)),
                      Text(l.genderValue(child.gender), style: const TextStyle(fontSize: 16)),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  ListView(
                    children: child.medications.map((m) => ListTile(
                      leading: const Icon(Icons.medication),
                      title: Text(m),
                    )).toList(),
                  ),
                  ListView(
                    children: child.illnesses.map((i) => ListTile(
                      leading: const Icon(Icons.local_hospital),
                      title: Text(i),
                    )).toList(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
