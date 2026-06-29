import 'package:cloud_firestore/cloud_firestore.dart';

enum AccountType { standard, premium }

enum PayFrequency { monthly, semiMonthly, weekly }

extension PayFrequencyLabel on PayFrequency {
  String get label {
    switch (this) {
      case PayFrequency.monthly:
        return 'Monthly';
      case PayFrequency.semiMonthly:
        return 'Twice a Month (15th & 30th)';
      case PayFrequency.weekly:
        return 'Weekly';
    }
  }

  /// Multiplier to convert per-period amount to monthly equivalent
  double get toMonthlyMultiplier {
    switch (this) {
      case PayFrequency.monthly:
        return 1.0;
      case PayFrequency.semiMonthly:
        return 2.0;
      case PayFrequency.weekly:
        return 4.0; // ~4 weeks/month
    }
  }
}

class UserModel {
  final String uid;
  final String username;
  final String email;
  final String phoneNumber;
  final double monthlyIncome;
  final double totalSavings;
  final double incomePerPeriod;
  final String? profilePicture;
  final DateTime? createdAt;
  final AccountType accountType;
  final DateTime? subscriptionExpiry;
  final DateTime? trialExpiry;
  final DateTime? scheduledDeletionDate;
  final PayFrequency payFrequency;
  final String? finverseLoginIdentityToken;
  final String? finverseLoginIdentityId;
  final String? finverseAccountNumber;
  final String? finverseBankName;
  final DateTime? finverseLinkedAt;
  final DateTime? finverseLastSyncedAt;

  // UnionBank fields
  final String? ubpAccessToken;
  final String? ubpAccountNumber;
  final String? ubpBankName;
  final DateTime? ubpLinkedAt;
  final DateTime? ubpLastSyncedAt;
  /// Whether UBP transactions participate in envelope budgeting.
  /// false (default) = record-only; true = categorizing deducts from envelopes.
  final bool ubpIncludeInBudget;

  final bool onboardingCompleted;

  UserModel({
    required this.uid,
    required this.username,
    required this.email,
    required this.phoneNumber,
    this.monthlyIncome = 0.0,
    this.totalSavings = 0.0,
    this.incomePerPeriod = 0.0,
    this.profilePicture,
    this.createdAt,
    this.accountType = AccountType.standard,
    this.subscriptionExpiry,
    this.trialExpiry,
    this.scheduledDeletionDate,
    this.payFrequency = PayFrequency.monthly,
    this.finverseLoginIdentityToken,
    this.finverseLoginIdentityId,
    this.finverseAccountNumber,
    this.finverseBankName,
    this.finverseLinkedAt,
    this.finverseLastSyncedAt,
    this.ubpAccessToken,
    this.ubpAccountNumber,
    this.ubpBankName,
    this.ubpLinkedAt,
    this.ubpLastSyncedAt,
    this.ubpIncludeInBudget = false,
    this.onboardingCompleted = false,
  });

  bool get isPremium =>
      accountType == AccountType.premium &&
      (subscriptionExpiry == null ||
          subscriptionExpiry!.isAfter(DateTime.now()));

  bool get isTrialActive =>
      accountType != AccountType.premium &&
      trialExpiry != null &&
      trialExpiry!.isAfter(DateTime.now());

  bool get isTrialExpired =>
      accountType != AccountType.premium &&
      (trialExpiry == null || trialExpiry!.isBefore(DateTime.now()));

  /// User can access all features if premium OR trial is still active
  bool get hasAccess => isPremium || isTrialActive;

  /// Account is scheduled for deletion
  bool get isDeletionScheduled =>
      scheduledDeletionDate != null &&
      scheduledDeletionDate!.isAfter(DateTime.now());

  /// Days remaining until account deletion
  int get deletionDaysLeft {
    if (scheduledDeletionDate == null) return 0;
    final diff = scheduledDeletionDate!.difference(DateTime.now()).inDays;
    return diff < 0 ? 0 : diff;
  }

  int get trialDaysLeft {
    if (trialExpiry == null) return 0;
    final diff = trialExpiry!.difference(DateTime.now()).inDays;
    return diff < 0 ? 0 : diff;
  }

  /// Any bank account is linked (Finverse or UnionBank)
  bool get isBankLinked => isFinverseLinked || isUnionBankLinked;

  /// Finverse bank account is linked
  bool get isFinverseLinked =>
      finverseLoginIdentityToken != null &&
      finverseLoginIdentityToken!.isNotEmpty;

  /// UnionBank account is linked
  bool get isUnionBankLinked =>
      ubpAccessToken != null && ubpAccessToken!.isNotEmpty;

