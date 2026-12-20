import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zad/data/zad_repository.dart';
import 'package:zad/models/zad_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Beneficiary can claim 7, 20, or entire quantity & verify via PIN',
      () async {
    final repo = LocalDemoZadRepository();
    await repo.init();

    // 1. Beneficiary claims 20 portions (full quantity of list-3)
    final listings = await repo.getListings();
    final twentyItem = listings.firstWhere((l) => l.id == 'list-3');
    expect(twentyItem.remainingQty, 20);

    final claim20 = await repo.claimListing(
      userId: 'demo-beneficiary',
      listingId: twentyItem.id,
      qty: 20,
    );
    expect(claim20.qtyClaimed, 20);

    final after20 =
        (await repo.getListings()).firstWhere((l) => l.id == 'list-3');
    expect(after20.remainingQty, 0);

    // 2. Beneficiary claims 7 liters of soup from list-5
    final claim7 = await repo.claimListing(
      userId: 'demo-beneficiary',
      listingId: 'list-5',
      qty: 7,
    );
    expect(claim7.qtyClaimed, 7);
    expect(claim7.unit, 'liter');

    // 3. Beneficiary claims whole batch pot of rice & soup (no meal count)
    final claimWhole = await repo.claimListing(
      userId: 'demo-beneficiary',
      listingId: 'list-4',
      qty: 1,
    );
    expect(claimWhole.unit, 'whole_batch');

    // 4. Donor verifies anonymously using 6-digit PIN
    final receipt = await repo.verifyQrClaim(
      donorUserId: 'demo-donor',
      tokenOrPin: claimWhole.shortPin,
    );
    expect(receipt.claimCode, claimWhole.claimCode);
    expect(receipt.unit, 'whole_batch');

    // 5. Reusing token fails
    expect(
      () => repo.verifyQrClaim(
        donorUserId: 'demo-donor',
        tokenOrPin: claimWhole.qrToken,
      ),
      throwsA(isA<ZadException>()),
    );
  });

  test('Admin sees full recipient audit details while donor history stays anonymous',
      () async {
    final repo = LocalDemoZadRepository();
    await repo.init();

    final adminClaims = await repo.getAllClaims();
    expect(adminClaims.isNotEmpty, true);
    expect(adminClaims.first.recipientName.isNotEmpty, true);
    expect(adminClaims.first.recipientPhone.isNotEmpty, true);

    final donorClaims = await repo.getClaimsForRestaurant('rest-1');
    expect(donorClaims.isNotEmpty, true);
    expect(donorClaims.first.recipientName, isEmpty);
    expect(donorClaims.first.recipientPhone, isEmpty);
  });

  test('IBAN donation confirmation automatically publishes suspended meals',
      () async {
    final repo = LocalDemoZadRepository();
    await repo.init();

    final beforeCount = (await repo.getListings()).length;
    final donation = IbanDonation(
      id: 'iban-test-1',
      referenceCode: 'ZAD-DON-9999',
      donorUserId: 'demo-beneficiary',
      donorName: 'أحمد العلي',
      donorRole: UserRole.beneficiary,
      restaurantId: 'rest-1',
      restaurantName: 'مطعم الشام الأصيل',
      itemTitle: 'وجبات ساخنة',
      unit: 'portion',
      quantity: 15,
      unitPrice: 100,
      totalAmount: 1500,
      createdAt: DateTime.now(),
    );

    await repo.submitIbanDonation(donation);
    await repo.confirmIbanDonation(
      donation.id,
      publishAsSuspendedListing: true,
    );

    final afterListings = await repo.getListings();
    expect(afterListings.length, beforeCount + 1);
    expect(afterListings.first.type, ListingType.suspended);
    expect(afterListings.first.remainingQty, 15);
  });

  test('Cancelling a bulk claim restores full remaining quantity', () async {
    final repo = LocalDemoZadRepository();
    await repo.init();

    final claim = await repo.claimListing(
      userId: 'demo-beneficiary',
      listingId: 'list-5',
      qty: 7,
    );
    await repo.cancelClaim(claim.id);

    final after =
        (await repo.getListings()).firstWhere((l) => l.id == 'list-5');
    expect(after.remainingQty, 12);
  });

  test(
      'Campaign progress stays protected until admin confirms, hits 100%, auto-publishes meals, and notifies proof',
      () async {
    final repo = LocalDemoZadRepository();
    await repo.init();

    // cmp-105 is Restaurant Meals campaign (30/50 meals, remaining 20)
    final beforeListings = (await repo.getListings()).length;
    final contrib = CampaignContribution(
      id: 'cc-test-complete',
      campaignId: 'cmp-105',
      campaignTitle: 'تأمين 50 وجبة غداء عبر مطعم الشام الأصيل',
      campaignCaseCode: '#105',
      referenceCode: 'ZAAD-CMP105-9991',
      donorUserId: 'demo-donor',
      donorName: 'مطعم الشام الأصيل',
      donorRole: UserRole.donor,
      isAnonymous: false,
      amount: 20,
      currency: 'وجبة',
      createdAt: DateTime.now(),
    );

    await repo.submitCampaignContribution(contrib);
    // Pending pledge must NOT raise confirmed progress yet
    final stillActive =
        (await repo.getCampaigns()).firstWhere((c) => c.id == 'cmp-105');
    expect(stillActive.raisedAmount, 30);
    expect(stillActive.isCompleted, false);

    // Admin confirms -> reaches 50/50 (100%) -> auto-publishes 50 suspended meals!
    await repo.confirmCampaignContribution(contrib.id);
    final completed =
        (await repo.getCampaigns()).firstWhere((c) => c.id == 'cmp-105');
    expect(completed.raisedAmount, 50);
    expect(completed.isCompleted, true);

    final afterListings = await repo.getListings();
    expect(afterListings.length, beforeListings + 1);
    expect(afterListings.first.type, ListingType.suspended);
    expect(afterListings.first.remainingQty, 50);

    // Admin uploads proof -> contributors get notified
    await repo.uploadCampaignProof(
      campaignId: 'cmp-105',
      proofNote: 'تم التنفيذ والتوزيع بحمد الله 💚',
    );
    final notifs = await repo.getNotifications('demo-donor');
    expect(
      notifs.any((n) => n.type == 'campaign_proof'),
      true,
    );
  });

  test(
      'Beneficiary has 7 weekly quota, holds multiple active tickets from multiple restaurants, and Admin receives live alerts',
      () async {
    final repo = LocalDemoZadRepository();
    await repo.init();

    final users = await repo.getAllUsers();
    final ben = users.firstWhere((u) => u.id == 'demo-beneficiary');
    expect(ben.weeklyQuota, 7);

    // Book from restaurant 1 (list-1) AND restaurant 2 (list-2)
    await repo.claimListing(
      userId: 'demo-beneficiary',
      listingId: 'list-1',
      qty: 1,
    );
    await repo.claimListing(
      userId: 'demo-beneficiary',
      listingId: 'list-2',
      qty: 2,
    );

    final myClaims = await repo.getMyClaims('demo-beneficiary');
    final activePending = myClaims
        .where((c) => c.status == ClaimStatus.pending)
        .toList();
    expect(activePending.length, 2);

    // Admin received real-time notifications for those bookings
    final adminNotifs = await repo.getNotifications('demo-admin');
    expect(adminNotifs.where((n) => n.type == 'admin_claim').length, 2);
  });

  test(
      'Phone-only registration works, admin verifies any account, and proxy quota is 70/week',
      () async {
    final repo = LocalDemoZadRepository();
    await repo.init();

    // Register beneficiary with only name + phone + password (no email/district)
    final newUser = await repo.register(
      name: 'سعيد',
      phone: '+905551234567',
      password: 'secret',
      role: UserRole.beneficiary,
    );
    expect(newUser.isVerified, false);
    expect(newUser.phoneVerified, false);
    expect(newUser.phoneVerificationCode.length, 6);
    expect(newUser.weeklyQuota, 7);

    // Unverified phone cannot claim
    expect(
      () => repo.claimListing(
        userId: newUser.id,
        listingId: 'list-1',
        qty: 1,
      ),
      throwsA(isA<ZadException>()),
    );

    // Duplicate phone registration is blocked
    expect(
      () => repo.register(
        name: 'حساب مكرر',
        phone: '+905551234567',
        password: 'secret',
        role: UserRole.beneficiary,
      ),
      throwsA(isA<ZadException>()),
    );

    // Admin verifies phone & account -> unlocks claiming!
    await repo.setUserVerified(newUser.id, true);
    final verified =
        (await repo.getAllUsers()).firstWhere((u) => u.id == newUser.id);
    expect(verified.isVerified, true);
    expect(verified.phoneVerified, true);

    final claim = await repo.claimListing(
      userId: newUser.id,
      listingId: 'list-1',
      qty: 1,
    );
    expect(claim.qtyClaimed, 1);

    // Changing phone resets verification and generates a new code
    final changed = await repo.updatePhoneNumber(
      userId: newUser.id,
      newPhone: '+905559876543',
    );
    expect(changed.phone, '+905559876543');
    expect(changed.phoneVerified, false);
    expect(changed.phoneVerificationCode.length, 6);

    // Verified proxy has 70/week quota (10/day)
    final proxy =
        (await repo.getAllUsers()).firstWhere((u) => u.id == 'demo-proxy');
    expect(proxy.weeklyQuota, 70);

    // Self-service account deletion removes user permanently
    await repo.deleteAccount(newUser.id);
    expect(
      (await repo.getAllUsers()).any((u) => u.id == newUser.id),
      false,
    );
  });

  test('Arabic/Persian numerals and leading zeros normalize to distinct E.164 phone numbers', () async {
    final p1 = normalizePhoneNumber('٠٥٣٤٢٥٩٥٥٩٣', countryCode: '+90');
    final p2 = normalizePhoneNumber('٠٥٣٣٩٩٩٨٨٧٧', countryCode: '+90');
    final p3 = normalizePhoneNumber('0534 259 5593', countryCode: '+90');
    final p4 = normalizePhoneNumber('+90٠٥٣٤٢٥٩٥٥٩٣', countryCode: '+90');

    expect(p1, '+905342595593');
    expect(p2, '+905339998877');
    expect(p1 == p2, false);
    expect(p3, '+905342595593');
    expect(p4, '+905342595593');

    final repo = LocalDemoZadRepository();
    await repo.init();
    final u1 = await repo.register(
      name: 'مستخدم 1',
      phone: p1,
      password: 'password123',
      role: UserRole.beneficiary,
    );
    final u2 = await repo.register(
      name: 'مستخدم 2',
      phone: p2,
      password: 'password123',
      role: UserRole.beneficiary,
    );
    expect(u1.phone, '+905342595593');
    expect(u2.phone, '+905339998877');
  });

  test('Admin sets custom user quota, claims/completes on behalf of users, and UTC pickup times parse locally', () async {
    final repo = LocalDemoZadRepository();
    await repo.init();

    // 1. Custom per-user quota
    await repo.setUserWeeklyQuota('demo-beneficiary', 25);
    final updatedBen =
        (await repo.getAllUsers()).firstWhere((u) => u.id == 'demo-beneficiary');
    expect(updatedBen.weeklyQuota, 25);

    // 2. Admin books a meal on behalf of beneficiary & completes pickup
    final beforeListing =
        (await repo.getListings()).firstWhere((l) => l.id == 'list-1');
    await repo.adminClaimForUser(
      targetUserId: 'demo-beneficiary',
      listingId: 'list-1',
      qty: 2,
      autoComplete: false,
    );
    final afterClaim = (await repo.getMyClaims('demo-beneficiary')).first;
    expect(afterClaim.status, ClaimStatus.pending);
    expect(afterClaim.qtyClaimed, 2);

    await repo.adminCompleteClaim(afterClaim.id);
    final completed = (await repo.getMyClaims('demo-beneficiary'))
        .firstWhere((c) => c.id == afterClaim.id);
    expect(completed.status, ClaimStatus.pickedUp);
    final afterListing =
        (await repo.getListings()).firstWhere((l) => l.id == 'list-1');
    expect(afterListing.remainingQty, beforeListing.remainingQty - 2);

    // 3. UTC pickup timestamps convert accurately to local time
    final utcEnd = DateTime.now().toUtc().add(const Duration(hours: 3));
    final parsed = FoodListing.fromJson({
      'id': 'tz-1',
      'restaurant_id': 'rest-1',
      'title': 'وجبة',
      'quantity': 5,
      'remaining_qty': 5,
      'pickup_start': DateTime.now().toUtc().toIso8601String(),
      'pickup_end': utcEnd.toIso8601String(),
      'expires_at': utcEnd.toIso8601String(),
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
    expect(parsed.pickupEnd.isUtc, false);
    final diffMinutes = parsed.pickupEnd.difference(DateTime.now()).inMinutes;
    expect(diffMinutes, inInclusiveRange(178, 181));
  });
}
