import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/backup/backup_service.dart';
import '../../core/config/prefs.dart';
import '../../core/crypto/vault_crypto.dart';
import '../../core/otp/otp.dart';
import '../../vault/account.dart';
import '../../vault/vault_store.dart';
import '../add/add_account_screen.dart';
import '../backup/backup_screen.dart';
import '../lock/lock_screen.dart';
import '../settings/settings_screen.dart';
import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';

/// Écran principal une fois le coffre ouvert : en-tête commun,
/// onglets Codes / Ajouter / Sauvegarde / Paramètres (comme le prototype).
class AccountsScreen extends StatefulWidget {
  const AccountsScreen({super.key, required this.store, required this.vaultKey, required this.data});
  final VaultStore store;
  final VaultKey vaultKey;
  final VaultData data;

  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

enum _Tab { codes, add, backup, settings }

class _AccountsScreenState extends State<AccountsScreen> with WidgetsBindingObserver {
  List<Account> get _accounts => widget.data.accounts;
  late final Timer _timer;
  _Tab _tab = _Tab.codes;
  String _query = '';
  String _group = 'Tous';
  final Map<String, DateTime> _revealedUntil = {};
  DateTime _lastTouch = DateTime.now();
  DateTime? _leftAt;
  bool _locked = false;

  /// Délai de verrouillage en secondes : 0 = dès qu'on quitte l'app, null = jamais.
  int? get _lockDelay => int.tryParse(appPrefs.settings['autoLock']);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer.cancel();
    super.dispose();
  }

