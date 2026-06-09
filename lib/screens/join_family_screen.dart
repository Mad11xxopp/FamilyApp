import 'dart:async';

import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../widgets/service_scope.dart';

/// Screen where a user joins an existing family using an invite code.
class JoinFamilyScreen extends StatefulWidget {
  final String uid;
  final String userName;
  final FamilyRole role;
  final VoidCallback onComplete;

  const JoinFamilyScreen({
    super.key,
    required this.uid,
    required this.userName,
    required this.role,
    required this.onComplete,
  });

  @override
  State<JoinFamilyScreen> createState() => _JoinFamilyScreenState();
}

class _JoinFamilyScreenState extends State<JoinFamilyScreen> {
  final _codeController = TextEditingController();
  bool _saving = false;
  String? _error;

  Future<void> _join() async {
    final code = _codeController.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() => _error = 'Please enter a family code');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final locator = ServiceScope.read(context);
      final family = await locator.familyService.joinFamily(
        code: code,
        uid: widget.uid,
        role: widget.role,
        userName: widget.userName,
        birthYear: locator.roles.currentMember?.birthYear,
      );

      if (!mounted) return;

      if (family == null) {
        setState(() {
          _error = 'No family found with that code';
          _saving = false;
        });
        return;
      }

      final member = locator.roles.currentMember;
      if (member != null) {
        unawaited(
          locator.backendAccountService.linkCurrentUserToFamily(
            member: member.copyWith(familyId: family.id),
            familyCode: family.familyCode,
            familyName: family.name,
          ),
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Joined ${family.name}!')));
      widget.onComplete();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _saving = false;
      });
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Join Family'),
        backgroundColor: Colors.teal,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.group_add, size: 64, color: scheme.primary),
              const SizedBox(height: 16),
              Text(
                'Join a Family',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'Enter the 6-character invite code\nshared by your family admin.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 32),
              TextField(
                controller: _codeController,
                decoration: InputDecoration(
                  labelText: 'Family Code',
                  hintText: 'e.g. ABC123',
                  prefixIcon: const Icon(Icons.vpn_key),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                textCapitalization: TextCapitalization.characters,
                maxLength: 6,
                style: const TextStyle(
                  fontSize: 24,
                  letterSpacing: 4,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: scheme.error),
                  textAlign: TextAlign.center,
                ),
              ],
              const Spacer(),
              SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed: _saving ? null : _join,
                  child:
                      _saving
                          ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                          : const Text(
                            'Join Family',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
