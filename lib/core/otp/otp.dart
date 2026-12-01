import 'dart:typed_data';

import 'package:crypto/crypto.dart';

enum OtpAlgorithm { sha1, sha256, sha512 }

enum OtpType { totp, hotp }

/// Calcul HOTP (RFC 4226) et TOTP (RFC 6238).
class Otp {
  static String hotp(
    Uint8List key,
    int counter, {
    int digits = 6,
    OtpAlgorithm algorithm = OtpAlgorithm.sha1,
  }) {
    final msg = ByteData(8)
      ..setUint32(0, counter ~/ 0x100000000)
      ..setUint32(4, counter & 0xffffffff);
    final hash = switch (algorithm) {
      OtpAlgorithm.sha1 => sha1,
      OtpAlgorithm.sha256 => sha256,
      OtpAlgorithm.sha512 => sha512,
    };
    final h = Hmac(hash, key).convert(msg.buffer.asUint8List()).bytes;
    final o = h.last & 0x0f;
    final bin = ((h[o] & 0x7f) << 24) |
        ((h[o + 1] & 0xff) << 16) |
        ((h[o + 2] & 0xff) << 8) |
        (h[o + 3] & 0xff);
    var mod = 1;
    for (var i = 0; i < digits; i++) {
      mod *= 10;
    }
    return (bin % mod).toString().padLeft(digits, '0');
  }

  static String totp(
    Uint8List key, {
    DateTime? time,
    int period = 30,
    int digits = 6,
    OtpAlgorithm algorithm = OtpAlgorithm.sha1,
  }) {
    final t = (time ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000;
    return hotp(key, t ~/ period, digits: digits, algorithm: algorithm);
  }

  static int secondsRemaining({DateTime? time, int period = 30}) {
    final t = (time ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000;
    return period - (t % period);
  }

  /// "123456" -> "123 456", "12345678" -> "1234 5678".
  static String format(String code) {
    if (code.length == 8) return '${code.substring(0, 4)} ${code.substring(4)}';
    if (code.length == 6) return '${code.substring(0, 3)} ${code.substring(3)}';
    return code;
  }
}
