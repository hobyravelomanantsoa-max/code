import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/auth/biometric.dart';
import '../../core/backup/backup_service.dart';
import '../../core/config/prefs.dart';
import '../../core/config/settings.dart';
import '../../core/crypto/vault_crypto.dart';
import '../../vault/vault_store.dart';
import '../backup/backup_screen.dart';
import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';
import '../widgets/proto.dart';

/// Écran Paramètres, à l'identique du prototype : Apparence, sections de
/// réglages générées depuis settingDefs, Organisation des groupes, Profil.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.store,
    required this.vaultKey,
    required this.data,
    required this.onChanged,
    this.embedded = false,
    this.onOpenBackup,
  });
  final VaultStore store;
  final VaultKey vaultKey;
  final VaultData data;
  final VoidCallback onChanged;
  final bool embedded;

  /// Mode onglet : ouvre l'onglet Sauvegarde au lieu d'un nouvel écran.
  final VoidCallback? onOpenBackup;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final _hex = TextEditingController(text: appPrefs.prefs.customAccent);
  final _newGroup = TextEditingController();
  final _profile = TextEditingController();
  String? _hexError;

  @override
  void dispose() {
    _hex.dispose();
    _newGroup.dispose();
    _profile.dispose();
    super.dispose();
  }

  void _snack(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _set(String key, String value) async {
    await appPrefs.update((p) => p.settings = p.settings.copyWith(key, value));
    if (key == 'unlock' && value == 'pwd') {
      await BiometricService.clear();
      await appPrefs.update((p) => p.bioEnabled = false);
    }
    if (mounted) setState(() {});
  }

  Future<void> _applyCustom() async {
    final v = _hex.text.trim().toLowerCase();
    if (!Prefs.isHex(v)) return setState(() => _hexError = 'Format attendu : #RRGGBB');
    final ratio = AppColors.contrast(Colors.white, AppColors.parseHex(v));
    if (ratio < 4.5) {
      return setState(() => _hexError =
          'Contraste trop faible avec le texte blanc : ${ratio.toStringAsFixed(1).replaceAll('.', ',')}:1 (minimum 4,5:1)');
    }
    setState(() => _hexError = null);
    await appPrefs.update((p) {
      p.customAccent = v;
      p.settings = p.settings.copyWith('accent', 'custom');
    });
    if (mounted) setState(() {});
  }

  Future<void> _saveVault() async {
    final sealed = await widget.store.save(widget.vaultKey, widget.data);
    await BackupService(widget.store).autoSnapshot(sealed);
    widget.onChanged();
    if (mounted) setState(() {});
  }

  Future<void> _addGroup() async {
    final g = _newGroup.text.trim();
    if (g.isEmpty || widget.data.groups.contains(g)) return;
    widget.data.groups.add(g);
    _newGroup.clear();
    await _saveVault();
  }

  Future<void> _deleteGroup(String g) async {
    widget.data.groups.remove(g);
    for (final a in widget.data.accounts) {
      if (a.group == g) a.group = '';
    }
    await _saveVault();
  }

  Future<void> _copyProfile() async {
    await Clipboard.setData(ClipboardData(
      text: jsonEncode({
        ...appPrefs.settings.toProfileJson(),
        'customAccent': appPrefs.prefs.customAccent,
        'groupColors': appPrefs.prefs.groupColors,
        'groupes': widget.data.groups,
      }),
    ));
    if (mounted) _snack('Profil copié');
  }

  Future<void> _applyProfile() async {
    try {
      final json = jsonDecode(_profile.text) as Map<String, dynamic>;
      final incoming = Prefs.fromJson(json);
      await appPrefs.update((p) {
        p.settings = incoming.settings;
        p.customAccent = incoming.customAccent;
        p.groupColors = {...p.groupColors, ...incoming.groupColors};
      });
      final groups = json['groupes'];
      if (groups is List) {
        for (final g in groups.whereType<String>()) {
          if (!widget.data.groups.contains(g)) widget.data.groups.add(g);
        }
        await _saveVault();
      }
      _profile.clear();
      _hex.text = appPrefs.prefs.customAccent;
      if (mounted) {
        setState(() {});
        _snack('Profil appliqué');
      }
    } catch (_) {
      _snack('Profil illisible');
    }
  }

  Future<void> _reset() async {
    await appPrefs.update((p) {
      p.settings = AppSettings();
      p.customAccent = defaultCustomAccent;
      p.groupColors = Map.of(defaultGroupColors);
    });
    _hex.text = defaultCustomAccent;
    if (mounted) {
      setState(() {});
      _snack('Paramètres par défaut rétablis');
    }
  }

  SettingDef _def(String key) => settingDefs.firstWhere((d) => d.key == key);

  Widget _row(SettingDef d) {
    final value = appPrefs.settings[d.key];
    final yesNo = d.options.length == 2 && d.options.containsKey('oui');
    return ProtoSetRow(
      label: d.label,
      child: yesNo
          ? Switch(value: value == 'oui', onChanged: (on) => _set(d.key, on ? 'oui' : 'non'))
          : ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 190),
              child: ProtoSelect<String>(value: value, items: d.options, onChanged: (v) => _set(d.key, v)),
            ),
    );
  }

  Widget _tag(String g) {
    final c = AppColors.group(g);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: c.withValues(alpha: 0.45)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(g, style: TextStyle(color: c, fontSize: 12)),
    );
  }

  Widget _appearance() {
    final s = appPrefs.settings;
    final groups = widget.data.groups;
    final firstGroup = groups.isNotEmpty ? groups.first : 'Groupe';
    return ProtoCard(children: [
      // Aperçu en direct
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.bg,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Text('Aperçu', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(width: 8),
              _tag(firstGroup),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Text('482 913',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: AppColors.codeSize,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accent,
                  )),
              const SizedBox(width: 10),
              Text('12s', style: TextStyle(color: AppColors.muted, fontSize: 12)),
            ]),
            const SizedBox(height: 10),
            GradientButton(label: 'Déverrouiller', onPressed: () {}),
          ],
        ),
      ),
      _row(_def('theme')),
      const Text("Couleur d'accent", style: TextStyle(fontSize: 15)),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final e in AppColors.accentPresets.entries)
            _Swatch(
              colors: [e.value[0], e.value[1]],
              selected: s['accent'] == e.key,
              label: _def('accent').options[e.key]!,
              onTap: () => _set('accent', e.key),
            ),
          _Swatch(
            colors: [
              AppColors.parseHex(appPrefs.prefs.customAccent),
              Color.lerp(AppColors.parseHex(appPrefs.prefs.customAccent), Colors.white, 0.25)!,
            ],
            selected: s['accent'] == 'custom',
            label: 'Couleur libre',
            onTap: _applyCustom,
          ),
        ],
      ),
      Row(children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Prefs.isHex(_hex.text.trim()) ? AppColors.parseHex(_hex.text.trim()) : AppColors.line,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.line),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: _hex,
            maxLength: 7,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: '#RRGGBB', counterText: ''),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(onPressed: _applyCustom, child: const Text('Appliquer')),
      ]),
      if (_hexError != null) Text(_hexError!, style: TextStyle(color: AppColors.warn, fontSize: 13)),
      const Text('Fond (thème sombre)', style: TextStyle(fontSize: 15)),
      Row(children: [
        for (final e in AppColors.backgrounds.entries) ...[
          if (e.key != AppColors.backgrounds.keys.first) const SizedBox(width: 8),
          Expanded(
            child: _BgTile(
              color: e.value[0],
              label: _def('background').options[e.key]!,
              selected: s['background'] == e.key,
              onTap: () => _set('background', e.key),
            ),
          ),
        ],
      ]),
      _row(_def('codeSize')),
      const Text('Couleur par groupe', style: TextStyle(fontSize: 15)),
      for (final g in groups)
        Row(children: [
          _tag(g),
          const Spacer(),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 150),
            child: ProtoSelect<String>(
              value: appPrefs.prefs.groupColors[g] ?? 'gris',
              items: {for (final c in groupColorNames) c: '${c[0].toUpperCase()}${c.substring(1)}'},
              onChanged: (v) async {
                await appPrefs.update((p) => p.groupColors[g] = v);
                if (mounted) setState(() {});
              },
            ),
          ),
        ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    const order = ['Sécurité', 'Affichage', 'Nouveaux comptes', 'Sauvegarde', 'Export'];
    final body = ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        const ProtoSection('Apparence'),
        _appearance(),
        for (final c in order) ...[
          ProtoSection(c),
          ProtoCard(children: [
            for (final d in settingDefs.where((d) => d.category == c)) _row(d),
            if (c == 'Sauvegarde')
              GhostButton(
                label: 'Sauvegarder, restaurer, exporter',
                icon: Icons.backup_outlined,
                onPressed: widget.onOpenBackup ??
                    () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => BackupScreen(
                              store: widget.store,
                              vaultKey: widget.vaultKey,
                              data: widget.data,
                              onChanged: widget.onChanged,
                            ),
                          ),
                        ),
              ),
          ]),
        ],
        const ProtoSection('Organisation'),
        ProtoCard(children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final g in widget.data.groups)
                Container(
                  padding: const EdgeInsets.only(left: 12),
                  decoration: BoxDecoration(
                    color: AppColors.bg,
                    border: Border.all(color: AppColors.line),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(g, style: const TextStyle(fontWeight: FontWeight.w500)),
                    IconButton(
                      onPressed: () => _deleteGroup(g),
                      tooltip: 'Supprimer $g',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.close, size: 16, color: AppColors.muted),
                    ),
                  ]),
                ),
            ],
          ),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _newGroup,
                decoration: const InputDecoration(hintText: 'Nouveau groupe'),
                onSubmitted: (_) => _addGroup(),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(onPressed: _addGroup, child: const Text('Ajouter')),
          ]),
        ]),
        const ProtoSection('Profil de configuration'),
        ProtoCard(
          text: 'Copiez vos réglages pour les appliquer sur un autre téléphone.',
          children: [
            GhostButton(label: 'Copier le profil', icon: Icons.copy, onPressed: _copyProfile),
            TextField(
              controller: _profile,
              minLines: 3,
              maxLines: 5,
              style: const TextStyle(fontSize: 13),
              decoration: const InputDecoration(hintText: 'Collez un profil ici'),
            ),
            GhostButton(label: 'Appliquer le profil', onPressed: _applyProfile),
            DangerButton(label: 'Réinitialiser les paramètres', onPressed: _reset),
          ],
        ),
      ],
    );
    if (widget.embedded) return body;
    return Scaffold(appBar: AppBar(title: const Text('Paramètres')), body: body);
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.colors, required this.selected, required this.label, required this.onTap});
  final List<Color> colors;
  final bool selected;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: label,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
              border: Border.all(color: selected ? AppColors.ink : Colors.transparent, width: 3),
              boxShadow: [BoxShadow(color: AppColors.line, spreadRadius: 1)],
            ),
          ),
        ),
      );
}

class _BgTile extends StatelessWidget {
  const _BgTile({required this.color, required this.label, required this.selected, required this.onTap});
  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 30, 6, 8),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? AppColors.a2 : AppColors.line, width: 2),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFEEEEEE), fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
      );
}
