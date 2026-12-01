import 'package:flutter/material.dart';

import '../../core/crypto/vault_crypto.dart';
import '../../vault/demo_accounts.dart';
import '../../vault/vault_store.dart';
import '../accounts/accounts_screen.dart';
import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';

/// Premier lancement : création du mot de passe maître.
/// Lancements suivants : déverrouillage du coffre.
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
  int _fails = 0;

  bool get _setup => !widget.store.exists;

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
      if (_setup) {
        final data = VaultData(
          accounts: demoAccounts(),
          groups: const ['Cloud', 'Banque', 'Dev', 'Messagerie'],
        );
        final key = await store.create(pw, data);
        _open(key, data);
      } else {
        final (key, data) = await store.unlock(pw);
        _open(key, data);
      }
    } on WrongPasswordException {
      _fails++;
      setState(() => _error = 'Mot de passe incorrect ($_fails échec${_fails > 1 ? 's' : ''})');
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
    final subtitle = widget.message ??
        (_setup ? 'Choisissez votre mot de passe maître' : 'Déverrouillez pour afficher vos codes');
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -1.1),
            radius: 1.1,
            colors: [Color(0xFF2B1858), AppColors.bg],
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
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF3B2A6E), Color(0xFF15122A)],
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
                    Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _pw,
                      obscureText: _hidden,
                      autofocus: true,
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
                    SizedBox(
                      height: 40,
                      child: Center(
                        child: Text(_error ?? '', style: const TextStyle(color: AppColors.warn)),
                      ),
                    ),
                    if (_setup)
                      const Text(
                        'Le mot de passe ne peut pas être récupéré. Notez-le en lieu sûr.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.muted, fontSize: 13),
                      )
                    else
                      TextButton.icon(
                        onPressed: _busy ? null : _forgot,
                        icon: const Icon(Icons.help_outline, size: 18),
                        label: const Text('Mot de passe oublié'),
                        style: TextButton.styleFrom(foregroundColor: AppColors.muted),
                      ),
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
