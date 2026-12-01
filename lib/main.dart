import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'core/config/prefs.dart';
import 'core/platform/secure_window.dart';
import 'ui/lock/lock_screen.dart';
import 'ui/theme/app_theme.dart';
import 'vault/vault_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dir = await getApplicationDocumentsDirectory();
  appPrefs = await PrefsController.load(File('${dir.path}/prefs.json'));
  AppColors.apply(appPrefs.prefs);
  await SecureWindow.set(appPrefs.settings['blockScreenshots'] == 'oui');
  final store = VaultStore(File('${dir.path}/coffre.vault'));
  runApp(MfaVaultApp(store: store));
}

class MfaVaultApp extends StatefulWidget {
  const MfaVaultApp({super.key, required this.store});
  final VaultStore store;

  @override
  State<MfaVaultApp> createState() => _MfaVaultAppState();
}

class _MfaVaultAppState extends State<MfaVaultApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    appPrefs.addListener(_onPrefs);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    appPrefs.removeListener(_onPrefs);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onPrefs() {
    AppColors.apply(appPrefs.prefs);
    SecureWindow.set(appPrefs.settings['blockScreenshots'] == 'oui');
    setState(() {});
  }

  // Thème « Système » : suit le passage clair / sombre du téléphone.
  @override
  void didChangePlatformBrightness() => _onPrefs();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Coffre MFA',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: LockScreen(store: widget.store),
    );
  }
}
