import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'settings.dart';

const groupColorNames = ['gris', 'violet', 'bleu', 'vert', 'orange', 'rose'];
const defaultGroupColors = {'Cloud': 'bleu', 'Banque': 'vert', 'Dev': 'violet', 'Messagerie': 'orange'};
const defaultCustomAccent = '#7c3aed';
final _hex = RegExp(r'^#[0-9a-fA-F]{6}$');

/// Préférences non secrètes, lisibles avant le déverrouillage
/// (thème, méthode de déverrouillage, compteur d'échecs).
class Prefs {
  Prefs({
    AppSettings? settings,
    this.customAccent = defaultCustomAccent,
    Map<String, String>? groupColors,
    this.failedAttempts = 0,
    this.bioEnabled = false,
    this.lastExternalBackup,
  })  : settings = settings ?? AppSettings(),
        groupColors = groupColors ?? Map.of(defaultGroupColors);

  AppSettings settings;
  String customAccent;
  Map<String, String> groupColors;
  int failedAttempts;
  bool bioEnabled;
  DateTime? lastExternalBackup;

  Map<String, dynamic> toJson() => {
        ...settings.toProfileJson(),
        'customAccent': customAccent,
        'groupColors': groupColors,
        'failedAttempts': failedAttempts,
        'bioEnabled': bioEnabled,
        'lastExternalBackup': lastExternalBackup?.toIso8601String(),
      };

  factory Prefs.fromJson(Map<String, dynamic> j) {
    final accent = j['customAccent'];
    final colors = <String, String>{};
    final raw = j['groupColors'];
    if (raw is Map) {
      raw.forEach((k, v) {
        if (k is String && v is String && groupColorNames.contains(v)) colors[k] = v;
      });
    }
    return Prefs(
      settings: AppSettings.fromProfileJson(j),
      customAccent: accent is String && _hex.hasMatch(accent) ? accent.toLowerCase() : defaultCustomAccent,
      groupColors: raw is Map ? colors : null,
      failedAttempts: j['failedAttempts'] is int ? j['failedAttempts'] as int : 0,
      bioEnabled: j['bioEnabled'] == true,
      lastExternalBackup: j['lastExternalBackup'] is String ? DateTime.tryParse(j['lastExternalBackup'] as String) : null,
    );
  }

  static bool isHex(String s) => _hex.hasMatch(s);
}

class PrefsController extends ChangeNotifier {
  PrefsController(this.file, this.prefs);
  final File file;
  Prefs prefs;

  AppSettings get settings => prefs.settings;

  static Future<PrefsController> load(File file) async {
    Prefs p;
    try {
      p = file.existsSync()
          ? Prefs.fromJson(jsonDecode(await file.readAsString()) as Map<String, dynamic>)
          : Prefs();
    } catch (_) {
      p = Prefs();
    }
    return PrefsController(file, p);
  }

  Future<void> update(void Function(Prefs p) change) async {
    change(prefs);
    notifyListeners();
    await file.writeAsString(jsonEncode(prefs.toJson()), flush: true);
  }
}

/// Instance unique, initialisée dans main().
late PrefsController appPrefs;
