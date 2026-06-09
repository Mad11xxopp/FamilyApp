import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../widgets/service_scope.dart';

class DoctorRegistrationScreen extends StatefulWidget {
  final bool useCurrentFirebaseUser;

  const DoctorRegistrationScreen({
    super.key,
    this.useCurrentFirebaseUser = false,
  });

  @override
  State<DoctorRegistrationScreen> createState() =>
      _DoctorRegistrationScreenState();
}

class _DoctorRegistrationScreenState extends State<DoctorRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _phone = TextEditingController();
  final _clinic = TextEditingController();
  final _specialization = TextEditingController();
  final _license = TextEditingController();
  final _experience = TextEditingController(text: '0');
  final _city = TextEditingController();
  final _country = TextEditingController();
  final _medicalLicenseDoc = TextEditingController();
  final _employmentDoc = TextEditingController();
  final _idDoc = TextEditingController();
  final _diplomaDoc = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (widget.useCurrentFirebaseUser && user != null) {
      _email.text = user.email ?? '';
      _fullName.text = user.displayName ?? '';
    }
  }

  @override
  void dispose() {
    _fullName.dispose();
    _email.dispose();
    _password.dispose();
    _phone.dispose();
    _clinic.dispose();
    _specialization.dispose();
    _license.dispose();
    _experience.dispose();
    _city.dispose();
    _country.dispose();
    _medicalLicenseDoc.dispose();
    _employmentDoc.dispose();
    _idDoc.dispose();
    _diplomaDoc.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      User? user = FirebaseAuth.instance.currentUser;
      if (!widget.useCurrentFirebaseUser || user == null) {
        final credential = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
              email: _email.text.trim(),
              password: _password.text.trim(),
            );
        user = credential.user;
      }
      if (user != null) {
        await user.updateDisplayName(_fullName.text.trim());
        final token = await user.getIdToken();
        if (token != null && token.isNotEmpty && mounted) {
          ServiceScope.of(context).apiClient.setToken(token);
        }
      }

      if (!mounted) return;
      final doctor = await ServiceScope.of(
        context,
      ).doctorService.registerDoctor({
        'firebaseUid': user?.uid,
        'fullName': _fullName.text.trim(),
        'email': _email.text.trim(),
        'password': _password.text.trim(),
        'phoneNumber': _phone.text.trim(),
        'clinicName': _clinic.text.trim(),
        'specialization': _specialization.text.trim(),
        'medicalLicenseNumber': _license.text.trim(),
        'yearsOfExperience': int.tryParse(_experience.text.trim()) ?? 0,
        'city': _city.text.trim(),
        'country': _country.text.trim(),
        'documents': {
          'medicalLicense': _medicalLicenseDoc.text.trim(),
          'employmentCertificate': _employmentDoc.text.trim(),
          'idPassport': _idDoc.text.trim(),
          'diplomaCertificate': _diplomaDoc.text.trim(),
        },
      });

      if (!mounted) return;
      await ServiceScope.of(context).roles.registerMember(
        uid: user?.uid ?? _email.text.trim(),
        name: doctor.fullName,
        role: FamilyRole.doctor,
        phone: _phone.text.trim(),
        email: doctor.email,
      );
      if (!mounted) return;
      Navigator.pop(context);
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message ?? 'Doctor registration failed.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _friendlySubmitError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _friendlySubmitError(Object error) {
    final baseUrl = ServiceScope.of(context).apiClient.baseUrl;
    final message = error.toString();
    final lower = message.toLowerCase();
    final isNetworkError =
        lower.contains('clientexception') ||
        lower.contains('socketexception') ||
        lower.contains('network is unreachable') ||
        lower.contains('connection refused') ||
        lower.contains('failed host lookup') ||
        lower.contains('timed out');

    if (!isNetworkError) return message;

    if (baseUrl.contains('10.202.5.7')) {
      return 'Backend is unreachable. This build uses $baseUrl. '
          '10.202.5.7 works only in the Android emulator. For a real phone, '
          'rebuild the APK with --dart-define=API_BASE_URL=http://YOUR_PC_IP:3000 '
          'or use a hosted backend URL.';
    }

    return 'Backend is unreachable at $baseUrl. Make sure the Node backend is '
        'running, the phone is on the same Wi-Fi, and Windows Firewall allows '
        'port 3000.';
  }

  String? _required(String? value) {
    if (value == null || value.trim().isEmpty) return 'Required';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Doctor registration')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Verification is required before any medical data is visible.',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              if (_error != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _error!,
                    style: TextStyle(color: scheme.onErrorContainer),
                  ),
                ),
              _field(_fullName, 'Full name', Icons.badge_outlined),
              _field(_email, 'Email', Icons.mail_outline),
              _field(_password, 'Password', Icons.lock_outline, obscure: true),
              _field(_phone, 'Phone number', Icons.phone_outlined),
              _field(_clinic, 'Clinic name', Icons.apartment_outlined),
              _field(
                _specialization,
                'Specialization',
                Icons.medical_services_outlined,
              ),
              _field(_license, 'Medical license number', Icons.verified),
              _field(
                _experience,
                'Years of experience',
                Icons.timeline,
                keyboardType: TextInputType.number,
              ),
              _field(_city, 'City', Icons.location_city_outlined),
              _field(_country, 'Country', Icons.public),
              const SizedBox(height: 14),
              Text(
                'Verification documents',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              _field(
                _medicalLicenseDoc,
                'Medical license file URL/path',
                Icons.description,
              ),
              _field(
                _employmentDoc,
                'Clinic certificate file URL/path',
                Icons.business_center_outlined,
              ),
              _field(
                _idDoc,
                'ID or passport copy URL/path',
                Icons.perm_identity,
              ),
              _field(
                _diplomaDoc,
                'Diploma/certificate URL/path',
                Icons.school_outlined,
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _saving ? null : _submit,
                icon: const Icon(Icons.send_outlined),
                label:
                    _saving
                        ? const Text('Submitting...')
                        : const Text('Submit for verification'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool obscure = false,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboardType,
        validator: _required,
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
      ),
    );
  }
}
