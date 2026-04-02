import 'package:cloud_firestore/cloud_firestore.dart';

enum AccountType { standard, premium }

class UserModel {
  final String uid;
  final String username;
  final String email;
  final String phoneNumber;
  final double monthlyIncome;
  final double totalSavings;
  final String? profilePicture;
  final DateTime? createdAt;
  final AccountType accountType;
  final DateTime? subscriptionExpiry;

  UserModel({
    required this.uid,
    required this.username,
    required this.email,
    required this.phoneNumber,
    this.monthlyIncome = 0.0,
    this.totalSavings = 0.0,
    this.profilePicture,
    this.createdAt,
    this.accountType = AccountType.standard,
    this.subscriptionExpiry,
  });

  bool get isPremium =>
      accountType == AccountType.premium &&
      (subscriptionExpiry == null ||
          subscriptionExpiry!.isAfter(DateTime.now()));

  Map<String, dynamic> toMap() {
    return {
      'username': username,
      'email': email,
      'phoneNumber': phoneNumber,
      'monthlyIncome': monthlyIncome,
      'totalSavings': totalSavings,
      'profilePicture': profilePicture,
      'createdAt': createdAt ?? FieldValue.serverTimestamp(),
      'accountType': accountType.name,
      'subscriptionExpiry': subscriptionExpiry,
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
    );
  }

  UserModel copyWith({
    String? username,
    String? email,
    String? phoneNumber,
    double? monthlyIncome,
    double? totalSavings,
    String? profilePicture,
    DateTime? createdAt,
    AccountType? accountType,
    DateTime? subscriptionExpiry,
  }) {
    return UserModel(
      uid: uid,
      username: username ?? this.username,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      monthlyIncome: monthlyIncome ?? this.monthlyIncome,
      totalSavings: totalSavings ?? this.totalSavings,
      profilePicture: profilePicture ?? this.profilePicture,
      createdAt: createdAt ?? this.createdAt,
      accountType: accountType ?? this.accountType,
      subscriptionExpiry: subscriptionExpiry ?? this.subscriptionExpiry,
    );
  }
}
