import 'package:flutter/material.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/zad_models.dart';
import '../../state/app_controller.dart';
import '../../widgets/zad_common_widgets.dart';
import '../beneficiary/proxy_verification_screen.dart';
import 'campaigns_hub_screen.dart';
import 'privacy_policy_screen.dart';

class ProfileScreen extends StatefulWidget {
  final AppController controller;
  const ProfileScreen({super.key, required this.controller});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late TextEditingController _nameCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _districtCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.controller.currentUser?.name);
    _phoneCtrl =
        TextEditingController(text: widget.controller.currentUser?.phone);
    _districtCtrl =
        TextEditingController(text: widget.controller.currentUser?.district);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _districtCtrl.dispose();
    super.dispose();
  }

  Future<void> _showReportDialog(BuildContext context, AppStrings s) async {
    final reasonCtrl = TextEditingController();
    final detailsCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('report_issue')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: reasonCtrl,
              decoration: InputDecoration(labelText: s.t('report_issue')),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: detailsCtrl,
              maxLines: 3,
              decoration: InputDecoration(labelText: s.t('listing_desc')),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.t('skip')),
          ),
          ElevatedButton(
            onPressed: () async {
              if (reasonCtrl.text.trim().isEmpty) return;
              await widget.controller.submitReport(
                reason: reasonCtrl.text.trim(),
                details: detailsCtrl.text.trim(),
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(s.t('submit_request')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final user = widget.controller.currentUser;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: Text(s.t('nav_profile'))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  s.t('guest_must_register'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: widget.controller.exitGuestMode,
                  child: Text('${s.t('login')} / ${s.t('register')}'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(s.t('nav_profile'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: ZadColors.primaryDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${user.phone.isNotEmpty ? user.phone : user.email}${user.district.isNotEmpty ? ' • ${user.district}' : ''}',
                    style: const TextStyle(
                      color: ZadColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Chip(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: ZadColors.primaryLight,
                        label: Text(
                          _roleText(s, user.role),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: ZadColors.primaryDark,
                          ),
                        ),
                      ),
                      if (user.isVerified)
                        Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: ZadColors.primary,
                          label: Text(
                            s.t('verified_account'),
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      if (user.proxyApplicationPending)
                        Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: ZadColors.accentLight,
                          label: Text(
                            s.t('proxy_pending_badge'),
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            color: ZadColors.primaryLight,
            child: ListTile(
              leading: const Icon(Icons.volunteer_activism_rounded,
                  color: ZadColors.primary),
              title: Text(
                s.t('campaigns_hub_title'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                s.t('donate_iban_sub'),
                style: const TextStyle(fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        CampaignsHubScreen(controller: widget.controller),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          if (user.role == UserRole.proxy && !user.isVerified)
            Card(
              color: ZadColors.accentLight,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: ZadColors.accent),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.warning_amber_rounded,
                            color: ZadColors.accent, size: 26),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            s.t('proxy_incomplete_title'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: ZadColors.primaryDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      s.t('proxy_incomplete_body'),
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: ZadColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1D9E53),
                      ),
                      onPressed: () =>
                          openAdminWhatsApp(context, widget.controller),
                      icon: const Icon(Icons.chat_rounded, size: 18),
                      label: Text(s.t('verify_proxy_whatsapp_btn')),
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ProxyVerificationScreen(
                                controller: widget.controller),
                          ),
                        );
                      },
                      icon: const Icon(Icons.edit_note_rounded, size: 18),
                      label: Text(
                        user.proxyApplicationPending
                            ? s.t('proxy_pending_badge')
                            : s.t('proxy_verify_title'),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (user.role == UserRole.beneficiary)
            Card(
              color: ZadColors.accentLight,
              child: ListTile(
                leading: const Icon(Icons.volunteer_activism_rounded,
                    color: ZadColors.accent),
                title: Text(
                  s.t('proxy_verify_title'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  user.proxyApplicationPending
                      ? s.t('proxy_pending_badge')
                      : s.t('role_proxy_desc'),
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          ProxyVerificationScreen(controller: widget.controller),
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _nameCtrl,
                    decoration: InputDecoration(labelText: s.t('full_name')),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: s.t('phone'),
                      prefixIcon: const Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _districtCtrl,
                    decoration: InputDecoration(labelText: s.t('district')),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: () async {
                      final newPhone = _phoneCtrl.text.trim();
                      final phoneChanged =
                          newPhone.isNotEmpty && newPhone != user.phone;
                      try {
                        await widget.controller.updateProfile(
                          name: _nameCtrl.text.trim(),
                          district: _districtCtrl.text.trim(),
                        );
                        if (phoneChanged) {
                          await widget.controller.updatePhoneNumber(newPhone);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(s.t('phone_changed_reverify')),
                              backgroundColor: ZadColors.accent,
                            ),
                          );
                          return;
                        }
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(s.t('save_changes'))),
                        );
                      } catch (e) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(e.toString().contains('PHONE_ALREADY_EXISTS')
                                ? s.t('err_phone_exists')
                                : e.toString()),
                            backgroundColor: ZadColors.danger,
                          ),
                        );
                      }
                    },
                    child: Text(s.t('save_changes')),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.share_rounded,
                      color: ZadColors.primary),
                  title: Text(
                    s.t('share_app_title'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    s.t('share_app_sub'),
                    style: const TextStyle(
                      fontSize: 12,
                      color: ZadColors.textSecondary,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded,
                      color: ZadColors.primary),
                  onTap: () => openShareAppSheet(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.chat_rounded,
                      color: Color(0xFF1D9E53)),
                  title: Text(
                    s.t('contact_whatsapp'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '+${widget.controller.ibanConfig.adminWhatsapp.replaceAll(RegExp(r'[^0-9]'), '')}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: ZadColors.textSecondary,
                    ),
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded,
                      size: 18, color: Color(0xFF1D9E53)),
                  onTap: () => openAdminWhatsApp(context, widget.controller),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined,
                      color: ZadColors.primary),
                  title: Text(s.t('privacy_policy')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const PrivacyPolicyScreen()),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.flag_outlined,
                      color: ZadColors.accent),
                  title: Text(s.t('report_issue')),
                  onTap: () => _showReportDialog(context, s),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.logout_rounded,
                      color: ZadColors.textSecondary),
                  title: Text(s.t('logout')),
                  onTap: () => confirmAndLogout(context, widget.controller),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.delete_forever_outlined,
                      color: ZadColors.danger),
                  title: Text(
                    s.t('delete_account'),
                    style: const TextStyle(
                      color: ZadColors.danger,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text(s.t('delete_account')),
                        content: Text(s.t('delete_account_confirm')),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: Text(s.t('cancel_btn')),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: ZadColors.danger,
                            ),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: Text(s.t('delete_account')),
                          ),
                        ],
                      ),
                    );
                    if (ok == true) {
                      await widget.controller.deleteMyAccount();
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _roleText(AppStrings s, UserRole role) {
    return switch (role) {
      UserRole.beneficiary => s.t('role_beneficiary'),
      UserRole.proxy => s.t('role_proxy'),
      UserRole.donor => s.t('role_donor'),
      UserRole.admin => s.t('role_admin'),
    };
  }
}
