import 'dart:convert';
import 'dart:io';

import '../../vault/vault_store.dart';
import '../config/prefs.dart';
import '../crypto/vault_crypto.dart';

/// Une copie automatique du coffre gardée dans le téléphone.
class Snapshot {
  Snapshot(this.file, this.date);
  final File file;
  final DateTime date;
}

/// Sauvegardes : fichier .mfabak chiffré à exporter, et copies automatiques
/// versionnées dans le dossier privé de l'application.
class BackupService {
  BackupService(this.store);
  final VaultStore store;

  Directory get _dir => Directory('${store.file.parent.path}/copies');

  static String fileName(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return 'coffre-mfa-${d.year}${two(d.month)}${two(d.day)}-${two(d.hour)}${two(d.minute)}${two(d.second)}.mfabak';
  }

  /// Contenu d'une sauvegarde : chiffré avec la clé du coffre (même mot de passe)
  /// ou avec une clé tirée d'un mot de passe distinct.
  static Future<String> exportSealed(VaultData data, VaultKey key) =>
      VaultCrypto.seal(jsonEncode(data.toJson()), key);

  static Future<String> exportWithPassword(VaultData data, String password) async {
    final key = await VaultCrypto.newKey(password);
    return exportSealed(data, key);
  }

  /// Ouvre une sauvegarde avec son mot de passe. Lève WrongPasswordException ou FormatException.
  static Future<(VaultKey, VaultData)> open(String sealed, String password) async {
    final key = await VaultCrypto.keyFor(sealed, password);
    final clear = await VaultCrypto.open(sealed, key);
    Object? json;
    try {
      json = jsonDecode(clear);
    } on FormatException {
      throw const FormatException('Contenu de sauvegarde illisible');
    }
    if (json is! Map<String, dynamic> || json['accounts'] is! List) {
      throw const FormatException("Ce fichier n'est pas une sauvegarde du coffre");
    }
    return (key, VaultData.fromJson(json));
  }

  /// Copie automatique après une modification, selon les paramètres.
  Future<void> autoSnapshot(String sealed, {DateTime? now}) async {
    final mode = appPrefs.settings['autoBackup'];
    if (mode == 'off') return;
    final t = now ?? DateTime.now();
    final existing = await list();
    if (mode == 'daily' && existing.isNotEmpty && t.difference(existing.first.date).inHours < 24) return;
    await snapshot(sealed, t, keep: int.tryParse(appPrefs.settings['keepVersions']) ?? 10);
  }

  Future<void> snapshot(String sealed, DateTime t, {required int keep}) async {
    await _dir.create(recursive: true);
    await File('${_dir.path}/${fileName(t)}').writeAsString(sealed, flush: true);
    final all = await list();
    for (final old in all.skip(keep)) {
      await old.file.delete();
    }
  }

  /// Copies existantes, la plus récente en premier.
  Future<List<Snapshot>> list() async {
    if (!await _dir.exists()) return [];
    final re = RegExp(r'coffre-mfa-(\d{4})(\d{2})(\d{2})-(\d{2})(\d{2})(\d{2})\.mfabak$');
    final out = <Snapshot>[];
    await for (final e in _dir.list()) {
      final m = re.firstMatch(e.path);
      if (e is File && m != null) {
        final g = [for (var i = 1; i <= 6; i++) int.parse(m.group(i)!)];
        out.add(Snapshot(e, DateTime(g[0], g[1], g[2], g[3], g[4], g[5])));
      }
    }
    out.sort((a, b) => b.date.compareTo(a.date));
    return out;
  }
}
