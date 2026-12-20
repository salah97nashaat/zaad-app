enum UserRole { beneficiary, proxy, donor, admin }

enum ListingType { free, suspended }

enum ListingStatus { available, reserved, completed, expired }

enum ClaimStatus { pending, pickedUp, cancelled, noShow }

enum ReportStatus { open, reviewed, resolved }

enum IbanDonationStatus { pending, confirmed, rejected }

enum CampaignType { restaurantMeals, familyNeed, project }

enum CampaignStatus { active, completed, closed }

class ZadUser {
  final String id;
  final String name;
  final String phone;
  final String email;
  final UserRole role;
  final String district;
  final String language; // ar, tr, en
  final int weeklyQuota;
  final int trustScore;
  final int consecutiveNoShows;
  final DateTime? suspendedUntil;
  final bool isVerified;
  final bool phoneVerified;
  final String phoneVerificationCode;
  final bool isBanned;
  final String? proxyApplicationNote;
  final bool proxyApplicationPending;
  final bool safetyAccepted;
  final DateTime createdAt;

  const ZadUser({
    required this.id,
    required this.name,
    required this.phone,
    required this.email,
    required this.role,
    required this.district,
    this.language = 'ar',
    this.weeklyQuota = 7,
    this.trustScore = 100,
    this.consecutiveNoShows = 0,
    this.suspendedUntil,
    this.isVerified = false,
    this.phoneVerified = false,
    this.phoneVerificationCode = '',
    this.isBanned = false,
    this.proxyApplicationNote,
    this.proxyApplicationPending = false,
    this.safetyAccepted = false,
    required this.createdAt,
  });

  /// Unlimited per-claim by default (respects listing.remainingQty & optional listing.maxPerClaim)
  int get maxPerClaim => 9999;

  bool get isSuspended =>
      suspendedUntil != null && suspendedUntil!.isAfter(DateTime.now());

  ZadUser copyWith({
    String? name,
    String? phone,
    String? email,
    UserRole? role,
    String? district,
    String? language,
    int? weeklyQuota,
    int? trustScore,
    int? consecutiveNoShows,
    DateTime? suspendedUntil,
    bool clearSuspended = false,
    bool? isVerified,
    bool? phoneVerified,
    String? phoneVerificationCode,
    bool? isBanned,
    String? proxyApplicationNote,
    bool? proxyApplicationPending,
    bool? safetyAccepted,
  }) {
    return ZadUser(
      id: id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      role: role ?? this.role,
      district: district ?? this.district,
      language: language ?? this.language,
      weeklyQuota: weeklyQuota ?? this.weeklyQuota,
      trustScore: trustScore ?? this.trustScore,
      consecutiveNoShows: consecutiveNoShows ?? this.consecutiveNoShows,
      suspendedUntil:
          clearSuspended ? null : (suspendedUntil ?? this.suspendedUntil),
      isVerified: isVerified ?? this.isVerified,
      phoneVerified: phoneVerified ?? this.phoneVerified,
      phoneVerificationCode:
          phoneVerificationCode ?? this.phoneVerificationCode,
      isBanned: isBanned ?? this.isBanned,
      proxyApplicationNote: proxyApplicationNote ?? this.proxyApplicationNote,
      proxyApplicationPending:
          proxyApplicationPending ?? this.proxyApplicationPending,
      safetyAccepted: safetyAccepted ?? this.safetyAccepted,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'email': email,
        'role': role.name,
        'district': district,
        'language': language,
        'weekly_quota': weeklyQuota,
        'trust_score': trustScore,
        'consecutive_no_shows': consecutiveNoShows,
        'suspended_until': suspendedUntil?.toIso8601String(),
        'is_verified': isVerified,
        'phone_verified': phoneVerified,
        'phone_verification_code': phoneVerificationCode,
        'is_banned': isBanned,
        'proxy_application_note': proxyApplicationNote,
        'proxy_application_pending': proxyApplicationPending,
        'safety_accepted': safetyAccepted,
        'created_at': createdAt.toIso8601String(),
      };

  factory ZadUser.fromJson(Map<String, dynamic> json) => ZadUser(
        id: json['id'] as String,
        name: (json['name'] ?? '') as String,
        phone: (json['phone'] ?? '') as String,
        email: (json['email'] ?? '') as String,
        role: UserRole.values.firstWhere(
          (e) => e.name == json['role'],
          orElse: () => UserRole.beneficiary,
        ),
        district: (json['district'] ?? '') as String,
        language: (json['language'] ?? 'ar') as String,
        weeklyQuota: (json['weekly_quota'] ?? 7) as int,
        trustScore: (json['trust_score'] ?? 100) as int,
        consecutiveNoShows: (json['consecutive_no_shows'] ?? 0) as int,
        suspendedUntil: json['suspended_until'] != null
            ? DateTime.tryParse(json['suspended_until'] as String)
            : null,
        isVerified: (json['is_verified'] ?? false) as bool,
        phoneVerified: (json['phone_verified'] ?? false) as bool,
        phoneVerificationCode:
            (json['phone_verification_code'] ?? '') as String,
        isBanned: (json['is_banned'] ?? false) as bool,
        proxyApplicationNote: json['proxy_application_note'] as String?,
        proxyApplicationPending:
            (json['proxy_application_pending'] ?? false) as bool,
        safetyAccepted: (json['safety_accepted'] ??
                json['safety_accepted_at'] != null) as bool,
        createdAt: DateTime.tryParse((json['created_at'] ?? '') as String) ??
            DateTime.now(),
      );
}

class Restaurant {
  final String id;
  final String userId;
  final String name;
  final String address;
  final String district;
  final double lat;
  final double lng;
  final String defaultPickupStart;
  final String defaultPickupEnd;
  final bool isActive;
  final int totalMealsDonated;
  final DateTime createdAt;

