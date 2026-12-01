import 'package:flutter_test/flutter_test.dart';
import 'package:mfa_vault/core/config/settings.dart';

void main() {
  test('Valeurs par défaut', () {
    final s = AppSettings();
    expect(s['theme'], 'dark');
    expect(s['accent'], 'violet');
    expect(s['autoLock'], '60');
  });

  test('Profil exporté puis réimporté', () {
    final s = AppSettings().copyWith('accent', 'vert').copyWith('codeSize', 'big');
    final back = AppSettings.fromProfileJson(s.toProfileJson());
    expect(back['accent'], 'vert');
    expect(back['codeSize'], 'big');
  });

  test('Valeur invalide refusée ou ignorée', () {
    expect(() => AppSettings().copyWith('theme', 'rouge'), throwsArgumentError);
    final p = AppSettings.fromProfileJson({
      'parametres': {'theme': 'rouge', 'accent': 'bleu', 'inconnu': 'x'}
    });
    expect(p['theme'], 'dark');
    expect(p['accent'], 'bleu');
  });
}
