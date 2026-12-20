import 'package:flutter/material.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('privacy_policy'))),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: const [
          _PolicySection(
            title: '1. عن تطبيق Zaad (زاد)',
            body:
                'تطبيق Zaad هو مبادرة إنسانية مجانية 100% لربط المطاعم والمخابز التي لديها فائض طعام صالح للاستهلاك مع المستفيدين ووسطاء الخير عبر أكواد QR سرية تحفظ الخصوصية والكرامة، بدون أي بيع أو معاملات مالية داخل التطبيق.',
          ),
          _PolicySection(
            title: '2. البيانات التي نجمعها وسببها',
            body:
                '• الاسم ورقم الهاتف: لإنشاء الحساب ومنع التكرار وتأكيد ملكية الرقم عبر واتساب.\n'
                '• الموقع الجغرافي (GPS): لعرض المطاعم القريبة وحساب المسافة أو تحديد موقع المطعم.\n'
                '• الكاميرا والصور: لمسح أكواد QR عند التسليم أو رفع صور فائض الطعام.\n'
                '• لا نشارك اسم أو رقم هاتف المستفيد مع أي مطعم على الإطلاق.',
          ),
          _PolicySection(
            title: '3. السلامة الغذائية وإخلاء المسؤولية',
            body:
                'يلتزم المطعم بنشر طعام طازج ومُعدّ في نفس اليوم وصالح للاستهلاك، ويلتزم المستفيد بالاستلام ضمن الوقت المحدد. يُمنع إعادة بيع أي وجبة مجانية منعاً باتاً.',
          ),
          _PolicySection(
            title: '4. حذف الحساب والبيانات',
            body:
                'يمكنك حذف حسابك وجميع بياناتك الشخصية نهائياً في أي وقت من داخل التطبيق عبر: حسابي ← حذف حسابي نهائياً، أو عبر رابط حذف الحساب المعلن في صفحة المتجر.',
          ),
          _PolicySection(
            title: '5. English Summary (Privacy Policy)',
            body:
                'Zaad is a 100% free surplus-food sharing initiative with zero financial transactions inside the app. We collect only your name, phone number, optional location (for nearby restaurants), and camera access (for QR pickup scanning and meal photos). Beneficiary identities are never revealed to restaurants. You may permanently delete your account and personal data anytime inside Profile -> Permanently Delete My Account.',
          ),
        ],
      ),
    );
  }
}

class _PolicySection extends StatelessWidget {
  final String title;
  final String body;
  const _PolicySection({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15.5,
                color: ZadColors.primaryDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              body,
              style: const TextStyle(
                height: 1.6,
                color: ZadColors.textPrimary,
                fontSize: 13.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
