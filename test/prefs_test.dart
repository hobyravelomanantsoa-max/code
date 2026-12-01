import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mfa_vault/core/config/prefs.dart';
import 'package:mfa_vault/ui/theme/app_theme.dart';

void main() {
  test('Préférences : aller-retour JSON', () {
    final p = Prefs()
      ..settings = Prefs().settings.copyWith('accent', 'custom')
      ..customAccent = '#1d4ed8'
      ..failedAttempts = 2
      ..bioEnabled = true;
    p.groupColors['Perso'] = 'rose';
    final back = Prefs.fromJson(p.toJson());
    expect(back.settings['accent'], 'custom');
    expect(back.customAccent, '#1d4ed8');
    expect(back.groupColors['Perso'], 'rose');
    expect(back.failedAttempts, 2);
    expect(back.bioEnabled, isTrue);
  });

  test('Préférences invalides ignorées', () {
    final back = Prefs.fromJson({
      'customAccent': 'rouge',
      'groupColors': {'Cloud': 'turquoise'},
      'failedAttempts': 'x',
    });
    expect(back.customAccent, defaultCustomAccent);
    expect(back.groupColors.containsKey('Cloud'), isFalse);
    expect(back.failedAttempts, 0);
  });

  test('Contraste des couleurs libres', () {
    expect(AppColors.contrast(Colors.white, Colors.black), closeTo(21, 0.01));
    expect(AppColors.contrast(Colors.white, AppColors.parseHex('#ffd700')), lessThan(4.5));
    expect(AppColors.contrast(Colors.white, AppColors.parseHex('#7c3aed')), greaterThan(4.5));
  });
}