  const Restaurant({
    required this.id,
    required this.userId,
    required this.name,
    required this.address,
    required this.district,
    required this.lat,
    required this.lng,
    this.defaultPickupStart = '20:00',
    this.defaultPickupEnd = '23:00',
    this.isActive = false,
    this.totalMealsDonated = 0,
    required this.createdAt,
  });

  Restaurant copyWith({
    String? name,
    String? address,
    String? district,
    double? lat,
    double? lng,
    String? defaultPickupStart,
    String? defaultPickupEnd,
    bool? isActive,
    int? totalMealsDonated,
  }) {
    return Restaurant(
      id: id,
      userId: userId,
      name: name ?? this.name,
      address: address ?? this.address,
      district: district ?? this.district,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      defaultPickupStart: defaultPickupStart ?? this.defaultPickupStart,
      defaultPickupEnd: defaultPickupEnd ?? this.defaultPickupEnd,
      isActive: isActive ?? this.isActive,
      totalMealsDonated: totalMealsDonated ?? this.totalMealsDonated,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'name': name,
        'address': address,
        'district': district,
        'lat': lat,
        'lng': lng,
        'default_pickup_start': defaultPickupStart,
        'default_pickup_end': defaultPickupEnd,
        'is_active': isActive,
        'total_meals_donated': totalMealsDonated,
        'created_at': createdAt.toIso8601String(),
      };

  factory Restaurant.fromJson(Map<String, dynamic> json) => Restaurant(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        name: (json['name'] ?? '') as String,
        address: (json['address'] ?? '') as String,
        district: (json['district'] ?? '') as String,
        lat: (json['lat'] as num?)?.toDouble() ?? 41.015137,
        lng: (json['lng'] as num?)?.toDouble() ?? 28.979530,
        defaultPickupStart: (json['default_pickup_start'] ?? '20:00') as String,
        defaultPickupEnd: (json['default_pickup_end'] ?? '23:00') as String,
        isActive: (json['is_active'] ?? false) as bool,
        totalMealsDonated: (json['total_meals_donated'] ?? 0) as int,
        createdAt: DateTime.tryParse((json['created_at'] ?? '') as String) ??
            DateTime.now(),
      );
}

class FoodListing {
  final String id;
  final String restaurantId;
  final String restaurantName;
  final String restaurantAddress;
  final String restaurantDistrict;
  final double lat;
  final double lng;
  final String title;
  final String description;
  final String category; // cooked | bakery | salads | sweets
  final String allergens;
  final List<String> imagePaths;
  final int quantity;
  final int remainingQty;
  final String unit; // portion | kg | liter | tray | whole_batch
  final int? maxPerClaim; // null = beneficiary can claim any qty or full amount
  final ListingType type;
  final DateTime pickupStart;
  final DateTime pickupEnd;
  final DateTime expiresAt;
  final ListingStatus status;
  final bool safetyConfirmed;
  final DateTime createdAt;

  const FoodListing({
    required this.id,
    required this.restaurantId,
    required this.restaurantName,
    required this.restaurantAddress,
    required this.restaurantDistrict,
    required this.lat,
    required this.lng,
    required this.title,
    required this.description,
    required this.category,
    this.allergens = '',
    this.imagePaths = const [],
    required this.quantity,
    required this.remainingQty,
    this.unit = 'portion',
    this.maxPerClaim,
    this.type = ListingType.free,
    required this.pickupStart,
    required this.pickupEnd,
    required this.expiresAt,
    this.status = ListingStatus.available,
    this.safetyConfirmed = true,
    required this.createdAt,
  });

