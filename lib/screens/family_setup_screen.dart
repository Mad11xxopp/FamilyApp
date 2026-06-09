import 'package:flutter/material.dart';
import '../core/constants.dart';
import 'create_family_screen.dart';
import 'join_family_screen.dart';

/// Shown after role selection. The user chooses to create a new family
/// or join an existing one using an invite code.
class FamilySetupScreen extends StatelessWidget {
  final String uid;
  final String userName;
  final FamilyRole role;
  final VoidCallback onComplete;

  const FamilySetupScreen({
    super.key,
    required this.uid,
    required this.userName,
    required this.role,
    required this.onComplete,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Family Setup'),
        backgroundColor: Colors.teal,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 20),
              Icon(Icons.family_restroom, size: 80, color: scheme.primary),
              const SizedBox(height: 20),
              Text(
                'Welcome, $userName!',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'Create a new family or join an existing one\nto get started.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontSize: 15),
              ),
              const SizedBox(height: 40),
              // Create family option
              _OptionCard(
                icon: Icons.add_home,
                title: 'Create a Family',
                subtitle: 'Start a new family and invite members',
                color: Colors.teal,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (routeContext) => CreateFamilyScreen(
                            uid: uid,
                            onComplete: () {
                              Navigator.pop(routeContext);
                              onComplete();
                            },
                          ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              // Join family option
              _OptionCard(
                icon: Icons.group_add,
                title: 'Join a Family',
                subtitle: 'Enter an invite code to join',
                color: Colors.blue,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (routeContext) => JoinFamilyScreen(
                            uid: uid,
                            userName: userName,
                            role: role,
                            onComplete: () {
                              Navigator.pop(routeContext);
                              onComplete();
                            },
                          ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _OptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: color.withAlpha(30),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.grey[400]),
            ],
          ),
        ),
      ),
    );
  }
}
