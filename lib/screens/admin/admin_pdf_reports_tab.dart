import 'package:flutter/material.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../services/pdf_report_service.dart';
import '../../state/app_controller.dart';

class AdminPdfReportsTab extends StatefulWidget {
  final AppController controller;
  const AdminPdfReportsTab({super.key, required this.controller});

  @override
  State<AdminPdfReportsTab> createState() => _AdminPdfReportsTabState();
}

class _AdminPdfReportsTabState extends State<AdminPdfReportsTab> {
  String? _busyKey;

  Future<void> _run(String key, Future<void> Function() task) async {
    setState(() => _busyKey = key);
    try {
      await task();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('PDF Error: $e'),
          backgroundColor: ZadColors.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final c = widget.controller;

    final items = [
      (
        key: 'weekly',
        icon: Icons.calendar_view_week_rounded,
        color: ZadColors.primary,
        title: s.t('weekly_pdf_title'),
        sub: 'ملخص الأثر الكلي + الحجوزات والتسليمات + حملات الخير وتبرعات الآيبان لآخر 7 أيام',
        action: () => PdfReportService.exportWeeklyComprehensiveReport(
              users: c.allUsers,
              restaurants: c.restaurants,
              listings: c.listings,
              claims: c.allClaims,
              campaigns: c.campaigns,
              campaignContributions: c.allCampaignContributions,
              ibanDonations: c.allIbanDonations,
              currency: c.ibanConfig.currency,
            ),
      ),
      (
        key: 'audit',
        icon: Icons.fact_check_outlined,
        color: ZadColors.primaryDark,
        title: 'تقرير السجل التفصيلي لحركة الوجبات (PDF)',
        sub: 'كل حجز بالتفصيل: المطعم، الوجبة، الكمية، اسم المستفيد/الوسيط، الهاتف، وتواريخ الحجز والاستلام',
        action: () => PdfReportService.exportAuditLogPdf(claims: c.allClaims),
      ),
      (
        key: 'beneficiaries',
        icon: Icons.people_outline_rounded,
        color: ZadColors.info,
        title: 'تقرير المستفيدين (PDF)',
        sub: 'قائمة المستفيدين المسجلين، المناطق، الهواتف، الحصة الأسبوعية (7)، وعدد الحجوزات',
        action: () => PdfReportService.exportBeneficiariesPdf(
              users: c.allUsers,
              claims: c.allClaims,
              proxiesOnly: false,
            ),
      ),
      (
        key: 'proxies',
        icon: Icons.volunteer_activism_outlined,
        color: ZadColors.accent,
        title: 'تقرير وسطاء الخير (PDF)',
        sub: 'وسطاء الخير الموثّقون وقيد التوثيق مع السقف الأسبوعي وسجل الحجوزات',
        action: () => PdfReportService.exportBeneficiariesPdf(
              users: c.allUsers,
              claims: c.allClaims,
              proxiesOnly: true,
            ),
      ),
      (
        key: 'philanthropists',
        icon: Icons.account_balance_rounded,
        color: ZadColors.success,
        title: 'تقرير فاعلي الخير وتبرعات الآيبان (PDF)',
        sub: 'جميع المساهمات في حملات الخير وتبرعات الآيبان بالمبالغ والمراجع البنكية والتواريخ',
        action: () => PdfReportService.exportPhilanthropistsPdf(
              campaignContributions: c.allCampaignContributions,
              ibanDonations: c.allIbanDonations,
            ),
      ),
      (
        key: 'restaurants',
        icon: Icons.storefront_rounded,
        color: ZadColors.primary,
        title: 'تقرير المطاعم والمخابز وتبرعاتها (PDF)',
        sub: 'كل مطعم، المنطقة، العنوان، عدد الإعلانات المنشورة، وإجمالي الوجبات المُنقذة',
        action: () => PdfReportService.exportRestaurantsPdf(
              restaurants: c.restaurants,
              listings: c.listings,
            ),
      ),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: ZadColors.primaryLight,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Row(
            children: [
              Icon(Icons.picture_as_pdf_rounded,
                  color: ZadColors.primary, size: 28),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'تصدير وحفظ ومشاركة التقارير الأسبوعية بصيغة PDF عربية جاهزة للطباعة أو الإرسال عبر واتساب بضغطة زر.',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: ZadColors.primaryDark,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ...items.map(
          (item) => Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              contentPadding: const EdgeInsets.all(14),
              leading: CircleAvatar(
                backgroundColor: item.color.withValues(alpha: 0.14),
                child: Icon(item.icon, color: item.color),
              ),
              title: Text(
                item.title,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(item.sub, style: const TextStyle(fontSize: 12)),
              ),
              trailing: _busyKey == item.key
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    )
                  : FilledButton(
                      onPressed: () => _run(item.key, item.action),
                      child: Text(s.t('export_pdf')),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
