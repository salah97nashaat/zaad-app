import 'package:flutter/material.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../state/app_controller.dart';

class SafetyConsentScreen extends StatefulWidget {
  final AppController controller;
  const SafetyConsentScreen({super.key, required this.controller});

  @override
  State<SafetyConsentScreen> createState() => _SafetyConsentScreenState();
}

class _SafetyConsentScreenState extends State<SafetyConsentScreen> {
  bool _agreed = false;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final rules = [
      (Icons.restaurant_menu_rounded, s.t('safety_rule_1')),
      (Icons.block_rounded, s.t('safety_rule_2')),
      (Icons.schedule_rounded, s.t('safety_rule_3')),
      (Icons.verified_user_outlined, s.t('safety_rule_4')),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(s.t('safety_title'))),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: ZadColors.accentLight,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: ZadColors.accent.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.health_and_safety_rounded,
                        color: ZadColors.accent, size: 32),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        s.t('safety_intro'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Expanded(
                child: ListView.separated(
                  itemCount: rules.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final (icon, text) = rules[i];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: ZadColors.primaryLight,
                              child: Icon(icon,
                                  color: ZadColors.primary, size: 20),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                text,
                                style: const TextStyle(height: 1.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              CheckboxListTile(
                value: _agreed,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: ZadColors.primary,
                onChanged: (v) => setState(() => _agreed = v ?? false),
                title: Text(
                  s.t('safety_agree'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed:
                    _agreed ? widget.controller.acceptSafetyConsent : null,
                child: Text(s.t('continue')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
