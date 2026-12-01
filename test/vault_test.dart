import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mfa_vault/core/crypto/vault_crypto.dart';
import 'package:mfa_vault/vault/demo_accounts.dart';
import 'package:mfa_vault/vault/vault_store.dart';

// Paramètres Argon2id réduits pour que les tests restent rapides.
const fast = KdfParams(memoryKiB: 256, iterations: 1);

void main() {
  test('Chiffrer puis déchiffrer', () async {
    final key = await VaultCrypto.newKey('motdepasse123', params: fast);
    final sealed = await VaultCrypto.seal('secret JBSWY3DPEHPK3PXP', key);
    expect(sealed.contains('JBSWY3DPEHPK3PXP'), isFalse);
    final again = await VaultCrypto.keyFor(sealed, 'motdepasse123');
    expect(await VaultCrypto.open(sealed, again), 'secret JBSWY3DPEHPK3PXP');
  });

  test('Mauvais mot de passe refusé', () async {
    final key = await VaultCrypto.newKey('motdepasse123', params: fast);
    final sealed = await VaultCrypto.seal('contenu', key);
    final wrong = await VaultCrypto.keyFor(sealed, 'autrechose');
    expect(() => VaultCrypto.open(sealed, wrong), throwsA(isA<WrongPasswordException>()));
  });

  test('Fichier modifié refusé', () async {
    final key = await VaultCrypto.newKey('motdepasse123', params: fast);
    final sealed = await VaultCrypto.seal('contenu', key);
    final tampered = sealed.replaceFirst('"data":"', '"data":"AAAA');
    expect(() => VaultCrypto.open(tampered, key), throwsA(anything));
  });

  test('Coffre sur disque : création, réouverture, effacement', () async {
    final dir = Directory.systemTemp.createTempSync('coffre');
    final store = VaultStore(File('${dir.path}/coffre.vault'));
    expect(store.exists, isFalse);
    final data = VaultData(accounts: demoAccounts(), groups: ['Cloud']);
    await store.create('motdepasse123', data, params: fast);
    expect(store.exists, isTrue);
    expect(File(store.file.path).readAsStringSync().contains('JBSWY3DPEHPK3PXP'), isFalse);

    final (_, back) = await store.unlock('motdepasse123');
    expect(back.accounts, hasLength(5));
    expect(back.accounts.first.secret, 'JBSWY3DPEHPK3PXP');
    expect(back.groups, ['Cloud']);

    await expectLater(store.unlock('mauvais'), throwsA(isA<WrongPasswordException>()));
    await store.erase();
    expect(store.exists, isFalse);
    dir.deleteSync(recursive: true);
  });
}
