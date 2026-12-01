import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mfa_vault/core/otp/base32.dart';
import 'package:mfa_vault/core/otp/otp.dart';

Uint8List _k(String s) => Uint8List.fromList(ascii.encode(s));

void main() {
  // Vecteurs de test officiels de la RFC 6238 (annexe B), 8 chiffres.
  final keys = {
    OtpAlgorithm.sha1: _k('12345678901234567890'),
    OtpAlgorithm.sha256: _k('12345678901234567890123456789012'),
    OtpAlgorithm.sha512: _k('${'1234567890' * 6}1234'),
  };
  const vectors = <int, List<String>>{
    59: ['94287082', '46119246', '90693936'],
    1111111109: ['07081804', '68084774', '25091201'],
    1111111111: ['14050471', '67062674', '99943326'],
    1234567890: ['89005924', '91819424', '93441116'],
    2000000000: ['69279037', '90698825', '38618901'],
    20000000000: ['65353130', '77737706', '47863826'],
  };

  vectors.forEach((t, expected) {
    test('RFC 6238 à T=$t', () {
      final time = DateTime.fromMillisecondsSinceEpoch(t * 1000, isUtc: true);
      final algos = [OtpAlgorithm.sha1, OtpAlgorithm.sha256, OtpAlgorithm.sha512];
      for (var i = 0; i < 3; i++) {
        expect(
          Otp.totp(keys[algos[i]]!, time: time, digits: 8, algorithm: algos[i]),
          expected[i],
        );
      }
    });
  });

  test('Base32 aller-retour', () {
    final bytes = ascii.encode('Hello!') + [0xde, 0xad, 0xbe, 0xef];
    expect(Base32.encode(bytes), 'JBSWY3DPEHPK3PXP');
    expect(Base32.decode('jbsw y3dp ehpk 3pxp'), bytes);
  });

  test('Base32 invalide', () {
    expect(() => Base32.decode('ABC1'), throwsFormatException);
  });

  test('Format des codes', () {
    expect(Otp.format('123456'), '123 456');
    expect(Otp.format('12345678'), '1234 5678');
  });

  test('Secondes restantes', () {
    final t = DateTime.fromMillisecondsSinceEpoch(65 * 1000, isUtc: true);
    expect(Otp.secondsRemaining(time: t), 25);
  });
}
