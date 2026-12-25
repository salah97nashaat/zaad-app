import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../core/config/app_config.dart';
import '../models/zad_models.dart';
import '../services/push_notification_service.dart';
import '../services/realtime_notification_service.dart';
import '../services/telegram_notifier.dart';

class ZadException implements Exception {
  final String code;
  ZadException(this.code);
  @override
  String toString() => code;
}

/// Converts Arabic-Indic (٠-٩) and Persian (۰-۹) numerals to standard ASCII 0-9.
String arabicToAsciiDigits(String input) {
  const arabic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  const persian = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
  var out = input;
  for (var i = 0; i < 10; i++) {
    out = out.replaceAll(arabic[i], '$i').replaceAll(persian[i], '$i');
  }
  return out;
}

/// Normalizes any phone input (Arabic/Persian/English digits, spaces, leading 0)
/// into a consistent E.164-like string such as `+905342595593`.
String normalizePhoneNumber(String raw, {String? countryCode}) {
  final ascii = arabicToAsciiDigits(raw).trim();
  if (ascii.contains('@')) return ascii.toLowerCase();

  var cleaned = ascii.replaceAll(RegExp(r'[\s\-\(\)]+'), '');
  if (cleaned.startsWith('00')) {
    cleaned = '+${cleaned.substring(2)}';
  }

  if (cleaned.startsWith('+')) {
    var digits = cleaned.replaceAll(RegExp(r'[^0-9]'), '');
    if (countryCode != null && countryCode.trim().isNotEmpty) {
      final ccDigits =
          arabicToAsciiDigits(countryCode).replaceAll(RegExp(r'[^0-9]'), '');
      if (ccDigits.isNotEmpty && digits.startsWith('${ccDigits}0')) {
        var rest = digits.substring(ccDigits.length);
        while (rest.startsWith('0')) {
          rest = rest.substring(1);
        }
        digits = '$ccDigits$rest';
      }
    }
    return digits.isEmpty ? '' : '+$digits';
  }

  var localDigits = cleaned.replaceAll(RegExp(r'[^0-9]'), '');
  if (countryCode != null && countryCode.trim().isNotEmpty) {
    final ccDigits =
        arabicToAsciiDigits(countryCode).replaceAll(RegExp(r'[^0-9]'), '');
    // Strip leading local zero (e.g. 0534... -> 534...) when combining with +90
    while (localDigits.startsWith('0')) {
      localDigits = localDigits.substring(1);
    }
    // Avoid duplicating country code if user pasted full number without '+'
    if (ccDigits.isNotEmpty &&
        localDigits.startsWith(ccDigits) &&
        localDigits.length >= ccDigits.length + 7) {
      return '+$localDigits';
    }
    return '+$ccDigits$localDigits';
  }

  return localDigits;
}

abstract class ZadRepository {
  bool get isDemoMode;

  Future<void> init();
  Future<ZadUser?> restoreSession();

  Future<ZadUser> login({required String email, required String password});
  Future<ZadUser> register({
    required String name,
    String email = '',
    required String phone,
    required String password,
    required UserRole role,
    String district = '',
    String? restaurantName,
    String? restaurantAddress,
    double? restaurantLat,
    double? restaurantLng,
  });
  Future<ZadUser> switchDemoRole(UserRole role);
  Future<void> logout();
  Future<void> deleteAccount(String userId);

  Future<ZadUser> acceptSafetyConsent(String userId);
  Future<ZadUser> updateProfile({
    required String userId,
    String? name,
    String? district,
    String? language,
  });
  Future<ZadUser> updatePhoneNumber({
    required String userId,
    required String newPhone,
  });
  Future<ZadUser?> getUserById(String userId);
  Future<ZadUser> submitProxyVerification(String userId, String note);

  Future<List<FoodListing>> getListings();
  Future<List<Restaurant>> getRestaurants();
  Future<Restaurant?> getRestaurantForDonor(String userId);
  Future<Restaurant> upsertRestaurant(Restaurant restaurant);
  Future<FoodListing> createListing(FoodListing listing);
  Future<void> closeListing(String listingId);
  Future<void> extendListing(String listingId, Duration extra);

  Future<FoodClaim> claimListing({
    required String userId,
    required String listingId,
    required int qty,
  });
  Future<void> cancelClaim(String claimId);
  Future<List<FoodClaim>> getMyClaims(String userId);
  Future<List<FoodClaim>> getClaimsForRestaurant(String restaurantId);
  Future<List<FoodClaim>> getAllClaims();
  Future<VerifiedClaimReceipt> verifyQrClaim({
    required String donorUserId,
    required String tokenOrPin,
  });

  // IBAN Food Donations
  Future<IbanConfig> getIbanConfig();
  Future<void> saveIbanConfig(IbanConfig config);
  Future<IbanDonation> submitIbanDonation(IbanDonation donation);
  Future<List<IbanDonation>> getIbanDonations({String? userId});
  Future<void> confirmIbanDonation(
    String donationId, {
    bool publishAsSuspendedListing = true,
  });
  Future<void> rejectIbanDonation(String donationId);

  // Charity Crowdfunding Campaigns
  Future<List<CharityCampaign>> getCampaigns();
  Future<CharityCampaign> createCampaign(CharityCampaign campaign);
  Future<void> uploadCampaignProof({
    required String campaignId,
    String? proofImagePath,
    required String proofNote,
  });
  Future<CampaignContribution> submitCampaignContribution(
      CampaignContribution contribution);
  Future<List<CampaignContribution>> getCampaignContributions({
    String? campaignId,
    String? userId,
  });
  Future<void> confirmCampaignContribution(String contributionId);
  Future<void> rejectCampaignContribution(String contributionId);

  Future<List<ZadNotification>> getNotifications(String userId);
  Future<void> markNotificationsRead(String userId);
  Future<void> sendBroadcastNotification({
    required List<String> roles,
    required String title,
    required String body,
  });
  void subscribeNotifications(
    String userId,
    void Function(ZadNotification n) onNew,
  );
  void unsubscribeNotifications();

  Future<void> submitReport(ZadReport report);
  Future<List<ZadReport>> getReports();
  Future<void> updateReportStatus(String reportId, ReportStatus status);

  // Admin operations
  Future<List<ZadUser>> getAllUsers();
  Future<void> setRestaurantActive(String restaurantId, bool isActive);
  Future<void> verifyProxyUser(String userId, bool verified, int newQuota);
  Future<void> setUserVerified(String userId, bool verified);
  Future<void> setUserWeeklyQuota(String userId, int newQuota);
  Future<void> setUserBanned(String userId, bool banned);
  Future<void> adminCompleteClaim(String claimId);
  Future<void> adminCancelClaim(String claimId);
  Future<void> adminClaimForUser({
    required String targetUserId,
    required String listingId,
    required int qty,
    bool autoComplete = false,
  });
}

/// 100% Persistent Local Sandbox Repository ($0 server, works immediately on APK!)
class LocalDemoZadRepository implements ZadRepository {
  static const _kStoreKey = 'zad_local_sandbox_v8';
  static const _kCurrentUserKey = 'zad_local_current_user_v8';
  final _uuid = const Uuid();
  final _rng = Random();

  final List<ZadUser> _users = [];
  final List<Restaurant> _restaurants = [];
  final List<FoodListing> _listings = [];
  final List<FoodClaim> _claims = [];
  final List<ZadReport> _reports = [];
  final List<ZadNotification> _notifications = [];
  final List<IbanDonation> _ibanDonations = [];
  final List<CharityCampaign> _campaigns = [];
  final List<CampaignContribution> _campaignContributions = [];
  IbanConfig _ibanConfig = const IbanConfig();

  @override
  bool get isDemoMode => true;

