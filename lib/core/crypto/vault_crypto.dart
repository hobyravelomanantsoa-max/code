import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

/// Paramètres Argon2id. memoryKiB = nombre de blocs de 1 Ko.
class KdfParams {
  const KdfParams({this.memoryKiB = 19456, this.iterations = 2, this.parallelism = 1});
  final int memoryKiB;
  final int iterations;
  final int parallelism;

  static const standard = KdfParams();
  static const strong = KdfParams(memoryKiB: 65536, iterations: 3);
}

/// Clé dérivée du mot de passe maître, gardée en mémoire tant que le coffre est ouvert.
/// Le mot de passe lui-même n'est jamais conservé.
class VaultKey {
  VaultKey(this.bytes, this.salt, this.params);
  final List<int> bytes;
  final List<int> salt;
  final KdfParams params;
}

class WrongPasswordException implements Exception {
  const WrongPasswordException();
  @override
  String toString() => 'Mot de passe incorrect';
}

/// Chiffrement du coffre : Argon2id pour dériver la clé, AES-256-GCM pour chiffrer.
class VaultCrypto {
  static final _aes = AesGcm.with256bits();
  static const format = 'coffre-mfa';

  static List<int> randomBytes(int n) {
    final r = Random.secure();
    return List<int>.generate(n, (_) => r.nextInt(256));
  }

  /// Dérivation lancée dans un isolate séparé pour ne pas figer l'écran.
  static Future<List<int>> _derive(String password, List<int> salt, KdfParams p) {
    final m = p.memoryKiB, t = p.iterations, par = p.parallelism;
    return Isolate.run(() async {
      final algo = Argon2id(parallelism: par, memory: m, iterations: t, hashLength: 32);
      final key = await algo.deriveKeyFromPassword(password: password, nonce: salt);
      return key.extractBytes();
    });
  }

  static Future<VaultKey> newKey(String password, {KdfParams params = KdfParams.standard}) async {
    final salt = randomBytes(16);
    return VaultKey(await _derive(password, salt, params), salt, params);
  }

  /// Retrouve la clé d'un fichier chiffré existant à partir du mot de passe.
  static Future<VaultKey> keyFor(String sealed, String password) async {
    final kdf = _header(sealed)['kdf'] as Map<String, dynamic>;
    final params = KdfParams(
      memoryKiB: kdf['m'] as int,
      iterations: kdf['t'] as int,
      parallelism: kdf['p'] as int,
    );
    final salt = base64Decode(kdf['salt'] as String);
    return VaultKey(await _derive(password, salt, params), salt, params);
  }

  static Future<String> seal(String plaintext, VaultKey key) async {
    final box = await _aes.encrypt(
      utf8.encode(plaintext),
      secretKey: SecretKey(key.bytes),
      nonce: _aes.newNonce(),
    );
    return jsonEncode({
      'format': format,
      'v': 1,
      'kdf': {
        'alg': 'argon2id',
        'm': key.params.memoryKiB,
        't': key.params.iterations,
        'p': key.params.parallelism,
        'salt': base64Encode(key.salt),
      },
      'nonce': base64Encode(box.nonce),
      'data': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
    });
  }

  static Future<String> open(String sealed, VaultKey key) async {
    final j = _header(sealed);
    final box = SecretBox(
      base64Decode(j['data'] as String),
      nonce: base64Decode(j['nonce'] as String),
      mac: Mac(base64Decode(j['mac'] as String)),
    );
    try {
      final clear = await _aes.decrypt(box, secretKey: SecretKey(key.bytes));
      return utf8.decode(clear);
    } on SecretBoxAuthenticationError {
      throw const WrongPasswordException();
    }
  }

  static Map<String, dynamic> _header(String sealed) {
    Object? j;
    try {
      j = jsonDecode(sealed);
    } on FormatException {
      throw const FormatException('Fichier de coffre illisible');
    }
    if (j is! Map<String, dynamic> || j['format'] != format) {
      throw const FormatException("Ce fichier n'est pas un coffre MFA");
    }
    return j;
  }
}
