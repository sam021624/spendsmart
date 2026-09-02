import 'package:cloud_firestore/cloud_firestore.dart';

enum WalletType {
  cash,
  gcash,
  maya,
  bpi,
  unionbank,
  // ignore: constant_identifier_names
  security_bank,
  other,
}

enum AccountClassification { debit, credit }

extension WalletTypeLabel on WalletType {
  String get label {
    switch (this) {
      case WalletType.cash:
        return 'Cash';
      case WalletType.gcash:
        return 'GCash';
      case WalletType.maya:
        return 'Maya';
      case WalletType.bpi:
        return 'BPI';
      case WalletType.unionbank:
        return 'UnionBank';
      case WalletType.security_bank:
        return 'Security Bank';
      case WalletType.other:
        return 'Other';
    }
  }

  String? get iconAsset {
    switch (this) {
      case WalletType.gcash:
        return 'assets/icons/gcash.png';
      case WalletType.maya:
        return 'assets/icons/maya.jpg';
      case WalletType.bpi:
        return 'assets/icons/bpi.png';
      case WalletType.cash:
        return null; // uses the onboarding wallet glyph
      case WalletType.unionbank:
        return 'assets/icons/unionbank.png';
      case WalletType.security_bank:
        return 'assets/icons/securitybank.png';
      case WalletType.other:
        return null; // uses icon widget instead
    }
  }
}

extension AccountClassificationLabel on AccountClassification {
  String get label {
    switch (this) {
      case AccountClassification.debit:
        return 'Debit';
      case AccountClassification.credit:
        return 'Credit';
    }
  }
}

class WalletModel {
  final String id;
  final WalletType type;
  final AccountClassification accountClassification;
  final String name; // display name, max 50 chars
  final double balance; // in PHP, non-negative, max 9,999,999.99
  final bool
  includeInBudget; // whether this wallet contributes to Ready To Assign
  final double?
  interestRate; // optional annual interest rate (%), reference only
  final DateTime createdAt;

  WalletModel({
    required this.id,
    required this.type,
    required this.accountClassification,
    required this.name,
    required this.balance,
    this.includeInBudget = true,
    this.interestRate,
    required this.createdAt,
  });

  // Convenience getters
  bool get isDebit => accountClassification == AccountClassification.debit;
  bool get isCredit => accountClassification == AccountClassification.credit;
  bool get isEligibleCashWithdrawalDestination =>
      type == WalletType.cash && isDebit;

  /// Display value for net worth calculation:
  /// Debit → positive balance; Credit → negative (used credit is a liability)
  double get netWorthContribution => isDebit ? balance : -balance;

  static String? _normalizedStoredField(
    Map<String, dynamic> map,
    List<String> fieldNames,
  ) {
    for (final fieldName in fieldNames) {
      final value = map[fieldName]?.toString().trim();
      if (value != null && value.isNotEmpty) {
        return value.toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');
      }
    }
    return null;
  }

  static WalletType _walletTypeFromMap(Map<String, dynamic> map) {
    final value = _normalizedStoredField(map, [
      'type',
      'walletType',
      'wallet_type',
    ]);
    final normalizedValue = switch (value) {
      'cash_wallet' ||
      'cashwallet' ||
      'cash_account' ||
      'cash_on_hand' ||
      'physical_cash' ||
      'physicalcash' => WalletType.cash.name,
      'securitybank' => WalletType.security_bank.name,
      _ => value,
    };
    return WalletType.values.firstWhere(
      (type) => type.name == normalizedValue,
      orElse: () => WalletType.other,
    );
  }

  static AccountClassification _accountClassificationFromMap(
    Map<String, dynamic> map,
  ) {
    final value = _normalizedStoredField(map, [
      'accountClassification',
      'account_classification',
      'accountType',
      'account_type',
    ]);
    final normalizedValue = switch (value) {
      'debit_account' || 'debitaccount' => AccountClassification.debit.name,
      'credit_account' || 'creditaccount' => AccountClassification.credit.name,
      _ => value,
    };
    return AccountClassification.values.firstWhere(
      (classification) => classification.name == normalizedValue,
      orElse: () => AccountClassification.debit,
    );
  }

  factory WalletModel.fromMap(Map<String, dynamic> map, String id) {
    return WalletModel(
      id: id,
      type: _walletTypeFromMap(map),
      accountClassification: _accountClassificationFromMap(map),
      name: map['name'] ?? '',
      balance: (map['balance'] ?? 0.0).toDouble(),
      includeInBudget: map['includeInBudget'] ?? true,
      interestRate: map['interestRate'] != null
          ? (map['interestRate'] as num).toDouble()
          : null,
      createdAt: map['createdAt'] != null
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
    'type': type.name,
    'accountClassification': accountClassification.name,
    'name': name,
    'balance': balance,
    'includeInBudget': includeInBudget,
    if (interestRate != null) 'interestRate': interestRate,
    'createdAt': FieldValue.serverTimestamp(),
  };

  WalletModel copyWith({
    String? name,
    double? balance,
    AccountClassification? accountClassification,
    bool? includeInBudget,
    double? Function()? interestRate,
  }) => WalletModel(
    id: id,
    type: type,
    accountClassification: accountClassification ?? this.accountClassification,
    name: name ?? this.name,
    balance: balance ?? this.balance,
    includeInBudget: includeInBudget ?? this.includeInBudget,
    interestRate: interestRate != null ? interestRate() : this.interestRate,
    createdAt: createdAt,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WalletModel &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}
