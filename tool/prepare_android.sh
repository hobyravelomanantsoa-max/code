#!/usr/bin/env bash
# Génère et personnalise la partie Android (lancé par la compilation GitHub).
set -e

if [ ! -d android ]; then
  flutter create --platforms=android --org com.coffremfa --project-name mfa_vault .
  rm -f test/widget_test.dart
fi

# Android 7.0 minimum (scanner, empreinte, stockage sécurisé)
[ -f android/app/build.gradle.kts ] && sed -i -E 's/minSdk *= *flutter\.minSdkVersion/minSdk = 24/' android/app/build.gradle.kts
[ -f android/app/build.gradle ] && sed -i -E 's/minSdkVersion +flutter\.minSdkVersion/minSdkVersion 24/' android/app/build.gradle

# Nom affiché et permission biométrique
MAN=android/app/src/main/AndroidManifest.xml
sed -i 's/android:label="mfa_vault"/android:label="Coffre MFA"/' "$MAN"
grep -q USE_BIOMETRIC "$MAN" || sed -i 's#<application#<uses-permission android:name="android.permission.USE_BIOMETRIC"/>\n    <application#' "$MAN"

# Activité principale : FragmentActivity (exigée par l'empreinte)
# et blocage des captures d'écran (FLAG_SECURE) piloté depuis Dart.
MA=$(find android/app/src/main -name MainActivity.kt | head -n 1)
PKG=$(sed -n 's/^package //p' "$MA")
cat > "$MA" <<KT
package $PKG

import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "coffre_mfa/secure")
            .setMethodCallHandler { call, result ->
                if (call.method == "setSecure") {
                    val on = call.argument<Boolean>("on") ?: true
                    if (on) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }
}
KT
echo "Partie Android prête ($PKG)."
