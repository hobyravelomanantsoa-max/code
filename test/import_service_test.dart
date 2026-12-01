import 'package:flutter_test/flutter_test.dart';
import 'package:mfa_vault/importers/import_service.dart';

void main() {
  test('Reconnaît un lien otpauth://', () {
    final l = ImportService.parse('otpauth://totp/Site:moi?secret=JBSWY3DPEHPK3PXP', group: 'Dev');
    expect(l.single.issuer, 'Site');
    expect(l.single.group, 'Dev');
  });

  test("Reconnaît l'export Google", () {
    final l = ImportService.parse(
        'otpauth-migration://offline?data=CjEKCkhlbGxvId6tvu8SGEV4YW1wbGU6YWxpY2VAZ29vZ2xlLmNvbRoHRXhhbXBsZTAC');
    expect(l.single.label, 'alice@google.com');
  });

  test('Refuse un QR code qui n\'est pas MFA', () {
    expect(() => ImportService.parse('https://exemple.com'), throwsFormatException);
  });

  test('QR Oracle Mobile Authenticator : message explicite', () {
    expect(
      () => ImportService.parse('oraclemobileauthenticator://totp/moi?issuer=idcs&OTP=xyz'),
      throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('Scan offline QR code'))),
    );
  });

  test('Écarte les doublons', () {
    final a = ImportService.parse('otpauth://totp/Site:moi?secret=JBSWY3DPEHPK3PXP');
    final b = ImportService.parse('otpauth://totp/Site:moi?secret=JBSWY3DPEHPK3PXP');
    final c = ImportService.parse('otpauth://totp/Autre:moi?secret=GEZDGNBVGY3TQOJQ');
    expect(ImportService.withoutDuplicates(a, [...b, ...c]), hasLength(1));
    expect(ImportService.withoutDuplicates([], [...b, ...b]), hasLength(1));
  });

  test('Identifiants uniques', () {
    expect(ImportService.newId() == ImportService.newId(), isFalse);
  });
}
