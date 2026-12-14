import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/settings_provider.dart';
import '../services/biometric_service.dart';
import '../theme/app_theme.dart';

/// Mengunci aplikasi dengan biometrik/PIN saat fitur diaktifkan.
/// Kalau fitur mati atau pengguna belum login, langsung meneruskan [child].
class BiometricGate extends StatefulWidget {
  const BiometricGate({super.key, required this.child});

  final Widget child;

  @override
  State<BiometricGate> createState() => _BiometricGateState();
}

class _BiometricGateState extends State<BiometricGate>
    with WidgetsBindingObserver {
  bool _unlocked = false;
  bool _authenticating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final settings = context.read<SettingsProvider>();
    if (!settings.biometricLockEnabled) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (_unlocked && mounted) setState(() => _unlocked = false);
    }
  }

  Future<void> _runAuth() async {
    if (_authenticating || _unlocked || !mounted) return;
    setState(() => _authenticating = true);
    final ok = await context.read<BiometricService>().authenticate();
    if (!mounted) return;
    setState(() {
      _authenticating = false;
      _unlocked = ok;
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final auth = context.watch<AuthProvider>();

    if (!auth.isLoggedIn) {
      _unlocked = false;
      return widget.child;
    }
    if (!settings.biometricLockEnabled || _unlocked) {
      return widget.child;
    }

    return _LockScreen(
      authenticating: _authenticating,
      onRetry: _runAuth,
      onLogout: () => context.read<AuthProvider>().logout(),
    );
  }
}

class _LockScreen extends StatelessWidget {
  const _LockScreen({
    required this.authenticating,
    required this.onRetry,
    required this.onLogout,
  });

  final bool authenticating;
  final Future<void> Function() onRetry;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundTop,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 56, color: Colors.white70),
              const SizedBox(height: 16),
              const Text(
                'Aplikasi Terkunci',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Verifikasi dengan sidik jari atau PIN perangkat.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: authenticating ? null : () => onRetry(),
                  icon: const Icon(Icons.fingerprint),
                  label: Text(authenticating ? 'Memverifikasi...' : 'Buka'),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: onLogout,
                child: const Text(
                  'Keluar',
                  style: TextStyle(color: Color(0xFFF09595)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
