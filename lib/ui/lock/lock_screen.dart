import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/auth/biometric.dart';
import '../../core/backup/backup_service.dart';
import '../../core/config/prefs.dart';
import '../../core/crypto/vault_crypto.dart';
import '../../vault/demo_accounts.dart';
import '../../vault/vault_store.dart';
import '../accounts/accounts_screen.dart';
import '../backup/password_dialog.dart';
import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';
import '../../version.dart';

/// Premier lancement : création du mot de passe maître.
/// Lancements suivants : déverrouillage par mot de passe ou empreinte.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.store, this.message});
  final VaultStore store;
  final String? message;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  bool _hidden = true;
  bool _busy = false;
  String? _error;
  String? _info;

  bool get _setup => !widget.store.exists;
  bool get _bioAllowed => appPrefs.settings['unlock'] == 'pwd_bio';
  bool get _bioReady => !_setup && _bioAllowed && appPrefs.prefs.bioEnabled;
  int? get _wipeLimit => int.tryParse(appPrefs.settings['wipeAfter']);

  @override
  void initState() {
    super.initState();
    _info = widget.message;
    if (_bioReady) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _bio());
    }
  }

  @override
  void dispose() {
    _pw.dispose();
    _pw2.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pw = _pw.text;
    setState(() => _error = null);
    if (_setup) {
      if (pw.length < 8) return setState(() => _error = 'Au moins 8 caractères');
      if (pw != _pw2.text) return setState(() => _error = 'Les deux mots de passe sont différents');
    } else if (pw.isEmpty) {
      return;
    }
    setState(() => _busy = true);
    try {
      final store = widget.store;
      final VaultKey key;
      final VaultData data;
      if (_setup) {
        data = VaultData(accounts: demoAccounts(), groups: const ['Cloud', 'Banque', 'Dev', 'Messagerie']);
        key = await store.create(pw, data);
      } else {
        final r = await store.unlock(pw);
        key = r.$1;
        data = r.$2;
      }
      await appPrefs.update((p) => p.failedAttempts = 0);
      await _offerBiometric(key);
      _open(key, data);
    } on WrongPasswordException {
      await _failed();
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _failed() async {
    await appPrefs.update((p) => p.failedAttempts++);
    final n = appPrefs.prefs.failedAttempts;
    final limit = _wipeLimit;
    if (limit != null && n >= limit) {
      await widget.store.erase();
      await BiometricService.clear();
      await appPrefs.update((p) {
        p.failedAttempts = 0;
        p.bioEnabled = false;
      });
      setState(() {
        _error = null;
        _info = 'Trop d\'échecs : le coffre a été effacé';
      });
      return;
    }
    setState(() => _error = limit == null
        ? 'Mot de passe incorrect ($n échec${n > 1 ? 's' : ''})'
        : 'Mot de passe incorrect : $n échec${n > 1 ? 's' : ''} sur $limit avant effacement');
  }

  /// Après un déverrouillage par mot de passe, propose d'activer l'empreinte.
  Future<void> _offerBiometric(VaultKey key) async {
    if (!_bioAllowed || appPrefs.prefs.bioEnabled || !mounted) return;
    if (!await BiometricService.isAvailable() || !mounted) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Activer l'empreinte ?"),
        content: const Text('Vous pourrez ouvrir le coffre avec votre empreinte. '
            'Le mot de passe maître reste toujours utilisable.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Plus tard')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Activer')),
        ],
      ),
    );
    if (yes != true) return;
    if (!await BiometricService.authenticate("Confirmer l'empreinte")) return;
    await BiometricService.storeKey(key);
    await appPrefs.update((p) => p.bioEnabled = true);
  }

  Future<void> _bio() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final key = await BiometricService.unlockKey();
      if (key == null) return;
      final data = await widget.store.unlockWithKey(key);
      await appPrefs.update((p) => p.failedAttempts = 0);
      _open(key, data);
    } on WrongPasswordException {
      await BiometricService.clear();
      await appPrefs.update((p) => p.bioEnabled = false);
      setState(() => _error = 'Empreinte à réactiver : utilisez le mot de passe');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Premier lancement : recréer le coffre à partir d'un fichier .mfabak.
  Future<void> _restore() async {
    final res = await FilePicker.platform.pickFiles(withData: true);
    final bytes = res?.files.single.bytes;
    if (bytes == null || !mounted) return;
    final sealed = utf8.decode(bytes, allowMalformed: true);
    final pw = await askPassword(context,
        title: 'Mot de passe de la sauvegarde',
        message: 'Ce mot de passe deviendra le mot de passe maître du coffre.');
    if (pw == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final (key, data) = await BackupService.open(sealed, pw);
      await widget.store.writeSealed(sealed);
      await appPrefs.update((p) => p.failedAttempts = 0);
      _open(key, data);
    } on WrongPasswordException {
      setState(() => _error = 'Mot de passe de la sauvegarde incorrect');
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _open(VaultKey key, VaultData data) {
    if (!mounted) return;
    _pw.clear();
    _pw2.clear();
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => AccountsScreen(store: widget.store, vaultKey: key, data: data),
    ));
  }

  Future<void> _forgot() async {
    final erase = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mot de passe oublié'),
        content: const Text(
          "Sans le mot de passe, le coffre ne peut pas être déchiffré. "
          "Vous pouvez l'effacer et recommencer, puis restaurer une sauvegarde.\n\n"
          "L'effacement est définitif.",
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.warn),
            child: const Text('Effacer le coffre'),
          ),
        ],
      ),
    );
    if (erase == true) {
      await widget.store.erase();
      await BiometricService.clear();
      await appPrefs.update((p) {
        p.bioEnabled = false;
        p.failedAttempts = 0;
      });
      if (mounted) setState(() => _error = null);
    }
  }

  InputDecoration _field(String hint) => InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          tooltip: _hidden ? 'Afficher' : 'Masquer',
          icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
          onPressed: () => setState(() => _hidden = !_hidden),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final subtitle = _info ??
        (_setup ? 'Choisissez votre mot de passe maître' : 'Déverrouillez pour afficher vos codes');
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -1.1),
            radius: 1.1,
            colors: [AppColors.glow, AppColors.bg],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 40, 22, 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color.lerp(const Color(0xFF15122A), AppColors.a1, 0.45)!, const Color(0xFF15122A)],
                        ),
                        border: Border.all(color: AppColors.a2.withValues(alpha: 0.7)),
                        boxShadow: [BoxShadow(color: AppColors.a1.withValues(alpha: 0.6), blurRadius: 40, spreadRadius: -6)],
                      ),
                      child: const Icon(Icons.shield_outlined, size: 44, color: Colors.white),
                    ),
                    const SizedBox(height: 20),
                    Text(_setup ? 'Créer votre coffre' : 'Coffre verrouillé',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Text(subtitle, textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _pw,
                      obscureText: _hidden,
                      autofocus: !_bioReady,
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration: _field('Mot de passe maître'),
                      onSubmitted: (_) => _setup ? null : _submit(),
                    ),
                    if (_setup) ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: _pw2,
                        obscureText: _hidden,
                        enableSuggestions: false,
                        autocorrect: false,
                        decoration: _field('Confirmer le mot de passe'),
                        onSubmitted: (_) => _submit(),
                      ),
                    ],
                    const SizedBox(height: 16),
                    GradientButton(
                      label: _setup ? 'Créer le coffre' : 'Déverrouiller',
                      icon: Icons.arrow_forward,
                      busy: _busy,
                      onPressed: _submit,
                    ),
                    if (_bioReady) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _bio,
                          icon: Icon(Icons.fingerprint, color: AppColors.accent),
                          label: const Text("Utiliser l'empreinte"),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.ink,
                            backgroundColor: AppColors.surface2,
                            side: BorderSide(color: AppColors.line),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ),
                    ],
                    SizedBox(
                      height: 44,
                      child: Center(
                        child: Text(_error ?? '', textAlign: TextAlign.center, style: TextStyle(color: AppColors.warn)),
                      ),
                    ),
                    if (_setup) ...[
                      Text(
                        'Le mot de passe ne peut pas être récupéré. Notez-le en lieu sûr.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.muted, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: _busy ? null : _restore,
                        icon: const Icon(Icons.restore),
                        label: const Text('Restaurer une sauvegarde'),
                      ),
                    ] else
                      TextButton.icon(
                        onPressed: _busy ? null : _forgot,
                        icon: const Icon(Icons.help_outline, size: 18),
                        label: const Text('Mot de passe oublié'),
                        style: TextButton.styleFrom(foregroundColor: AppColors.muted),
                      ),
                    const SizedBox(height: 16),
                    Text('Version $appVersion', style: TextStyle(color: AppColors.muted, fontSize: 12)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
