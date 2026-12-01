import 'package:flutter_test/flutter_test.dart';
import 'package:mfa_vault/core/otp/otp.dart';
import 'package:mfa_vault/importers/google_migration.dart';
import 'package:mfa_vault/importers/otpauth_uri.dart';

void main() {
  test('Lien otpauth:// complet', () {
    final a = OtpauthUri.parse(
      'otpauth://totp/ACME%20Co:moi@exemple.com?secret=JBSWY3DPEHPK3PXP&issuer=ACME%20Co&algorithm=SHA256&digits=8&period=60',
      id: 'x',
    );
    expect(a.issuer, 'ACME Co');
    expect(a.label, 'moi@exemple.com');
    expect(a.secret, 'JBSWY3DPEHPK3PXP');
    expect(a.algorithm, OtpAlgorithm.sha256);
    expect(a.digits, 8);
    expect(a.period, 60);
    expect(a.type, OtpType.totp);
  });

  test('Lien otpauth:// sans secret refusé', () {
    expect(() => OtpauthUri.parse('otpauth://totp/Site:moi?issuer=Site', id: 'x'),
        throwsFormatException);
  });

  test('Export Google Authenticator (otpauth-migration)', () {
    var n = 0;
    final list = GoogleMigration.decode(
      'otpauth-migration://offline?data=CjEKCkhlbGxvId6tvu8SGEV4YW1wbGU6YWxpY2VAZ29vZ2xlLmNvbRoHRXhhbXBsZTAC',
      newId: () => 'g${n++}',
    );
    expect(list, hasLength(1));
    expect(list.first.issuer, 'Example');
    expect(list.first.label, 'alice@google.com');
    expect(list.first.secret, 'JBSWY3DPEHPK3PXP');
    expect(list.first.type, OtpType.totp);
    expect(list.first.digits, 6);
  });

  test('Export Google sans data refusé', () {
    expect(() => GoogleMigration.decode('otpauth-migration://offline', newId: () => 'x'),
        throwsFormatException);
  });
}
