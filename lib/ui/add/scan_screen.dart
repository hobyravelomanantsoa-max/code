import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';

/// Scan caméra. Lit plusieurs QR codes à la suite (l'export Google
/// d'un grand nombre de comptes est découpé en plusieurs QR codes).
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  final Set<String> _found = {};
  bool _warned = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    var added = false;
    for (final b in capture.barcodes) {
      final v = b.rawValue;
      if (v == null) continue;
      final lower = v.toLowerCase();
      if (lower.startsWith('otpauth')) {
        if (_found.add(v)) added = true;
      } else if (!_warned) {
        // QR code lu mais inutilisable : on renvoie le texte pour afficher la raison.
        _warned = true;
        Navigator.pop(context, [v]);
        return;
      }
    }
    if (added) {
      HapticFeedback.mediumImpact();
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = _found.length;
    return Scaffold(
      appBar: AppBar(title: const Text('Scanner un QR code')),
      body: Stack(
        children: [
          MobileScanner(controller: _controller, onDetect: _onDetect),
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.a2, width: 3),
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.bg.withValues(alpha: 0.92),
                border: Border.all(color: AppColors.line),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    n == 0
                        ? "Visez le QR code d'activation ou d'export Google"
                        : '$n QR code${n > 1 ? 's' : ''} lu${n > 1 ? 's' : ''}. Scannez les suivants ou terminez.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  GradientButton(
                    label: 'Terminer',
                    icon: Icons.check,
                    onPressed: n == 0 ? null : () => Navigator.pop(context, _found.toList()),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
