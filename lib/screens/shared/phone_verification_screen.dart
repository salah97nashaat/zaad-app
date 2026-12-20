import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../state/app_controller.dart';
import '../../widgets/zad_common_widgets.dart';

class PhoneVerificationScreen extends StatefulWidget {
  final AppController controller;
  const PhoneVerificationScreen({super.key, required this.controller});

  @override
  State<PhoneVerificationScreen> createState() =>
      _PhoneVerificationScreenState();
}

class _PhoneVerificationScreenState extends State<PhoneVerificationScreen> {
  bool _checking = false;

  Future<void> _openWhatsAppVerify() async {
    final user = widget.controller.currentUser;
    if (user == null) return;
    final adminWa = widget.controller.ibanConfig.adminWhatsapp
        .replaceAll(RegExp(r'[^0-9]'), '');
    final msg =
        'تأكيد رقمي في تطبيق زاد\nالاسم: ${user.name}\nالرقم: ${user.phone}\nالكود: ${user.phoneVerificationCode}';
    final uri = Uri.parse(
      'https://wa.me/$adminWa?text=${Uri.encodeComponent(msg)}',
    );
    await Clipboard.setData(ClipboardData(text: msg));
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('WhatsApp: $adminWa — ${user.phoneVerificationCode}')),
      );
    }
  }

  Future<void> _checkStatus() async {
    final s = AppStrings.of(context);
    setState(() => _checking = true);
    final verified = await widget.controller.reloadCurrentUser();
    if (!mounted) return;
    setState(() => _checking = false);
    if (!verified) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.t('still_waiting_verify')),
          backgroundColor: ZadColors.accent,
        ),
      );
    }
  }

  Future<void> _editPhoneDialog() async {
    final s = AppStrings.of(context);
    final ctrl =
        TextEditingController(text: widget.controller.currentUser?.phone ?? '');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('change_phone_btn')),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            labelText: s.t('phone'),
            prefixIcon: const Icon(Icons.phone_outlined),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.t('cancel_btn')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(110, 42)),
            onPressed: () async {
              final next = ctrl.text.trim();
              if (next.length < 8) return;
              try {
                await widget.controller.updatePhoneNumber(next);
                if (ctx.mounted) Navigator.pop(ctx);
              } catch (e) {
                if (!ctx.mounted) return;
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(
                    content: Text(friendlyError(e, s)),
                    backgroundColor: ZadColors.danger,
                  ),
                );
              }
            },
            child: Text(s.t('save_changes')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final user = widget.controller.currentUser;
    if (user == null) return const SizedBox.shrink();

    return Column(
      children: [
        DemoRoleSwitcherBar(controller: widget.controller),
        Expanded(
          child: Scaffold(
            appBar: AppBar(
              title: Text(s.t('verify_phone_title')),
              actions: [
                IconButton(
                  onPressed: () => confirmAndLogout(context, widget.controller),
                  icon: const Icon(Icons.logout_rounded),
                ),
              ],
            ),
            body: SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: ZadColors.primaryLight,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.verified_user_outlined,
                            color: ZadColors.primary, size: 54),
                        const SizedBox(height: 12),
                        Text(
                          user.phone,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: ZadColors.primaryDark,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          s.t('verify_phone_desc'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: ZadColors.textPrimary,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        children: [
                          Text(
                            s.t('verification_code_label'),
                            style: const TextStyle(
                              color: ZadColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SelectableText(
                                user.phoneVerificationCode.isEmpty
                                    ? '------'
                                    : user.phoneVerificationCode,
                                style: const TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                  color: ZadColors.primary,
                                  letterSpacing: 4,
                                ),
                              ),
                              IconButton(
                                tooltip: s.t('copy_ref'),
                                icon: const Icon(Icons.copy_rounded,
                                    color: ZadColors.primary),
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(
                                      text: user.phoneVerificationCode));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(s.t('ref_copied'))),
                                  );
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1D9E53),
                    ),
                    onPressed: _openWhatsAppVerify,
                    icon: const Icon(Icons.chat_rounded),
                    label: Text(s.t('verify_via_whatsapp')),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _checking ? null : _checkStatus,
                    icon: _checking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded),
                    label: Text(s.t('check_verification_status')),
                  ),
                  const SizedBox(height: 10),
                  TextButton.icon(
                    onPressed: _editPhoneDialog,
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(s.t('change_phone_btn')),
                  ),
                  TextButton.icon(
                    onPressed: widget.controller.enterGuestMode,
                    icon: const Icon(Icons.explore_outlined),
                    label: Text(s.t('browse_as_guest')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
