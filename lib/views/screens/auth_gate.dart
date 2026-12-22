import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_spacing.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import '../../view_models/profile_view_model.dart';
import '../../view_models/score_sync_controller.dart';
import '../../view_models/session_view_model.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final SessionViewModel _model;
  late Stream<User?> _session;

  @override
  void initState() {
    super.initState();
    // Read the providers here: reading them during build is not allowed.
    _model = SessionViewModel(
      profile: context.read<ProfileViewModel>(),
      sync: context.read<ScoreSyncController>(),
    );
    _session = _model.watch();
  }

  @override
  void dispose() {
    _model.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _session,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: context.space.md,
                children: [
                  Text(SessionViewModel.errorMessage(snapshot.error)),
                  TextButton(
                    onPressed: () => setState(() => _session = _model.watch()),
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final user = snapshot.data;
        return user == null
            ? const LoginScreen()
            : HomeScreen(key: ValueKey(user.uid));
      },
    );
  }
}
