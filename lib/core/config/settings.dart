/// Paramètres déclaratifs : chaque réglage est décrit une seule fois ici.
/// L'écran Paramètres se construira automatiquement à partir de cette liste.
class SettingDef {
  const SettingDef(this.key, this.category, this.label, this.options, this.defaultValue);
  final String key;
  final String category;
  final String label;
  final Map<String, String> options; // valeur -> libellé affiché
  final String defaultValue;
}

const _yesNo = {'oui': 'Oui', 'non': 'Non'};

const List<SettingDef> settingDefs = [
  SettingDef('unlock', 'Sécurité', 'Méthodes de déverrouillage', {'all': 'Toutes', 'pwd_bio': 'Mot de passe + empreinte', 'pwd': 'Mot de passe'}, 'pwd_bio'),
  SettingDef('autoLock', 'Sécurité', 'Verrouillage automatique', {'0': 'Immédiat', '30': '30 secondes', '60': '1 minute', '300': '5 minutes', 'never': 'Jamais'}, '60'),
  SettingDef('kdfCost', 'Sécurité', 'Coût Argon2id', {'standard': 'Standard', 'strong': 'Renforcé'}, 'standard'),
  SettingDef('wipeAfter', 'Sécurité', 'Effacement après échecs', {'off': 'Désactivé', '5': '5 tentatives', '10': '10 tentatives'}, 'off'),
  SettingDef('blockScreenshots', 'Sécurité', "Bloquer les captures d'écran", _yesNo, 'oui'),
  SettingDef('mask', 'Affichage', 'Codes masqués', {'tap': 'Au toucher', 'never': 'Toujours visibles'}, 'tap'),
  SettingDef('showNext', 'Affichage', 'Afficher le code suivant', _yesNo, 'non'),
  SettingDef('language', 'Affichage', 'Langue', {'fr': 'Français', 'en': 'English'}, 'fr'),
  SettingDef('sort', 'Affichage', 'Tri des comptes', {'manual': 'Manuel', 'alpha': 'Alphabétique', 'used': 'Plus utilisés'}, 'manual'),
  SettingDef('theme', 'Apparence', 'Thème', {'dark': 'Sombre', 'light': 'Clair', 'system': 'Système'}, 'dark'),
  SettingDef('accent', 'Apparence', "Couleur d'accent", {'violet': 'Violet', 'bleu': 'Bleu', 'vert': 'Vert', 'orange': 'Orange', 'rose': 'Rose', 'custom': 'Couleur libre'}, 'violet'),
  SettingDef('background', 'Apparence', 'Fond', {'nuit': 'Nuit violette', 'ardoise': 'Ardoise', 'oled': 'Noir OLED'}, 'nuit'),
  SettingDef('codeSize', 'Apparence', 'Taille des codes', {'normal': 'Normale', 'big': 'Grande'}, 'normal'),
  SettingDef('autoBackup', 'Sauvegarde', 'Sauvegarde automatique', {'change': 'À chaque modification', 'daily': 'Quotidienne', 'off': 'Désactivée'}, 'change'),
  SettingDef('keepVersions', 'Sauvegarde', 'Versions gardées', {'5': '5', '10': '10', '30': '30'}, '10'),
  SettingDef('backupPassword', 'Sauvegarde', 'Mot de passe de sauvegarde', {'same': 'Identique au coffre', 'separate': 'Distinct'}, 'same'),
  SettingDef('restoreReminder', 'Sauvegarde', 'Rappel de test de restauration', {'never': 'Jamais', 'month': 'Mensuel', 'quarter': 'Trimestriel'}, 'quarter'),
  SettingDef('allowPlainExport', 'Export', "Autoriser l'export en clair", _yesNo, 'non'),
];

class AppSettings {
  AppSettings([Map<String, String>? values])
      : _values = {
          for (final d in settingDefs) d.key: d.defaultValue,
          ...?values,
        };

  final Map<String, String> _values;

  String operator [](String key) => _values[key]!;

  static bool isValid(String key, String value) =>
      settingDefs.any((d) => d.key == key && d.options.containsKey(value));

  AppSettings copyWith(String key, String value) {
    if (!isValid(key, value)) {
      throw ArgumentError('Valeur $value invalide pour $key');
    }
    return AppSettings({..._values, key: value});
  }

  Map<String, dynamic> toProfileJson() =>
      {'profil': 'coffre-mfa', 'v': 1, 'parametres': Map.of(_values)};

  /// Les valeurs inconnues ou invalides d'un profil sont ignorées.
  factory AppSettings.fromProfileJson(Map<String, dynamic> json) {
    final raw = json['parametres'];
    final valid = <String, String>{};
    if (raw is Map) {
      raw.forEach((k, v) {
        if (k is String && v is String && isValid(k, v)) valid[k] = v;
      });
    }
    return AppSettings(valid);
  }
}
