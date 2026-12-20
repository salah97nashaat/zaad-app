import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/zad_models.dart';
import '../../state/app_controller.dart';
import '../../widgets/zad_common_widgets.dart';

class QrScannerScreen extends StatefulWidget {
  final AppController controller;
  const QrScannerScreen({super.key, required this.controller});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final _manualCtrl = TextEditingController();
  bool _cameraOpen = false;
  bool _processing = false;
  VerifiedClaimReceipt? _lastReceipt;

  @override
  void dispose() {
    _manualCtrl.dispose();
    super.dispose();
  }

  Future<void> _verify(String code) async {
    if (_processing || code.trim().isEmpty) return;
    final s = AppStrings.of(context);
    setState(() {
      _processing = true;
      _cameraOpen = false;
    });
    try {
      final receipt = await widget.controller.verifyQrClaim(code);
      if (!mounted) return;
      setState(() => _lastReceipt = receipt);
      _manualCtrl.clear();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyError(e, s)),
          backgroundColor: ZadColors.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(s.t('scan_qr_title'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_cameraOpen)
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 280,
                child: Stack(
                  children: [
                    MobileScanner(
                      onDetect: (capture) {
                        final code = capture.barcodes.firstOrNull?.rawValue;
                        if (code != null && code.isNotEmpty) {
                          _verify(code);
                        }
                      },
                    ),
                    Positioned(
                      top: 10,
                      right: 10,
                      child: IconButton.filled(
                        onPressed: () => setState(() => _cameraOpen = false),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: const BoxDecoration(
                        color: ZadColors.primaryLight,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.qr_code_scanner_rounded,
                        size: 52,
                        color: ZadColors.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () => setState(() => _cameraOpen = true),
                      icon: const Icon(Icons.camera_alt_rounded),
                      label: Text(s.t('scan_qr_title')),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _manualCtrl,
                    decoration: InputDecoration(
                      labelText: s.t('manual_code_hint'),
                      prefixIcon: const Icon(Icons.pin_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _processing
                        ? null
                        : () => _verify(_manualCtrl.text),
                    icon: const Icon(Icons.verified_rounded),
                    label: Text(s.t('verify_deliver')),
                  ),
                ],
              ),
            ),
          ),
          if (_lastReceipt != null) ...[
            const SizedBox(height: 18),
            Card(
              color: ZadColors.primaryLight,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    const Icon(Icons.check_circle_rounded,
                        color: ZadColors.success, size: 52),
                    const SizedBox(height: 8),
                    Text(
                      s.t('delivery_confirmed'),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: ZadColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '#${_lastReceipt!.claimCode} • ${_lastReceipt!.listingTitle} (${formatClaimQty(_lastReceipt!.qtyClaimed, _lastReceipt!.unit, s)})',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      s.t('anonymous_receipt'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: ZadColors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
