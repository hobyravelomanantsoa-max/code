import 'package:flutter/material.dart';

import 'ui/lock/lock_screen.dart';
import 'ui/theme/app_theme.dart';
import 'vault/vault_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await VaultStore.appDefault();
  runApp(MfaVaultApp(store: store));
}

class MfaVaultApp extends StatelessWidget {
  const MfaVaultApp({super.key, required this.store});
  final VaultStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Coffre MFA',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: LockScreen(store: store),
    );
  }
}
