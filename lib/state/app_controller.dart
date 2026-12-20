import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/config/app_config.dart';
import '../data/zad_repository.dart';
import '../models/zad_models.dart';
import '../services/realtime_notification_service.dart';

class AppController extends ChangeNotifier {
  static const _kOnboardingKey = 'zad_onboarding_done';
  static const _kLangKey = 'zad_lang_code';

  final ZadRepository repo;

  AppController(this.repo);

  bool initialized = false;
  bool onboardingDone = false;
  bool isGuest = false;
  String languageCode = 'ar';
  ZadUser? currentUser;
  Restaurant? donorRestaurant;

  List<FoodListing> listings = [];
  List<Restaurant> restaurants = [];
  List<FoodClaim> myClaims = [];
  List<FoodClaim> donorClaims = [];
  List<FoodClaim> allClaims = [];
  List<ZadNotification> notifications = [];
  List<ZadReport> reports = [];
  List<ZadUser> allUsers = [];
  List<IbanDonation> myIbanDonations = [];
  List<IbanDonation> allIbanDonations = [];
  List<CharityCampaign> campaigns = [];
  List<CampaignContribution> allCampaignContributions = [];
  IbanConfig ibanConfig = const IbanConfig();

  double userLat = AppConfig.defaultLat;
  double userLng = AppConfig.defaultLng;
  bool busy = false;

  bool get isDemoMode => repo.isDemoMode;

  List<FoodClaim> get activePendingClaims => myClaims
      .where((c) =>
          c.status == ClaimStatus.pending &&
          c.pickupEnd.isAfter(DateTime.now()))
      .toList();

  FoodClaim? get activePendingClaim =>
      activePendingClaims.isEmpty ? null : activePendingClaims.first;

  int get unreadNotificationsCount =>
      notifications.where((n) => !n.isRead).length;

  int get weeklyUsedQuota {
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    return myClaims
        .where((c) =>
            (c.status == ClaimStatus.pending ||
                c.status == ClaimStatus.pickedUp) &&
            c.claimedAt.isAfter(weekAgo))
        .length;
  }

  int get weeklyRemainingQuota {
    final total = currentUser?.weeklyQuota ?? 7;
    return max(0, total - weeklyUsedQuota);
  }

  Future<void> bootstrap() async {
    await RealtimeNotificationService.init();
    await repo.init();
    final prefs = await SharedPreferences.getInstance();
    onboardingDone = prefs.getBool(_kOnboardingKey) ?? false;
    languageCode = prefs.getString(_kLangKey) ?? 'ar';
    try {
      currentUser = await repo.restoreSession();
      if (currentUser != null) {
        languageCode = currentUser!.language;
        await refreshAll();
      }
    } catch (_) {
      currentUser = null;
    }
    _tryFetchLocation();
    initialized = true;
    notifyListeners();
  }

