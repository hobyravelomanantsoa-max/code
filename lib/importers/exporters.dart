import 'dart:convert';

import '../core/otp/otp.dart';
import '../vault/account.dart';

/// Exports en clair vers d'autres applications. À utiliser avec précaution.
class Exporters {
  static String _algo(OtpAlgorithm a) => switch (a) {
        OtpAlgorithm.sha1 => 'SHA1',
        OtpAlgorithm.sha256 => 'SHA256',
        OtpAlgorithm.sha512 => 'SHA512',
      };

  static String otpauthUri(Account a) {
    final label = Uri.encodeComponent(a.label.isEmpty ? a.issuer : '${a.issuer}:${a.label}');
    final q = <String, String>{
      'secret': a.secret,
      'issuer': a.issuer,
      'algorithm': _algo(a.algorithm),
      'digits': '${a.digits}',
      if (a.type == OtpType.totp) 'period': '${a.period}',
      if (a.type == OtpType.hotp) 'counter': '${a.counter}',
    };
    final query = q.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&');
    return 'otpauth://${a.type.name}/$label?$query';
  }

  static String otpauthList(List<Account> accounts) => accounts.map(otpauthUri).join('\n');

  /// Format d'export non chiffré d'Aegis Authenticator.
  static String aegisJson(List<Account> accounts) => const JsonEncoder.withIndent('  ').convert({
        'version': 1,
        'header': {'slots': null, 'params': null},
        'db': {
          'version': 2,
          'entries': [
            for (final a in accounts)
              {
                'type': a.type.name,
                'uuid': _uuid(a.id),
                'name': a.label.isEmpty ? a.issuer : a.label,
                'issuer': a.issuer,
                'note': a.group,
                'favorite': false,
                'icon': null,
                'info': {
                  'secret': a.secret,
                  'algo': _algo(a.algorithm),
                  'digits': a.digits,
                  if (a.type == OtpType.totp) 'period': a.period,
                  if (a.type == OtpType.hotp) 'counter': a.counter,
                },
              },
          ],
        },
      });

  /// UUID stable dérivé de l'identifiant du compte (format 8-4-4-4-12).
  static String _uuid(String id) {
    var h = 0xcbf29ce484222325;
    final out = StringBuffer();
    for (var round = 0; round < 4; round++) {
      for (final c in '$id#$round'.codeUnits) {
        h = (h ^ c) * 0x100000001b3 & 0xFFFFFFFFFFFF;
      }
      out.write(h.toRadixString(16).padLeft(12, '0').substring(4));
    }
    final s = out.toString();
    return '${s.substring(0, 8)}-${s.substring(8, 12)}-4${s.substring(13, 16)}-a${s.substring(17, 20)}-${s.substring(20, 32)}';
  }
}
