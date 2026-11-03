import 'package:flutter/material.dart';
import '../../../core/network/auth_dependencies.dart';
import '../../../data/models/auth_user.dart';
import '../../home/presentation/home_screen.dart';
import '../../onboarding/presentation/onboarding_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, this.restoreSession});

  final Future<AuthUser?> Function()? restoreSession;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late Future<AuthUser?> _session;

  Future<AuthUser?> _restore() =>
      widget.restoreSession?.call() ??
      AuthDependencies.authRepository.restoreSession();

  @override
  void initState() {
    super.initState();
    _session = _restore();
  }

  void _retry() => setState(() => _session = _restore());

  @override
  Widget build(BuildContext context) => FutureBuilder<AuthUser?>(
        future: _session,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cloud_off_outlined, size: 48),
                      const SizedBox(height: 12),
                      const Text(
                        'Could not verify your session. Check your connection and retry.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _retry, child: const Text('Retry')),
                      TextButton(
                        onPressed: () async {
                          await AuthDependencies.authRepository.logout();
                          if (mounted) _retry();
                        },
                        child: const Text('Sign in again'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
          final user = snapshot.data;
          if (user == null) return const OnboardingScreen();
          return HomeScreen(userName: user.name, userEmail: user.email);
        },
      );
}