  Future<void> _tryFetchLocation() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return;
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.always ||
          perm == LocationPermission.whileInUse) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 6),
          ),
        );
        userLat = pos.latitude;
        userLng = pos.longitude;
        notifyListeners();
      }
    } catch (_) {
      // Fallback gracefully to default coordinates
    }
  }

  double distanceKm(double lat, double lng) {
    final meters = Geolocator.distanceBetween(userLat, userLng, lat, lng);
    return meters / 1000.0;
  }

  Future<void> completeOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kOnboardingKey, true);
    onboardingDone = true;
    notifyListeners();
  }

  Future<void> setLanguage(String code) async {
    languageCode = code;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLangKey, code);
    if (currentUser != null) {
      currentUser = await repo.updateProfile(
        userId: currentUser!.id,
        language: code,
      );
    }
    notifyListeners();
  }

  Future<void> enterGuestMode() async {
    isGuest = true;
    onboardingDone = true;
    listings = await repo.getListings();
    restaurants = await repo.getRestaurants();
    campaigns = await repo.getCampaigns();
    allCampaignContributions = await repo.getCampaignContributions();
    ibanConfig = await repo.getIbanConfig();
    notifyListeners();
  }

  void exitGuestMode() {
    isGuest = false;
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    busy = true;
    notifyListeners();
    try {
      isGuest = false;
      currentUser = await repo.login(email: email, password: password);
      await refreshAll();
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> register({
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
    busy = true;
    notifyListeners();
    try {
      isGuest = false;
      currentUser = await repo.register(
        name: name,
        email: email,
        phone: phone,
        password: password,
        role: role,
        district: district,
        restaurantName: restaurantName,
        restaurantAddress: restaurantAddress,
        restaurantLat: restaurantLat,
        restaurantLng: restaurantLng,
      );
      await refreshAll();
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> switchDemoRole(UserRole role) async {
    isGuest = false;
    currentUser = await repo.switchDemoRole(role);
    onboardingDone = true;
    await refreshAll();
    notifyListeners();
  }

  Future<void> logout() async {
    await repo.logout();
    isGuest = false;
    currentUser = null;
    donorRestaurant = null;
    myClaims = [];
    notifications = [];
    notifyListeners();
  }

  Future<void> deleteMyAccount() async {
    if (currentUser == null) return;
    await repo.deleteAccount(currentUser!.id);
    isGuest = false;
    currentUser = null;
    donorRestaurant = null;
    myClaims = [];
    notifications = [];
    notifyListeners();
  }

  Future<void> updatePhoneNumber(String newPhone) async {
    if (currentUser == null) return;
    currentUser = await repo.updatePhoneNumber(
      userId: currentUser!.id,
      newPhone: newPhone,
    );
    notifyListeners();
  }

  Future<bool> reloadCurrentUser() async {
    if (currentUser == null) return false;
    final fresh = await repo.getUserById(currentUser!.id);
    if (fresh != null) {
      currentUser = fresh;
      await refreshAll();
      return fresh.phoneVerified;
    }
    return false;
  }

  Future<void> acceptSafetyConsent() async {
    if (currentUser == null) return;
    currentUser = await repo.acceptSafetyConsent(currentUser!.id);
    notifyListeners();
  }

  Future<void> updateProfile({String? name, String? district}) async {
    if (currentUser == null) return;
    currentUser = await repo.updateProfile(
      userId: currentUser!.id,
      name: name,
      district: district,
    );
    notifyListeners();
  }

  Future<void> submitProxyVerification(String note) async {
    if (currentUser == null) return;
    currentUser = await repo.submitProxyVerification(currentUser!.id, note);
    notifyListeners();
  }

  Future<void> refreshAll() async {
    final user = currentUser;
    if (user == null) {
      if (isGuest) {
        listings = await repo.getListings();
        restaurants = await repo.getRestaurants();
        campaigns = await repo.getCampaigns();
        allCampaignContributions = await repo.getCampaignContributions();
        ibanConfig = await repo.getIbanConfig();
        notifyListeners();
      }
      return;
    }
    listings = await repo.getListings();
    restaurants = await repo.getRestaurants();
    notifications = await repo.getNotifications(user.id);
    ibanConfig = await repo.getIbanConfig();
    myIbanDonations = await repo.getIbanDonations(userId: user.id);
    campaigns = await repo.getCampaigns();
    allCampaignContributions = await repo.getCampaignContributions();

    if (user.role == UserRole.beneficiary || user.role == UserRole.proxy) {
      myClaims = await repo.getMyClaims(user.id);
    } else if (user.role == UserRole.donor) {
      donorRestaurant = await repo.getRestaurantForDonor(user.id);
      if (donorRestaurant != null) {
        donorClaims = await repo.getClaimsForRestaurant(donorRestaurant!.id);
      }
    } else if (user.role == UserRole.admin) {
      allUsers = await repo.getAllUsers();
      reports = await repo.getReports();
      allClaims = await repo.getAllClaims();
      allIbanDonations = await repo.getIbanDonations();
    }
    notifyListeners();
  }

  Future<void> saveIbanConfig(IbanConfig config) async {
    await repo.saveIbanConfig(config);
    ibanConfig = config;
    notifyListeners();
  }

  Future<IbanDonation> submitIbanDonation(IbanDonation donation) async {
    final created = await repo.submitIbanDonation(donation);
    await refreshAll();
    return created;
  }

  Future<void> confirmIbanDonation(String donationId,
      {bool publish = true}) async {
    await repo.confirmIbanDonation(
      donationId,
      publishAsSuspendedListing: publish,
    );
    await refreshAll();
  }

  Future<void> rejectIbanDonation(String donationId) async {
    await repo.rejectIbanDonation(donationId);
    await refreshAll();
  }

  List<CampaignContribution> confirmedContributorsFor(String campaignId) =>
      allCampaignContributions
          .where((cc) =>
              cc.campaignId == campaignId &&
              cc.status == IbanDonationStatus.confirmed)
          .toList();

  int pendingTransfersCountFor(String campaignId) => allCampaignContributions
      .where((cc) =>
          cc.campaignId == campaignId &&
          cc.status == IbanDonationStatus.pending)
      .length;

  List<CampaignContribution> get myCampaignContributions =>
      allCampaignContributions
          .where((cc) => cc.donorUserId == currentUser?.id)
          .toList();

  Future<CharityCampaign> createCampaign(CharityCampaign campaign) async {
    final created = await repo.createCampaign(campaign);
    await refreshAll();
    return created;
  }

  Future<void> uploadCampaignProof({
    required String campaignId,
    String? proofImagePath,
    required String proofNote,
  }) async {
    await repo.uploadCampaignProof(
      campaignId: campaignId,
      proofImagePath: proofImagePath,
      proofNote: proofNote,
    );
    await refreshAll();
  }

  Future<CampaignContribution> submitCampaignContribution(
      CampaignContribution contribution) async {
    final created = await repo.submitCampaignContribution(contribution);
    await refreshAll();
    return created;
  }

  Future<void> confirmCampaignContribution(String contributionId) async {
    await repo.confirmCampaignContribution(contributionId);
    await refreshAll();
  }

  Future<void> rejectCampaignContribution(String contributionId) async {
    await repo.rejectCampaignContribution(contributionId);
    await refreshAll();
  }

  Future<FoodClaim> claimListing(String listingId, int qty) async {
    final claim = await repo.claimListing(
      userId: currentUser!.id,
      listingId: listingId,
      qty: qty,
    );
    await refreshAll();
    return claim;
  }

  Future<void> cancelClaim(String claimId) async {
    await repo.cancelClaim(claimId);
    await refreshAll();
  }

  Future<FoodListing> publishListing(FoodListing listing) async {
    final created = await repo.createListing(listing);
    await refreshAll();
    return created;
  }

  Future<void> closeListing(String listingId) async {
    await repo.closeListing(listingId);
    await refreshAll();
  }

  Future<VerifiedClaimReceipt> verifyQrClaim(String tokenOrPin) async {
    final receipt = await repo.verifyQrClaim(
      donorUserId: currentUser!.id,
      tokenOrPin: tokenOrPin,
    );
    await refreshAll();
    return receipt;
  }

  Future<void> saveRestaurant(Restaurant updated) async {
    donorRestaurant = await repo.upsertRestaurant(updated);
    await refreshAll();
  }

  Future<void> submitReport({
    String? listingId,
    String? listingTitle,
    required String reason,
    required String details,
  }) async {
    if (currentUser == null) return;
    await repo.submitReport(
      ZadReport(
        id: 'rep-${DateTime.now().millisecondsSinceEpoch}',
        reporterId: currentUser!.id,
        reporterName: currentUser!.name,
        listingId: listingId,
        listingTitle: listingTitle,
        reason: reason,
        details: details,
        createdAt: DateTime.now(),
      ),
    );
    await refreshAll();
  }

  Future<void> approveRestaurant(String restaurantId, bool active) async {
    await repo.setRestaurantActive(restaurantId, active);
    await refreshAll();
  }

  Future<void> verifyProxy(String userId, bool verified, int quota) async {
    await repo.verifyProxyUser(userId, verified, quota);
    await refreshAll();
  }

  Future<void> setUserVerified(String userId, bool verified) async {
    await repo.setUserVerified(userId, verified);
    await refreshAll();
  }

  Future<void> toggleBanUser(String userId, bool banned) async {
    await repo.setUserBanned(userId, banned);
    await refreshAll();
  }

  Future<void> markAllNotificationsRead() async {
    if (currentUser == null) return;
    await repo.markNotificationsRead(currentUser!.id);
    notifications = await repo.getNotifications(currentUser!.id);
    notifyListeners();
  }

  Future<void> resolveReport(String reportId) async {
    await repo.updateReportStatus(reportId, ReportStatus.resolved);
    await refreshAll();
  }
}
