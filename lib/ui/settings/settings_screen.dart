import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/auth/biometric.dart';
import '../../core/config/prefs.dart';
import '../../core/config/settings.dart';
import '../../core/crypto/vault_crypto.dart';
import '../../vault/vault_store.dart';
import '../backup/backup_screen.dart';
import '../theme/app_theme.dart';

/// Écran Paramètres, construit à partir de la liste déclarative settingDefs.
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
  final bool embedded;

  /// Mode onglet : ouvre l'onglet Sauvegarde au lieu d'un nouvel écran.
  final VoidCallback? onOpenBackup;
  final VaultStore store;
  final VaultKey vaultKey;
  final VaultData data;
  final VoidCallback onChanged;

  List<String> get groups => data.groups;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // Catégorie gérée à part, avec aperçu.
  static const _hidden = {'Apparence'};
  late final _hex = TextEditingController(text: appPrefs.prefs.customAccent);
  String? _hexError;

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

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

  Future<void> _reset() async {
    await appPrefs.update((p) {
      p.settings = AppSettings();
      p.customAccent = defaultCustomAccent;
      p.groupColors = Map.of(defaultGroupColors);
    });
    _hex.text = defaultCustomAccent;
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Paramètres par défaut rétablis')));
    }
  }

  Future<void> _copyProfile() async {
    final json = jsonEncode({
      ...appPrefs.settings.toProfileJson(),
      'customAccent': appPrefs.prefs.customAccent,
      'groupColors': appPrefs.prefs.groupColors,
    });
    await Clipboard.setData(ClipboardData(text: json));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profil copié')));
    }
  }

  SettingDef _def(String key) => settingDefs.firstWhere((d) => d.key == key);

  Widget _row(SettingDef d) {
    final value = appPrefs.settings[d.key];
    final yesNo = d.options.length == 2 && d.options.containsKey('oui');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(d.label, style: const TextStyle(fontSize: 15))),
          if (yesNo)
            Switch(
              value: value == 'oui',
              activeTrackColor: AppColors.a1,
              onChanged: (on) => _set(d.key, on ? 'oui' : 'non'),
            )
          else
            DropdownButton<String>(
              value: value,
              underline: const SizedBox.shrink(),
              borderRadius: BorderRadius.circular(12),
              items: [for (final e in d.options.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: (v) => v == null ? null : _set(d.key, v),
            ),
        ],
      ),
    );
  }

  Widget _card(List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
        decoration: BoxDecoration(
          color: AppColors.surface2,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Text(t.toUpperCase(),
            style: TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.8)),
      );

  Widget _appearance() {
    final s = appPrefs.settings;
    final groups = {...widget.groups, ...appPrefs.prefs.groupColors.keys}.toList();
    return _card([
      // Aperçu en direct
      Container(
        padding: const EdgeInsets.all(14),
        margin: const EdgeInsets.only(top: 4, bottom: 10),
        decoration: BoxDecoration(
          color: AppColors.bg,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Aperçu', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                  const SizedBox(height: 4),
                  Text('482 913',
                      style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: AppColors.codeSize,
                          fontWeight: FontWeight.w700,
                          color: AppColors.accent)),
                ],
              ),
            ),
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(colors: [AppColors.a1, AppColors.a2]),
              ),
              child: const Icon(Icons.lock_open, color: Colors.white),
            ),
          ],
        ),
      ),
      _row(_def('theme')),
      const SizedBox(height: 8),
      const Text("Couleur d'accent", style: TextStyle(fontSize: 15)),
      const SizedBox(height: 8),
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
            colors: [AppColors.parseHex(appPrefs.prefs.customAccent), Colors.white],
            selected: s['accent'] == 'custom',
            label: 'Couleur libre',
            onTap: _applyCustom,
          ),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _hex,
              maxLength: 7,
              decoration: const InputDecoration(hintText: '#RRGGBB', counterText: '', prefixIcon: Icon(Icons.palette_outlined)),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(onPressed: _applyCustom, child: const Text('Appliquer')),
        ],
      ),
      if (_hexError != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(_hexError!, style: TextStyle(color: AppColors.warn, fontSize: 13)),
        ),
      const SizedBox(height: 12),
      _row(_def('background')),
      _row(_def('codeSize')),
      const SizedBox(height: 8),
      const Text('Couleur par groupe', style: TextStyle(fontSize: 15)),
      for (final g in groups)
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.group(g).withValues(alpha: 0.5)),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(g, style: TextStyle(color: AppColors.group(g), fontSize: 13)),
            ),
            const Spacer(),
            DropdownButton<String>(
              value: appPrefs.prefs.groupColors[g] ?? 'gris',
              underline: const SizedBox.shrink(),
              items: [
                for (final c in groupColorNames)
                  DropdownMenuItem(value: c, child: Text('${c[0].toUpperCase()}${c.substring(1)}')),
              ],
              onChanged: (v) async {
                if (v == null) return;
                await appPrefs.update((p) => p.groupColors[g] = v);
                if (mounted) setState(() {});
              },
            ),
          ],
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final categories = <String>[];
    for (final d in settingDefs) {
      if (!_hidden.contains(d.category) && !categories.contains(d.category)) categories.add(d.category);
    }
    final body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          _title('Apparence'),
          _appearance(),
          for (final c in categories) ...[
            _title(c),
            _card([
              for (final d in settingDefs.where((d) => d.category == c)) _row(d),
              if (c == 'Sauvegarde')
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: OutlinedButton.icon(
                    onPressed: widget.onOpenBackup ?? () => Navigator.push(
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
                    icon: const Icon(Icons.backup_outlined),
                    label: const Text('Sauvegarder, restaurer, exporter'),
                  ),
                ),
            ]),
          ],
          _title('Profil de configuration'),
          _card([
            Text('Copiez vos réglages pour les retrouver sur un autre téléphone.',
                style: TextStyle(color: AppColors.muted, fontSize: 13)),
            const SizedBox(height: 10),
            OutlinedButton.icon(onPressed: _copyProfile, icon: const Icon(Icons.copy), label: const Text('Copier le profil')),
            TextButton(
              onPressed: _reset,
              style: TextButton.styleFrom(foregroundColor: AppColors.warn),
              child: const Text('Réinitialiser les paramètres'),
            ),
          ]),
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
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: colors),
              border: Border.all(color: selected ? AppColors.ink : AppColors.line, width: selected ? 3 : 1),
            ),
          ),
        ),
      );
}