  void _tick() {
    final d = _lockDelay;
    if (d != null && d > 0 && DateTime.now().difference(_lastTouch).inSeconds >= d) {
      _lock(message: 'Verrouillé après inactivité');
      return;
    }
    // Seul l'onglet Codes a besoin d'être redessiné chaque seconde.
    if (mounted && _tab == _Tab.codes) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _leftAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final left = _leftAt;
      _leftAt = null;
      final d = _lockDelay;
      if (left != null && d != null && DateTime.now().difference(left).inSeconds >= d) {
        _lock(message: "Verrouillé après avoir quitté l'application");
      } else {
        _lastTouch = DateTime.now();
      }
    }
  }

  void _lock({String? message}) {
    if (_locked || !mounted) return;
    _locked = true;
    Navigator.of(context).popUntil((r) => r.isFirst);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => LockScreen(store: widget.store, message: message)),
    );
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 2)));

  Future<void> _save() async {
    final sealed = await widget.store.save(widget.vaultKey, widget.data);
    await BackupService(widget.store).autoSnapshot(sealed);
  }

  bool get _needsBackup {
    if (_accounts.isEmpty) return false;
    final mode = appPrefs.settings['restoreReminder'];
    if (mode == 'never') return false;
    final last = appPrefs.prefs.lastExternalBackup;
    if (last == null) return true;
    return DateTime.now().difference(last).inDays >= (mode == 'month' ? 30 : 90);
  }

  Future<void> _added(List<Account> added) async {
    setState(() {
      _accounts.addAll(added);
      _tab = _Tab.codes;
    });
    await _save();
    final n = added.length;
    if (mounted) _snack('$n compte${n > 1 ? 's' : ''} ajouté${n > 1 ? 's' : ''} au coffre');
  }

  Future<void> _edit(Account a) async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bg,
      builder: (_) => _EditSheet(account: a, groups: widget.data.groups),
    );
    if (result == null) return;
    if (result == 'delete') {
      setState(() => _accounts.remove(a));
      await _save();
      if (mounted) _snack('Compte supprimé');
    } else {
      setState(() {});
      await _save();
      if (mounted) _snack('Compte modifié');
    }
  }

  bool _isHidden(Account a) =>
      appPrefs.settings['mask'] == 'tap' && !(_revealedUntil[a.id]?.isAfter(DateTime.now()) ?? false);

  void _toggleReveal(Account a) {
    if (appPrefs.settings['mask'] != 'tap') return;
    setState(() {
      if (_isHidden(a)) {
        _revealedUntil[a.id] = DateTime.now().add(const Duration(seconds: 15));
      } else {
        _revealedUntil.remove(a.id);
      }
    });
  }

  Future<void> _copy(Account a) async {
    await Clipboard.setData(ClipboardData(text: a.currentCode()));
    a.used++;
    if (appPrefs.settings['mask'] == 'tap') {
      _revealedUntil[a.id] = DateTime.now().add(const Duration(seconds: 15));
    }
    unawaited(_save());
    if (!mounted) return;
    setState(() {});
    _snack('Code copié');
  }

  List<String> get _groups => [
        'Tous',
        ...{...widget.data.groups, ..._accounts.map((a) => a.group).where((g) => g.isNotEmpty)},
      ];

  List<Account> get _visible {
    final list = _accounts
        .where((a) =>
            (_group == 'Tous' || a.group == _group) &&
            '${a.issuer} ${a.label}'.toLowerCase().contains(_query.toLowerCase()))
        .toList();
    switch (appPrefs.settings['sort']) {
      case 'alpha':
        list.sort((x, y) => x.issuer.toLowerCase().compareTo(y.issuer.toLowerCase()));
      case 'used':
        list.sort((x, y) => y.used.compareTo(x.used));
    }
    return list;
  }

  (String, String) get _titles {
    final n = _accounts.length;
    return switch (_tab) {
      _Tab.codes => ('Coffre déverrouillé', '$n compte${n > 1 ? 's' : ''} 2FA dans le coffre'),
      _Tab.add => ('Ajouter un compte', 'QR code, image, lien ou saisie'),
      _Tab.backup => ('Sauvegarde', 'Fichier chiffré, restauration, export'),
      _Tab.settings => ('Paramètres', 'Sécurité, affichage, apparence'),
    };
  }

  Widget _codesTab() {
    final now = DateTime.now();
    final visible = _visible;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        TextField(
          onChanged: (v) => setState(() => _query = v),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Rechercher un compte, service…',
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final g in _groups)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(g),
                    selected: g == _group,
                    onSelected: (_) => setState(() => _group = g),
                  ),
                ),
            ],
          ),
        ),
        if (_needsBackup)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Material(
              color: AppColors.warn.withValues(alpha: 0.10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: AppColors.warn.withValues(alpha: 0.45)),
              ),
              child: ListTile(
                onTap: () => setState(() => _tab = _Tab.backup),
                leading: Icon(Icons.backup_outlined, color: AppColors.warn),
                title: Text(
                  appPrefs.prefs.lastExternalBackup == null ? 'Aucune sauvegarde externe' : 'Sauvegarde externe ancienne',
                  style: TextStyle(color: AppColors.warn, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Touchez pour sauvegarder vos comptes hors du téléphone.'),
              ),
            ),
          ),
        for (final a in visible)
          _AccountCard(
            account: a,
            now: now,
            hidden: _isHidden(a),
            showNext: appPrefs.settings['showNext'] == 'oui',
            onTap: () => _toggleReveal(a),
            onCopy: () => _copy(a),
            onEdit: () => _edit(a),
          ),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
            child: Column(
              children: [
                Icon(Icons.shield_outlined, size: 48, color: AppColors.muted),
                const SizedBox(height: 12),
                Text(
                  _accounts.isEmpty ? 'Aucun compte pour le moment.' : 'Aucun compte ne correspond.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted),
                ),
                if (_accounts.isEmpty) ...[
                  const SizedBox(height: 16),
                  GradientButton(
                    label: 'Ajouter un compte',
                    icon: Icons.add,
                    onPressed: () => setState(() => _tab = _Tab.add),
                  ),
                ],
              ],
            ),
          ),
        if (visible.isNotEmpty && appPrefs.settings['mask'] == 'tap')
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text('Touchez un compte pour afficher son code.',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 12)),
          ),
      ],
    );
  }

  Widget _body() => switch (_tab) {
        _Tab.codes => _codesTab(),
        _Tab.add => AddAccountScreen(
            key: const ValueKey('add'),
            existing: _accounts,
            groups: widget.data.groups,
            onAdded: _added,
          ),
        _Tab.backup => BackupScreen(
            key: const ValueKey('backup'),
            store: widget.store,
            vaultKey: widget.vaultKey,
            data: widget.data,
            onChanged: () => setState(() {}),
            embedded: true,
          ),
        _Tab.settings => SettingsScreen(
            key: const ValueKey('settings'),
            store: widget.store,
            vaultKey: widget.vaultKey,
            data: widget.data,
            onChanged: () => setState(() {}),
            embedded: true,
            onOpenBackup: () => setState(() => _tab = _Tab.backup),
          ),
      };

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = _titles;
    return Listener(
      onPointerDown: (_) => _lastTouch = DateTime.now(),
      child: Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -1.3),
              radius: 1.2,
              colors: [AppColors.glow, AppColors.bg],
              stops: const [0, 0.55],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _Header(
                  title: title,
                  subtitle: subtitle,
                  showPill: _tab == _Tab.codes,
                  onLock: () => _lock(),
                ),
                Expanded(child: _body()),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _BottomBar(
          current: _tab,
          onSelect: (t) => setState(() => _tab = t),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.subtitle, required this.showPill, required this.onLock});
  final String title;
  final String subtitle;
  final bool showPill;
  final VoidCallback onLock;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.line))),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.surface2,
              border: Border.all(color: AppColors.line),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.verified_user_outlined, color: AppColors.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    if (showPill)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.ok.withValues(alpha: 0.14),
                          border: Border.all(color: AppColors.ok.withValues(alpha: 0.35)),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text('Sécurisé',
                            style: TextStyle(color: AppColors.ok, fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(color: AppColors.muted, fontSize: 13)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: onLock,
            icon: const Icon(Icons.lock_outline, size: 16),
            label: const Text('Verrouiller'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.warn,
              backgroundColor: AppColors.warn.withValues(alpha: 0.10),
              side: BorderSide(color: AppColors.warn.withValues(alpha: 0.55)),
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.current, required this.onSelect});
  final _Tab current;
  final ValueChanged<_Tab> onSelect;

  static const _items = [
    (_Tab.codes, Icons.shield_outlined, 'Codes'),
    (_Tab.add, Icons.qr_code_scanner, 'Ajouter'),
    (_Tab.backup, Icons.upload_outlined, 'Sauvegarde'),
    (_Tab.settings, Icons.settings_outlined, 'Paramètres'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.bg,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (final (tab, icon, label) in _items)
                Expanded(
                  child: InkWell(
                    onTap: () => onSelect(tab),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, color: tab == current ? AppColors.accent : AppColors.muted),
                        const SizedBox(height: 3),
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: tab == current ? AppColors.accent : AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.account,
    required this.now,
    required this.hidden,
    required this.showNext,
    required this.onTap,
    required this.onCopy,
    required this.onEdit,
  });
  final Account account;
  final DateTime now;
  final bool hidden;
  final bool showNext;
  final VoidCallback onTap;
  final VoidCallback onCopy;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final a = account;
    final remaining = a.secondsRemaining(now);
    final hot = a.type == OtpType.totp && remaining < 6;
    final color = hot ? AppColors.warn : AppColors.accent;
    final gc = AppColors.group(a.group);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(a.issuer,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ),
                    if (a.group.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                        decoration: BoxDecoration(
                          border: Border.all(color: gc.withValues(alpha: 0.45)),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(a.group, style: TextStyle(color: gc, fontSize: 12)),
                      ),
                    ],
                    IconButton(
                      onPressed: onEdit,
                      tooltip: 'Modifier',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.more_horiz, color: AppColors.muted, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(a.label, style: TextStyle(color: AppColors.muted, fontSize: 13)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      hidden ? (a.digits == 8 ? '•••• ••••' : '••• •••') : Otp.format(a.currentCode(now)),
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: AppColors.codeSize,
                        fontWeight: FontWeight.w700,
                        color: color,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        value: remaining / a.period,
                        strokeWidth: 2.2,
                        color: color,
                        backgroundColor: AppColors.line,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text('${remaining}s',
                        style: TextStyle(color: AppColors.muted, fontSize: 12)),
                    if (showNext && !hidden && a.type == OtpType.totp) ...[
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          'puis ${Otp.format(a.currentCode(now.add(Duration(seconds: a.period))))}',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: AppColors.muted, fontSize: 13),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onCopy,
            tooltip: 'Copier le code',
            icon: const Icon(Icons.copy_rounded),
            style: IconButton.styleFrom(
              minimumSize: const Size(48, 48),
              side: BorderSide(color: AppColors.line),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ],
      ),
    ),
    );
  }
}

