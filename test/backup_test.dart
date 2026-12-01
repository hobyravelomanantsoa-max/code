import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mfa_vault/core/backup/backup_service.dart';
import 'package:mfa_vault/core/crypto/vault_crypto.dart';
import 'package:mfa_vault/importers/exporters.dart';
import 'package:mfa_vault/importers/import_service.dart';
import 'package:mfa_vault/vault/demo_accounts.dart';
import 'package:mfa_vault/vault/vault_store.dart';

const fast = KdfParams(memoryKiB: 256, iterations: 1);

void main() {
  test('Sauvegarde chiffrée puis restauration', () async {
    final data = VaultData(accounts: demoAccounts(), groups: ['Cloud', 'Dev']);
    final key = await VaultCrypto.newKey('motdepasse123', params: fast);
    final sealed = await BackupService.exportSealed(data, key);
    expect(sealed.contains('JBSWY3DPEHPK3PXP'), isFalse);
    final (_, back) = await BackupService.open(sealed, 'motdepasse123');
    expect(back.accounts, hasLength(5));
    expect(back.groups, ['Cloud', 'Dev']);
    await expectLater(BackupService.open(sealed, 'mauvais'), throwsA(isA<WrongPasswordException>()));
  });

  test('Fichier qui n\'est pas une sauvegarde', () async {
    await expectLater(BackupService.open('{"format":"autre"}', 'x'), throwsFormatException);
  });

  test('Copies automatiques : rotation', () async {
    final dir = Directory.systemTemp.createTempSync('copies');
    final store = VaultStore(File('${dir.path}/coffre.vault'));
    final service = BackupService(store);
    for (var i = 0; i < 5; i++) {
      await service.snapshot('contenu $i', DateTime(2026, 12, 1, 10, 0, i), keep: 3);
    }
    final list = await service.list();
    expect(list, hasLength(3));
    expect(list.first.date, DateTime(2026, 12, 1, 10, 0, 4));
    expect(await list.first.file.readAsString(), 'contenu 4');
    dir.deleteSync(recursive: true);
  });

  test('Nom de fichier', () {
    expect(BackupService.fileName(DateTime(2026, 3, 4, 5, 6, 7)), 'coffre-mfa-20260304-050607.mfabak');
  });

  test('Export otpauth puis réimport identique', () {
    for (final a in demoAccounts()) {
      final back = ImportService.parse(Exporters.otpauthUri(a)).single;
      expect(back.issuer, a.issuer);
      expect(back.label, a.label);
      expect(back.secret, a.secret);
      expect(back.digits, a.digits);
      expect(back.currentCode(DateTime(2026)), a.currentCode(DateTime(2026)));
    }
  });

  test('Export Aegis', () {
    final json = Exporters.aegisJson(demoAccounts());
    expect(json, contains('"secret": "JBSWY3DPEHPK3PXP"'));
    expect(json, contains('"algo": "SHA1"'));
    expect(RegExp(r'"uuid": "[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-a[0-9a-f]{3}-[0-9a-f]{12}"').allMatches(json), hasLength(5));
  });
}
