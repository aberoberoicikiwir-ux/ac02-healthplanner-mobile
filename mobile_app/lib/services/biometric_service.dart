import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

/// Pembungkus `local_auth` untuk kunci aplikasi memakai biometrik,
/// dengan fallback ke PIN/pola perangkat.
class BiometricService {
  BiometricService([LocalAuthentication? auth])
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  /// True bila perangkat mendukung biometrik atau kredensial perangkat.
  Future<bool> isAvailable() async {
    try {
      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      return supported || canCheck;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Minta verifikasi. [biometricOnly] false berarti PIN/pola boleh dipakai.
  Future<bool> authenticate({
    String reason = 'Verifikasi untuk membuka Healthmaxxing',
  }) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        sensitiveTransaction: true,
        persistAcrossBackgrounding: true,
      );
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
