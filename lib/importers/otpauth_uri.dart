import '../core/otp/base32.dart';
import '../core/otp/otp.dart';
import '../vault/account.dart';

/// Lit un lien otpauth://totp/Emetteur:compte?secret=...&issuer=...
class OtpauthUri {
  static Account parse(String text, {required String id, String group = ''}) {
    final uri = Uri.parse(text.trim());
    if (uri.scheme.toLowerCase() != 'otpauth') {
      throw const FormatException('Lien otpauth:// attendu');
    }
    final type = switch (uri.host.toLowerCase()) {
      'totp' => OtpType.totp,
      'hotp' => OtpType.hotp,
      _ => throw const FormatException('Type inconnu (totp ou hotp attendu)'),
    };
    final rawLabel = Uri.decodeComponent(
        uri.path.startsWith('/') ? uri.path.substring(1) : uri.path);
    final q = uri.queryParameters;
    var issuer = q['issuer'] ?? '';
    var name = rawLabel;
    final sep = rawLabel.indexOf(':');
    if (sep >= 0) {
      if (issuer.isEmpty) issuer = rawLabel.substring(0, sep);
      name = rawLabel.substring(sep + 1).trim();
    }
    final secret = (q['secret'] ?? '').toUpperCase().replaceAll(' ', '');
    if (!Base32.isValid(secret)) {
      throw const FormatException('Secret absent ou invalide');
    }
    final algorithm = switch ((q['algorithm'] ?? 'SHA1').toUpperCase()) {
      'SHA256' => OtpAlgorithm.sha256,
      'SHA512' => OtpAlgorithm.sha512,
      _ => OtpAlgorithm.sha1,
    };
    return Account(
      id: id,
      issuer: issuer.isEmpty ? name : issuer,
      label: name,
      secret: secret,
      group: group,
      digits: int.tryParse(q['digits'] ?? '') ?? 6,
      period: int.tryParse(q['period'] ?? '') ?? 30,
      algorithm: algorithm,
      type: type,
      counter: int.tryParse(q['counter'] ?? '') ?? 0,
    );
  }
}
