import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/config/app_config.dart';
import '../data/zad_repository.dart';
import '../models/zad_models.dart';
import '../services/push_notification_service.dart';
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
  bool hasUserLocation = false;
  bool locatingUser = false;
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

  Future<T> _safe<T>(Future<T> Function() task, T fallback) async {
    try {
      return await task().timeout(const Duration(seconds: 10));
    } catch (_) {
      return fallback;
    }
  }

  void _bindLiveNotifications() {
    final u = currentUser;
    if (u == null) {
      repo.unsubscribeNotifications();
      return;
    }
    repo.subscribeNotifications(u.id, (n) {
      if (notifications.any((e) => e.id == n.id)) return;
      notifications = [n, ...notifications];
      RealtimeNotificationService.showLiveAlert(
        title: n.title,
        body: n.body,
        isAdminAlert: u.role == UserRole.admin,
      );
      if (n.type == 'new_listing') {
        refreshAll();
      }
      notifyListeners();
    });
  }

  Future<void> bootstrap() async {
    await _safe(() => RealtimeNotificationService.init(), null);
    await _safe(
      () => PushNotificationService.init(onIncomingPush: () => refreshAll()),
      null,
    );
    await _safe(() => repo.init(), null);
    final prefs = await SharedPreferences.getInstance();
    onboardingDone = prefs.getBool(_kOnboardingKey) ?? false;
    languageCode = prefs.getString(_kLangKey) ?? 'ar';
    try {
      currentUser = await repo
          .restoreSession()
          .timeout(const Duration(seconds: 10));
      if (currentUser != null) {
        languageCode = currentUser!.language;
        await refreshAll();
        _bindLiveNotifications();
        PushNotificationService.syncRoleTopics(currentUser!.role);
      } else {
        PushNotificationService.syncRoleTopics(null);
      }
    } catch (_) {
      currentUser = null;
    }
    initialized = true;
    notifyListeners();
  }

  double distanceKm(double lat, double lng) {
    final meters = Geolocator.distanceBetween(userLat, userLng, lat, lng);
    return meters / 1000.0;
  }

  /// On-demand location enablement for any user (never called automatically at launch).
  Future<bool> enableUserLocation() async {
    if (locatingUser) return hasUserLocation;
    locatingUser = true;
    notifyListeners();
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return false;
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.whileInUse ||
          perm == LocationPermission.always) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
          ),
        ).timeout(const Duration(seconds: 10));
        userLat = pos.latitude;
        userLng = pos.longitude;
        hasUserLocation = true;
        return true;
      }
      return false;
    } catch (_) {
      return false;
    } finally {
      locatingUser = false;
      notifyListeners();
    }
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
    notifyListeners();
    await refreshAll();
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
      _bindLiveNotifications();
      PushNotificationService.syncRoleTopics(currentUser?.role);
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
      _bindLiveNotifications();
      PushNotificationService.syncRoleTopics(currentUser?.role);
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
    _bindLiveNotifications();
    PushNotificationService.syncRoleTopics(currentUser?.role);
    notifyListeners();
  }

  Future<void> logout() async {
    repo.unsubscribeNotifications();
    await repo.logout();
    PushNotificationService.syncRoleTopics(null);
    isGuest = false;
    currentUser = null;
    donorRestaurant = null;
    myClaims = [];
    notifications = [];
    notifyListeners();
  }

  Future<void> deleteMyAccount() async {
    if (currentUser == null) return;
    repo.unsubscribeNotifications();
    await repo.deleteAccount(currentUser!.id);
    PushNotificationService.syncRoleTopics(null);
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
        await Future.wait([
          _safe(() => repo.getListings(), listings).then((v) => listings = v),
          _safe(() => repo.getRestaurants(), restaurants)
              .then((v) => restaurants = v),
          _safe(() => repo.getCampaigns(), campaigns)
              .then((v) => campaigns = v),
          _safe(() => repo.getCampaignContributions(), allCampaignContributions)
              .then((v) => allCampaignContributions = v),
          _safe(() => repo.getIbanConfig(), ibanConfig)
              .then((v) => ibanConfig = v),
        ]);
        notifyListeners();
      }
      return;
    }

    final tasks = <Future<void>>[
      _safe(() => repo.getListings(), listings).then((v) => listings = v),
      _safe(() => repo.getRestaurants(), restaurants)
          .then((v) => restaurants = v),
      _safe(() => repo.getNotifications(user.id), notifications)
          .then((v) => notifications = v),
      _safe(() => repo.getIbanConfig(), ibanConfig).then((v) => ibanConfig = v),
      _safe(() => repo.getIbanDonations(userId: user.id), myIbanDonations)
          .then((v) => myIbanDonations = v),
      _safe(() => repo.getCampaigns(), campaigns).then((v) => campaigns = v),
      _safe(() => repo.getCampaignContributions(), allCampaignContributions)
          .then((v) => allCampaignContributions = v),
    ];

    if (user.role == UserRole.beneficiary || user.role == UserRole.proxy) {
      tasks.add(
        _safe(() => repo.getMyClaims(user.id), myClaims)
            .then((v) => myClaims = v),
      );
    } else if (user.role == UserRole.donor) {
      tasks.add(
        _safe(() => repo.getRestaurantForDonor(user.id), donorRestaurant)
            .then((r) async {
          donorRestaurant = r;
          if (r != null) {
            donorClaims = await _safe(
              () => repo.getClaimsForRestaurant(r.id),
              donorClaims,
            );
          }
        }),
      );
    } else if (user.role == UserRole.admin) {
      tasks.addAll([
        _safe(() => repo.getAllUsers(), allUsers).then((v) => allUsers = v),
        _safe(() => repo.getReports(), reports).then((v) => reports = v),
        _safe(() => repo.getAllClaims(), allClaims).then((v) => allClaims = v),
        _safe(() => repo.getIbanDonations(), allIbanDonations)
            .then((v) => allIbanDonations = v),
      ]);
    }

    await Future.wait(tasks);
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

  Future<void> extendListing(
    String listingId, {
    Duration extra = const Duration(hours: 1),
  }) async {
    await repo.extendListing(listingId, extra);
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

  Future<void> setUserWeeklyQuota(String userId, int newQuota) async {
    await repo.setUserWeeklyQuota(userId, newQuota);
    await refreshAll();
  }

  Future<void> adminCompleteClaim(String claimId) async {
    await repo.adminCompleteClaim(claimId);
    await refreshAll();
  }

  Future<void> adminCancelClaim(String claimId) async {
    await repo.adminCancelClaim(claimId);
    await refreshAll();
  }

  Future<void> adminClaimForUser({
    required String targetUserId,
    required String listingId,
    required int qty,
    bool autoComplete = false,
  }) async {
    await repo.adminClaimForUser(
      targetUserId: targetUserId,
      listingId: listingId,
      qty: qty,
      autoComplete: autoComplete,
    );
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

  Future<void> sendBroadcastNotification({
    required List<String> roles,
    required String title,
    required String body,
  }) async {
    await repo.sendBroadcastNotification(
      roles: roles,
      title: title,
      body: body,
    );
    await refreshAll();
  }

  Future<void> resolveReport(String reportId) async {
    await repo.updateReportStatus(reportId, ReportStatus.resolved);
    await refreshAll();
  }
}
