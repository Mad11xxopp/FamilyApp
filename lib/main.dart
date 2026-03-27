import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'l10n/app_localizations.dart';
import 'services/service_locator.dart';
import 'widgets/service_scope.dart';
import 'settings_notifier.dart';
import 'screens/main_screen.dart';
import 'screens/login_screen.dart';
import 'screens/role_selection_screen.dart';
import 'screens/family_setup_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    final locator = ServiceLocator();
    await locator.init();
    await loadSavedLocale();

    runApp(MyApp(locator: locator));
  } catch (e, st) {
    debugPrint('Startup error: $e');
    debugPrintStack(stackTrace: st);

    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text('Startup failed: $e'),
          ),
        ),
      ),
    );
  }
}

class MyApp extends StatelessWidget {
  final ServiceLocator locator;

  const MyApp({super.key, required this.locator});

  @override
  Widget build(BuildContext context) {
    return ServiceScope(
      locator: locator,
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: themeNotifier,
        builder: (context, mode, _) {
          return ValueListenableBuilder<Locale>(
            valueListenable: localeNotifier,
            builder: (context, locale, _) {
              return MaterialApp(
                title: 'Family Hub',
                debugShowCheckedModeBanner: false,
                themeMode: mode,
                locale: locale,
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                theme: ThemeData(
                  colorSchemeSeed: Colors.teal,
                  useMaterial3: true,
                  brightness: Brightness.light,
                ),
                darkTheme: ThemeData(
                  colorSchemeSeed: Colors.teal,
                  useMaterial3: true,
                  brightness: Brightness.dark,
                ),
                home: AuthGate(locator: locator),
              );
            },
          );
        },
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  final ServiceLocator locator;

  const AuthGate({super.key, required this.locator});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasData) {
          return UserBootstrap(
            locator: locator,
            user: snapshot.data!,
          );
        }

        return const LoginScreen();
      },
    );
  }
}

class UserBootstrap extends StatefulWidget {
  final ServiceLocator locator;
  final User user;

  const UserBootstrap({
    super.key,
    required this.locator,
    required this.user,
  });

  @override
  State<UserBootstrap> createState() => _UserBootstrapState();
}

class _UserBootstrapState extends State<UserBootstrap> {
  late Future<_BootstrapResult> _future;

  @override
  void initState() {
    super.initState();
    _future = _bootstrap();
  }

  Future<_BootstrapResult> _bootstrap() async {
    final hasRole = await widget.locator.roles.ensureMemberLoaded(
      uid: widget.user.uid,
    );
    if (!hasRole) return _BootstrapResult.needsRole;

    final hasFamily = await widget.locator.familyService.userHasFamily(
      widget.user.uid,
    );
    if (!hasFamily) return _BootstrapResult.needsFamily;

    // Set the family code on the sync service so Firestore data is scoped
    // to the correct family collection.
    final family = await widget.locator.familyService.getFamilyForUser(
      widget.user.uid,
    );
    if (family != null) {
      widget.locator.sync.setFamilyCode(family.familyCode);
      widget.locator.sync.startListening();
    }

    return _BootstrapResult.ready;
  }

  void _retry() {
    setState(() {
      _future = _bootstrap();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_BootstrapResult>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Text('User setup failed: ${snapshot.error}'),
            ),
          );
        }

        switch (snapshot.data!) {
          case _BootstrapResult.needsRole:
            return RoleSelectionScreen(
              uid: widget.user.uid,
              email: widget.user.email,
              onComplete: _retry,
            );
          case _BootstrapResult.needsFamily:
            final member = widget.locator.roles.currentMember!;
            return FamilySetupScreen(
              uid: widget.user.uid,
              userName: member.name,
              role: member.role,
              onComplete: _retry,
            );
          case _BootstrapResult.ready:
            return const MainScreen();
        }
      },
    );
  }
}

enum _BootstrapResult { needsRole, needsFamily, ready }