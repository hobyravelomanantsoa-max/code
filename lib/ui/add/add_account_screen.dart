import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/otp/base32.dart';
import '../../core/otp/otp.dart';
import '../../importers/import_service.dart';
import '../../vault/account.dart';
import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';
import 'scan_screen.dart';

/// Ajout de comptes : caméra, image, lien collé ou saisie manuelle.
/// Renvoie la liste des nouveaux comptes (sans doublons).
class AddAccountScreen extends StatefulWidget {
  const AddAccountScreen({super.key, required this.existing, required this.groups, this.onAdded});
  final List<Account> existing;
  final List<String> groups;

  /// Mode onglet : appelé avec les nouveaux comptes au lieu de fermer l'écran.
  final ValueChanged<List<Account>>? onAdded;

  @override
  State<AddAccountScreen> createState() => _AddAccountScreenState();
}

class _AddAccountScreenState extends State<AddAccountScreen> {
  late String _group = widget.groups.isNotEmpty ? widget.groups.first : '';
  final _link = TextEditingController();
  final _issuer = TextEditingController();
  final _label = TextEditingController();
  final _secret = TextEditingController();
  int _digits = 6;
  int _period = 30;
  OtpAlgorithm _algo = OtpAlgorithm.sha1;
  String? _msg;
  bool _busy = false;

  @override
  void dispose() {
    _link.dispose();
    _issuer.dispose();
    _label.dispose();
    _secret.dispose();
    super.dispose();
  }

  void _finish(List<Account> incoming) {
    final fresh = ImportService.withoutDuplicates(widget.existing, incoming);
    if (fresh.isEmpty) {
      setState(() => _msg = 'Ces comptes sont déjà dans le coffre');
      return;
    }
    final onAdded = widget.onAdded;
    if (onAdded != null) {
      setState(() {
        _msg = null;
        _link.clear();
        _issuer.clear();
        _label.clear();
        _secret.clear();
      });
      onAdded(fresh);
    } else {
      Navigator.pop(context, fresh);
    }
  }

  void _fromTexts(List<String> texts) {
    try {
      final all = <Account>[];
      for (final t in texts) {
        all.addAll(ImportService.parse(t, group: _group));
      }
      _finish(all);
    } on FormatException catch (e) {
      setState(() => _msg = e.message);
    }
  }

  Future<void> _scan() async {
    final res = await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(builder: (_) => const ScanScreen()),
    );
    if (res != null && res.isNotEmpty) _fromTexts(res);
  }

  Future<void> _fromImage() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null) return;
    setState(() => _busy = true);
    final controller = MobileScannerController(autoStart: false);
    try {
      final capture = await controller.analyzeImage(file.path);
      final values = <String>[
        for (final b in capture?.barcodes ?? const <Barcode>[])
          if (b.rawValue != null) b.rawValue!,
      ];
      if (values.isEmpty) {
        setState(() => _msg = "Aucun QR code trouvé dans l'image");
      } else {
        _fromTexts(values);
      }
    } catch (_) {
      setState(() => _msg = "Impossible de lire cette image");
    } finally {
      controller.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) setState(() => _link.text = data!.text!.trim());
  }

  void _manual() {
    final secret = _secret.text.toUpperCase().replaceAll(RegExp(r'\s'), '');
    if (_issuer.text.trim().isEmpty) {
      return setState(() => _msg = "Indiquez l'émetteur");
    }
    if (secret.length < 16 || !Base32.isValid(secret)) {
      return setState(() => _msg = 'Clé secrète invalide (Base32, 16 caractères minimum)');
    }
    _finish([
      Account(
        id: ImportService.newId(),
        issuer: _issuer.text.trim(),
        label: _label.text.trim(),
        secret: secret,
        group: _group,
        digits: _digits,
        period: _period,
        algorithm: _algo,
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          _Box(
            child: Row(
              children: [
                const Text('Groupe'),
                const Spacer(),
                _Choice<String>(
                  value: _group,
                  items: {for (final g in widget.groups) g: g, '': 'Sans groupe'},
                  onChanged: (v) => setState(() => _group = v),
                ),
              ],
            ),
          ),
          if (_msg != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_msg!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.warn)),
            ),
          _Section(
            title: 'Scanner avec la caméra',
            subtitle: "QR code d'activation d'un site, ou export de Google Authenticator (⋮ → Transférer des comptes → Exporter).",
            child: GradientButton(label: 'Ouvrir la caméra', icon: Icons.qr_code_scanner, onPressed: _scan),
          ),
          _Section(
            title: 'Depuis une image',
            subtitle: "Capture d'écran d'un QR code enregistrée sur le téléphone.",
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _fromImage,
              icon: const Icon(Icons.image_outlined),
              label: Text(_busy ? 'Lecture…' : 'Choisir une image'),
            ),
          ),
          _Section(
            title: 'Coller un lien',
            subtitle: 'Lien otpauth:// ou otpauth-migration://',
            child: Column(
              children: [
                TextField(
                  controller: _link,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: 'otpauth://totp/Site:moi@exemple.com?secret=…',
                    suffixIcon: IconButton(icon: const Icon(Icons.content_paste), tooltip: 'Coller', onPressed: _paste),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => _link.text.trim().isEmpty ? null : _fromTexts([_link.text]),
                    child: const Text('Importer'),
                  ),
                ),
              ],
            ),
          ),
          _Section(
            title: 'Saisie manuelle',
            subtitle: 'Pour un site qui affiche la clé secrète en texte.',
            child: Column(
              children: [
                TextField(controller: _issuer, decoration: const InputDecoration(hintText: 'Émetteur (ex. Oracle Cloud)')),
                const SizedBox(height: 10),
                TextField(controller: _label, decoration: const InputDecoration(hintText: 'Compte (ex. moi@exemple.com)')),
                const SizedBox(height: 10),
                TextField(
                  controller: _secret,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(hintText: 'Clé secrète (Base32)'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _Choice<int>(value: _digits, items: const {6: '6 chiffres', 8: '8 chiffres'}, onChanged: (v) => setState(() => _digits = v)),
                    const SizedBox(width: 8),
                    _Choice<int>(value: _period, items: const {30: '30 s', 60: '60 s'}, onChanged: (v) => setState(() => _period = v)),
                    const SizedBox(width: 8),
                    _Choice<OtpAlgorithm>(
                      value: _algo,
                      items: const {OtpAlgorithm.sha1: 'SHA1', OtpAlgorithm.sha256: 'SHA256', OtpAlgorithm.sha512: 'SHA512'},
                      onChanged: (v) => setState(() => _algo = v),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                GradientButton(label: 'Ajouter le compte', onPressed: _manual),
              ],
            ),
          ),
        ],
      );
    if (widget.onAdded != null) return body;
    return Scaffold(appBar: AppBar(title: const Text('Ajouter un compte')), body: body);
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface2,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(18),
        ),
        child: child,
      );
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.subtitle, required this.child});
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) => _Box(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(subtitle, style: TextStyle(color: AppColors.muted, fontSize: 13)),
            const SizedBox(height: 12),
            child,
          ],
        ),
      );
}

/// Liste déroulante compacte.
class _Choice<T> extends StatelessWidget {
  const _Choice({required this.value, required this.items, required this.onChanged});
  final T value;
  final Map<T, String> items;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButton<T>(
        value: value,
        underline: const SizedBox.shrink(),
        borderRadius: BorderRadius.circular(12),
        items: [for (final e in items.entries) DropdownMenuItem<T>(value: e.key, child: Text(e.value))],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      );
}