  @override
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kStoreKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        _users
          ..clear()
          ..addAll(((decoded['users'] as List?) ?? [])
              .map((e) => ZadUser.fromJson(e as Map<String, dynamic>)));
        _restaurants
          ..clear()
          ..addAll(((decoded['restaurants'] as List?) ?? [])
              .map((e) => Restaurant.fromJson(e as Map<String, dynamic>)));
        _listings
          ..clear()
          ..addAll(((decoded['listings'] as List?) ?? [])
              .map((e) => FoodListing.fromJson(e as Map<String, dynamic>)));
        _claims
          ..clear()
          ..addAll(((decoded['claims'] as List?) ?? [])
              .map((e) => FoodClaim.fromJson(e as Map<String, dynamic>)));
        _reports
          ..clear()
          ..addAll(((decoded['reports'] as List?) ?? [])
              .map((e) => ZadReport.fromJson(e as Map<String, dynamic>)));
        _notifications
          ..clear()
          ..addAll(((decoded['notifications'] as List?) ?? [])
              .map((e) => ZadNotification.fromJson(e as Map<String, dynamic>)));
        _ibanDonations
          ..clear()
          ..addAll(((decoded['iban_donations'] as List?) ?? [])
              .map((e) => IbanDonation.fromJson(e as Map<String, dynamic>)));
        _campaigns
          ..clear()
          ..addAll(((decoded['campaigns'] as List?) ?? [])
              .map((e) => CharityCampaign.fromJson(e as Map<String, dynamic>)));
        _campaignContributions
          ..clear()
          ..addAll(((decoded['campaign_contributions'] as List?) ?? []).map(
              (e) => CampaignContribution.fromJson(e as Map<String, dynamic>)));
        if (decoded['iban_config'] is Map<String, dynamic>) {
          _ibanConfig = IbanConfig.fromJson(
              decoded['iban_config'] as Map<String, dynamic>);
        }
        _cleanupExpired();
        return;
      } catch (_) {
        // Re-seed if corrupted
      }
    }
    _seedInitialData();
    await _persist();
  }

  void _seedInitialData() {
    final now = DateTime.now();
    _users.clear();
    _restaurants.clear();
    _listings.clear();
    _claims.clear();
    _reports.clear();
    _notifications.clear();

    _users.addAll([
      ZadUser(
        id: 'demo-beneficiary',
        name: 'أحمد العلي',
        phone: '+905551112233',
        email: 'user@zad.app',
        role: UserRole.beneficiary,
        district: 'الفاتح - Fatih',
        weeklyQuota: 7,
        trustScore: 100,
        phoneVerified: true,
        safetyAccepted: true,
        createdAt: now.subtract(const Duration(days: 10)),
      ),
      ZadUser(
        id: 'demo-proxy',
        name: 'أم عمر (وسيط خير)',
        phone: '+905554445566',
        email: 'proxy@zad.app',
        role: UserRole.proxy,
        district: 'الفاتح - Fatih',
        weeklyQuota: 70,
        trustScore: 100,
        isVerified: true,
        phoneVerified: true,
        proxyApplicationNote: 'أوصل الطعام لـ 5 عائلات متعففة في حي الفاتح',
        safetyAccepted: true,
        createdAt: now.subtract(const Duration(days: 15)),
      ),
      ZadUser(
        id: 'demo-donor',
        name: 'مطعم الشام الأصيل',
        phone: '+905557778899',
        email: 'donor@zad.app',
        role: UserRole.donor,
        district: 'الفاتح - Fatih',
        isVerified: true,
        phoneVerified: true,
        safetyAccepted: true,
        createdAt: now.subtract(const Duration(days: 20)),
      ),
      ZadUser(
        id: 'demo-donor-2',
        name: 'مخبز البركة اليومي',
        phone: '+905559990011',
        email: 'bakery@zad.app',
        role: UserRole.donor,
        district: 'أكسراي - Aksaray',
        isVerified: true,
        phoneVerified: true,
        safetyAccepted: true,
        createdAt: now.subtract(const Duration(days: 12)),
      ),
      ZadUser(
        id: 'demo-donor-pending',
        name: 'مطعم دار الكرم',
        phone: '+905553334455',
        email: 'karam@zad.app',
        role: UserRole.donor,
        district: 'باشاك شهير',
        isVerified: false,
        phoneVerified: false,
        phoneVerificationCode: '619402',
        safetyAccepted: true,
        createdAt: now.subtract(const Duration(hours: 3)),
      ),
      ZadUser(
        id: 'demo-proxy-pending',
        name: 'خالد المتطوع',
        phone: '+905552223344',
        email: 'khalid@zad.app',
        role: UserRole.proxy,
        district: 'أسنيورت',
        weeklyQuota: 7,
        isVerified: false,
        phoneVerified: false,
        phoneVerificationCode: '742815',
        proxyApplicationPending: true,
        proxyApplicationNote: 'أرغب بالتطوع لتوصيل الوجبات لـ 3 عائلات أيتام في الحي.',
        safetyAccepted: true,
        createdAt: now.subtract(const Duration(hours: 5)),
      ),
      ZadUser(
        id: 'demo-admin',
        name: 'مشرف زاد',
        phone: '+905550000000',
        email: 'admin@zad.app',
        role: UserRole.admin,
        district: 'الإدارة العامة',
        isVerified: true,
        phoneVerified: true,
        safetyAccepted: true,
        createdAt: now.subtract(const Duration(days: 30)),
      ),
    ]);

    _restaurants.addAll([
      Restaurant(
        id: 'rest-1',
        userId: 'demo-donor',
        name: 'مطعم الشام الأصيل',
        address: 'شارع فوزي باشا، قرب جامع الفاتح',
        district: 'الفاتح - Fatih',
        lat: AppConfig.defaultLat + 0.004,
        lng: AppConfig.defaultLng - 0.006,
        defaultPickupStart: '20:00',
        defaultPickupEnd: '23:30',
        isActive: true,
        totalMealsDonated: 148,
        createdAt: now.subtract(const Duration(days: 20)),
      ),
      Restaurant(
        id: 'rest-2',
        userId: 'demo-donor-2',
        name: 'مخبز البركة اليومي',
        address: 'ميدان أكسراي، مقابل محطة الترام',
        district: 'أكسراي - Aksaray',
        lat: AppConfig.defaultLat - 0.006,
        lng: AppConfig.defaultLng - 0.011,
        defaultPickupStart: '19:30',
        defaultPickupEnd: '22:30',
        isActive: true,
        totalMealsDonated: 215,
        createdAt: now.subtract(const Duration(days: 12)),
      ),
      Restaurant(
        id: 'rest-3',
        userId: 'demo-donor-pending',
        name: 'مطعم دار الكرم',
        address: 'المرحلة الرابعة، قرب الحديقة',
        district: 'باشاك شهير',
        lat: AppConfig.defaultLat + 0.014,
        lng: AppConfig.defaultLng + 0.008,
        defaultPickupStart: '21:00',
        defaultPickupEnd: '23:00',
        isActive: false,
        totalMealsDonated: 0,
        createdAt: now.subtract(const Duration(hours: 3)),
      ),
    ]);

    _listings.addAll([
      FoodListing(
        id: 'list-1',
        restaurantId: 'rest-1',
        restaurantName: 'مطعم الشام الأصيل',
        restaurantAddress: 'شارع فوزي باشا، قرب جامع الفاتح',
        restaurantDistrict: 'الفاتح - Fatih',
        lat: AppConfig.defaultLat + 0.004,
        lng: AppConfig.defaultLng - 0.006,
        title: 'وجبة طعام (رز ودجاج)',
        description: 'وجبة طعام جاهزة للاستلام.',
        category: 'cooked',
        allergens: '',
        quantity: 12,
        remainingQty: 8,
        type: ListingType.free,
        pickupStart: now.subtract(const Duration(minutes: 15)),
        pickupEnd: now.add(const Duration(hours: 3)),
        expiresAt: now.add(const Duration(hours: 3)),
        status: ListingStatus.available,
        createdAt: now.subtract(const Duration(minutes: 30)),
      ),
      FoodListing(
        id: 'list-2',
        restaurantId: 'rest-2',
        restaurantName: 'مخبز البركة اليومي',
        restaurantAddress: 'ميدان أكسراي، مقابل محطة الترام',
        restaurantDistrict: 'أكسراي - Aksaray',
        lat: AppConfig.defaultLat - 0.006,
        lng: AppConfig.defaultLng - 0.011,
        title: 'مخبوزات ومعجنات',
        description: 'خبز ومعجنات.',
        category: 'bakery',
        allergens: '',
        quantity: 15,
        remainingQty: 11,
        type: ListingType.free,
        pickupStart: now,
        pickupEnd: now.add(const Duration(hours: 2, minutes: 15)),
        expiresAt: now.add(const Duration(hours: 2, minutes: 15)),
        status: ListingStatus.available,
        createdAt: now.subtract(const Duration(minutes: 45)),
      ),
      FoodListing(
        id: 'list-3',
        restaurantId: 'rest-1',
        restaurantName: 'مطعم الشام الأصيل',
        restaurantAddress: 'شارع فوزي باشا، قرب جامع الفاتح',
        restaurantDistrict: 'الفاتح - Fatih',
        lat: AppConfig.defaultLat + 0.004,
        lng: AppConfig.defaultLng - 0.006,
        title: 'وجبة شاورما (وجبة معلّقة)',
        description: 'وجبة شاورما.',
        category: 'cooked',
        allergens: '',
        quantity: 20,
        remainingQty: 20,
        unit: 'portion',
        type: ListingType.suspended,
        pickupStart: now,
        pickupEnd: now.add(const Duration(hours: 2, minutes: 20)),
        expiresAt: now.add(const Duration(hours: 2, minutes: 20)),
        status: ListingStatus.available,
        createdAt: now.subtract(const Duration(minutes: 20)),
      ),
      FoodListing(
        id: 'list-4',
        restaurantId: 'rest-1',
        restaurantName: 'مطعم الشام الأصيل',
        restaurantAddress: 'شارع فوزي باشا، قرب جامع الفاتح',
        restaurantDistrict: 'الفاتح - Fatih',
        lat: AppConfig.defaultLat + 0.004,
        lng: AppConfig.defaultLng - 0.006,
        title: 'كمية رز وشوربة',
        description: 'كمية رز وشوربة (يرجى إحضار وعاء).',
        category: 'cooked',
        allergens: '',
        quantity: 1,
        remainingQty: 1,
        unit: 'whole_batch',
        type: ListingType.free,
        pickupStart: now,
        pickupEnd: now.add(const Duration(hours: 2, minutes: 45)),
        expiresAt: now.add(const Duration(hours: 2, minutes: 45)),
        status: ListingStatus.available,
        createdAt: now.subtract(const Duration(minutes: 10)),
      ),
      FoodListing(
        id: 'list-5',
        restaurantId: 'rest-2',
        restaurantName: 'مخبز البركة اليومي',
        restaurantAddress: 'ميدان أكسراي، مقابل محطة الترام',
        restaurantDistrict: 'أكسراي - Aksaray',
        lat: AppConfig.defaultLat - 0.006,
        lng: AppConfig.defaultLng - 0.011,
        title: 'شوربة عدس',
        description: 'شوربة عدس باللتر.',
        category: 'cooked',
        allergens: '',
        quantity: 12,
        remainingQty: 12,
        unit: 'liter',
        type: ListingType.free,
        pickupStart: now,
        pickupEnd: now.add(const Duration(hours: 3)),
        expiresAt: now.add(const Duration(hours: 3)),
        status: ListingStatus.available,
        createdAt: now.subtract(const Duration(minutes: 5)),
      ),
    ]);

    _notifications.addAll([
      ZadNotification(
        id: 'notif-1',
        userId: 'demo-beneficiary',
        title: 'فائض طازج قريب منك 🌿',
        body: 'مطعم الشام الأصيل نشر 12 وجبة كبسة دجاج طازجة في حي الفاتح.',
        type: 'nearby',
        createdAt: now.subtract(const Duration(minutes: 25)),
      ),
      ZadNotification(
        id: 'notif-2',
        userId: 'demo-donor',
        title: 'شكراً لمساهمتك في الخير 💚',
        body: 'أنقذ مطعمك 148 وجبة حتى الآن وحصل على شارة «مطعم مشارك في الخير».',
        type: 'impact',
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
    ]);

    _reports.add(
      ZadReport(
        id: 'rep-1',
        reporterId: 'demo-beneficiary',
        reporterName: 'أحمد العلي',
        listingId: 'list-2',
        listingTitle: 'سلة مخبوزات ومعجنات طازجة',
        reason: 'تأخر في فتح نافذة الاستلام',
        details: 'المخبز فتح قبل الموعد بـ 10 دقائق فقط، يرجى التنبيه.',
        status: ReportStatus.open,
        createdAt: now.subtract(const Duration(hours: 4)),
      ),
    );

    // Seed sample historical claims so Admin Full Audit & Donor History show rich detail immediately
    _claims.addAll([
      FoodClaim(
        id: 'clm-seed-1',
        claimCode: 'CLM-4082',
        shortPin: '408291',
        listingId: 'list-1',
        listingTitle: 'وجبات كبسة دجاج طازجة + سلطة',
        restaurantId: 'rest-1',
        restaurantName: 'مطعم الشام الأصيل',
        restaurantAddress: 'شارع فوزي باشا، قرب جامع الفاتح',
        lat: AppConfig.defaultLat + 0.004,
        lng: AppConfig.defaultLng - 0.006,
        userId: 'demo-beneficiary',
        recipientName: 'أحمد العلي',
        recipientPhone: '+905551112233',
        recipientRole: UserRole.beneficiary,
        qtyClaimed: 2,
        unit: 'portion',
        qrToken: 'ZAD:seed-1',
        status: ClaimStatus.pickedUp,
        claimedAt: now.subtract(const Duration(hours: 5)),
        pickedUpAt: now.subtract(const Duration(hours: 4, minutes: 20)),
        pickupEnd: now.subtract(const Duration(hours: 3)),
      ),
      FoodClaim(
        id: 'clm-seed-2',
        claimCode: 'CLM-5190',
        shortPin: '519044',
        listingId: 'list-2',
        listingTitle: 'سلة مخبوزات ومعجنات طازجة',
        restaurantId: 'rest-2',
        restaurantName: 'مخبز البركة اليومي',
        restaurantAddress: 'ميدان أكسراي، مقابل محطة الترام',
        lat: AppConfig.defaultLat - 0.006,
        lng: AppConfig.defaultLng - 0.011,
        userId: 'demo-proxy',
        recipientName: 'أم عمر (وسيط خير)',
        recipientPhone: '+905554445566',
        recipientRole: UserRole.proxy,
        recipientIsVerifiedProxy: true,
        qtyClaimed: 7,
        unit: 'portion',
        qrToken: 'ZAD:seed-2',
        status: ClaimStatus.pickedUp,
        claimedAt: now.subtract(const Duration(hours: 3)),
        pickedUpAt: now.subtract(const Duration(hours: 2, minutes: 10)),
        pickupEnd: now.subtract(const Duration(hours: 1)),
      ),
    ]);

    _ibanDonations.clear();
    _ibanDonations.add(
      IbanDonation(
        id: 'iban-seed-1',
        referenceCode: 'ZAD-DON-7721',
        donorUserId: 'demo-beneficiary',
        donorName: 'أحمد العلي',
        donorRole: UserRole.beneficiary,
        restaurantId: 'rest-1',
        restaurantName: 'مطعم الشام الأصيل',
        itemTitle: 'وجبات ساخنة معلّقة (تبرع فاعل خير)',
        unit: 'portion',
        quantity: 10,
        unitPrice: 100,
        totalAmount: 1000,
        currency: 'TL',
        senderName: 'فاعل خير',
        note: 'تبرع لعشر وجبات غداء للمحتاجين',
        status: IbanDonationStatus.pending,
        createdAt: now.subtract(const Duration(hours: 1)),
      ),
    );

    // Seed sample In-Kind Charity Campaigns (100% Google Play & Apple Store compliant — Food & Baskets, NO money/IBAN!)
    _campaigns.clear();
    _campaigns.addAll([
      CharityCampaign(
        id: 'cmp-104',
        caseCode: '#104',
        title: 'تأمين 20 سلة غذائية وحليب أطفال لأسر متعففة',
        description:
            'مبادرة تكافل عيني لتأمين سلال غذائية لأسر متعففة في الحي (الأسماء محجوبة حفظاً للكرامة).',
        type: CampaignType.familyNeed,
        targetAmount: 20,
        raisedAmount: 13,
        currency: 'سلة',
        isUrgent: true,
        status: CampaignStatus.active,
        createdAt: now.subtract(const Duration(days: 2)),
      ),
      CharityCampaign(
        id: 'cmp-105',
        caseCode: '#105',
        title: 'تأمين 50 وجبة غداء عبر مطعم الشام الأصيل',
        description:
            'فور اكتمال 50 وجبة ستُنشر تلقائياً كوجبات معلّقة ومجانية بالكامل للمحتاجين عبر QR.',
        type: CampaignType.restaurantMeals,
        targetAmount: 50,
        raisedAmount: 30,
        currency: 'وجبة',
        isUrgent: false,
        restaurantId: 'rest-1',
        restaurantName: 'مطعم الشام الأصيل',
        mealCount: 50,
        status: CampaignStatus.active,
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      CharityCampaign(
        id: 'cmp-103',
        caseCode: '#103',
        title: 'توزيع 100 ربطة خبز على الأسر المتعففة',
        description:
            'مبادرة أسبوعية بالتعاون مع مخبز البركة اليومي لتأمين الخبز.',
        type: CampaignType.project,
        targetAmount: 100,
        raisedAmount: 100,
        currency: 'ربطة خبز',
        isUrgent: false,
        restaurantId: 'rest-2',
        restaurantName: 'مخبز البركة اليومي',
        status: CampaignStatus.completed,
        proofNote:
            'تم تأمين وتوزيع 100 ربطة خبز بحمد الله ثم بفضل مساهماتكم الكريمة 💚',
        createdAt: now.subtract(const Duration(days: 5)),
        completedAt: now.subtract(const Duration(days: 1)),
      ),
    ]);

    _campaignContributions.clear();
    _campaignContributions.addAll([
      CampaignContribution(
        id: 'cc-1',
        campaignId: 'cmp-104',
        campaignTitle: 'تأمين 20 سلة غذائية وحليب أطفال لأسر متعففة',
        campaignCaseCode: '#104',
        referenceCode: 'ZAD-CMP104-1102',
        donorUserId: 'demo-donor',
        donorName: 'مطعم الشام الأصيل',
        donorRole: UserRole.donor,
        isAnonymous: false,
        amount: 8,
        currency: 'سلة',
        note: 'بارك الله في القائمين على الخير',
        status: IbanDonationStatus.confirmed,
        createdAt: now.subtract(const Duration(days: 1, hours: 6)),
        confirmedAt: now.subtract(const Duration(days: 1, hours: 5)),
      ),
      CampaignContribution(
        id: 'cc-2',
        campaignId: 'cmp-104',
        campaignTitle: 'تأمين 20 سلة غذائية وحليب أطفال لأسر متعففة',
        campaignCaseCode: '#104',
        referenceCode: 'ZAD-CMP104-2241',
        donorUserId: 'demo-proxy',
        donorName: 'أم عمر (وسيط خير)',
        donorRole: UserRole.proxy,
        isAnonymous: true,
        amount: 5,
        currency: 'سلة',
        note: 'لوجه الله تعالى',
        status: IbanDonationStatus.confirmed,
        createdAt: now.subtract(const Duration(hours: 14)),
        confirmedAt: now.subtract(const Duration(hours: 13)),
      ),
      CampaignContribution(
        id: 'cc-3',
        campaignId: 'cmp-104',
        campaignTitle: 'تأمين 20 سلة غذائية وحليب أطفال لأسر متعففة',
        campaignCaseCode: '#104',
        referenceCode: 'ZAD-CMP104-3915',
        donorUserId: 'demo-beneficiary',
        donorName: 'أحمد العلي',
        donorRole: UserRole.beneficiary,
        isAnonymous: false,
        amount: 2,
        currency: 'سلة',
        note: 'مساهمة متواضعة',
        status: IbanDonationStatus.pending,
        createdAt: now.subtract(const Duration(minutes: 45)),
      ),
      CampaignContribution(
        id: 'cc-4',
        campaignId: 'cmp-105',
        campaignTitle: 'تأمين 50 وجبة غداء عبر مطعم الشام الأصيل',
        campaignCaseCode: '#105',
        referenceCode: 'ZAD-CMP105-5582',
        donorUserId: 'demo-beneficiary',
        donorName: 'أحمد العلي',
        donorRole: UserRole.beneficiary,
        isAnonymous: false,
        amount: 10,
        currency: 'وجبة',
        status: IbanDonationStatus.confirmed,
        createdAt: now.subtract(const Duration(hours: 10)),
        confirmedAt: now.subtract(const Duration(hours: 9)),
      ),
      CampaignContribution(
        id: 'cc-5',
        campaignId: 'cmp-105',
        campaignTitle: 'تأمين 50 وجبة غداء عبر مطعم الشام الأصيل',
        campaignCaseCode: '#105',
        referenceCode: 'ZAD-CMP105-6619',
        donorUserId: 'demo-proxy',
        donorName: 'أم عمر (وسيط خير)',
        donorRole: UserRole.proxy,
        isAnonymous: true,
        amount: 20,
        currency: 'وجبة',
        status: IbanDonationStatus.confirmed,
        createdAt: now.subtract(const Duration(hours: 6)),
        confirmedAt: now.subtract(const Duration(hours: 5)),
      ),
    ]);
  }

  void _cleanupExpired() {
    final now = DateTime.now();
    for (var i = 0; i < _listings.length; i++) {
      final l = _listings[i];
      if ((l.status == ListingStatus.available ||
              l.status == ListingStatus.reserved) &&
          l.expiresAt.isBefore(now)) {
        _listings[i] = l.copyWith(status: ListingStatus.expired);
      }
    }
    for (var i = 0; i < _claims.length; i++) {
      final c = _claims[i];
      if (c.status == ClaimStatus.pending && c.pickupEnd.isBefore(now)) {
        _claims[i] = c.copyWith(status: ClaimStatus.noShow);
        final uIdx = _users.indexWhere((u) => u.id == c.userId);
        if (uIdx != -1) {
          final u = _users[uIdx];
          final nextNoShows = u.consecutiveNoShows + 1;
          _users[uIdx] = u.copyWith(
            consecutiveNoShows: nextNoShows,
            trustScore: max(0, u.trustScore - 15),
            suspendedUntil: nextNoShows >= 2
                ? now.add(const Duration(hours: 48))
                : u.suspendedUntil,
          );
        }
      }
    }
  }

  void _pushNotif({
    required String userId,
    required String title,
    required String body,
    required String type,
    bool fireLive = true,
    bool isAdmin = false,
  }) {
    _notifications.insert(
      0,
      ZadNotification(
        id: _uuid.v4(),
        userId: userId,
        title: title,
        body: body,
        type: type,
        createdAt: DateTime.now(),
      ),
    );
    if (fireLive) {
      RealtimeNotificationService.showLiveAlert(
        title: title,
        body: body,
        isAdminAlert: isAdmin,
      );
    }
  }

  void _notifyAdmins(String title, String body, String type) {
    final admins = _users.where((u) => u.role == UserRole.admin);
    for (final admin in admins) {
      _pushNotif(
        userId: admin.id,
        title: title,
        body: body,
        type: type,
        fireLive: true,
        isAdmin: true,
      );
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kStoreKey,
      jsonEncode({
        'users': _users.map((e) => e.toJson()).toList(),
        'restaurants': _restaurants.map((e) => e.toJson()).toList(),
        'listings': _listings.map((e) => e.toJson()).toList(),
        'claims': _claims.map((e) => e.toJson()).toList(),
        'reports': _reports.map((e) => e.toJson()).toList(),
        'notifications': _notifications.map((e) => e.toJson()).toList(),
        'iban_donations': _ibanDonations.map((e) => e.toJson()).toList(),
        'campaigns': _campaigns.map((e) => e.toJson()).toList(),
        'campaign_contributions':
            _campaignContributions.map((e) => e.toJson()).toList(),
        'iban_config': _ibanConfig.toJson(),
      }),
    );
  }

  @override
  Future<ZadUser?> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString(_kCurrentUserKey);
    if (id == null) return null;
    final idx = _users.indexWhere((u) => u.id == id);
    return idx == -1 ? null : _users[idx];
  }

  Future<void> _setSession(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kCurrentUserKey, userId);
  }

  @override
  Future<ZadUser> login({
    required String email,
    required String password,
  }) async {
    final normalized = normalizePhoneNumber(email);
    final match = _users.where(
      (u) =>
          u.email.toLowerCase() == normalized ||
          normalizePhoneNumber(u.phone) == normalized,
    );
    if (match.isEmpty) {
      throw ZadException('INVALID_CREDENTIALS');
    }
    final user = match.first;
    await _setSession(user.id);
    return user;
  }

  @override
  Future<ZadUser> register({
    required String name,
    String email = '',
    required String phone,
    required String password,
    required UserRole role,
    String district = '',
    String? restaurantName,
    String? restaurantAddress,
    double? restaurantLat,
    double? restaurantLng,
  }) async {
    final normalizedPhone = normalizePhoneNumber(phone);
    if (_users.any((u) =>
        normalizePhoneNumber(u.phone) == normalizedPhone)) {
      throw ZadException('PHONE_ALREADY_EXISTS');
    }

    final id = _uuid.v4();
    final now = DateTime.now();
    final verifyCode = '${100000 + _rng.nextInt(900000)}';
    final user = ZadUser(
      id: id,
      name: name.trim(),
      phone: normalizedPhone,
      email: email.trim().toLowerCase(),
      role: role,
      district: district.trim(),
      weeklyQuota: 7,
      isVerified: false,
      phoneVerified: false,
      phoneVerificationCode: verifyCode,
      safetyAccepted: false,
      createdAt: now,
    );
    _users.add(user);

    if (role == UserRole.donor) {
      final rest = Restaurant(
        id: _uuid.v4(),
        userId: id,
        name: (restaurantName?.trim().isNotEmpty ?? false)
            ? restaurantName!.trim()
            : name.trim(),
        address: (restaurantAddress?.trim().isNotEmpty ?? false)
            ? restaurantAddress!.trim()
            : district.trim(),
        district: district.trim(),
        lat: restaurantLat ??
            (AppConfig.defaultLat + (_rng.nextDouble() - 0.5) * 0.02),
        lng: restaurantLng ??
            (AppConfig.defaultLng + (_rng.nextDouble() - 0.5) * 0.02),
        isActive: false,
        createdAt: now,
      );
      _restaurants.add(rest);
      _notifyAdmins(
        'مطعم جديد بانتظار تأكيد الرقم والاعتماد 🍽️',
        '${rest.name} — ${user.phone}\nكود الواتساب: $verifyCode',
        'new_restaurant',
      );
      TelegramNotifier.notify(
        event: 'new_restaurant',
        title: 'مطعم جديد بانتظار تأكيد الرقم والاعتماد',
        message: '🍽️ ${rest.name}\n📞 ${user.phone}\n🔑 الكود: $verifyCode',
      );
    } else {
      _notifyAdmins(
        'حساب جديد بانتظار تأكيد الرقم 📱',
        '${user.name} (${user.role.name}) — ${user.phone}\nكود الواتساب: $verifyCode',
        'new_user',
      );
    }

    await _setSession(id);
    await _persist();
    return user;
  }

  @override
  Future<ZadUser> switchDemoRole(UserRole role) async {
    final targetId = switch (role) {
      UserRole.beneficiary => 'demo-beneficiary',
      UserRole.proxy => 'demo-proxy',
      UserRole.donor => 'demo-donor',
      UserRole.admin => 'demo-admin',
    };
    final user = _users.firstWhere((u) => u.id == targetId);
    await _setSession(user.id);
    return user;
  }

  @override
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kCurrentUserKey);
  }

  @override
  Future<void> deleteAccount(String userId) async {
    _users.removeWhere((u) => u.id == userId);
    _restaurants.removeWhere((r) => r.userId == userId);
    _notifications.removeWhere((n) => n.userId == userId);
    await logout();
    await _persist();
  }

  @override
  Future<ZadUser> acceptSafetyConsent(String userId) async {
    final idx = _users.indexWhere((u) => u.id == userId);
    final updated = _users[idx].copyWith(safetyAccepted: true);
    _users[idx] = updated;
    await _persist();
    return updated;
  }

  @override
  Future<ZadUser> updateProfile({
    required String userId,
    String? name,
    String? district,
    String? language,
  }) async {
    final idx = _users.indexWhere((u) => u.id == userId);
    final updated = _users[idx].copyWith(
      name: name,
      district: district,
      language: language,
    );
    _users[idx] = updated;
    await _persist();
    return updated;
  }

  @override
  Future<ZadUser> updatePhoneNumber({
    required String userId,
    required String newPhone,
  }) async {
    final normalized = newPhone.trim().replaceAll(RegExp(r'\s+'), '');
    if (_users.any((u) =>
        u.id != userId &&
        u.phone.replaceAll(RegExp(r'\s+'), '') == normalized)) {
      throw ZadException('PHONE_ALREADY_EXISTS');
    }
    final idx = _users.indexWhere((u) => u.id == userId);
    final oldPhone = _users[idx].phone;
    final newCode = '${100000 + _rng.nextInt(900000)}';
    final updated = _users[idx].copyWith(
      phone: normalized,
      phoneVerified: false,
      isVerified: false,
      phoneVerificationCode: newCode,
    );
    _users[idx] = updated;
    _notifyAdmins(
      'تعديل رقم هاتف مستخدم 📱',
      '${updated.name} غيّر رقمه من $oldPhone إلى $normalized\nالكود الجديد: $newCode',
      'phone_changed',
    );
    await _persist();
    return updated;
  }

  @override
  Future<ZadUser?> getUserById(String userId) async {
    final idx = _users.indexWhere((u) => u.id == userId);
    return idx == -1 ? null : _users[idx];
  }

  @override
  Future<ZadUser> submitProxyVerification(String userId, String note) async {
    final idx = _users.indexWhere((u) => u.id == userId);
    final updated = _users[idx].copyWith(
      proxyApplicationNote: note.trim(),
      proxyApplicationPending: true,
    );
    _users[idx] = updated;
    _notifyAdmins(
      'طلب ترقية لوسيط خير 🤝',
      '${updated.name} (${updated.phone}) طلب ترقية حسابه إلى وسيط خير:\n$note',
      'proxy_request',
    );
    await _persist();
    TelegramNotifier.notify(
      event: 'proxy_request',
      title: 'طلب ترقية لوسيط خير جديد',
      message: '🤝 ${updated.name} (${updated.phone})\n📝 $note',
    );
    return updated;
  }

  @override
  Future<List<FoodListing>> getListings() async {
    _cleanupExpired();
    return List.unmodifiable(_listings);
  }

  @override
  Future<List<Restaurant>> getRestaurants() async =>
      List.unmodifiable(_restaurants);

  @override
  Future<Restaurant?> getRestaurantForDonor(String userId) async {
    final matches = _restaurants.where((r) => r.userId == userId);
    return matches.isEmpty ? null : matches.first;
  }

  @override
  Future<Restaurant> upsertRestaurant(Restaurant restaurant) async {
    final idx = _restaurants.indexWhere((r) => r.id == restaurant.id);
    if (idx == -1) {
      _restaurants.add(restaurant);
    } else {
      _restaurants[idx] = restaurant;
    }
    await _persist();
    return restaurant;
  }

  @override
  Future<FoodListing> createListing(FoodListing listing) async {
    _listings.insert(0, listing);
    // Live notification to all beneficiaries & proxies
    for (final u in _users.where(
      (u) => u.role == UserRole.beneficiary || u.role == UserRole.proxy,
    )) {
      _pushNotif(
        userId: u.id,
        title: 'فائض طازج جديد متاح الآن 🌿',
        body: '${listing.restaurantName}: ${listing.title}',
        type: 'nearby',
        fireLive: u.id == 'demo-beneficiary',
      );
    }
    // Live notification to Admin
    _notifyAdmins(
      'نشر فائض جديد 🍽️',
      '${listing.restaurantName} نشر: ${listing.title} (${listing.quantity})',
      'new_listing',
    );
    await _persist();
    return listing;
  }

  @override
  Future<void> closeListing(String listingId) async {
    final idx = _listings.indexWhere((l) => l.id == listingId);
    if (idx != -1) {
      _listings[idx] = _listings[idx].copyWith(
        remainingQty: 0,
        status: ListingStatus.completed,
      );
      await _persist();
    }
  }

  @override
  Future<void> extendListing(String listingId, Duration extra) async {
    final idx = _listings.indexWhere((l) => l.id == listingId);
    if (idx != -1) {
      final current = _listings[idx];
      final baseEnd = current.expiresAt.isAfter(DateTime.now())
          ? current.expiresAt
          : DateTime.now();
      final newEnd = baseEnd.add(extra);
      _listings[idx] = current.copyWith(
        pickupEnd: newEnd,
        expiresAt: newEnd,
        status: current.remainingQty > 0
            ? ListingStatus.available
            : current.status,
      );
      await _persist();
    }
  }

  @override
  Future<FoodClaim> claimListing({
    required String userId,
    required String listingId,
    required int qty,
  }) async {
    _cleanupExpired();
    final user = _users.firstWhere((u) => u.id == userId);
    if (user.isBanned) throw ZadException('USER_BANNED');
    if (user.isSuspended) throw ZadException('USER_SUSPENDED');

    final lIdx = _listings.indexWhere((l) => l.id == listingId);
    if (lIdx == -1) throw ZadException('LISTING_NOT_FOUND');
    final listing = _listings[lIdx];
    if (!listing.isClaimable || qty < 1 || listing.remainingQty < qty) {
      throw ZadException('LISTING_UNAVAILABLE');
    }
    if (listing.maxPerClaim != null && qty > listing.maxPerClaim!) {
      throw ZadException('INVALID_QTY_LIMIT');
    }

    // Daily check for verified proxy (10/day = 70/week) + weekly quota check
    final now = DateTime.now();
    if (user.role == UserRole.proxy && user.isVerified) {
      final dayAgo = now.subtract(const Duration(hours: 24));
      final claimsToday = _claims
          .where((c) =>
              c.userId == userId &&
              (c.status == ClaimStatus.pending ||
                  c.status == ClaimStatus.pickedUp) &&
              c.claimedAt.isAfter(dayAgo))
          .length;
      if (claimsToday >= 10) {
        throw ZadException('DAILY_QUOTA_EXCEEDED');
      }
    }

    final weekAgo = now.subtract(const Duration(days: 7));
    final claimsThisWeek = _claims
        .where((c) =>
            c.userId == userId &&
            (c.status == ClaimStatus.pending ||
                c.status == ClaimStatus.pickedUp) &&
            c.claimedAt.isAfter(weekAgo))
        .length;

    if (claimsThisWeek + 1 > user.weeklyQuota) {
      throw ZadException('WEEKLY_QUOTA_EXCEEDED');
    }

    final newRem = listing.remainingQty - qty;
    _listings[lIdx] = listing.copyWith(
      remainingQty: newRem,
      status: newRem == 0 ? ListingStatus.reserved : ListingStatus.available,
    );

    final codeNum = 1000 + _rng.nextInt(9000);
    final pinNum = 100000 + _rng.nextInt(900000);
    final claim = FoodClaim(
      id: _uuid.v4(),
      claimCode: 'CLM-$codeNum',
      shortPin: '$pinNum',
      listingId: listing.id,
      listingTitle: listing.title,
      restaurantId: listing.restaurantId,
      restaurantName: listing.restaurantName,
      restaurantAddress: listing.restaurantAddress,
      lat: listing.lat,
      lng: listing.lng,
      userId: userId,
      recipientName: user.name,
      recipientPhone: user.phone,
      recipientRole: user.role,
      recipientIsVerifiedProxy: user.role == UserRole.proxy && user.isVerified,
      qtyClaimed: qty,
      unit: listing.unit,
      qrToken: 'ZAD:${_uuid.v4()}',
      status: ClaimStatus.pending,
      claimedAt: DateTime.now(),
      pickupEnd: listing.pickupEnd,
    );
    _claims.insert(0, claim);
    _pushNotif(
      userId: userId,
      title: 'تم تأكيد حجزك (#${claim.claimCode}) 🎫',
      body: 'تم حجز $qty من ${listing.restaurantName}. تذكرتك السرية جاهزة.',
      type: 'claim',
    );
    final restOwner = _restaurants
        .where((r) => r.id == listing.restaurantId)
        .firstOrNull;
    if (restOwner != null) {
      _pushNotif(
        userId: restOwner.userId,
        title: 'حجز جديد لطلبك (#${claim.claimCode}) 🛎️',
        body: 'تم حجز $qty من «${listing.title}». المتبقي: $newRem.',
        type: 'restaurant_claim',
        fireLive: false,
      );
    }
    _notifyAdmins(
      'حجز جديد #${claim.claimCode} 📋',
      '${user.name} (${user.role.name}) حجز $qty من ${listing.restaurantName} — ${listing.title}',
      'admin_claim',
    );
    await _persist();
    return claim;
  }

  @override
  Future<void> cancelClaim(String claimId) async {
    final cIdx = _claims.indexWhere((c) => c.id == claimId);
    if (cIdx == -1) return;
    final claim = _claims[cIdx];
    if (claim.status != ClaimStatus.pending) return;

    _claims[cIdx] = claim.copyWith(status: ClaimStatus.cancelled);
    final lIdx = _listings.indexWhere((l) => l.id == claim.listingId);
    if (lIdx != -1) {
      final l = _listings[lIdx];
      _listings[lIdx] = l.copyWith(
        remainingQty: l.remainingQty + claim.qtyClaimed,
        status: l.isExpired ? ListingStatus.expired : ListingStatus.available,
      );
    }
    await _persist();
  }

  @override
  Future<List<FoodClaim>> getMyClaims(String userId) async {
    _cleanupExpired();
    return _claims.where((c) => c.userId == userId).toList();
  }

  @override
  Future<List<FoodClaim>> getClaimsForRestaurant(String restaurantId) async {
    _cleanupExpired();
    // Privacy: strip personal recipient name/phone for donor history!
    return _claims
        .where((c) => c.restaurantId == restaurantId)
        .map((c) => FoodClaim(
              id: c.id,
              claimCode: c.claimCode,
              shortPin: '******',
              listingId: c.listingId,
              listingTitle: c.listingTitle,
              restaurantId: c.restaurantId,
              restaurantName: c.restaurantName,
              restaurantAddress: c.restaurantAddress,
              lat: c.lat,
              lng: c.lng,
              userId: '',
              recipientName: '',
              recipientPhone: '',
              recipientRole: c.recipientRole,
              recipientIsVerifiedProxy: c.recipientIsVerifiedProxy,
              qtyClaimed: c.qtyClaimed,
              unit: c.unit,
              qrToken: '',
              status: c.status,
              claimedAt: c.claimedAt,
              pickedUpAt: c.pickedUpAt,
              pickupEnd: c.pickupEnd,
            ))
        .toList();
  }

  @override
  Future<List<FoodClaim>> getAllClaims() async {
    _cleanupExpired();
    return List.unmodifiable(_claims);
  }

  @override
  Future<IbanConfig> getIbanConfig() async => _ibanConfig;

  @override
  Future<void> saveIbanConfig(IbanConfig config) async {
    _ibanConfig = config;
    await _persist();
  }

  @override
  Future<IbanDonation> submitIbanDonation(IbanDonation donation) async {
    _ibanDonations.insert(0, donation);
    final unitAr = switch (donation.unit) {
      'kg' => 'كيلو',
      'liter' => 'لتر',
      'tray' => 'قدر/صينية',
      'whole_batch' => 'كمية كاملة',
      _ => 'وجبة/حصة',
    };
    final fullDetail =
        'المتبرع: ${donation.donorName}'
        '${donation.senderName.isNotEmpty ? ' (المحوّل: ${donation.senderName})' : ''}\n'
        'المختار: ${donation.itemTitle}\n'
        'العدد: ${donation.quantity} $unitAr\n'
        'الوجهة: ${donation.restaurantName}\n'
        'المبلغ: ${donation.totalAmount.toStringAsFixed(0)} ${donation.currency}\n'
        'رمز المرجع: ${donation.referenceCode}'
        '${donation.note.isNotEmpty ? '\nملاحظة: ${donation.note}' : ''}';
    _notifyAdmins(
      'تحويل تبرع جديد (${donation.referenceCode}) 💰',
      fullDetail,
      'admin_iban',
    );
    await _persist();
    TelegramNotifier.notify(
      event: 'iban_donation',
      title: 'تبرع جديد عبر الآيبان بانتظار التأكيد',
      message: fullDetail,
    );
    return donation;
  }

  @override
  Future<List<IbanDonation>> getIbanDonations({String? userId}) async {
    if (userId == null) return List.unmodifiable(_ibanDonations);
    return _ibanDonations.where((d) => d.donorUserId == userId).toList();
  }

  @override
  Future<void> confirmIbanDonation(
    String donationId, {
    bool publishAsSuspendedListing = true,
  }) async {
    final idx = _ibanDonations.indexWhere((d) => d.id == donationId);
    if (idx == -1) return;
    final d = _ibanDonations[idx];
    final now = DateTime.now();
    _ibanDonations[idx] = d.copyWith(
      status: IbanDonationStatus.confirmed,
      confirmedAt: now,
    );

    if (publishAsSuspendedListing && _restaurants.isNotEmpty) {
      final rest = _restaurants.firstWhere(
        (r) => r.id == d.restaurantId,
        orElse: () => _restaurants.firstWhere(
          (r) => r.isActive,
          orElse: () => _restaurants.first,
        ),
      );
      _listings.insert(
        0,
        FoodListing(
          id: _uuid.v4(),
          restaurantId: rest.id,
          restaurantName: rest.name,
          restaurantAddress: rest.address,
          restaurantDistrict: rest.district,
          lat: rest.lat,
          lng: rest.lng,
          title: '${d.itemTitle} (وجبة معلّقة)',
          description:
              'تبرع كريم عبر الآيبان (${d.referenceCode}) — وجبات مدفوعة بالكامل للمحتاجين.',
          category: 'cooked',
          allergens: '',
          quantity: d.unit == 'whole_batch' ? 1 : d.quantity,
          remainingQty: d.unit == 'whole_batch' ? 1 : d.quantity,
          unit: d.unit,
          type: ListingType.suspended,
          pickupStart: now,
          pickupEnd: now.add(const Duration(hours: 6)),
          expiresAt: now.add(const Duration(hours: 6)),
          status: ListingStatus.available,
          safetyConfirmed: true,
          createdAt: now,
        ),
      );
    }

    _notifications.insert(
      0,
      ZadNotification(
        id: _uuid.v4(),
        userId: d.donorUserId,
        title: 'تم تأكيد تبرعك بالآيبان 💚',
        body:
            'جزاك الله خيراً! تم تأكيد ${d.referenceCode} ونشر ${d.itemTitle} كوجبات معلّقة للمحتاجين.',
        type: 'iban_confirmed',
        createdAt: now,
      ),
    );
    await _persist();
  }

  @override
  Future<void> rejectIbanDonation(String donationId) async {
    final idx = _ibanDonations.indexWhere((d) => d.id == donationId);
    if (idx != -1) {
      _ibanDonations[idx] =
          _ibanDonations[idx].copyWith(status: IbanDonationStatus.rejected);
      await _persist();
    }
  }

  @override
  Future<List<CharityCampaign>> getCampaigns() async =>
      List.unmodifiable(_campaigns);

  @override
  Future<CharityCampaign> createCampaign(CharityCampaign campaign) async {
    _campaigns.insert(0, campaign);
    await _persist();
    return campaign;
  }

  @override
  Future<void> uploadCampaignProof({
    required String campaignId,
    String? proofImagePath,
    required String proofNote,
  }) async {
    final idx = _campaigns.indexWhere((c) => c.id == campaignId);
    if (idx == -1) return;
    final c = _campaigns[idx];
    final now = DateTime.now();
    _campaigns[idx] = c.copyWith(
      status: CampaignStatus.completed,
      proofImagePath: proofImagePath ?? c.proofImagePath,
      proofNote: proofNote.trim(),
      completedAt: c.completedAt ?? now,
    );

    // Notify every unique confirmed contributor with proof of completion!
    final donorIds = _campaignContributions
        .where((cc) =>
            cc.campaignId == campaignId &&
            cc.status == IbanDonationStatus.confirmed)
        .map((cc) => cc.donorUserId)
        .toSet();
    for (final uid in donorIds) {
      _notifications.insert(
        0,
        ZadNotification(
          id: _uuid.v4(),
          userId: uid,
          title: 'تم تنفيذ الحالة ${c.caseCode} بفضل الله 💚',
          body: '${c.title}: $proofNote',
          type: 'campaign_proof',
          createdAt: now,
        ),
      );
    }
    await _persist();
  }

  @override
  Future<CampaignContribution> submitCampaignContribution(
      CampaignContribution contribution) async {
    _campaignContributions.insert(0, contribution);
    final cmpDetail =
        'المتبرع: ${contribution.donorName} (${contribution.isAnonymous ? "مخفي للعامة" : "ظاهر"})'
        '${contribution.senderName.isNotEmpty ? ' — المحوّل: ${contribution.senderName}' : ''}\n'
        'الحملة: ${contribution.campaignCaseCode} — ${contribution.campaignTitle}\n'
        'المبلغ: ${contribution.amount.toStringAsFixed(0)} ${contribution.currency}\n'
        'رمز المرجع: ${contribution.referenceCode}'
        '${contribution.note.isNotEmpty ? '\nملاحظة: ${contribution.note}' : ''}';
    _notifyAdmins(
      'تحويل حملة ${contribution.campaignCaseCode} (${contribution.referenceCode}) 💚',
      cmpDetail,
      'admin_campaign',
    );
    await _persist();
    TelegramNotifier.notify(
      event: 'campaign_contribution',
      title: 'مساهمة جديدة في حملة ${contribution.campaignCaseCode}',
      message: cmpDetail,
    );
    return contribution;
  }

  @override
  Future<List<CampaignContribution>> getCampaignContributions({
    String? campaignId,
    String? userId,
  }) async {
    return _campaignContributions.where((cc) {
      if (campaignId != null && cc.campaignId != campaignId) return false;
      if (userId != null && cc.donorUserId != userId) return false;
      return true;
    }).toList();
  }

  @override
  Future<void> confirmCampaignContribution(String contributionId) async {
    final cIdx =
        _campaignContributions.indexWhere((cc) => cc.id == contributionId);
    if (cIdx == -1) return;
    final cc = _campaignContributions[cIdx];
    if (cc.status == IbanDonationStatus.confirmed) return;

    final now = DateTime.now();
    _campaignContributions[cIdx] = cc.copyWith(
      status: IbanDonationStatus.confirmed,
      confirmedAt: now,
    );

    final cmpIdx = _campaigns.indexWhere((c) => c.id == cc.campaignId);
    if (cmpIdx != -1) {
      final cmp = _campaigns[cmpIdx];
      final wasCompleted = cmp.isCompleted;
      final newRaised = cmp.raisedAmount + cc.amount;
      final nowCompleted = newRaised >= cmp.targetAmount;

      _campaigns[cmpIdx] = cmp.copyWith(
        raisedAmount: newRaised,
        status: nowCompleted ? CampaignStatus.completed : cmp.status,
        completedAt: nowCompleted ? (cmp.completedAt ?? now) : cmp.completedAt,
      );

      // Auto-publish suspended meals when a Restaurant Meal Drive hits 100%!
      if (!wasCompleted &&
          nowCompleted &&
          cmp.type == CampaignType.restaurantMeals &&
          cmp.mealCount > 0 &&
          _restaurants.isNotEmpty) {
        final rest = _restaurants.firstWhere(
          (r) => r.id == cmp.restaurantId,
          orElse: () => _restaurants.firstWhere(
            (r) => r.isActive,
            orElse: () => _restaurants.first,
          ),
        );
        _listings.insert(
          0,
          FoodListing(
            id: _uuid.v4(),
            restaurantId: rest.id,
            restaurantName: rest.name,
            restaurantAddress: rest.address,
            restaurantDistrict: rest.district,
            lat: rest.lat,
            lng: rest.lng,
            title: '${cmp.title} (حملة ${cmp.caseCode} مكتملة)',
            description:
                'وجبات معلّقة مجانية 100% بعد اكتمال حملة الخير ${cmp.caseCode} بمساهمة فاعلي الخير 💚',
            category: 'cooked',
            quantity: cmp.mealCount,
            remainingQty: cmp.mealCount,
            unit: 'portion',
            type: ListingType.suspended,
            pickupStart: now,
            pickupEnd: now.add(const Duration(hours: 8)),
            expiresAt: now.add(const Duration(hours: 8)),
            status: ListingStatus.available,
            safetyConfirmed: true,
            createdAt: now,
          ),
        );
      }
    }

    _notifications.insert(
      0,
      ZadNotification(
        id: _uuid.v4(),
        userId: cc.donorUserId,
        title: 'تم تأكيد مساهمتك (${cc.campaignCaseCode}) 💚',
        body:
            'جزاك الله خيراً! تم اعتماد مساهمتك بقيمة ${cc.amount.toStringAsFixed(0)} ${cc.currency} في «${cc.campaignTitle}».',
        type: 'campaign_confirmed',
        createdAt: now,
      ),
    );
    await _persist();
  }

  @override
  Future<void> rejectCampaignContribution(String contributionId) async {
    final cIdx =
        _campaignContributions.indexWhere((cc) => cc.id == contributionId);
    if (cIdx != -1) {
      _campaignContributions[cIdx] = _campaignContributions[cIdx]
          .copyWith(status: IbanDonationStatus.rejected);
      await _persist();
    }
  }

  @override
  Future<VerifiedClaimReceipt> verifyQrClaim({
    required String donorUserId,
    required String tokenOrPin,
  }) async {
    final cleaned = tokenOrPin.trim().replaceAll('#', '').replaceAll('-', '');
    final raw = tokenOrPin.trim();
    final rest = await getRestaurantForDonor(donorUserId);
    if (rest == null) throw ZadException('NOT_YOUR_RESTAURANT');

    final cIdx = _claims.indexWhere((c) =>
        c.qrToken == raw ||
        c.shortPin == cleaned ||
        c.claimCode.replaceAll('-', '').toUpperCase() == cleaned.toUpperCase());

    if (cIdx == -1) throw ZadException('INVALID_QR');
    final claim = _claims[cIdx];
    if (claim.restaurantId != rest.id) throw ZadException('NOT_YOUR_RESTAURANT');
    if (claim.status != ClaimStatus.pending) throw ZadException('INVALID_QR');
    if (DateTime.now().isAfter(claim.pickupEnd)) {
      throw ZadException('CLAIM_EXPIRED');
    }

    final now = DateTime.now();
    _claims[cIdx] = claim.copyWith(
      status: ClaimStatus.pickedUp,
      pickedUpAt: now,
    );

    final rIdx = _restaurants.indexWhere((r) => r.id == rest.id);
    if (rIdx != -1) {
      _restaurants[rIdx] = _restaurants[rIdx].copyWith(
        totalMealsDonated:
            _restaurants[rIdx].totalMealsDonated + claim.qtyClaimed,
      );
    }

    // Reset consecutive no-shows for the user on successful pickup
    final uIdx = _users.indexWhere((u) => u.id == claim.userId);
    if (uIdx != -1) {
      _users[uIdx] = _users[uIdx].copyWith(
        consecutiveNoShows: 0,
        trustScore: min(100, _users[uIdx].trustScore + 5),
      );
    }

    _pushNotif(
      userId: claim.userId,
      title: 'بالعافية! تم تأكيد الاستلام 💚',
      body: 'تم استلام #${claim.claimCode} من ${claim.restaurantName}.',
      type: 'picked_up',
    );
    _notifyAdmins(
      'تم تسليم طلب #${claim.claimCode} ✅',
      '${claim.restaurantName} سلّم ${claim.qtyClaimed} (${claim.listingTitle}) إلى ${claim.recipientName}',
      'admin_pickup',
    );
    await _persist();

    // Return ONLY anonymous info!
    return VerifiedClaimReceipt(
      claimCode: claim.claimCode,
      listingTitle: claim.listingTitle,
      qtyClaimed: claim.qtyClaimed,
      unit: claim.unit,
      verifiedAt: now,
    );
  }

  @override
  Future<List<ZadNotification>> getNotifications(String userId) async {
    return _notifications.where((n) => n.userId == userId).toList();
  }

  @override
  Future<void> markNotificationsRead(String userId) async {
    for (var i = 0; i < _notifications.length; i++) {
      if (_notifications[i].userId == userId) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
      }
    }
    await _persist();
  }

  @override
  Future<void> sendBroadcastNotification({
    required List<String> roles,
    required String title,
    required String body,
  }) async {
    final now = DateTime.now();
    for (final u in _users) {
      if (!u.isBanned && roles.contains(u.role.name)) {
        _notifications.insert(
          0,
          ZadNotification(
            id: 'bc-${now.millisecondsSinceEpoch}-${u.id}',
            userId: u.id,
            title: title,
            body: body,
            type: 'broadcast',
            createdAt: now,
          ),
        );
      }
    }
    await _persist();
  }

  @override
  void subscribeNotifications(
    String userId,
    void Function(ZadNotification n) onNew,
  ) {}

  @override
  void unsubscribeNotifications() {}

  @override
  Future<void> submitReport(ZadReport report) async {
    _reports.insert(0, report);
    await _persist();
    TelegramNotifier.notify(
      event: 'new_report',
      title: 'بلاغ جديد في زاد',
      message: '⚠️ السبب: ${report.reason}\n📝 ${report.details}',
    );
  }

  @override
  Future<List<ZadReport>> getReports() async => List.unmodifiable(_reports);

  @override
  Future<void> updateReportStatus(String reportId, ReportStatus status) async {
    final idx = _reports.indexWhere((r) => r.id == reportId);
    if (idx != -1) {
      _reports[idx] = _reports[idx].copyWith(status: status);
      await _persist();
    }
  }

  @override
  Future<List<ZadUser>> getAllUsers() async => List.unmodifiable(_users);

  @override
  Future<void> setRestaurantActive(String restaurantId, bool isActive) async {
    final idx = _restaurants.indexWhere((r) => r.id == restaurantId);
    if (idx != -1) {
      _restaurants[idx] = _restaurants[idx].copyWith(isActive: isActive);
      final ownerIdx =
          _users.indexWhere((u) => u.id == _restaurants[idx].userId);
      if (ownerIdx != -1) {
        _users[ownerIdx] = _users[ownerIdx].copyWith(
          isVerified: isActive,
          phoneVerified: isActive ? true : _users[ownerIdx].phoneVerified,
        );
        if (isActive) {
          _pushNotif(
            userId: _users[ownerIdx].id,
            title: 'تم توثيق واعتماد مطعمك ✓',
            body: 'أصبح ${_restaurants[idx].name} مطعماً موثّقاً ويمكنك النشر الآن.',
            type: 'verified',
          );
        }
      }
      await _persist();
    }
  }

  @override
  Future<void> verifyProxyUser(
      String userId, bool verified, int newQuota) async {
    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx != -1) {
      _users[idx] = _users[idx].copyWith(
        role: verified ? UserRole.proxy : UserRole.beneficiary,
        isVerified: verified ? true : _users[idx].isVerified,
        phoneVerified: verified ? true : _users[idx].phoneVerified,
        weeklyQuota: newQuota,
        proxyApplicationPending: false,
      );
      if (verified) {
        _pushNotif(
          userId: userId,
          title: 'تمت ترقية وتوثيق حسابك كوسيط خير ✓',
          body: 'رصيدك الآن $newQuota حصة أسبوعياً.',
          type: 'verified',
        );
      }
      await _persist();
    }
  }

  @override
  Future<void> setUserVerified(String userId, bool verified) async {
    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx != -1) {
      _users[idx] = _users[idx].copyWith(
        isVerified: verified,
        phoneVerified: verified ? true : _users[idx].phoneVerified,
      );
      if (verified) {
        _pushNotif(
          userId: userId,
          title: 'تم تأكيد رقمك وتوثيق حسابك ✓',
          body: 'حصل حسابك على شارة التوثيق الرسمية من إدارة زاد ويمكنك الحجز الآن.',
          type: 'verified',
        );
      }
      await _persist();
    }
  }

  @override
  Future<void> setUserWeeklyQuota(String userId, int newQuota) async {
    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx != -1) {
      _users[idx] = _users[idx].copyWith(weeklyQuota: newQuota.clamp(1, 500));
      await _persist();
    }
  }

  @override
  Future<void> setUserBanned(String userId, bool banned) async {
    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx != -1) {
      _users[idx] = _users[idx].copyWith(isBanned: banned);
      await _persist();
    }
  }

  @override
  Future<void> adminCompleteClaim(String claimId) async {
    final cIdx = _claims.indexWhere((c) => c.id == claimId);
    if (cIdx == -1) return;
    final claim = _claims[cIdx];
    if (claim.status != ClaimStatus.pending) return;
    final now = DateTime.now();
    _claims[cIdx] = claim.copyWith(status: ClaimStatus.pickedUp, pickedUpAt: now);
    final rIdx = _restaurants.indexWhere((r) => r.id == claim.restaurantId);
    if (rIdx != -1) {
      _restaurants[rIdx] = _restaurants[rIdx].copyWith(
        totalMealsDonated:
            _restaurants[rIdx].totalMealsDonated + claim.qtyClaimed,
      );
    }
    await _persist();
  }

  @override
  Future<void> adminCancelClaim(String claimId) async {
    await cancelClaim(claimId);
  }

  @override
  Future<void> adminClaimForUser({
    required String targetUserId,
    required String listingId,
    required int qty,
    bool autoComplete = false,
  }) async {
    final lIdx = _listings.indexWhere((l) => l.id == listingId);
    if (lIdx == -1) throw ZadException('LISTING_UNAVAILABLE');
    final listing = _listings[lIdx];
    if (listing.remainingQty < qty || qty < 1) {
      throw ZadException('INSUFFICIENT_QUANTITY');
    }
    final u = _users.firstWhere((e) => e.id == targetUserId);
    final now = DateTime.now();
    final newRem = listing.remainingQty - qty;
    _listings[lIdx] = listing.copyWith(
      remainingQty: newRem,
      status: newRem == 0
          ? (autoComplete ? ListingStatus.completed : ListingStatus.reserved)
          : listing.status,
    );
    final claim = FoodClaim(
      id: _uuid.v4(),
      claimCode: 'CLM-${1000 + _rng.nextInt(9000)}',
      shortPin: '${100000 + _rng.nextInt(900000)}',
      listingId: listing.id,
      listingTitle: listing.title,
      restaurantId: listing.restaurantId,
      restaurantName: listing.restaurantName,
      restaurantAddress: listing.restaurantAddress,
      lat: listing.lat,
      lng: listing.lng,
      userId: u.id,
      recipientName: u.name,
      recipientPhone: u.phone,
      recipientRole: u.role,
      recipientIsVerifiedProxy: u.role == UserRole.proxy && u.isVerified,
      qtyClaimed: qty,
      unit: listing.unit,
      qrToken: _uuid.v4().replaceAll('-', ''),
      status: autoComplete ? ClaimStatus.pickedUp : ClaimStatus.pending,
      claimedAt: now,
      pickedUpAt: autoComplete ? now : null,
      pickupEnd: listing.pickupEnd,
    );
    _claims.insert(0, claim);
    if (autoComplete) {
      final rIdx = _restaurants.indexWhere((r) => r.id == listing.restaurantId);
      if (rIdx != -1) {
        _restaurants[rIdx] = _restaurants[rIdx].copyWith(
          totalMealsDonated: _restaurants[rIdx].totalMealsDonated + qty,
        );
      }
    }
    await _persist();
  }
}

