import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import '../crypto/vault_crypto.dart';

/// Déverrouillage par empreinte : la clé du coffre est gardée dans le
/// stockage sécurisé d'Android (chiffré par le Keystore) et n'est lue
/// qu'après une authentification biométrique réussie.
class BiometricService {
  static final _auth = LocalAuthentication();
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  static const _slot = 'vault_key';

  static Future<bool> isAvailable() async {
    try {
      return await _auth.isDeviceSupported() && await _auth.canCheckBiometrics;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
    } catch (_) {
      return false;
    }
  }

  static Future<void> storeKey(VaultKey k) => _storage.write(
        key: _slot,
        value: jsonEncode({
          'k': base64Encode(k.bytes),
          's': base64Encode(k.salt),
          'm': k.params.memoryKiB,
          't': k.params.iterations,
          'p': k.params.parallelism,
        }),
      );

  /// Demande l'empreinte puis renvoie la clé, ou null si refus ou absence.
  static Future<VaultKey?> unlockKey() async {
    if (!await authenticate('Déverrouiller le coffre MFA')) return null;
    final v = await _storage.read(key: _slot);
    if (v == null) return null;
    final j = jsonDecode(v) as Map<String, dynamic>;
    return VaultKey(
      base64Decode(j['k'] as String),
      base64Decode(j['s'] as String),
      KdfParams(memoryKiB: j['m'] as int, iterations: j['t'] as int, parallelism: j['p'] as int),
    );
  }

  static Future<void> clear() async {
    try {
      await _storage.delete(key: _slot);
    } catch (_) {}
  }
}