  bool get isWholeBatch => unit == 'whole_batch';

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  bool get isClaimable =>
      status == ListingStatus.available && remainingQty > 0 && !isExpired;

  FoodListing copyWith({
    String? title,
    String? description,
    String? category,
    String? allergens,
    List<String>? imagePaths,
    int? quantity,
    int? remainingQty,
    String? unit,
    int? maxPerClaim,
    ListingType? type,
    DateTime? pickupStart,
    DateTime? pickupEnd,
    DateTime? expiresAt,
    ListingStatus? status,
  }) {
    return FoodListing(
      id: id,
      restaurantId: restaurantId,
      restaurantName: restaurantName,
      restaurantAddress: restaurantAddress,
      restaurantDistrict: restaurantDistrict,
      lat: lat,
      lng: lng,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      allergens: allergens ?? this.allergens,
      imagePaths: imagePaths ?? this.imagePaths,
      quantity: quantity ?? this.quantity,
      remainingQty: remainingQty ?? this.remainingQty,
      unit: unit ?? this.unit,
      maxPerClaim: maxPerClaim ?? this.maxPerClaim,
      type: type ?? this.type,
      pickupStart: pickupStart ?? this.pickupStart,
      pickupEnd: pickupEnd ?? this.pickupEnd,
      expiresAt: expiresAt ?? this.expiresAt,
      status: status ?? this.status,
      safetyConfirmed: safetyConfirmed,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'restaurant_id': restaurantId,
        'restaurant_name': restaurantName,
        'restaurant_address': restaurantAddress,
        'restaurant_district': restaurantDistrict,
        'lat': lat,
        'lng': lng,
        'title': title,
        'description': description,
        'category': category,
        'allergens': allergens,
        'image_urls': imagePaths,
        'quantity': quantity,
        'remaining_qty': remainingQty,
        'unit': unit,
        'max_per_claim': maxPerClaim,
        'type': type.name,
        'pickup_start': pickupStart.toIso8601String(),
        'pickup_end': pickupEnd.toIso8601String(),
        'expires_at': expiresAt.toIso8601String(),
        'status': status.name,
        'safety_confirmed': safetyConfirmed,
        'created_at': createdAt.toIso8601String(),
      };

  factory FoodListing.fromJson(Map<String, dynamic> json) {
    final rest = json['restaurants'] as Map<String, dynamic>?;
    return FoodListing(
      id: json['id'] as String,
      restaurantId: json['restaurant_id'] as String,
      restaurantName: (rest?['name'] ?? json['restaurant_name'] ?? '') as String,
      restaurantAddress:
          (rest?['address'] ?? json['restaurant_address'] ?? '') as String,
      restaurantDistrict:
          (rest?['district'] ?? json['restaurant_district'] ?? '') as String,
      lat: ((rest?['lat'] ?? json['lat']) as num?)?.toDouble() ?? 41.015137,
      lng: ((rest?['lng'] ?? json['lng']) as num?)?.toDouble() ?? 28.979530,
      title: (json['title'] ?? '') as String,
      description: (json['description'] ?? '') as String,
      category: (json['category'] ?? 'cooked') as String,
      allergens: (json['allergens'] ?? '') as String,
      imagePaths: ((json['image_urls'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      quantity: (json['quantity'] ?? 1) as int,
      remainingQty: (json['remaining_qty'] ?? 0) as int,
      unit: (json['unit'] ?? 'portion') as String,
      maxPerClaim: json['max_per_claim'] as int?,
      type: json['type'] == 'suspended'
          ? ListingType.suspended
          : ListingType.free,
      pickupStart: DateTime.tryParse((json['pickup_start'] ?? '') as String) ??
          DateTime.now(),
      pickupEnd: DateTime.tryParse((json['pickup_end'] ?? '') as String) ??
          DateTime.now().add(const Duration(hours: 2)),
      expiresAt: DateTime.tryParse((json['expires_at'] ?? '') as String) ??
          DateTime.now().add(const Duration(hours: 2)),
      status: ListingStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => ListingStatus.available,
      ),
      safetyConfirmed: (json['safety_confirmed'] ?? true) as bool,
      createdAt: DateTime.tryParse((json['created_at'] ?? '') as String) ??
          DateTime.now(),
    );
  }
}

class FoodClaim {
  final String id;
  final String claimCode; // #CLM-4082 (anonymous)
  final String shortPin; // 6-digit fallback code
  final String listingId;
  final String listingTitle;
  final String restaurantId;
  final String restaurantName;
  final String restaurantAddress;
  final double lat;
  final double lng;
  final String userId;
  final String recipientName;
  final String recipientPhone;
  final UserRole recipientRole;
  final bool recipientIsVerifiedProxy;
  final int qtyClaimed;
  final String unit;
  final String qrToken;
  final ClaimStatus status;
  final DateTime claimedAt;
  final DateTime? pickedUpAt;
  final DateTime pickupEnd;

  const FoodClaim({
    required this.id,
    required this.claimCode,
    required this.shortPin,
    required this.listingId,
    required this.listingTitle,
    required this.restaurantId,
    required this.restaurantName,
    required this.restaurantAddress,
    required this.lat,
    required this.lng,
    required this.userId,
    this.recipientName = '',
    this.recipientPhone = '',
    this.recipientRole = UserRole.beneficiary,
    this.recipientIsVerifiedProxy = false,
    required this.qtyClaimed,
    this.unit = 'portion',
    required this.qrToken,
    required this.status,
    required this.claimedAt,
    this.pickedUpAt,
    required this.pickupEnd,
  });

  FoodClaim copyWith({
    ClaimStatus? status,
    DateTime? pickedUpAt,
  }) {
    return FoodClaim(
      id: id,
      claimCode: claimCode,
      shortPin: shortPin,
      listingId: listingId,
      listingTitle: listingTitle,
      restaurantId: restaurantId,
      restaurantName: restaurantName,
      restaurantAddress: restaurantAddress,
      lat: lat,
      lng: lng,
      userId: userId,
      recipientName: recipientName,
      recipientPhone: recipientPhone,
      recipientRole: recipientRole,
      recipientIsVerifiedProxy: recipientIsVerifiedProxy,
      qtyClaimed: qtyClaimed,
      unit: unit,
      qrToken: qrToken,
      status: status ?? this.status,
      claimedAt: claimedAt,
      pickedUpAt: pickedUpAt ?? this.pickedUpAt,
      pickupEnd: pickupEnd,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'claim_code': claimCode,
        'short_pin': shortPin,
        'listing_id': listingId,
        'listing_title': listingTitle,
        'restaurant_id': restaurantId,
        'restaurant_name': restaurantName,
        'restaurant_address': restaurantAddress,
        'lat': lat,
        'lng': lng,
        'user_id': userId,
        'recipient_name': recipientName,
        'recipient_phone': recipientPhone,
        'recipient_role': recipientRole.name,
        'recipient_is_verified_proxy': recipientIsVerifiedProxy,
        'qty_claimed': qtyClaimed,
        'unit': unit,
        'qr_token': qrToken,
        'status': _claimStatusToWire(status),
        'claimed_at': claimedAt.toIso8601String(),
        'picked_up_at': pickedUpAt?.toIso8601String(),
        'pickup_end': pickupEnd.toIso8601String(),
      };

  factory FoodClaim.fromJson(Map<String, dynamic> json) {
    final fl = json['food_listings'] as Map<String, dynamic>?;
    final rest = fl?['restaurants'] as Map<String, dynamic>?;
    final prof = json['profiles'] as Map<String, dynamic>?;
    final rawRole = (prof?['role'] ?? json['recipient_role'] ?? 'beneficiary')
        .toString();
    return FoodClaim(
      id: json['id'] as String,
      claimCode: (json['claim_code'] ?? 'CLM-0000') as String,
      shortPin: (json['short_pin'] ?? '000000') as String,
      listingId: json['listing_id'] as String,
      listingTitle: (fl?['title'] ?? json['listing_title'] ?? '') as String,
      restaurantId:
          (fl?['restaurant_id'] ?? json['restaurant_id'] ?? '') as String,
      restaurantName: (rest?['name'] ?? json['restaurant_name'] ?? '') as String,
      restaurantAddress:
          (rest?['address'] ?? json['restaurant_address'] ?? '') as String,
      lat: ((rest?['lat'] ?? json['lat']) as num?)?.toDouble() ?? 41.015137,
      lng: ((rest?['lng'] ?? json['lng']) as num?)?.toDouble() ?? 28.979530,
      userId: (json['user_id'] ?? '') as String,
      recipientName:
          (prof?['name'] ?? json['recipient_name'] ?? '') as String,
      recipientPhone:
          (prof?['phone'] ?? json['recipient_phone'] ?? '') as String,
      recipientRole: UserRole.values.firstWhere(
        (e) => e.name == rawRole,
        orElse: () => UserRole.beneficiary,
      ),
      recipientIsVerifiedProxy: ((prof?['is_verified'] ??
              json['recipient_is_verified_proxy'] ??
              false) as bool),
      qtyClaimed: (json['qty_claimed'] ?? 1) as int,
      unit: (fl?['unit'] ?? json['unit'] ?? 'portion') as String,
      qrToken: (json['qr_token'] ?? '') as String,
      status: _claimStatusFromWire((json['status'] ?? 'pending') as String),
      claimedAt: DateTime.tryParse((json['claimed_at'] ?? '') as String) ??
          DateTime.now(),
      pickedUpAt: json['picked_up_at'] != null
          ? DateTime.tryParse(json['picked_up_at'] as String)
          : null,
      pickupEnd: DateTime.tryParse(
              (fl?['pickup_end'] ?? json['pickup_end'] ?? '') as String) ??
          DateTime.now().add(const Duration(hours: 2)),
    );
  }

  static String _claimStatusToWire(ClaimStatus status) {
    switch (status) {
      case ClaimStatus.pending:
        return 'pending';
      case ClaimStatus.pickedUp:
        return 'picked_up';
      case ClaimStatus.cancelled:
        return 'cancelled';
      case ClaimStatus.noShow:
        return 'no_show';
    }
  }

  static ClaimStatus _claimStatusFromWire(String raw) {
    switch (raw) {
      case 'picked_up':
      case 'pickedUp':
        return ClaimStatus.pickedUp;
      case 'cancelled':
        return ClaimStatus.cancelled;
      case 'no_show':
      case 'noShow':
        return ClaimStatus.noShow;
      default:
        return ClaimStatus.pending;
    }
  }
}

class VerifiedClaimReceipt {
  final String claimCode;
  final String listingTitle;
  final int qtyClaimed;
  final String unit;
  final DateTime verifiedAt;

  const VerifiedClaimReceipt({
    required this.claimCode,
    required this.listingTitle,
    required this.qtyClaimed,
    this.unit = 'portion',
    required this.verifiedAt,
  });
}

class ZadReport {
  final String id;
  final String reporterId;
  final String reporterName;
  final String? listingId;
  final String? listingTitle;
  final String reason;
  final String details;
  final ReportStatus status;
  final DateTime createdAt;

  const ZadReport({
    required this.id,
    required this.reporterId,
    required this.reporterName,
    this.listingId,
    this.listingTitle,
    required this.reason,
    required this.details,
    this.status = ReportStatus.open,
    required this.createdAt,
  });

  ZadReport copyWith({ReportStatus? status}) => ZadReport(
        id: id,
        reporterId: reporterId,
        reporterName: reporterName,
        listingId: listingId,
        listingTitle: listingTitle,
        reason: reason,
        details: details,
        status: status ?? this.status,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'reporter_id': reporterId,
        'reporter_name': reporterName,
        'listing_id': listingId,
        'listing_title': listingTitle,
        'reason': reason,
        'details': details,
        'status': status.name,
        'created_at': createdAt.toIso8601String(),
      };

  factory ZadReport.fromJson(Map<String, dynamic> json) => ZadReport(
        id: json['id'] as String,
        reporterId: (json['reporter_id'] ?? '') as String,
        reporterName: (json['reporter_name'] ?? 'User') as String,
        listingId: json['listing_id'] as String?,
        listingTitle: json['listing_title'] as String?,
        reason: (json['reason'] ?? '') as String,
        details: (json['details'] ?? '') as String,
        status: ReportStatus.values.firstWhere(
          (e) => e.name == json['status'],
          orElse: () => ReportStatus.open,
        ),
        createdAt: DateTime.tryParse((json['created_at'] ?? '') as String) ??
            DateTime.now(),
      );
}

class ZadNotification {
  final String id;
  final String userId;
  final String title;
  final String body;
  final String type;
  final bool isRead;
  final DateTime createdAt;

  const ZadNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    this.type = 'info',
    this.isRead = false,
    required this.createdAt,
  });

  ZadNotification copyWith({bool? isRead}) => ZadNotification(
        id: id,
        userId: userId,
        title: title,
        body: body,
        type: type,
        isRead: isRead ?? this.isRead,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'title': title,
        'body': body,
        'type': type,
        'is_read': isRead,
        'created_at': createdAt.toIso8601String(),
      };

  factory ZadNotification.fromJson(Map<String, dynamic> json) =>
      ZadNotification(
        id: json['id'] as String,
        userId: (json['user_id'] ?? '') as String,
        title: (json['title'] ?? '') as String,
        body: (json['body'] ?? '') as String,
        type: (json['type'] ?? 'info') as String,
        isRead: (json['is_read'] ?? false) as bool,
        createdAt: DateTime.tryParse((json['created_at'] ?? '') as String) ??
            DateTime.now(),
      );
}

class IbanConfig {
  final String bankName;
  final String accountHolder;
  final String iban;
  final String currency;
  final String adminWhatsapp; // Phone digits with country code, e.g. 905550000000

  const IbanConfig({
    this.bankName = '',
    this.accountHolder = 'Zaad',
    this.iban = '',
    this.currency = 'وجبة',
    this.adminWhatsapp = '905342595593',
  });

  IbanConfig copyWith({
    String? bankName,
    String? accountHolder,
    String? iban,
    String? currency,
    String? adminWhatsapp,
  }) =>
      IbanConfig(
        bankName: bankName ?? this.bankName,
        accountHolder: accountHolder ?? this.accountHolder,
        iban: iban ?? this.iban,
        currency: currency ?? this.currency,
        adminWhatsapp: adminWhatsapp ?? this.adminWhatsapp,
      );

  Map<String, dynamic> toJson() => {
        'bank_name': bankName,
        'account_holder': accountHolder,
        'iban': iban,
        'currency': currency,
        'admin_whatsapp': adminWhatsapp,
      };

  factory IbanConfig.fromJson(Map<String, dynamic> json) => IbanConfig(
        bankName: (json['bank_name'] ?? 'Ziraat Katılım') as String,
        accountHolder:
            (json['account_holder'] ?? 'مبادرة زاد للخير - Zad') as String,
        iban: (json['iban'] ?? '') as String,
        currency: (json['currency'] ?? 'وجبة') as String,
        adminWhatsapp: (json['admin_whatsapp'] ?? '905342595593') as String,
      );
}

class IbanDonation {
  final String id;
  final String referenceCode; // e.g. ZAD-DON-4821
  final String donorUserId;
  final String donorName;
  final UserRole donorRole;
  final String? restaurantId;
  final String restaurantName;
  final String itemTitle;
  final String unit;
  final int quantity;
  final double unitPrice;
  final double totalAmount;
  final String currency;
  final String senderName;
  final String note;
  final String? receiptImagePath;
  final IbanDonationStatus status;
  final DateTime createdAt;
  final DateTime? confirmedAt;

  const IbanDonation({
    required this.id,
    required this.referenceCode,
    required this.donorUserId,
    required this.donorName,
    required this.donorRole,
    this.restaurantId,
    required this.restaurantName,
    required this.itemTitle,
    required this.unit,
    required this.quantity,
    required this.unitPrice,
    required this.totalAmount,
    this.currency = 'TL',
    this.senderName = '',
    this.note = '',
    this.receiptImagePath,
    this.status = IbanDonationStatus.pending,
    required this.createdAt,
    this.confirmedAt,
  });

  IbanDonation copyWith({
    IbanDonationStatus? status,
    DateTime? confirmedAt,
  }) =>
      IbanDonation(
        id: id,
        referenceCode: referenceCode,
        donorUserId: donorUserId,
        donorName: donorName,
        donorRole: donorRole,
        restaurantId: restaurantId,
        restaurantName: restaurantName,
        itemTitle: itemTitle,
        unit: unit,
        quantity: quantity,
        unitPrice: unitPrice,
        totalAmount: totalAmount,
        currency: currency,
        senderName: senderName,
        note: note,
        receiptImagePath: receiptImagePath,
        status: status ?? this.status,
        createdAt: createdAt,
        confirmedAt: confirmedAt ?? this.confirmedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'reference_code': referenceCode,
        'donor_user_id': donorUserId,
        'donor_name': donorName,
        'donor_role': donorRole.name,
        'restaurant_id': restaurantId,
        'restaurant_name': restaurantName,
        'item_title': itemTitle,
        'unit': unit,
        'quantity': quantity,
        'unit_price': unitPrice,
        'total_amount': totalAmount,
        'currency': currency,
        'sender_name': senderName,
        'note': note,
        'receipt_image_path': receiptImagePath,
        'status': status.name,
        'created_at': createdAt.toIso8601String(),
        'confirmed_at': confirmedAt?.toIso8601String(),
      };

  factory IbanDonation.fromJson(Map<String, dynamic> json) => IbanDonation(
        id: json['id'] as String,
        referenceCode: (json['reference_code'] ?? 'ZAD-DON') as String,
        donorUserId: (json['donor_user_id'] ?? '') as String,
        donorName: (json['donor_name'] ?? '') as String,
        donorRole: UserRole.values.firstWhere(
          (e) => e.name == json['donor_role'],
          orElse: () => UserRole.beneficiary,
        ),
        restaurantId: json['restaurant_id'] as String?,
        restaurantName: (json['restaurant_name'] ?? 'صندوق زاد العام') as String,
        itemTitle: (json['item_title'] ?? '') as String,
        unit: (json['unit'] ?? 'portion') as String,
        quantity: (json['quantity'] ?? 1) as int,
        unitPrice: (json['unit_price'] as num?)?.toDouble() ?? 0,
        totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0,
        currency: (json['currency'] ?? 'TL') as String,
        senderName: (json['sender_name'] ?? '') as String,
        note: (json['note'] ?? '') as String,
        receiptImagePath: json['receipt_image_path'] as String?,
        status: IbanDonationStatus.values.firstWhere(
          (e) => e.name == json['status'],
          orElse: () => IbanDonationStatus.pending,
        ),
        createdAt: DateTime.tryParse((json['created_at'] ?? '') as String) ??
            DateTime.now(),
        confirmedAt: json['confirmed_at'] != null
            ? DateTime.tryParse(json['confirmed_at'] as String)
            : null,
      );
}

class CharityCampaign {
  final String id;
  final String caseCode; // e.g. #104
  final String title;
  final String description;
  final CampaignType type;
  final double targetAmount;
  final double raisedAmount; // Confirmed amount only
  final String currency;
  final bool isUrgent;
  final String? restaurantId;
  final String? restaurantName;
  final int mealCount; // Auto-published as suspended meals when 100% complete
  final CampaignStatus status;
  final String? proofImagePath;
  final String? proofNote;
  final DateTime createdAt;
  final DateTime? completedAt;

  const CharityCampaign({
    required this.id,
    required this.caseCode,
    required this.title,
    required this.description,
    required this.type,
    required this.targetAmount,
    this.raisedAmount = 0,
    this.currency = 'TL',
    this.isUrgent = false,
    this.restaurantId,
    this.restaurantName,
    this.mealCount = 0,
    this.status = CampaignStatus.active,
    this.proofImagePath,
    this.proofNote,
    required this.createdAt,
    this.completedAt,
  });

  double get remainingAmount =>
      (targetAmount - raisedAmount).clamp(0, targetAmount);

  double get progress =>
      targetAmount <= 0 ? 1.0 : (raisedAmount / targetAmount).clamp(0.0, 1.0);

  int get progressPercent => (progress * 100).round();

  bool get isCompleted =>
      status == CampaignStatus.completed || raisedAmount >= targetAmount;

  CharityCampaign copyWith({
    String? title,
    String? description,
    CampaignType? type,
    double? targetAmount,
    double? raisedAmount,
    String? currency,
    bool? isUrgent,
    String? restaurantId,
    String? restaurantName,
    int? mealCount,
    CampaignStatus? status,
    String? proofImagePath,
    String? proofNote,
    DateTime? completedAt,
  }) =>
      CharityCampaign(
        id: id,
        caseCode: caseCode,
        title: title ?? this.title,
        description: description ?? this.description,
        type: type ?? this.type,
        targetAmount: targetAmount ?? this.targetAmount,
        raisedAmount: raisedAmount ?? this.raisedAmount,
        currency: currency ?? this.currency,
        isUrgent: isUrgent ?? this.isUrgent,
        restaurantId: restaurantId ?? this.restaurantId,
        restaurantName: restaurantName ?? this.restaurantName,
        mealCount: mealCount ?? this.mealCount,
        status: status ?? this.status,
        proofImagePath: proofImagePath ?? this.proofImagePath,
        proofNote: proofNote ?? this.proofNote,
        createdAt: createdAt,
        completedAt: completedAt ?? this.completedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'case_code': caseCode,
        'title': title,
        'description': description,
        'type': type.name,
        'target_amount': targetAmount,
        'raised_amount': raisedAmount,
        'currency': currency,
        'is_urgent': isUrgent,
        'restaurant_id': restaurantId,
        'restaurant_name': restaurantName,
        'meal_count': mealCount,
        'status': status.name,
        'proof_image_path': proofImagePath,
        'proof_note': proofNote,
        'created_at': createdAt.toIso8601String(),
        'completed_at': completedAt?.toIso8601String(),
      };

  factory CharityCampaign.fromJson(Map<String, dynamic> json) =>
      CharityCampaign(
        id: json['id'] as String,
        caseCode: (json['case_code'] ?? '#100') as String,
        title: (json['title'] ?? '') as String,
        description: (json['description'] ?? '') as String,
        type: CampaignType.values.firstWhere(
          (e) => e.name == json['type'],
          orElse: () => CampaignType.familyNeed,
        ),
        targetAmount: (json['target_amount'] as num?)?.toDouble() ?? 0,
        raisedAmount: (json['raised_amount'] as num?)?.toDouble() ?? 0,
        currency: (json['currency'] ?? 'TL') as String,
        isUrgent: (json['is_urgent'] ?? false) as bool,
        restaurantId: json['restaurant_id'] as String?,
        restaurantName: json['restaurant_name'] as String?,
        mealCount: (json['meal_count'] ?? 0) as int,
        status: CampaignStatus.values.firstWhere(
          (e) => e.name == json['status'],
          orElse: () => CampaignStatus.active,
        ),
        proofImagePath: json['proof_image_path'] as String?,
        proofNote: json['proof_note'] as String?,
        createdAt: DateTime.tryParse((json['created_at'] ?? '') as String) ??
            DateTime.now(),
        completedAt: json['completed_at'] != null
            ? DateTime.tryParse(json['completed_at'] as String)
            : null,
      );
}

class CampaignContribution {
  final String id;
  final String campaignId;
  final String campaignTitle;
  final String campaignCaseCode;
  final String referenceCode; // e.g. ZAD-CMP104-8821
  final String donorUserId;
  final String donorName; // Real name (visible to admin, or public if !isAnonymous)
  final UserRole donorRole;
  final bool isAnonymous; // True => shown publicly as "فاعل خير"
  final double amount;
  final String currency;
  final String senderName;
  final String note;
  final String? receiptImagePath;
  final IbanDonationStatus status;
  final DateTime createdAt;
  final DateTime? confirmedAt;

  const CampaignContribution({
    required this.id,
    required this.campaignId,
    required this.campaignTitle,
    required this.campaignCaseCode,
    required this.referenceCode,
    required this.donorUserId,
    required this.donorName,
    required this.donorRole,
    this.isAnonymous = false,
    required this.amount,
    this.currency = 'TL',
    this.senderName = '',
    this.note = '',
    this.receiptImagePath,
    this.status = IbanDonationStatus.pending,
    required this.createdAt,
    this.confirmedAt,
  });

  CampaignContribution copyWith({
    IbanDonationStatus? status,
    DateTime? confirmedAt,
  }) =>
      CampaignContribution(
        id: id,
        campaignId: campaignId,
        campaignTitle: campaignTitle,
        campaignCaseCode: campaignCaseCode,
        referenceCode: referenceCode,
        donorUserId: donorUserId,
        donorName: donorName,
        donorRole: donorRole,
        isAnonymous: isAnonymous,
        amount: amount,
        currency: currency,
        senderName: senderName,
        note: note,
        receiptImagePath: receiptImagePath,
        status: status ?? this.status,
        createdAt: createdAt,
        confirmedAt: confirmedAt ?? this.confirmedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'campaign_id': campaignId,
        'campaign_title': campaignTitle,
        'campaign_case_code': campaignCaseCode,
        'reference_code': referenceCode,
        'donor_user_id': donorUserId,
        'donor_name': donorName,
        'donor_role': donorRole.name,
        'is_anonymous': isAnonymous,
        'amount': amount,
        'currency': currency,
        'sender_name': senderName,
        'note': note,
        'receipt_image_path': receiptImagePath,
        'status': status.name,
        'created_at': createdAt.toIso8601String(),
        'confirmed_at': confirmedAt?.toIso8601String(),
      };

  factory CampaignContribution.fromJson(Map<String, dynamic> json) =>
      CampaignContribution(
        id: json['id'] as String,
        campaignId: (json['campaign_id'] ?? '') as String,
        campaignTitle: (json['campaign_title'] ?? '') as String,
        campaignCaseCode: (json['campaign_case_code'] ?? '') as String,
        referenceCode: (json['reference_code'] ?? '') as String,
        donorUserId: (json['donor_user_id'] ?? '') as String,
        donorName: (json['donor_name'] ?? '') as String,
        donorRole: UserRole.values.firstWhere(
          (e) => e.name == json['donor_role'],
          orElse: () => UserRole.beneficiary,
        ),
        isAnonymous: (json['is_anonymous'] ?? false) as bool,
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        currency: (json['currency'] ?? 'TL') as String,
        senderName: (json['sender_name'] ?? '') as String,
        note: (json['note'] ?? '') as String,
        receiptImagePath: json['receipt_image_path'] as String?,
        status: IbanDonationStatus.values.firstWhere(
          (e) => e.name == json['status'],
          orElse: () => IbanDonationStatus.pending,
        ),
        createdAt: DateTime.tryParse((json['created_at'] ?? '') as String) ??
            DateTime.now(),
        confirmedAt: json['confirmed_at'] != null
            ? DateTime.tryParse(json['confirmed_at'] as String)
            : null,
      );
}
