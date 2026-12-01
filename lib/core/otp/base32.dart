import 'dart:typed_data';

/// Encodage Base32 (RFC 4648), utilisé pour les secrets TOTP.
class Base32 {
  static const _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

  static Uint8List decode(String input) {
    final s = input.toUpperCase().replaceAll(RegExp(r'[\s=-]'), '');
    var buffer = 0;
    var bits = 0;
    final out = <int>[];
    for (final ch in s.split('')) {
      final v = _alphabet.indexOf(ch);
      if (v < 0) {
        throw FormatException('Caractère Base32 invalide : $ch');
      }
      buffer = (buffer << 5) | v;
      bits += 5;
      if (bits >= 8) {
        bits -= 8;
        out.add((buffer >> bits) & 0xff);
      }
      buffer &= (1 << bits) - 1;
    }
    return Uint8List.fromList(out);
  }

  static String encode(List<int> data) {
    var buffer = 0;
    var bits = 0;
    final sb = StringBuffer();
    for (final b in data) {
      buffer = (buffer << 8) | (b & 0xff);
      bits += 8;
      while (bits >= 5) {
        bits -= 5;
        sb.write(_alphabet[(buffer >> bits) & 31]);
      }
      buffer &= (1 << bits) - 1;
    }
    if (bits > 0) {
      sb.write(_alphabet[(buffer << (5 - bits)) & 31]);
    }
    return sb.toString();
  }

  static bool isValid(String input) {
    try {
      return decode(input).isNotEmpty;
    } on FormatException {
      return false;
    }
  }
}
