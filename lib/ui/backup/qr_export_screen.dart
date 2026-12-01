import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../importers/exporters.dart';
import '../../vault/account.dart';
import '../theme/app_theme.dart';

/// Affiche un QR code par compte, à scanner dans une autre application.
class QrExportScreen extends StatefulWidget {
  const QrExportScreen({super.key, required this.accounts});
  final List<Account> accounts;

  @override
  State<QrExportScreen> createState() => _QrExportScreenState();
}

class _QrExportScreenState extends State<QrExportScreen> {
  final _pages = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.accounts.length;
    return Scaffold(
      appBar: AppBar(title: Text('QR codes (${_index + 1} / $n)')),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pages,
              itemCount: n,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) {
                final a = widget.accounts[i];
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(a.issuer, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                      Text(a.label, style: TextStyle(color: AppColors.muted)),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                        child: QrImageView(data: Exporters.otpauthUri(a), size: 260, backgroundColor: Colors.white),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _index == 0
                        ? null
                        : () => _pages.previousPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
                    child: const Text('Précédent'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _index >= n - 1
                        ? null
                        : () => _pages.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
                    child: const Text('Suivant'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
