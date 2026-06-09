import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import '../widgets/service_scope.dart';

class PinScreen extends StatefulWidget {
  const PinScreen({super.key});

  @override
  State<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends State<PinScreen> {
  static const _legacyPinHashKey = 'pin_hash';
  static const _legacyPinSaltKey = 'pin_salt';
  static const _pinHashPrefix = 'pin_hash_';
  static const _pinSaltPrefix = 'pin_salt_';

  final _pinController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _loading = true;
  bool _hasPin = false;
  String? _scopeId;
  String? _scopeLabel;

  @override
  void initState() {
    super.initState();
    _loadPinState();
  }

  @override
  void dispose() {
    _pinController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _loadPinState() async {
    final prefs = await SharedPreferences.getInstance();
    final scope = await _resolveScope();
    await _migrateLegacyPinIfNeeded(prefs, scope);
    if (!mounted) return;
    setState(() {
      _scopeId = scope.id;
      _scopeLabel = scope.label;
      _hasPin = prefs.getString(_pinHashKey(scope.id)) != null;
      _loading = false;
    });
  }

  Future<void> _submit() async {
    final l = AppLocalizations.of(context)!;
    final pin = _pinController.text.trim();

    if (!_isValidPin(pin)) {
      _showMessage('PIN должен состоять из 4-6 цифр');
      return;
    }

    if (_hasPin) {
      await _verifyPin(pin, l);
    } else {
      await _saveNewPin(pin);
    }
  }

  Future<void> _verifyPin(String pin, AppLocalizations l) async {
    final scopeId = _scopeId;
    if (scopeId == null) return;
    final prefs = await SharedPreferences.getInstance();
    final salt = prefs.getString(_pinSaltKey(scopeId));
    final savedHash = prefs.getString(_pinHashKey(scopeId));

    if (salt != null && savedHash == _hashPin(pin, salt)) {
      _showMessage(l.pinVerified);
      if (mounted) Navigator.pop(context, true);
      return;
    }

    _pinController.clear();
    _showMessage(l.wrongPin);
  }

  Future<void> _saveNewPin(String pin) async {
    final scopeId = _scopeId;
    if (scopeId == null) return;
    final confirmPin = _confirmController.text.trim();
    if (pin != confirmPin) {
      _showMessage('PIN не совпадает');
      return;
    }

    final salt = _newSalt();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pinSaltKey(scopeId), salt);
    await prefs.setString(_pinHashKey(scopeId), _hashPin(pin, salt));

    _showMessage('PIN сохранен');
    if (mounted) Navigator.pop(context, true);
  }

  bool _isValidPin(String value) => RegExp(r'^\d{4,6}$').hasMatch(value);

  String _pinHashKey(String scopeId) => '$_pinHashPrefix$scopeId';

  String _pinSaltKey(String scopeId) => '$_pinSaltPrefix$scopeId';

  Future<_PinScope> _resolveScope() async {
    final locator = ServiceScope.read(context);
    final member = locator.roles.currentMember;
    final familyId = member?.familyId;

    if (familyId != null) {
      final family = await locator.familyService.getFamilyById(familyId);
      if (family != null) {
        return _PinScope(
          id: 'family_${family.familyCode}',
          label: '${family.name} (${family.familyCode})',
        );
      }
      return _PinScope(id: 'family_id_$familyId', label: 'Family #$familyId');
    }

    if (member != null) {
      return _PinScope(id: 'member_${member.uid}', label: member.name);
    }

    return const _PinScope(id: 'global_fallback', label: 'This device');
  }

  Future<void> _migrateLegacyPinIfNeeded(
    SharedPreferences prefs,
    _PinScope scope,
  ) async {
    final scopedHashKey = _pinHashKey(scope.id);
    final scopedSaltKey = _pinSaltKey(scope.id);
    if (prefs.getString(scopedHashKey) != null) return;

    final legacyHash = prefs.getString(_legacyPinHashKey);
    final legacySalt = prefs.getString(_legacyPinSaltKey);
    if (legacyHash == null || legacySalt == null) return;

    await prefs.setString(scopedHashKey, legacyHash);
    await prefs.setString(scopedSaltKey, legacySalt);
    await prefs.remove(_legacyPinHashKey);
    await prefs.remove(_legacyPinSaltKey);
  }

  String _newSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64UrlEncode(bytes);
  }

  String _hashPin(String pin, String salt) {
    final bytes = utf8.encode('$salt:$pin');
    return sha256.convert(bytes).toString();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(l.pinLock), backgroundColor: Colors.teal),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(
                          _hasPin ? Icons.lock_open : Icons.lock_outline,
                          size: 48,
                          color: Colors.teal,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _hasPin ? l.enterPin : 'Создайте PIN',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _hasPin
                              ? 'Введите PIN, чтобы открыть защищенный раздел.'
                              : 'PIN хранится на этом устройстве как хеш, не в открытом виде.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey[700]),
                        ),
                        if (_scopeLabel != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            'PIN scope: $_scopeLabel',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                        ],
                        const SizedBox(height: 20),
                        _pinField(
                          controller: _pinController,
                          label: l.enterPin,
                        ),
                        if (!_hasPin) ...[
                          const SizedBox(height: 12),
                          _pinField(
                            controller: _confirmController,
                            label: 'Повторите PIN',
                          ),
                        ],
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: _submit,
                          icon: Icon(
                            _hasPin ? Icons.verified_user : Icons.save,
                          ),
                          label: Text(_hasPin ? l.verify : l.save),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
    );
  }

  Widget _pinField({
    required TextEditingController controller,
    required String label,
  }) {
    return TextField(
      controller: controller,
      obscureText: true,
      keyboardType: TextInputType.number,
      maxLength: 6,
      textInputAction: TextInputAction.done,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        counterText: '',
      ),
      onSubmitted: (_) => _submit(),
    );
  }
}

class _PinScope {
  final String id;
  final String label;

  const _PinScope({required this.id, required this.label});
}
