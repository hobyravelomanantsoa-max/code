import 'package:flutter/services.dart';

/// Bloque les captures d'écran et l'aperçu dans les applications récentes
/// (FLAG_SECURE côté Android, voir tool/prepare_android.sh).
class SecureWindow {
  static const _channel = MethodChannel('coffre_mfa/secure');

  static Future<void> set(bool on) async {
    try {
      await _channel.invokeMethod('setSecure', {'on': on});
    } on MissingPluginException {
      // Tests ou plateforme sans le code natif : rien à faire.
    } on PlatformException {
      // Ignoré : la fenêtre reste dans son état actuel.
    }
  }
}
