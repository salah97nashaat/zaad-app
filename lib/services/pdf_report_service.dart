import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/zad_models.dart';

class PdfReportService {
  static final _dateFmt = DateFormat('yyyy-MM-dd HH:mm');
  static final _dayFmt = DateFormat('yyyy-MM-dd');

  static Future<pw.ThemeData> _loadArabicTheme() async {
    final regularData = await rootBundle.load('assets/fonts/Cairo-Regular.ttf');
    final boldData = await rootBundle.load('assets/fonts/Cairo-Bold.ttf');
    return pw.ThemeData.withFont(
      base: pw.Font.ttf(regularData),
      bold: pw.Font.ttf(boldData),
    );
  }

  static pw.Widget _header(String title, String subtitle) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#0F6B4E'),
        borderRadius: pw.BorderRadius.circular(10),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'زاد (Zad) — $title',
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                subtitle,
                style: const pw.TextStyle(
                  color: PdfColors.grey200,
                  fontSize: 10,
                ),
              ),
            ],
          ),
          pw.Text(
            _dateFmt.format(DateTime.now()),
            style: const pw.TextStyle(color: PdfColors.white, fontSize: 10),
          ),
        ],
      ),
    );
  }

  static pw.Widget _kpiBox(String label, String value) {
    return pw.Expanded(
      child: pw.Container(
        margin: const pw.EdgeInsets.symmetric(horizontal: 4),
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey300),
          borderRadius: pw.BorderRadius.circular(8),
          color: PdfColor.fromHex('#F8F7F4'),
        ),
        child: pw.Column(
          children: [
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 15,
                fontWeight: pw.FontWeight.bold,
                color: PdfColor.fromHex('#0F6B4E'),
              ),
            ),
            pw.SizedBox(height: 3),
            pw.Text(label, style: const pw.TextStyle(fontSize: 9)),
          ],
        ),
      ),
    );
  }

  static pw.Widget _table({
    required List<String> headers,
    required List<List<String>> rows,
  }) {
    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: rows.isEmpty ? [List.filled(headers.length, '-')] : rows,
      headerStyle: pw.TextStyle(
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.white,
        fontSize: 9.5,
      ),
      headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#094A35')),
      cellStyle: const pw.TextStyle(fontSize: 8.8),
      cellAlignment: pw.Alignment.centerRight,
      headerAlignment: pw.Alignment.centerRight,
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      oddRowDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#F8F7F4')),
    );
  }

  static Future<void> _exportPdf(pw.Document doc, String filename) async {
    final bytes = await doc.save();
    await Printing.sharePdf(bytes: bytes, filename: filename);
  }

  /// 1. Comprehensive Weekly Report (Last 7 Days — Everything!)
  static Future<void> exportWeeklyComprehensiveReport({
    required List<ZadUser> users,
    required List<Restaurant> restaurants,
    required List<FoodListing> listings,
    required List<FoodClaim> claims,
    required List<CharityCampaign> campaigns,
    required List<CampaignContribution> campaignContributions,
    required List<IbanDonation> ibanDonations,
    required String currency,
  }) async {
    final theme = await _loadArabicTheme();
    final doc = pw.Document(theme: theme);
    final now = DateTime.now();
    final weekAgo = now.subtract(const Duration(days: 7));

    final weeklyClaims =
        claims.where((c) => c.claimedAt.isAfter(weekAgo)).toList();
    final pickedUpQty = weeklyClaims
        .where((c) => c.status == ClaimStatus.pickedUp)
        .fold<int>(0, (s, c) => s + c.qtyClaimed);

    final confirmedCampaignMoney = campaignContributions
        .where((cc) =>
            cc.status == IbanDonationStatus.confirmed &&
            cc.createdAt.isAfter(weekAgo))
        .fold<double>(0, (s, cc) => s + cc.amount);
    final confirmedIbanMoney = ibanDonations
        .where((d) =>
            d.status == IbanDonationStatus.confirmed &&
            d.createdAt.isAfter(weekAgo))
        .fold<double>(0, (s, d) => s + d.totalAmount);
    final totalMoney = confirmedCampaignMoney + confirmedIbanMoney;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        build: (_) => [
          _header(
            'التقرير الأسبوعي الشامل',
            'الفترة: ${_dayFmt.format(weekAgo)} إلى ${_dayFmt.format(now)}',
          ),
          pw.SizedBox(height: 14),
          pw.Row(
            children: [
              _kpiBox('المستفيدون والوسطاء',
                  '${users.where((u) => u.role == UserRole.beneficiary || u.role == UserRole.proxy).length}'),
              _kpiBox('المطاعم النشطة',
                  '${restaurants.where((r) => r.isActive).length}'),
              _kpiBox('حصص مُسلَّمة (7 أيام)', '$pickedUpQty'),
              _kpiBox('تبرعات مؤكدة (7 أيام)',
                  '${totalMoney.toStringAsFixed(0)} $currency'),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Text('1. سجل الحجوزات والتسليمات الأسبوعي',
              style:
                  pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          _table(
            headers: ['الكود', 'المطعم', 'الصنف', 'الكمية', 'المستلم', 'الدور', 'الحالة', 'التاريخ'],
            rows: weeklyClaims
                .map((c) => [
                      '#${c.claimCode}',
                      c.restaurantName,
                      c.listingTitle,
                      '${c.qtyClaimed}',
                      c.recipientName.isEmpty ? c.userId : c.recipientName,
                      c.recipientRole == UserRole.proxy ? 'وسيط خير' : 'مستفيد',
                      _claimStatusAr(c.status),
                      _dateFmt.format(c.claimedAt),
                    ])
                .toList(),
          ),
          pw.SizedBox(height: 16),
          pw.Text('2. ملخص حملات الخير',
              style:
                  pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          _table(
            headers: ['الحالة', 'العنوان', 'المستهدف', 'المجموع', 'النسبة', 'الوضع'],
            rows: campaigns
                .map((c) => [
                      c.caseCode,
                      c.title,
                      '${c.targetAmount.toStringAsFixed(0)} ${c.currency}',
                      '${c.raisedAmount.toStringAsFixed(0)} ${c.currency}',
                      '${c.progressPercent}%',
                      c.isCompleted ? 'مكتملة' : 'نشطة',
                    ])
                .toList(),
          ),
        ],
      ),
    );
    await _exportPdf(doc, 'zad_weekly_report_${_dayFmt.format(now)}.pdf');
  }

  /// 2. Beneficiaries & Proxies Directory PDF
  static Future<void> exportBeneficiariesPdf({
    required List<ZadUser> users,
    required List<FoodClaim> claims,
    required bool proxiesOnly,
  }) async {
    final theme = await _loadArabicTheme();
    final doc = pw.Document(theme: theme);
    final filtered = users
        .where((u) =>
            proxiesOnly ? u.role == UserRole.proxy : u.role == UserRole.beneficiary)
        .toList();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        build: (_) => [
          _header(
            proxiesOnly ? 'تقرير وسطاء الخير' : 'تقرير المستفيدين',
            'إجمالي السجلات: ${filtered.length}',
          ),
          pw.SizedBox(height: 14),
          _table(
            headers: ['الاسم', 'الهاتف', 'المنطقة', 'الحد الأسبوعي', 'عدد الحجوزات', 'الثقة', 'الحالة'],
            rows: filtered.map((u) {
              final count = claims.where((c) => c.userId == u.id).length;
              return [
                u.name,
                u.phone,
                u.district,
                '${u.weeklyQuota}',
                '$count',
                '${u.trustScore}%',
                u.isBanned
                    ? 'مجمّد'
                    : (u.isVerified ? 'موثّق' : 'نشط'),
              ];
            }).toList(),
          ),
        ],
      ),
    );
    await _exportPdf(
      doc,
      'zad_${proxiesOnly ? "proxies" : "beneficiaries"}_${_dayFmt.format(DateTime.now())}.pdf',
    );
  }

  /// 3. Restaurants & Donations Report PDF
  static Future<void> exportRestaurantsPdf({
    required List<Restaurant> restaurants,
    required List<FoodListing> listings,
  }) async {
    final theme = await _loadArabicTheme();
    final doc = pw.Document(theme: theme);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        build: (_) => [
          _header(
            'تقرير المطاعم والمخابز وتبرعاتها',
            'إجمالي المطاعم: ${restaurants.length}',
          ),
          pw.SizedBox(height: 14),
          _table(
            headers: ['المطعم', 'المنطقة', 'العنوان', 'عدد الإعلانات', 'الوجبات المُنقذة', 'الحالة'],
            rows: restaurants.map((r) {
              final listCount =
                  listings.where((l) => l.restaurantId == r.id).length;
              return [
                r.name,
                r.district,
                r.address,
                '$listCount',
                '${r.totalMealsDonated}',
                r.isActive ? 'معتمد' : 'بانتظار الاعتماد',
              ];
            }).toList(),
          ),
        ],
      ),
    );
    await _exportPdf(
      doc,
      'zad_restaurants_${_dayFmt.format(DateTime.now())}.pdf',
    );
  }

  /// 4. Philanthropists (Campaigns + IBAN Donors) Report PDF
  static Future<void> exportPhilanthropistsPdf({
    required List<CampaignContribution> campaignContributions,
    required List<IbanDonation> ibanDonations,
  }) async {
    final theme = await _loadArabicTheme();
    final doc = pw.Document(theme: theme);

    final rows = <List<String>>[
      ...campaignContributions.map((cc) => [
            cc.donorName,
            cc.isAnonymous ? 'مخفي للعامة' : 'ظاهر',
            'حملة ${cc.campaignCaseCode}',
            '${cc.amount.toStringAsFixed(0)} ${cc.currency}',
            cc.referenceCode,
            _ibanStatusAr(cc.status),
            _dateFmt.format(cc.createdAt),
          ]),
      ...ibanDonations.map((d) => [
            d.donorName,
            d.donorRole.name,
            d.itemTitle,
            '${d.totalAmount.toStringAsFixed(0)} ${d.currency}',
            d.referenceCode,
            _ibanStatusAr(d.status),
            _dateFmt.format(d.createdAt),
          ]),
    ];

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        build: (_) => [
          _header(
            'تقرير فاعلي الخير وتبرعات الآيبان',
            'إجمالي العمليات: ${rows.length}',
          ),
          pw.SizedBox(height: 14),
          _table(
            headers: ['المتبرع', 'الخصوصية/الدور', 'الوجهة', 'المبلغ', 'المرجع', 'الحالة', 'التاريخ'],
            rows: rows,
          ),
        ],
      ),
    );
    await _exportPdf(
      doc,
      'zad_philanthropists_${_dayFmt.format(DateTime.now())}.pdf',
    );
  }

  /// 5. Full Claims Audit Report PDF
  static Future<void> exportAuditLogPdf({required List<FoodClaim> claims}) async {
    final theme = await _loadArabicTheme();
    final doc = pw.Document(theme: theme);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        build: (_) => [
          _header(
            'التقرير التفصيلي لحركة الوجبات والاستلام',
            'إجمالي الحجوزات: ${claims.length}',
          ),
          pw.SizedBox(height: 14),
          _table(
            headers: ['الكود', 'المطعم', 'الوجبة', 'الكمية', 'المستلم', 'الهاتف', 'الحالة', 'الحجز', 'الاستلام'],
            rows: claims
                .map((c) => [
                      '#${c.claimCode}',
                      c.restaurantName,
                      c.listingTitle,
                      '${c.qtyClaimed}',
                      c.recipientName.isEmpty ? c.userId : c.recipientName,
                      c.recipientPhone,
                      _claimStatusAr(c.status),
                      _dateFmt.format(c.claimedAt),
                      c.pickedUpAt != null ? _dateFmt.format(c.pickedUpAt!) : '-',
                    ])
                .toList(),
          ),
        ],
      ),
    );
    await _exportPdf(
      doc,
      'zad_audit_log_${_dayFmt.format(DateTime.now())}.pdf',
    );
  }

  static String _claimStatusAr(ClaimStatus st) => switch (st) {
        ClaimStatus.pending => 'بانتظار الاستلام',
        ClaimStatus.pickedUp => 'تم الاستلام',
        ClaimStatus.cancelled => 'ملغي',
        ClaimStatus.noShow => 'لم يحضر',
      };

  static String _ibanStatusAr(IbanDonationStatus st) => switch (st) {
        IbanDonationStatus.pending => 'قيد المراجعة',
        IbanDonationStatus.confirmed => 'مؤكد',
        IbanDonationStatus.rejected => 'مرفوض',
      };
}
