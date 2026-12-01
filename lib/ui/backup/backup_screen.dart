import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/backup/backup_service.dart';
import '../../core/config/prefs.dart';
import '../../core/crypto/vault_crypto.dart';
import '../../importers/exporters.dart';
import '../../importers/import_service.dart';
import '../../vault/vault_store.dart';
import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';
import '../widgets/proto.dart';
import 'password_dialog.dart';
import 'qr_export_screen.dart';

/// Sauvegarde, restauration et exports.
class BackupScreen extends StatefulWidget {
  const BackupScreen({
    super.key,
    required this.store,
    required this.vaultKey,
    required this.data,
    required this.onChanged,
    this.embedded = false,
  });
  final bool embedded;
  final VaultStore store;
  final VaultKey vaultKey;
  final VaultData data;
  final VoidCallback onChanged;

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  late final _service = BackupService(widget.store);
  List<Snapshot> _snapshots = [];
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();

  @override
  void dispose() {
    _pw.dispose();
    _pw2.dispose();
    super.dispose();
  }
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadSnapshots();
  }

  Future<void> _loadSnapshots() async {
    final l = await _service.list();
    if (mounted) setState(() => _snapshots = l);
  }

  void _snack(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  String _date(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} à ${two(d.hour)}:${two(d.minute)}';
  }

  Future<void> _saveVault() async {
    final sealed = await widget.store.save(widget.vaultKey, widget.data);
    await _service.autoSnapshot(sealed);
    widget.onChanged();
    await _loadSnapshots();
  }

  /// Contenu chiffré de la sauvegarde, selon le réglage « mot de passe de sauvegarde ».
  Future<String?> _sealedBackup() async {
    if (appPrefs.settings['backupPassword'] == 'separate') {
      final pw = _pw.text;
      if (pw.length < 8) throw const FormatException('Mot de passe de la sauvegarde : 8 caractères minimum');
      if (pw != _pw2.text) throw const FormatException('Les deux mots de passe sont différents');
      return BackupService.exportWithPassword(widget.data, pw);
    }
    return BackupService.exportSealed(widget.data, widget.vaultKey);
  }

  Future<void> _markExported() async {
    await appPrefs.update((p) => p.lastExternalBackup = DateTime.now());
    if (mounted) setState(() {});
  }

  Future<void> _run(Future<void> Function() task) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await task();
    } on WrongPasswordException {
      _snack('Mot de passe incorrect');
    } on FormatException catch (e) {
      _snack(e.message);
    } catch (e) {
      _snack('Opération impossible : $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveToFile() => _run(() async {
        final sealed = await _sealedBackup();
        if (sealed == null) return;
        final path = await FilePicker.platform.saveFile(
          dialogTitle: 'Enregistrer la sauvegarde',
          fileName: BackupService.fileName(DateTime.now()),
          bytes: Uint8List.fromList(utf8.encode(sealed)),
        );
        if (path == null) return;
        await _markExported();
        _snack('Sauvegarde enregistrée');
      });

  Future<void> _share() => _run(() async {
        final sealed = await _sealedBackup();
        if (sealed == null) return;
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/${BackupService.fileName(DateTime.now())}');
        await file.writeAsString(sealed, flush: true);
        final result = await Share.shareXFiles(
          [XFile(file.path, mimeType: 'application/octet-stream')],
          subject: 'Sauvegarde Coffre MFA',
        );
        if (result.status != ShareResultStatus.dismissed) await _markExported();
      });

  Future<String?> _pickText() async {
    final res = await FilePicker.platform.pickFiles(withData: true);
    final bytes = res?.files.single.bytes;
    if (bytes == null) return null;
    return utf8.decode(bytes, allowMalformed: true);
  }

  Future<void> _importMerge() => _run(() async {
        final sealed = await _pickText();
        if (sealed == null || !mounted) return;
        final pw = await askPassword(context, title: 'Mot de passe de la sauvegarde');
        if (pw == null) return;
        final (_, backup) = await BackupService.open(sealed, pw);
        final fresh = ImportService.withoutDuplicates(widget.data.accounts, backup.accounts);
        widget.data.accounts.addAll(fresh);
        for (final g in backup.groups) {
          if (!widget.data.groups.contains(g)) widget.data.groups.add(g);
        }
        await _saveVault();
        _snack(fresh.isEmpty
            ? 'Aucun nouveau compte : tout était déjà dans le coffre'
            : '${fresh.length} compte${fresh.length > 1 ? 's' : ''} ajouté${fresh.length > 1 ? 's' : ''}');
      });

  Future<void> _restoreSnapshot(Snapshot s) => _run(() async {
        final ok = await confirmAction(context,
            title: 'Revenir à cette copie ?',
            message: 'Les comptes actuels seront remplacés par ceux du ${_date(s.date)}.',
            action: 'Restaurer',
            danger: true);
        if (!ok) return;
        final sealed = await s.file.readAsString();
        final clear = await VaultCrypto.open(sealed, widget.vaultKey);
        final old = VaultData.fromJson(jsonDecode(clear) as Map<String, dynamic>);
        widget.data.accounts
          ..clear()
          ..addAll(old.accounts);
        widget.data.groups
          ..clear()
          ..addAll(old.groups);
        await _saveVault();
        _snack('Copie du ${_date(s.date)} restaurée');
      });

  Future<bool> _confirmPlain() => confirmAction(context,
      title: 'Export non chiffré',
      message: 'Ce contenu donne accès à tous vos codes. '
          'Importez-le tout de suite dans l\'autre application, puis supprimez-le.',
      action: 'Continuer',
      danger: true);

  Future<void> _exportAegis() => _run(() async {
        if (!await _confirmPlain()) return;
        final path = await FilePicker.platform.saveFile(
          dialogTitle: 'Exporter pour Aegis',
          fileName: 'aegis-export.json',
          bytes: Uint8List.fromList(utf8.encode(Exporters.aegisJson(widget.data.accounts))),
        );
        if (path != null) _snack('Fichier Aegis enregistré. Supprimez-le après import.');
      });

  Future<void> _exportLinks() => _run(() async {
        if (!await _confirmPlain()) return;
        await Share.share(Exporters.otpauthList(widget.data.accounts), subject: 'Liens otpauth');
      });

  Future<void> _exportQr() async {
    if (widget.data.accounts.isEmpty || !await _confirmPlain() || !mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => QrExportScreen(accounts: widget.data.accounts)));
  }

  String _autoLabel() {
    final m = appPrefs.settings['autoBackup'];
    return m == 'change' ? 'à chaque modification' : m == 'daily' ? 'quotidienne' : 'désactivée';
  }

  @override
  Widget build(BuildContext context) {
    final last = appPrefs.prefs.lastExternalBackup;
    final n = widget.data.accounts.length;
    final plain = appPrefs.settings['allowPlainExport'] == 'oui';
    final separate = appPrefs.settings['backupPassword'] == 'separate';
    final body = AbsorbPointer(
      absorbing: _busy,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          ProtoCard(
            title: 'État',
            children: [
              Text(
                '$n compte${n > 1 ? 's' : ''} dans le coffre · dernière sauvegarde : ${last == null ? 'jamais' : _date(last)}',
                style: TextStyle(color: AppColors.muted, fontSize: 14),
              ),
              Text(
                'Sauvegarde automatique : ${_autoLabel()} · ${appPrefs.settings['keepVersions']} versions gardées',
                style: TextStyle(color: AppColors.muted, fontSize: 14),
              ),
            ],
          ),
          ProtoCard(
            title: 'Créer une sauvegarde chiffrée',
            text: separate
                ? 'Fichier .mfabak protégé par le mot de passe ci-dessous. Gardez-le hors du téléphone.'
                : 'Fichier .mfabak protégé par votre mot de passe maître. Gardez-le hors du téléphone.',
            children: [
              if (separate) ...[
                ProtoField(label: 'Mot de passe de la sauvegarde', child: TextField(controller: _pw, obscureText: true)),
                ProtoField(label: 'Confirmer', child: TextField(controller: _pw2, obscureText: true)),
              ],
              GradientButton(label: 'Chiffrer et enregistrer', icon: Icons.save_alt, busy: _busy, onPressed: _saveToFile),
              GhostButton(label: 'Partager (Drive, e-mail…)', icon: Icons.share, onPressed: _share),
            ],
          ),
          ProtoCard(
            title: 'Restaurer',
            text: 'Ajoute les comptes d\'une sauvegarde .mfabak au coffre, sans doublons.',
            children: [
              GradientButton(label: 'Choisir une sauvegarde', icon: Icons.file_open_outlined, onPressed: _importMerge),
              if (_snapshots.isNotEmpty) ...[
                Text('Ou revenir à une copie automatique :', style: TextStyle(color: AppColors.muted, fontSize: 14)),
                for (final s in _snapshots.take(10))
                  Row(
                    children: [
                      Expanded(child: Text(_date(s.date))),
                      TextButton(onPressed: () => _restoreSnapshot(s), child: const Text('Restaurer')),
                    ],
                  ),
              ],
            ],
          ),
          ProtoCard(
            title: 'Export en clair',
            text: plain
                ? 'Pour réimporter dans une autre application. À effacer juste après usage.'
                : 'Désactivé dans Paramètres → Export.',
            children: plain
                ? [
                    DangerButton(label: 'Copier les liens en clair', onPressed: _exportLinks),
                    DangerButton(label: 'Fichier pour Aegis', onPressed: _exportAegis),
                    DangerButton(label: 'QR codes, un par compte', onPressed: _exportQr),
                  ]
                : const [],
          ),
        ],
      ),
    );
    if (widget.embedded) return body;
    return Scaffold(appBar: AppBar(title: const Text('Sauvegarde')), body: body);
  }
}
