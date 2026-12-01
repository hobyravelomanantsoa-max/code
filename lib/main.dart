import 'package:flutter/material.dart';

import 'ui/accounts/accounts_screen.dart';
import 'ui/theme/app_theme.dart';

void main() => runApp(const MfaVaultApp());

class MfaVaultApp extends StatelessWidget {
  const MfaVaultApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Coffre MFA',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const AccountsScreen(),
    );
  }
}
