import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../core/crypto/vault_crypto.dart';
import 'account.dart';

class VaultData {
  VaultData({required this.accounts, required this.groups});
  final List<Account> accounts;
  final List<String> groups;

  Map<String, dynamic> toJson() => {
        'accounts': [for (final a in accounts) a.toJson()],
        'groups': groups,
      };

  factory VaultData.fromJson(Map<String, dynamic> j) => VaultData(
        accounts: [
          for (final a in (j['accounts'] as List? ?? const []))
            Account.fromJson(Map<String, dynamic>.from(a as Map)),
        ],
        groups: [for (final g in (j['groups'] as List? ?? const [])) g as String],
      );
}

/// Fichier chiffré du coffre, dans le dossier privé de l'application.
class VaultStore {
  VaultStore(this.file);
  final File file;

  static Future<VaultStore> appDefault() async {
    final dir = await getApplicationDocumentsDirectory();
    return VaultStore(File('${dir.path}/coffre.vault'));
  }

  bool get exists => file.existsSync();

  Future<VaultKey> create(String password, VaultData data,
      {KdfParams params = KdfParams.standard}) async {
    final key = await VaultCrypto.newKey(password, params: params);
    await save(key, data);
    return key;
  }

  Future<(VaultKey, VaultData)> unlock(String password) async {
    final sealed = await file.readAsString();
    final key = await VaultCrypto.keyFor(sealed, password);
    final clear = await VaultCrypto.open(sealed, key);
    return (key, VaultData.fromJson(jsonDecode(clear) as Map<String, dynamic>));
  }

  /// Ouverture avec une clé déjà connue (empreinte digitale).
  Future<VaultData> unlockWithKey(VaultKey key) async {
    final sealed = await file.readAsString();
    final clear = await VaultCrypto.open(sealed, key);
    return VaultData.fromJson(jsonDecode(clear) as Map<String, dynamic>);
  }

  /// Écriture atomique : fichier temporaire puis renommage. Renvoie le contenu chiffré.
  Future<String> save(VaultKey key, VaultData data) async {
    final sealed = await VaultCrypto.seal(jsonEncode(data.toJson()), key);
    await writeSealed(sealed);
    return sealed;
  }

  /// Remplace le coffre par un contenu chiffré (restauration).
  Future<void> writeSealed(String sealed) async {
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(sealed, flush: true);
    await tmp.rename(file.path);
  }

  Future<void> erase() async {
    if (exists) await file.delete();
  }
}
