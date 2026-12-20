import 'package:flutter/material.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../state/app_controller.dart';

class ProxyVerificationScreen extends StatefulWidget {
  final AppController controller;
  const ProxyVerificationScreen({super.key, required this.controller});

  @override
  State<ProxyVerificationScreen> createState() =>
      _ProxyVerificationScreenState();
}

class _ProxyVerificationScreenState extends State<ProxyVerificationScreen> {
  final _noteCtrl = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _noteCtrl.text = widget.controller.currentUser?.proxyApplicationNote ?? '';
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('proxy_verify_title'))),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: ZadColors.accentLight,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.volunteer_activism_rounded,
                      color: ZadColors.accent, size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      s.t('proxy_verify_desc'),
                      style: const TextStyle(height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _noteCtrl,
              maxLines: 5,
              decoration: InputDecoration(
                hintText: s.t('proxy_note_hint'),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _sending
                  ? null
                  : () async {
                      if (_noteCtrl.text.trim().isEmpty) return;
                      setState(() => _sending = true);
                      await widget.controller
                          .submitProxyVerification(_noteCtrl.text);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(s.t('proxy_pending_badge')),
                          backgroundColor: ZadColors.success,
                        ),
                      );
                      Navigator.pop(context);
                    },
              child: Text(s.t('submit_request')),
            ),
          ],
        ),
      ),
    );
  }
}
