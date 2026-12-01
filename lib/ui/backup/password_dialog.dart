import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Demande un mot de passe (avec confirmation si [confirm]). Renvoie null si annulé.
Future<String?> askPassword(BuildContext context, {required String title, String? message, bool confirm = false}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _PasswordDialog(title: title, message: message, confirm: confirm),
  );
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.title, this.message, required this.confirm});
  final String title;
  final String? message;
  final bool confirm;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  void _ok() {
    if (widget.confirm) {
      if (_a.text.length < 8) return setState(() => _error = 'Au moins 8 caractères');
      if (_a.text != _b.text) return setState(() => _error = 'Les deux mots de passe sont différents');
    } else if (_a.text.isEmpty) {
      return;
    }
    Navigator.pop(context, _a.text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.message != null) ...[
              Text(widget.message!, style: TextStyle(color: AppColors.muted, fontSize: 14)),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _a,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Mot de passe'),
              onSubmitted: (_) => widget.confirm ? null : _ok(),
            ),
            if (widget.confirm) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _b,
                obscureText: true,
                decoration: const InputDecoration(hintText: 'Confirmer'),
                onSubmitted: (_) => _ok(),
              ),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: TextStyle(color: AppColors.warn, fontSize: 13)),
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
          TextButton(onPressed: _ok, child: const Text('Valider')),
        ],
      );
}

/// Confirmation simple. Renvoie true si l'utilisateur accepte.
Future<bool> confirmAction(BuildContext context,
    {required String title, required String message, required String action, bool danger = false}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: danger ? TextButton.styleFrom(foregroundColor: AppColors.warn) : null,
          child: Text(action),
        ),
      ],
    ),
  );
  return ok == true;
}