/// Live Zero-Cost Serverless Supabase Repository
class SupabaseZadRepository implements ZadRepository {
  SupabaseClient get _db => Supabase.instance.client;
  RealtimeChannel? _notifChannel;

  Future<void> _pushUserNotif(
    String userId,
    String title,
    String body, [
    String type = 'info',
  ]) async {
    try {
      await _db.rpc('push_notification', params: {
        'p_user_id': userId,
        'p_title': title,
        'p_body': body,
        'p_type': type,
      });
    } catch (_) {}
  }

  Future<void> _broadcastNotif(
    List<String> roles,
    String title,
    String body, [
    String type = 'info',
  ]) async {
    try {
      await _db.rpc('broadcast_notification', params: {
        'p_roles': roles,
        'p_title': title,
        'p_body': body,
        'p_type': type,
      });
    } catch (_) {}
  }

  @override
  void subscribeNotifications(
    String userId,
    void Function(ZadNotification n) onNew,
  ) {
    unsubscribeNotifications();
    try {
      _notifChannel = _db
          .channel('zad_notifs_$userId')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'notifications',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: userId,
            ),
            callback: (payload) {
              try {
                final rec = payload.newRecord;
                if (rec.isNotEmpty) {
                  onNew(ZadNotification.fromJson(rec));
                }
              } catch (_) {}
            },
          )
          .subscribe();
    } catch (_) {}
  }

  @override
  void unsubscribeNotifications() {
    if (_notifChannel != null) {
      try {
        _db.removeChannel(_notifChannel!);
      } catch (_) {}
      _notifChannel = null;
    }
  }

  @override
  bool get isDemoMode => false;

  @override
  Future<void> init() async {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseAnonKey,
    );
  }

  @override
  Future<ZadUser?> restoreSession() async {
    final user = _db.auth.currentUser;
    if (user == null) return null;
    final data =
        await _db.from('profiles').select().eq('id', user.id).maybeSingle();
    if (data == null) return null;
    return ZadUser.fromJson(data);
  }

  String _phoneToAuthEmail(String raw) {
    final normalized = normalizePhoneNumber(raw);
    if (normalized.contains('@')) return normalized.toLowerCase();
    final digits = normalized.replaceAll(RegExp(r'[^0-9]'), '');
    return 'p$digits@zad.local';
  }

  @override
  Future<ZadUser> login({
    required String email,
    required String password,
  }) async {
    final res = await _db.auth.signInWithPassword(
      email: _phoneToAuthEmail(email),
      password: password,
    );
    final uid = res.user?.id;
    if (uid == null) throw ZadException('INVALID_CREDENTIALS');
    final data = await _db.from('profiles').select().eq('id', uid).single();
    return ZadUser.fromJson(data);
  }

  @override
  Future<ZadUser> register({
    required String name,
    String email = '',
    required String phone,
    required String password,
    required UserRole role,
    String district = '',
    String? restaurantName,
    String? restaurantAddress,
    double? restaurantLat,
    double? restaurantLng,
  }) async {
    final normalizedPhone = normalizePhoneNumber(phone);
    final digitsOnly = normalizedPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.length < 8) {
      throw ZadException('INVALID_PHONE');
    }

    final authEmail = email.trim().isNotEmpty
        ? email.trim().toLowerCase()
        : _phoneToAuthEmail(normalizedPhone);
    final AuthResponse res;
    try {
      res = await _db.auth.signUp(
        email: authEmail,
        password: password,
      );
    } on AuthException catch (e) {
      final lower = e.message.toLowerCase();
      if (lower.contains('already registered') ||
          lower.contains('already exists')) {
        throw ZadException('PHONE_ALREADY_EXISTS');
      }
      throw ZadException(e.message);
    }
    final uid = res.user?.id;
    if (uid == null) throw ZadException('REGISTER_FAILED');
    if (res.session == null) {
      throw ZadException(
        'يرجى تعطيل Confirm email في Supabase (Authentication -> Sign In / Providers) ثم حفظ التغييرات.',
      );
    }

    final verifyCode = '${100000 + Random().nextInt(900000)}';
    final profileData = {
      'id': uid,
      'name': name.trim(),
      'phone': normalizedPhone,
      'email': email.trim().toLowerCase(),
      'role': role.name,
      'district': district.trim(),
      'weekly_quota': 7,
      'phone_verified': false,
      'phone_verification_code': verifyCode,
    };
    try {
      await _db.from('profiles').insert(profileData);
    } on PostgrestException catch (e) {
      if (e.code == '23505') throw ZadException('PHONE_ALREADY_EXISTS');
      throw ZadException(e.message);
    }

    if (role == UserRole.donor) {
      await _db.from('restaurants').insert({
        'user_id': uid,
        'name': (restaurantName?.trim().isNotEmpty ?? false)
            ? restaurantName!.trim()
            : name.trim(),
        'address': (restaurantAddress?.trim().isNotEmpty ?? false)
            ? restaurantAddress!.trim()
            : district.trim(),
        'district': district.trim(),
        'lat': restaurantLat ?? AppConfig.defaultLat,
        'lng': restaurantLng ?? AppConfig.defaultLng,
      });
      TelegramNotifier.notify(
        event: 'new_restaurant',
        title: 'مطعم جديد بانتظار الاعتماد',
        message:
            '🍽️ ${restaurantName ?? name}\n👤 ${name.trim()}\n📞 $normalizedPhone\n📍 $district\n🔑 كود التحقق: $verifyCode',
      );
      _broadcastNotif(
        ['admin'],
        'مطعم جديد بانتظار الاعتماد 🍽️',
        '${restaurantName ?? name} ($normalizedPhone) — الكود: $verifyCode',
        'new_restaurant',
      );
    } else {
      final roleAr = role == UserRole.proxy ? 'وسيط خير' : 'مستفيد';
      TelegramNotifier.notify(
        event: 'new_user',
        title: 'حساب جديد ($roleAr)',
        message:
            '👤 ${name.trim()}\n📞 $normalizedPhone\n🏷️ الدور: $roleAr\n🔑 كود التحقق: $verifyCode',
      );
      _broadcastNotif(
        ['admin'],
        'حساب جديد ($roleAr) 👤',
        '${name.trim()} ($normalizedPhone) — الكود: $verifyCode',
        'new_user',
      );
    }

    final fetched = await _db.from('profiles').select().eq('id', uid).single();
    return ZadUser.fromJson(fetched);
  }

  @override
  Future<ZadUser> switchDemoRole(UserRole role) async {
    throw UnsupportedError('Demo role switcher is disabled in live Supabase mode.');
  }

  @override
  Future<void> logout() => _db.auth.signOut();

  @override
  Future<void> deleteAccount(String userId) async {
    TelegramNotifier.notify(
      event: 'account_deleted',
      title: 'حذف حساب مستخدم',
      message: '🗑️ قام المستخدم بحذف حسابه نهائياً ($userId)',
    );
    await _db.rpc('delete_my_account');
    await _db.auth.signOut();
  }

  @override
  Future<ZadUser> acceptSafetyConsent(String userId) async {
    final data = await _db
        .from('profiles')
        .update({'safety_accepted_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', userId)
        .select()
        .single();
    return ZadUser.fromJson(data);
  }

  @override
  Future<ZadUser> updateProfile({
    required String userId,
    String? name,
    String? district,
    String? language,
  }) async {
    final updates = <String, dynamic>{};
    if (name != null) updates['name'] = name;
    if (district != null) updates['district'] = district;
    if (language != null) updates['language'] = language;
    final data = await _db
        .from('profiles')
        .update(updates)
        .eq('id', userId)
        .select()
        .single();
    return ZadUser.fromJson(data);
  }

  @override
  Future<ZadUser> updatePhoneNumber({
    required String userId,
    required String newPhone,
  }) async {
    final normalized = normalizePhoneNumber(newPhone);
    final newCode = '${100000 + Random().nextInt(900000)}';
    try {
      final data = await _db
          .from('profiles')
          .update({
            'phone': normalized,
            'phone_verified': false,
            'is_verified': false,
            'phone_verification_code': newCode,
          })
          .eq('id', userId)
          .select()
          .single();
      final updated = ZadUser.fromJson(data);
      TelegramNotifier.notify(
        event: 'phone_changed',
        title: 'تعديل رقم هاتف مستخدم',
        message:
            '👤 ${updated.name}\n📞 الرقم الجديد: $normalized\n🔑 كود التحقق الجديد: $newCode',
      );
      return updated;
    } on PostgrestException catch (e) {
      if (e.code == '23505') throw ZadException('PHONE_ALREADY_EXISTS');
      throw ZadException(e.message);
    }
  }

  @override
  Future<ZadUser?> getUserById(String userId) async {
    final data =
        await _db.from('profiles').select().eq('id', userId).maybeSingle();
    return data == null ? null : ZadUser.fromJson(data);
  }

  @override
  Future<ZadUser> submitProxyVerification(String userId, String note) async {
    final data = await _db
        .from('profiles')
        .update({
          'proxy_application_note': note.trim(),
          'proxy_application_pending': true,
        })
        .eq('id', userId)
        .select()
        .single();
    final u = ZadUser.fromJson(data);
    TelegramNotifier.notify(
      event: 'proxy_request',
      title: 'طلب ترقية لوسيط خير جديد',
      message: '🤝 ${u.name} (${u.phone})\n📝 $note',
    );
    _broadcastNotif(
      ['admin'],
      'طلب ترقية لوسيط خير 🤝',
      '${u.name} (${u.phone}) طلب ترقية حسابه: $note',
      'proxy_request',
    );
    return u;
  }

  @override
  Future<List<FoodListing>> getListings() async {
    final rows = await _db
        .from('food_listings')
        .select('*, restaurants(*)')
        .order('created_at', ascending: false);
    return (rows as List)
        .map((e) => FoodListing.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<Restaurant>> getRestaurants() async {
    final rows =
        await _db.from('restaurants').select().order('created_at', ascending: false);
    return (rows as List)
        .map((e) => Restaurant.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<Restaurant?> getRestaurantForDonor(String userId) async {
    final row = await _db
        .from('restaurants')
        .select()
        .eq('user_id', userId)
        .maybeSingle();
    return row == null ? null : Restaurant.fromJson(row);
  }

  @override
  Future<Restaurant> upsertRestaurant(Restaurant restaurant) async {
    final row = await _db
        .from('restaurants')
        .upsert({
          'id': restaurant.id,
          'user_id': restaurant.userId,
          'name': restaurant.name,
          'address': restaurant.address,
          'district': restaurant.district,
          'lat': restaurant.lat,
          'lng': restaurant.lng,
          'default_pickup_start': restaurant.defaultPickupStart,
          'default_pickup_end': restaurant.defaultPickupEnd,
        })
        .select()
        .single();
    return Restaurant.fromJson(row);
  }

  @override
  Future<FoodListing> createListing(FoodListing listing) async {
    final row = await _db
        .from('food_listings')
        .insert({
          'restaurant_id': listing.restaurantId,
          'title': listing.title,
          'description': listing.description,
          'category': listing.category,
          'allergens': listing.allergens,
          'image_urls': listing.imagePaths,
          'quantity': listing.quantity,
          'remaining_qty': listing.remainingQty,
          'unit': listing.unit,
          'max_per_claim': listing.maxPerClaim,
          'type': listing.type.name,
          'pickup_start': listing.pickupStart.toUtc().toIso8601String(),
          'pickup_end': listing.pickupEnd.toUtc().toIso8601String(),
          'expires_at': listing.expiresAt.toUtc().toIso8601String(),
          'safety_confirmed': listing.safetyConfirmed,
        })
        .select('*, restaurants(*)')
        .single();
    final created = FoodListing.fromJson(row);
    TelegramNotifier.notify(
      event: 'new_listing',
      title: 'تم نشر وجبة / فائض جديد 🍽️',
      message:
          '🏪 ${created.restaurantName}\n🥘 ${created.title}\n📦 الكمية: ${created.quantity} (${created.unit})\n🏷️ النوع: ${created.type == ListingType.suspended ? "وجبة معلّقة" : "تبرع مجاني"}',
    );
    final districtText = created.restaurantDistrict.trim().isNotEmpty
        ? ' (${created.restaurantDistrict.trim()})'
        : '';
    final alertBody =
        '${created.restaurantName}$districtText — ${created.title} (${created.quantity})';
    _broadcastNotif(
      ['beneficiary', 'proxy', 'admin'],
      'وجبة جديدة متاحة الآن 🍽️',
      alertBody,
      'new_listing',
    );
    PushNotificationService.sendRolePush(
      roles: ['beneficiary', 'proxy'],
      title: 'وجبة جديدة متاحة الآن 🍽️',
      body: alertBody,
      event: 'new_listing',
    );
    return created;
  }

  @override
  Future<void> closeListing(String listingId) async {
    await _db
        .from('food_listings')
        .update({'remaining_qty': 0, 'status': 'completed'}).eq('id', listingId);
  }

  @override
  Future<void> extendListing(String listingId, Duration extra) async {
    final row = await _db
        .from('food_listings')
        .select('expires_at, remaining_qty')
        .eq('id', listingId)
        .single();
    final existing =
        DateTime.tryParse((row['expires_at'] ?? '').toString())?.toLocal() ??
            DateTime.now();
    final baseEnd = existing.isAfter(DateTime.now()) ? existing : DateTime.now();
    final newEndUtc = baseEnd.add(extra).toUtc().toIso8601String();
    final rem = (row['remaining_qty'] as num?)?.toInt() ?? 0;
    await _db.from('food_listings').update({
      'pickup_end': newEndUtc,
      'expires_at': newEndUtc,
      if (rem > 0) 'status': 'available',
    }).eq('id', listingId);
  }

  @override
  Future<FoodClaim> claimListing({
    required String userId,
    required String listingId,
    required int qty,
  }) async {
    try {
      final res = await _db.rpc(
        'claim_food_listing',
        params: {'p_listing_id': listingId, 'p_qty': qty},
      );
      final claimId = (res as Map<String, dynamic>)['id'] as String;
      final row = await _db
          .from('claims')
          .select('*, food_listings(*, restaurants(*))')
          .eq('id', claimId)
          .single();
      final claim = FoodClaim.fromJson(row);
      TelegramNotifier.notify(
        event: 'new_claim',
        title: 'حجز وجبة جديد (#${claim.claimCode})',
        message:
            '🏪 ${claim.restaurantName}\n🥘 ${claim.listingTitle}\n📦 الكمية: ${claim.qtyClaimed} (${claim.unit})',
      );
      _pushUserNotif(
        userId,
        'تذكرتك جاهزة (#${claim.claimCode}) 🎫',
        'تم حجز ${claim.qtyClaimed} من ${claim.listingTitle} لدى ${claim.restaurantName}.',
        'claim_created',
      );
      _broadcastNotif(
        ['admin'],
        'حجز وجبة جديد (#${claim.claimCode})',
        '${claim.restaurantName} — ${claim.listingTitle} (${claim.qtyClaimed})',
        'admin_claim',
      );
      return claim;
    } on PostgrestException catch (e) {
      throw ZadException(e.message);
    }
  }

  @override
  Future<void> cancelClaim(String claimId) async {
    await _db.rpc('cancel_claim', params: {'p_claim_id': claimId});
    TelegramNotifier.notify(
      event: 'claim_cancelled',
      title: 'إلغاء حجز وجبة',
      message: '↩️ تم إلغاء الحجز وإعادة الكمية للرصيد المتاح.',
    );
  }

  @override
  Future<List<FoodClaim>> getMyClaims(String userId) async {
    final rows = await _db
        .from('claims')
        .select('*, food_listings(*, restaurants(*))')
        .eq('user_id', userId)
        .order('claimed_at', ascending: false);
    return (rows as List)
        .map((e) => FoodClaim.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<FoodClaim>> getClaimsForRestaurant(String restaurantId) async {
    final rows = await _db
        .from('claims')
        .select('id, claim_code, listing_id, qty_claimed, status, claimed_at, picked_up_at, food_listings!inner(*, restaurants(*))')
        .eq('food_listings.restaurant_id', restaurantId)
        .order('claimed_at', ascending: false);
    return (rows as List)
        .map((e) => FoodClaim.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<FoodClaim>> getAllClaims() async {
    final rows = await _db
        .from('claims')
        .select('*, food_listings(*, restaurants(*)), profiles(name, phone, role, is_verified)')
        .order('claimed_at', ascending: false);
    return (rows as List)
        .map((e) => FoodClaim.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<IbanConfig> getIbanConfig() async {
    final row = await _db
        .from('app_settings')
        .select('value')
        .eq('key', 'iban_config')
        .maybeSingle();
    if (row == null || row['value'] == null) return const IbanConfig();
    return IbanConfig.fromJson(row['value'] as Map<String, dynamic>);
  }

  @override
  Future<void> saveIbanConfig(IbanConfig config) async {
    await _db.from('app_settings').upsert({
      'key': 'iban_config',
      'value': config.toJson(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  @override
  Future<IbanDonation> submitIbanDonation(IbanDonation donation) async {
    final row = await _db
        .from('iban_donations')
        .insert({
          'reference_code': donation.referenceCode,
          'donor_user_id': donation.donorUserId,
          'donor_name': donation.donorName,
          'donor_role': donation.donorRole.name,
          'restaurant_id': donation.restaurantId,
          'restaurant_name': donation.restaurantName,
          'item_title': donation.itemTitle,
          'unit': donation.unit,
          'quantity': donation.quantity,
          'unit_price': donation.unitPrice,
          'total_amount': donation.totalAmount,
          'currency': donation.currency,
          'sender_name': donation.senderName,
          'note': donation.note,
          'receipt_image_path': donation.receiptImagePath,
        })
        .select()
        .single();
    TelegramNotifier.notify(
      event: 'iban_donation',
      title: 'تحويل تبرع جديد (${donation.referenceCode})',
      message:
          'المتبرع: ${donation.donorName}'
          '${donation.senderName.isNotEmpty ? ' (المحوّل: ${donation.senderName})' : ''}\n'
          'المختار: ${donation.itemTitle} — العدد: ${donation.quantity} (${donation.unit})\n'
          'الوجهة: ${donation.restaurantName}\n'
          'المبلغ: ${donation.totalAmount.toStringAsFixed(0)} ${donation.currency}\n'
          'رمز المرجع: ${donation.referenceCode}'
          '${donation.note.isNotEmpty ? '\nملاحظة: ${donation.note}' : ''}',
    );
    return IbanDonation.fromJson(row);
  }

  @override
  Future<List<IbanDonation>> getIbanDonations({String? userId}) async {
    final query = _db.from('iban_donations').select();
    final rows = userId != null
        ? await query
            .eq('donor_user_id', userId)
            .order('created_at', ascending: false)
        : await query.order('created_at', ascending: false);
    return (rows as List)
        .map((e) => IbanDonation.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> confirmIbanDonation(
    String donationId, {
    bool publishAsSuspendedListing = true,
  }) async {
    final row = await _db
        .from('iban_donations')
        .update({
          'status': 'confirmed',
          'confirmed_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', donationId)
        .select()
        .single();
    final d = IbanDonation.fromJson(row);
    if (publishAsSuspendedListing && d.restaurantId != null) {
      final now = DateTime.now();
      await _db.from('food_listings').insert({
        'restaurant_id': d.restaurantId,
        'title': '${d.itemTitle} (وجبة معلّقة)',
        'description': 'تبرع كريم عبر الآيبان (${d.referenceCode})',
        'category': 'cooked',
        'quantity': d.unit == 'whole_batch' ? 1 : d.quantity,
        'remaining_qty': d.unit == 'whole_batch' ? 1 : d.quantity,
        'unit': d.unit,
        'type': 'suspended',
        'pickup_start': now.toUtc().toIso8601String(),
        'pickup_end': now.add(const Duration(hours: 6)).toUtc().toIso8601String(),
        'expires_at': now.add(const Duration(hours: 6)).toUtc().toIso8601String(),
        'safety_confirmed': true,
      });
    }
  }

  @override
  Future<void> rejectIbanDonation(String donationId) async {
    await _db
        .from('iban_donations')
        .update({'status': 'rejected'}).eq('id', donationId);
  }

  @override
  Future<List<CharityCampaign>> getCampaigns() async {
    final rows = await _db
        .from('charity_campaigns')
        .select()
        .order('is_urgent', ascending: false)
        .order('created_at', ascending: false);
    return (rows as List)
        .map((e) => CharityCampaign.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<CharityCampaign> createCampaign(CharityCampaign campaign) async {
    final row = await _db
        .from('charity_campaigns')
        .insert({
          'case_code': campaign.caseCode,
          'title': campaign.title,
          'description': campaign.description,
          'type': campaign.type.name,
          'target_amount': campaign.targetAmount,
          'raised_amount': campaign.raisedAmount,
          'currency': campaign.currency,
          'is_urgent': campaign.isUrgent,
          'restaurant_id': campaign.restaurantId,
          'restaurant_name': campaign.restaurantName,
          'meal_count': campaign.mealCount,
          'status': campaign.status.name,
        })
        .select()
        .single();
    final created = CharityCampaign.fromJson(row);
    TelegramNotifier.notify(
      event: 'new_campaign',
      title: 'حملة خير جديدة (${created.caseCode})',
      message:
          '💚 ${created.title}\n🎯 الهدف: ${created.targetAmount.toStringAsFixed(0)} ${created.currency}',
    );
    _broadcastNotif(
      ['beneficiary', 'proxy', 'donor'],
      'حملة خير جديدة (${created.caseCode}) 💚',
      '${created.title} — الهدف: ${created.targetAmount.toStringAsFixed(0)} ${created.currency}',
      'new_campaign',
    );
    return created;
  }

  @override
  Future<void> uploadCampaignProof({
    required String campaignId,
    String? proofImagePath,
    required String proofNote,
  }) async {
    await _db.from('charity_campaigns').update({
      'status': 'completed',
      'proof_image_path': proofImagePath,
      'proof_note': proofNote.trim(),
      'completed_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', campaignId);
  }

  @override
  Future<CampaignContribution> submitCampaignContribution(
      CampaignContribution contribution) async {
    final row = await _db
        .from('campaign_contributions')
        .insert({
          'campaign_id': contribution.campaignId,
          'campaign_title': contribution.campaignTitle,
          'campaign_case_code': contribution.campaignCaseCode,
          'reference_code': contribution.referenceCode,
          'donor_user_id': contribution.donorUserId,
          'donor_name': contribution.donorName,
          'donor_role': contribution.donorRole.name,
          'is_anonymous': contribution.isAnonymous,
          'amount': contribution.amount,
          'currency': contribution.currency,
          'sender_name': contribution.senderName,
          'note': contribution.note,
          'receipt_image_path': contribution.receiptImagePath,
        })
        .select()
        .single();
    TelegramNotifier.notify(
      event: 'campaign_contribution',
      title: 'تحويل حملة ${contribution.campaignCaseCode} (${contribution.referenceCode})',
      message:
          'المتبرع: ${contribution.donorName} (${contribution.isAnonymous ? "مخفي" : "ظاهر"})'
          '${contribution.senderName.isNotEmpty ? ' — المحوّل: ${contribution.senderName}' : ''}\n'
          'الحملة: ${contribution.campaignCaseCode} — ${contribution.campaignTitle}\n'
          'المبلغ: ${contribution.amount.toStringAsFixed(0)} ${contribution.currency}\n'
          'رمز المرجع: ${contribution.referenceCode}'
          '${contribution.note.isNotEmpty ? '\nملاحظة: ${contribution.note}' : ''}',
    );
    return CampaignContribution.fromJson(row);
  }

  @override
  Future<List<CampaignContribution>> getCampaignContributions({
    String? campaignId,
    String? userId,
  }) async {
    var query = _db.from('campaign_contributions').select();
    if (campaignId != null) query = query.eq('campaign_id', campaignId);
    if (userId != null) query = query.eq('donor_user_id', userId);
    final rows = await query.order('created_at', ascending: false);
    return (rows as List)
        .map((e) => CampaignContribution.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> confirmCampaignContribution(String contributionId) async {
    final ccRow = await _db
        .from('campaign_contributions')
        .update({
          'status': 'confirmed',
          'confirmed_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', contributionId)
        .select()
        .single();
    final cc = CampaignContribution.fromJson(ccRow);
    _pushUserNotif(
      cc.donorUserId,
      'تم تأكيد مساهمتك (${cc.campaignCaseCode}) 💚',
      'جزاك الله خيراً! تم اعتماد مساهمتك في «${cc.campaignTitle}».',
      'campaign_confirmed',
    );

    final cmpRow = await _db
        .from('charity_campaigns')
        .select()
        .eq('id', cc.campaignId)
        .single();
    final cmp = CharityCampaign.fromJson(cmpRow);
    final newRaised = cmp.raisedAmount + cc.amount;
    final nowCompleted = newRaised >= cmp.targetAmount;

    await _db.from('charity_campaigns').update({
      'raised_amount': newRaised,
      'status': nowCompleted ? 'completed' : cmp.status.name,
      if (nowCompleted) 'completed_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', cmp.id);

    if (!cmp.isCompleted &&
        nowCompleted &&
        cmp.type == CampaignType.restaurantMeals &&
        cmp.mealCount > 0 &&
        cmp.restaurantId != null) {
      final now = DateTime.now();
      await _db.from('food_listings').insert({
        'restaurant_id': cmp.restaurantId,
        'title': '${cmp.title} (${cmp.caseCode})',
        'description': 'وجبات معلّقة مجانية بعد اكتمال الحملة ${cmp.caseCode}',
        'category': 'cooked',
        'quantity': cmp.mealCount,
        'remaining_qty': cmp.mealCount,
        'unit': 'portion',
        'type': 'suspended',
        'pickup_start': now.toUtc().toIso8601String(),
        'pickup_end': now.add(const Duration(hours: 8)).toUtc().toIso8601String(),
        'expires_at': now.add(const Duration(hours: 8)).toUtc().toIso8601String(),
        'safety_confirmed': true,
      });
    }
  }

  @override
  Future<void> rejectCampaignContribution(String contributionId) async {
    await _db
        .from('campaign_contributions')
        .update({'status': 'rejected'}).eq('id', contributionId);
  }

  @override
  Future<VerifiedClaimReceipt> verifyQrClaim({
    required String donorUserId,
    required String tokenOrPin,
  }) async {
    try {
      final res = await _db.rpc(
        'verify_qr_claim',
        params: {'p_token_or_pin': tokenOrPin.trim()},
      ) as Map<String, dynamic>;
      final receipt = VerifiedClaimReceipt(
        claimCode: res['claim_code'] as String,
        listingTitle: res['listing_title'] as String,
        qtyClaimed: res['qty_claimed'] as int,
        unit: (res['unit'] ?? 'portion') as String,
        verifiedAt: DateTime.now(),
      );
      TelegramNotifier.notify(
        event: 'pickup_completed',
        title: 'تم تسليم طلب بنجاح (#${receipt.claimCode}) ✅',
        message:
            '🥘 ${receipt.listingTitle}\n📦 الكمية المسلمة: ${receipt.qtyClaimed} (${receipt.unit})',
      );
      return receipt;
    } on PostgrestException catch (e) {
      throw ZadException(e.message);
    }
  }

  @override
  Future<List<ZadNotification>> getNotifications(String userId) async {
    final rows = await _db
        .from('notifications')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return (rows as List)
        .map((e) => ZadNotification.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> markNotificationsRead(String userId) async {
    await _db
        .from('notifications')
        .update({'is_read': true}).eq('user_id', userId);
  }

  @override
  Future<void> sendBroadcastNotification({
    required List<String> roles,
    required String title,
    required String body,
  }) async {
    await _db.rpc('broadcast_notification', params: {
      'p_roles': roles,
      'p_title': title,
      'p_body': body,
      'p_type': 'broadcast',
    });
    PushNotificationService.sendRolePush(
      roles: roles,
      title: title,
      body: body,
      event: 'admin_broadcast',
    );
    TelegramNotifier.notify(
      event: 'admin_broadcast',
      title: '📢 تنبيه جماعي تم إرساله',
      message: '👥 الفئة: ${roles.join(', ')}\n📌 $title\n📝 $body',
    );
  }

  @override
  Future<void> submitReport(ZadReport report) async {
    await _db.from('reports').insert({
      'reporter_id': report.reporterId,
      'listing_id': report.listingId,
      'reason': report.reason,
      'details': report.details,
    });
    TelegramNotifier.notify(
      event: 'new_report',
      title: 'بلاغ جديد في زاد',
      message: '⚠️ ${report.reason}\n${report.details}',
    );
    _broadcastNotif(
      ['admin'],
      'بلاغ جديد ⚠️',
      '${report.reason}: ${report.details}',
      'new_report',
    );
  }

  @override
  Future<List<ZadReport>> getReports() async {
    final rows =
        await _db.from('reports').select().order('created_at', ascending: false);
    return (rows as List)
        .map((e) => ZadReport.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> updateReportStatus(String reportId, ReportStatus status) async {
    await _db
        .from('reports')
        .update({'status': status.name}).eq('id', reportId);
  }

  @override
  Future<List<ZadUser>> getAllUsers() async {
    final rows =
        await _db.from('profiles').select().order('created_at', ascending: false);
    return (rows as List)
        .map((e) => ZadUser.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> setRestaurantActive(String restaurantId, bool isActive) async {
    final row = await _db
        .from('restaurants')
        .update({'is_active': isActive})
        .eq('id', restaurantId)
        .select('user_id, name')
        .single();
    final ownerId = row['user_id'] as String?;
    final restName = (row['name'] ?? '') as String;
    if (ownerId != null && isActive) {
      await _db.from('profiles').update({
        'is_verified': true,
        'phone_verified': true,
      }).eq('id', ownerId);
      _pushUserNotif(
        ownerId,
        'تم اعتماد وتوثيق مطعمك ✓',
        'أصبح $restName مطعماً معتمداً ويمكنك نشر الوجبات الآن.',
        'verified',
      );
    }
    TelegramNotifier.notify(
      event: 'restaurant_status',
      title: isActive ? 'تم اعتماد وتوثيق مطعم ✅' : 'تم إيقاف مطعم ⏸️',
      message: '🍽️ $restName',
    );
  }

  @override
  Future<void> verifyProxyUser(
      String userId, bool verified, int newQuota) async {
    final row = await _db
        .from('profiles')
        .update({
          'role': verified ? 'proxy' : 'beneficiary',
          if (verified) 'is_verified': true,
          if (verified) 'phone_verified': true,
          'weekly_quota': newQuota,
          'proxy_application_pending': false,
        })
        .eq('id', userId)
        .select('name, phone')
        .single();
    _pushUserNotif(
      userId,
      verified
          ? 'تمت ترقية حسابك إلى وسيط خير ✓'
          : 'تحديث بخصوص طلب وسيط الخير',
      verified
          ? 'مبارك! أصبح حسابك وسيط خير موثّق برصيد $newQuota حصة أسبوعياً.'
          : 'لم يتم اعتماد طلب الترقية حالياً، ويمكنك الاستمرار بحسابك كمستفيد.',
      'verified',
    );
    TelegramNotifier.notify(
      event: 'proxy_verified',
      title: verified ? 'تم ترقية وتوثيق وسيط خير ✅' : 'تم رفض/إيقاف وسيط ⏸️',
      message: '🤝 ${row['name']} (${row['phone']}) — الحصة: $newQuota/أسبوع',
    );
  }

  @override
  Future<void> setUserVerified(String userId, bool verified) async {
    final row = await _db
        .from('profiles')
        .update({
          'is_verified': verified,
          if (verified) 'phone_verified': true,
        })
        .eq('id', userId)
        .select('name, phone')
        .single();
    if (verified) {
      _pushUserNotif(
        userId,
        'تم تأكيد رقمك وتوثيق حسابك ✓',
        'أصبح حسابك موثّقاً ويمكنك حجز الوجبات الآن.',
        'verified',
      );
    }
    TelegramNotifier.notify(
      event: 'user_verified',
      title: verified ? 'تم توثيق وتفعيل حساب ✅' : 'تم إلغاء توثيق حساب ⏸️',
      message: '👤 ${row['name']} (${row['phone']})',
    );
  }

  @override
  Future<void> setUserWeeklyQuota(String userId, int newQuota) async {
    final safe = newQuota.clamp(1, 500);
    final row = await _db
        .from('profiles')
        .update({'weekly_quota': safe})
        .eq('id', userId)
        .select('name, phone')
        .single();
    _pushUserNotif(
      userId,
      'تم تحديث رصيدك الأسبوعي 📊',
      'أصبح الحد الأسبوعي لحسابك الآن $safe حصة.',
      'quota',
    );
    TelegramNotifier.notify(
      event: 'quota_updated',
      title: 'تم تعديل الحد الأسبوعي لحساب',
      message: '👤 ${row['name']} (${row['phone']})\n📊 الحد الجديد: $safe حصة/أسبوع',
    );
  }

  @override
  Future<void> setUserBanned(String userId, bool banned) async {
    await _db.from('profiles').update({'is_banned': banned}).eq('id', userId);
  }

  @override
  Future<void> adminCompleteClaim(String claimId) async {
    try {
      await _db.rpc('admin_complete_claim', params: {'p_claim_id': claimId});
      TelegramNotifier.notify(
        event: 'admin_pickup_completed',
        title: 'تم تأكيد التسليم عبر الإدارة ✅',
        message: '🛡️ تم قبول وتسليم الطلب نيابةً عن المطعم/المستفيد.',
      );
    } on PostgrestException catch (e) {
      throw ZadException(e.message);
    }
  }

  @override
  Future<void> adminCancelClaim(String claimId) async {
    try {
      await _db.rpc('admin_cancel_claim', params: {'p_claim_id': claimId});
      TelegramNotifier.notify(
        event: 'admin_claim_cancelled',
        title: 'تم إلغاء طلب عبر الإدارة ↩️',
        message: '🛡️ تم إلغاء الطلب وإعادة الكمية للمتاح.',
      );
    } on PostgrestException catch (e) {
      throw ZadException(e.message);
    }
  }

  @override
  Future<void> adminClaimForUser({
    required String targetUserId,
    required String listingId,
    required int qty,
    bool autoComplete = false,
  }) async {
    try {
      final res = await _db.rpc('admin_claim_for_user', params: {
        'p_target_user_id': targetUserId,
        'p_listing_id': listingId,
        'p_qty': qty,
        'p_auto_complete': autoComplete,
      });
      final code = (res is Map ? res['claim_code'] : '') ?? '';
      _pushUserNotif(
        targetUserId,
        autoComplete
            ? 'تم تسليم وجبة لحسابك (#$code) ✅'
            : 'تم حجز وجبة لحسابك (#$code) 🎫',
        'قامت الإدارة بتنفيذ الطلب لحسابك (الكمية: $qty).',
        'admin_claim',
      );
      TelegramNotifier.notify(
        event: 'admin_claim_for_user',
        title: autoComplete
            ? 'تسليم وجبة عبر الإدارة (#$code) ✅'
            : 'حجز وجبة عبر الإدارة (#$code) 🎫',
        message: '📦 الكمية: $qty\n🛡️ تم التنفيذ نيابةً عن المستخدم من لوحة الإدارة.',
      );
    } on PostgrestException catch (e) {
      throw ZadException(e.message);
    }
  }
}
