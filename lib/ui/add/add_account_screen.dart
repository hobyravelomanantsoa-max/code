import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/config/prefs.dart';
import '../../core/otp/base32.dart';
import '../../core/otp/otp.dart';
import '../../importers/import_service.dart';
import '../../vault/account.dart';
import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';
import '../widgets/proto.dart';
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
  // Valeurs par défaut : Paramètres → Nouveaux comptes.
  int _digits = int.tryParse(appPrefs.settings['newDigits']) ?? 6;
  int _period = int.tryParse(appPrefs.settings['newPeriod']) ?? 30;
  OtpAlgorithm _algo = OtpAlgorithm.values.asNameMap()[appPrefs.settings['newAlgo']] ?? OtpAlgorithm.sha1;
  String? _linkMsg;
  String? _manualMsg;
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
        _linkMsg = null;
        _manualMsg = null;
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

  void _fromTexts(List<String> texts, {bool fromLink = false}) {
    try {
      final all = <Account>[];
      for (final t in texts) {
        all.addAll(ImportService.parse(t, group: _group));
      }
      _finish(all);
    } on FormatException catch (e) {
      setState(() => fromLink ? _linkMsg = e.message : _msg = e.message);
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
      return setState(() => _manualMsg = "Indiquez l'émetteur");
    }
    if (secret.length < 16 || !Base32.isValid(secret)) {
      return setState(() => _manualMsg = 'Clé secrète invalide (Base32, 16 caractères minimum)');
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

  Widget _msgText(String? m) => m == null
      ? const SizedBox.shrink()
      : Text(m, textAlign: TextAlign.center, style: TextStyle(color: AppColors.warn, fontSize: 14));

  Map<String, String> get _groupItems => {for (final g in widget.groups) g: g, '': 'Sans groupe'};

  @override
  Widget build(BuildContext context) {
    final body = ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        ProtoCard(
          title: 'Scanner un QR code',
          text: "QR d'activation d'un site, ou export de Google Authenticator (⋮ → Transférer des comptes → Exporter).",
          children: [
            GradientButton(label: 'Ouvrir la caméra', icon: Icons.qr_code_scanner, onPressed: _scan),
            GhostButton(
              label: _busy ? 'Lecture…' : 'Choisir une image (capture d\'écran)',
              icon: Icons.image_outlined,
              onPressed: _busy ? null : _fromImage,
            ),
            if (_msg != null) _msgText(_msg),
          ],
        ),
        ProtoCard(
          title: 'Coller un lien',
          text: 'Lien otpauth:// ou export Google otpauth-migration://.',
          children: [
            TextField(
              controller: _link,
              minLines: 3,
              maxLines: 5,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'otpauth://totp/Site:moi@exemple.com?secret=...',
                suffixIcon: IconButton(icon: const Icon(Icons.content_paste), tooltip: 'Coller', onPressed: _paste),
              ),
            ),
            ProtoField(
              label: 'Groupe',
              child: ProtoSelect<String>(value: _group, items: _groupItems, onChanged: (v) => setState(() => _group = v)),
            ),
            GradientButton(
              label: 'Importer',
              onPressed: () {
                if (_link.text.trim().isNotEmpty) _fromTexts([_link.text], fromLink: true);
              },
            ),
            if (_linkMsg != null) _msgText(_linkMsg),
          ],
        ),
        ProtoCard(
          title: 'Saisie manuelle',
          children: [
            ProtoField(label: 'Émetteur', child: TextField(controller: _issuer, decoration: const InputDecoration(hintText: 'ex. Oracle Cloud'))),
            ProtoField(label: 'Compte', child: TextField(controller: _label, decoration: const InputDecoration(hintText: 'ex. moi@exemple.com'))),
            ProtoField(
              label: 'Clé secrète (Base32)',
              child: TextField(controller: _secret, autocorrect: false, enableSuggestions: false),
            ),
            Row(
              children: [
                Expanded(
                  child: ProtoField(
                    label: 'Chiffres',
                    child: ProtoSelect<int>(value: _digits, items: const {6: '6', 8: '8'}, onChanged: (v) => setState(() => _digits = v)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ProtoField(
                    label: 'Période',
                    child: ProtoSelect<int>(value: _period, items: const {30: '30 s', 60: '60 s'}, onChanged: (v) => setState(() => _period = v)),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: ProtoField(
                    label: 'Algorithme',
                    child: ProtoSelect<OtpAlgorithm>(
                      value: _algo,
                      items: const {OtpAlgorithm.sha1: 'SHA1', OtpAlgorithm.sha256: 'SHA256', OtpAlgorithm.sha512: 'SHA512'},
                      onChanged: (v) => setState(() => _algo = v),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ProtoField(
                    label: 'Groupe',
                    child: ProtoSelect<String>(value: _group, items: _groupItems, onChanged: (v) => setState(() => _group = v)),
                  ),
                ),
              ],
            ),
            GradientButton(label: 'Ajouter le compte', onPressed: _manual),
            if (_manualMsg != null) _msgText(_manualMsg),
          ],
        ),
      ],
    );
    if (widget.onAdded != null) return body;
    return Scaffold(appBar: AppBar(title: const Text('Ajouter un compte')), body: body);
  }
}