  Map<String, dynamic> toMap() {
    return {
      'username': username,
      'email': email,
      'phoneNumber': phoneNumber,
      'monthlyIncome': monthlyIncome,
      'totalSavings': totalSavings,
      'incomePerPeriod': incomePerPeriod,
      'profilePicture': profilePicture,
      'createdAt': createdAt ?? FieldValue.serverTimestamp(),
      'accountType': accountType.name,
      'subscriptionExpiry': subscriptionExpiry,
      'trialExpiry': trialExpiry,
      'scheduledDeletionDate': scheduledDeletionDate,
      'payFrequency': payFrequency.name,
      'finverseLoginIdentityToken': finverseLoginIdentityToken,
      'finverseLoginIdentityId': finverseLoginIdentityId,
      'finverseAccountNumber': finverseAccountNumber,
      'finverseBankName': finverseBankName,
      'finverseLinkedAt': finverseLinkedAt,
      'finverseLastSyncedAt': finverseLastSyncedAt,
      'ubpAccessToken': ubpAccessToken,
      'ubpAccountNumber': ubpAccountNumber,
      'ubpBankName': ubpBankName,
      'ubpLinkedAt': ubpLinkedAt,
      'ubpLastSyncedAt': ubpLastSyncedAt,
      'ubpIncludeInBudget': ubpIncludeInBudget,
      'onboardingCompleted': onboardingCompleted,
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map, String id) {
    return UserModel(
      uid: id,
      username: map['username'] ?? '',
      email: map['email'] ?? '',
      phoneNumber: map['phoneNumber'] ?? '',
      monthlyIncome: (map['monthlyIncome'] ?? 0.0).toDouble(),
      totalSavings: (map['totalSavings'] ?? 0.0).toDouble(),
      incomePerPeriod: (map['incomePerPeriod'] ?? 0.0).toDouble(),
      profilePicture: map['profilePicture'],
      createdAt: map['createdAt'] != null
          ? (map['createdAt'] as Timestamp).toDate()
          : null,
      accountType: AccountType.values.firstWhere(
        (e) => e.name == map['accountType'],
        orElse: () => AccountType.standard,
      ),
      subscriptionExpiry: map['subscriptionExpiry'] != null
          ? (map['subscriptionExpiry'] as Timestamp).toDate()
          : null,
      trialExpiry: map['trialExpiry'] != null
          ? (map['trialExpiry'] as Timestamp).toDate()
          : null,
      scheduledDeletionDate: map['scheduledDeletionDate'] != null
          ? (map['scheduledDeletionDate'] as Timestamp).toDate()
          : null,
      payFrequency: PayFrequency.values.firstWhere(
        (e) => e.name == map['payFrequency'],
        orElse: () => PayFrequency.monthly,
      ),
      finverseLoginIdentityToken: map['finverseLoginIdentityToken'],
      finverseLoginIdentityId: map['finverseLoginIdentityId'],
      finverseAccountNumber: map['finverseAccountNumber'],
      finverseBankName: map['finverseBankName'],
      finverseLinkedAt: map['finverseLinkedAt'] != null
          ? (map['finverseLinkedAt'] as Timestamp).toDate()
          : null,
      finverseLastSyncedAt: map['finverseLastSyncedAt'] != null
          ? (map['finverseLastSyncedAt'] as Timestamp).toDate()
          : null,
      ubpAccessToken: map['ubpAccessToken'],
      ubpAccountNumber: map['ubpAccountNumber'],
      ubpBankName: map['ubpBankName'],
      ubpLinkedAt: map['ubpLinkedAt'] != null
          ? (map['ubpLinkedAt'] as Timestamp).toDate()
          : null,
      ubpLastSyncedAt: map['ubpLastSyncedAt'] != null
          ? (map['ubpLastSyncedAt'] as Timestamp).toDate()
          : null,
      ubpIncludeInBudget: map['ubpIncludeInBudget'] ?? false,
      onboardingCompleted: map['onboardingCompleted'] ?? true,
    );
  }

  UserModel copyWith({
    String? username,
    String? email,
    String? phoneNumber,
    double? monthlyIncome,
    double? totalSavings,
    double? incomePerPeriod,
    String? profilePicture,
    DateTime? createdAt,
    AccountType? accountType,
    DateTime? subscriptionExpiry,
    DateTime? trialExpiry,
    DateTime? scheduledDeletionDate,
    PayFrequency? payFrequency,
    String? finverseLoginIdentityToken,
    String? finverseLoginIdentityId,
    String? finverseAccountNumber,
    String? finverseBankName,
    DateTime? finverseLinkedAt,
    DateTime? finverseLastSyncedAt,
    String? ubpAccessToken,
    String? ubpAccountNumber,
    String? ubpBankName,
    DateTime? ubpLinkedAt,
    DateTime? ubpLastSyncedAt,
    bool? ubpIncludeInBudget,
    bool? onboardingCompleted,
  }) {
    return UserModel(
      uid: uid,
      username: username ?? this.username,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      monthlyIncome: monthlyIncome ?? this.monthlyIncome,
      totalSavings: totalSavings ?? this.totalSavings,
      incomePerPeriod: incomePerPeriod ?? this.incomePerPeriod,
      profilePicture: profilePicture ?? this.profilePicture,
      createdAt: createdAt ?? this.createdAt,
      accountType: accountType ?? this.accountType,
      subscriptionExpiry: subscriptionExpiry ?? this.subscriptionExpiry,
      trialExpiry: trialExpiry ?? this.trialExpiry,
      scheduledDeletionDate:
          scheduledDeletionDate ?? this.scheduledDeletionDate,
      payFrequency: payFrequency ?? this.payFrequency,
      finverseLoginIdentityToken:
          finverseLoginIdentityToken ?? this.finverseLoginIdentityToken,
      finverseLoginIdentityId:
          finverseLoginIdentityId ?? this.finverseLoginIdentityId,
      finverseAccountNumber:
          finverseAccountNumber ?? this.finverseAccountNumber,
      finverseBankName: finverseBankName ?? this.finverseBankName,
      finverseLinkedAt: finverseLinkedAt ?? this.finverseLinkedAt,
      finverseLastSyncedAt: finverseLastSyncedAt ?? this.finverseLastSyncedAt,
      ubpAccessToken: ubpAccessToken ?? this.ubpAccessToken,
      ubpAccountNumber: ubpAccountNumber ?? this.ubpAccountNumber,
      ubpBankName: ubpBankName ?? this.ubpBankName,
      ubpLinkedAt: ubpLinkedAt ?? this.ubpLinkedAt,
      ubpLastSyncedAt: ubpLastSyncedAt ?? this.ubpLastSyncedAt,
      ubpIncludeInBudget: ubpIncludeInBudget ?? this.ubpIncludeInBudget,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    );
  }
}
