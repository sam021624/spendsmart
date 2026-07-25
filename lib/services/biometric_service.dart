import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

class BiometricService {
  static final _auth = LocalAuthentication();
  static const _storage = FlutterSecureStorage();

  static const _keyEnabled = 'biometrics_enabled';
  static const _keyEmail = 'biometrics_email';
  static const _keyPassword = 'biometrics_password';

  static Future<bool> isAvailable() async {
    try {
      return await _auth.canCheckBiometrics || await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isEnabled() async {
    return (await _storage.read(key: _keyEnabled)) == 'true';
  }

  static Future<bool> hasEnrolledBiometrics() async {
    try {
      return (await _auth.getAvailableBiometrics()).isNotEmpty;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> authenticate() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final isSupported = await _auth.isDeviceSupported();
      final available = await _auth.getAvailableBiometrics();
      debugPrint(
        'canCheckBiometrics: $canCheck, isSupported: $isSupported, available: $available',
      );

      return await _auth.authenticate(
        localizedReason: 'Use biometrics to sign in to SpendSmart',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
    } on PlatformException catch (e) {
      debugPrint('Biometric error: ${e.code} - ${e.message}');
      return false;
    }
  }

  /// Verifies an enrolled biometric before a sensitive bank transfer.
  /// Device passcodes are intentionally not accepted in this flow.
  static Future<bool> authenticateForBankTransfer() async {
    try {
      final available = await _auth.getAvailableBiometrics();
      if (available.isEmpty) return false;

      return await _auth.authenticate(
        localizedReason: 'Confirm your bank transfer',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } on PlatformException catch (e) {
      debugPrint('Bank transfer biometric error: ${e.code} - ${e.message}');
      return false;
    }
  }

  static Future<void> enable({
    required String email,
    required String password,
  }) async {
    await _storage.write(key: _keyEnabled, value: 'true');
    await _storage.write(key: _keyEmail, value: email);
    await _storage.write(key: _keyPassword, value: password);
  }

  static Future<void> disable() async {
    await _storage.deleteAll();
  }

  static Future<({String? email, String? password})> getCredentials() async {
    final email = await _storage.read(key: _keyEmail);
    final password = await _storage.read(key: _keyPassword);
    return (email: email, password: password);
  }
}
