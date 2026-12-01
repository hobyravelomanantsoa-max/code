import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/otp/otp.dart';
import '../../vault/account.dart';
import '../../core/crypto/vault_crypto.dart';
import '../../vault/vault_store.dart';
import '../lock/lock_screen.dart';
import '../theme/app_theme.dart';

class AccountsScreen extends StatefulWidget {
  const AccountsScreen({super.key, required this.store, required this.vaultKey, required this.data});
  final VaultStore store;
  final VaultKey vaultKey;
  final VaultData data;

  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  List<Account> get _accounts => widget.data.accounts;
  late final Timer _timer;
  String _query = '';
  String _group = 'Tous';

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  List<String> get _groups => [
        'Tous',
        ..._accounts.map((a) => a.group).where((g) => g.isNotEmpty).toSet(),
      ];

  List<Account> get _visible => _accounts
      .where((a) =>
          (_group == 'Tous' || a.group == _group) &&
          '${a.issuer} ${a.label}'.toLowerCase().contains(_query.toLowerCase()))
      .toList();

  void _lock() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => LockScreen(store: widget.store)),
    );
  }

  Future<void> _copy(Account a) async {
    await Clipboard.setData(ClipboardData(text: a.currentCode()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Code copié'), duration: Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _Header(count: _accounts.length, onLock: _lock),
            Expanded(
              child: ListView(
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
                    height: 40,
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
                  for (final a in _visible)
                    _AccountCard(account: a, now: now, onCopy: () => _copy(a)),
                  if (_visible.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(40),
                      child: Text('Aucun compte ne correspond.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.muted)),
                    ),
                  const SizedBox(height: 16),
                  const Text(
                    'Version de test (phase 1) : coffre chiffré, comptes fictifs.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.count, required this.onLock});
  final int count;
  final VoidCallback onLock;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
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
            child: const Icon(Icons.verified_user_outlined, color: AppColors.accent),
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
                    const Text('Coffre déverrouillé',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.ok.withValues(alpha: 0.14),
                        border: Border.all(color: AppColors.ok.withValues(alpha: 0.35)),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: const Text('Sécurisé',
                          style: TextStyle(
                              color: AppColors.ok, fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text('$count comptes 2FA dans le coffre',
                    style: const TextStyle(color: AppColors.muted, fontSize: 13)),
              ],
            ),
          ),
          OutlinedButton.icon(
            onPressed: onLock,
            icon: const Icon(Icons.lock_outline, size: 16),
            label: const Text('Verrouiller'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.warn,
              backgroundColor: AppColors.warn.withValues(alpha: 0.10),
              side: BorderSide(color: AppColors.warn.withValues(alpha: 0.55)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.account, required this.now, required this.onCopy});
  final Account account;
  final DateTime now;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final a = account;
    final remaining = a.secondsRemaining(now);
    final hot = a.type == OtpType.totp && remaining < 6;
    final color = hot ? AppColors.warn : AppColors.accent;
    final gc = AppColors.group(a.group);
    return Container(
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
                  ],
                ),
                const SizedBox(height: 2),
                Text(a.label, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      Otp.format(a.currentCode(now)),
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 26,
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
                        style: const TextStyle(color: AppColors.muted, fontSize: 12)),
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
              side: const BorderSide(color: AppColors.line),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ],
      ),
    );
  }
}