/// Feuille de modification : renvoie 'save', 'delete' ou null.
class _EditSheet extends StatefulWidget {
  const _EditSheet({required this.account, required this.groups});
  final Account account;
  final List<String> groups;

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final _issuer = TextEditingController(text: widget.account.issuer);
  late final _label = TextEditingController(text: widget.account.label);
  late String _group = widget.account.group;

  @override
  void dispose() {
    _issuer.dispose();
    _label.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer ce compte ?'),
        content: const Text(
            'Le compte sera retiré du coffre. Sans autre sauvegarde, vous perdrez ces codes.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.warn),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) Navigator.pop(context, 'delete');
  }

  void _save() {
    final a = widget.account;
    if (_issuer.text.trim().isNotEmpty) a.issuer = _issuer.text.trim();
    a.label = _label.text.trim();
    a.group = _group;
    Navigator.pop(context, 'save');
  }

  @override
  Widget build(BuildContext context) {
    final groups = {...widget.groups, if (_group.isNotEmpty) _group}.toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 20, 16, 24 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Modifier le compte', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          TextField(controller: _issuer, decoration: const InputDecoration(hintText: 'Émetteur')),
          const SizedBox(height: 10),
          TextField(controller: _label, decoration: const InputDecoration(hintText: 'Compte')),
          const SizedBox(height: 10),
          Row(
            children: [
              const Text('Groupe'),
              const Spacer(),
              DropdownButton<String>(
                value: _group,
                underline: const SizedBox.shrink(),
                items: [
                  for (final g in groups) DropdownMenuItem(value: g, child: Text(g)),
                  const DropdownMenuItem(value: '', child: Text('Sans groupe')),
                ],
                onChanged: (v) => setState(() => _group = v ?? ''),
              ),
            ],
          ),
          const SizedBox(height: 16),
          GradientButton(label: 'Enregistrer', onPressed: _save),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _delete,
            style: TextButton.styleFrom(foregroundColor: AppColors.warn),
            child: const Text('Supprimer ce compte'),
          ),
        ],
      ),
    );
  }
}
