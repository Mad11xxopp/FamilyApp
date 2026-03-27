import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';

class PinScreen extends StatefulWidget {
  const PinScreen({super.key});

  @override
  State<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends State<PinScreen> {
  final TextEditingController controller = TextEditingController();
  final String pin = "1234"; // TODO: store hashed PIN in secure storage

  void checkPin() {
    final l = AppLocalizations.of(context)!;
    if (controller.text == pin) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.pinVerified)),
      );
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.wrongPin)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l.pinLock), backgroundColor: Colors.teal),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(l.enterPin, style: const TextStyle(fontSize: 24)),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 4,
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
            const SizedBox(height: 20),
            ElevatedButton(onPressed: checkPin, child: Text(l.verify)),
          ],
        ),
      ),
    );
  }
}
