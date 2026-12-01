import '../vault/account.dart';
import 'google_migration.dart';
import 'otpauth_uri.dart';

/// Point d'entrée unique : transforme le texte d'un QR code en comptes.
class ImportService {
  static int _seq = 0;

  static String newId() => 'a${DateTime.now().microsecondsSinceEpoch}_${_seq++}';

  static List<Account> parse(String text, {String group = ''}) {
    final t = text.trim();
    final lower = t.toLowerCase();
    if (lower.startsWith('otpauth-migration:')) {
      return GoogleMigration.decode(t, newId: newId, group: group);
    }
    if (lower.startsWith('otpauth:')) {
      return [OtpauthUri.parse(t, id: newId(), group: group)];
    }
    if (lower.startsWith('oraclemobileauthenticator:')) {
      throw const FormatException(
          "QR code réservé à Oracle Mobile Authenticator. Sur la page Oracle, cochez « Scan offline QR code » "
          'pour afficher un QR code compatible avec les autres applications.');
    }
    if (lower.startsWith('otpauth-migration:') == false && lower.contains('microsoft')) {
      throw const FormatException(
          'QR code réservé à Microsoft Authenticator. Choisissez « Configurer une autre application » sur la page Microsoft.');
    }
    throw const FormatException("Ce QR code n'est pas un code MFA");
  }

  /// Écarte les comptes déjà présents (même secret et même compte).
  static List<Account> withoutDuplicates(List<Account> existing, List<Account> incoming) {
    final seen = {for (final e in existing) '${e.secret}|${e.label}'};
    final out = <Account>[];
    for (final a in incoming) {
      if (seen.add('${a.secret}|${a.label}')) out.add(a);
    }
    return out;
  }
}
