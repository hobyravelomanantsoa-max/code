import 'dart:convert';
import 'dart:typed_data';

import '../core/otp/base32.dart';
import '../core/otp/otp.dart';
import '../vault/account.dart';

/// Décode l'export Google Authenticator : otpauth-migration://offline?data=...
/// Le paramètre data est un message Protocol Buffers (MigrationPayload)
/// encodé en Base64. Décodeur écrit à la main, sans dépendance.
class GoogleMigration {
  static List<Account> decode(String text,
      {required String Function() newId, String group = ''}) {
    final m = RegExp(r'data=([^&\s]+)').firstMatch(text.trim());
    if (m == null) {
      throw const FormatException('Paramètre data introuvable');
    }
    var b64 = Uri.decodeComponent(m.group(1)!)
        .replaceAll('-', '+')
        .replaceAll('_', '/');
    b64 = base64.normalize(b64);
    final payload = base64.decode(b64);

    final accounts = <Account>[];
    for (final field in _Proto(payload).fields()) {
      if (field.number != 1 || field.bytes == null) continue;
      var secret = '';
      var name = '';
      var issuer = '';
      var algorithm = OtpAlgorithm.sha1;
      var digits = 6;
      var type = OtpType.totp;
      var counter = 0;
      for (final p in _Proto(field.bytes!).fields()) {
        switch (p.number) {
          case 1:
            secret = Base32.encode(p.bytes!);
          case 2:
            name = utf8.decode(p.bytes!);
          case 3:
            issuer = utf8.decode(p.bytes!);
          case 4:
            algorithm = switch (p.value) {
              2 => OtpAlgorithm.sha256,
              3 => OtpAlgorithm.sha512,
              _ => OtpAlgorithm.sha1,
            };
          case 5:
            digits = p.value == 2 ? 8 : 6;
          case 6:
            type = p.value == 1 ? OtpType.hotp : OtpType.totp;
          case 7:
            counter = p.value ?? 0;
        }
      }
      var label = name;
      final sep = name.indexOf(':');
      if (sep >= 0) {
        if (issuer.isEmpty) issuer = name.substring(0, sep);
        label = name.substring(sep + 1);
      }
      accounts.add(Account(
        id: newId(),
        issuer: issuer.isEmpty ? label : issuer,
        label: label,
        secret: secret,
        group: group,
        digits: digits,
        algorithm: algorithm,
        type: type,
        counter: counter,
      ));
    }
    if (accounts.isEmpty) {
      throw const FormatException('Aucun compte dans ce QR code');
    }
    return accounts;
  }
}

class _Field {
  _Field(this.number, {this.value, this.bytes});
  final int number;
  final int? value;
  final Uint8List? bytes;
}

class _Proto {
  _Proto(this._b);
  final Uint8List _b;
  int _i = 0;

  int _varint() {
    var result = 0;
    var shift = 0;
    while (true) {
      if (_i >= _b.length) throw const FormatException('Données tronquées');
      final x = _b[_i++];
      result |= (x & 0x7f) << shift;
      if (x & 0x80 == 0) return result;
      shift += 7;
    }
  }

  Iterable<_Field> fields() sync* {
    while (_i < _b.length) {
      final tag = _varint();
      final number = tag >> 3;
      switch (tag & 7) {
        case 0:
          yield _Field(number, value: _varint());
        case 1:
          _i += 8;
        case 2:
          final len = _varint();
          if (_i + len > _b.length) {
            throw const FormatException('Données tronquées');
          }
          yield _Field(number, bytes: Uint8List.sublistView(_b, _i, _i + len));
          _i += len;
        case 5:
          _i += 4;
        default:
          throw const FormatException('Format protobuf inattendu');
      }
    }
  }
}
