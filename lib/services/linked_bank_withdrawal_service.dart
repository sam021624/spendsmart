import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LinkedBankWithdrawalQuote {
  const LinkedBankWithdrawalQuote({
    required this.principal,
    required this.fee,
    required this.totalDebit,
    required this.availableBalance,
    required this.hasSufficientFunds,
  });

  final double principal;
  final double fee;
  final double totalDebit;
  final double availableBalance;
  final bool hasSufficientFunds;

  factory LinkedBankWithdrawalQuote.fromMap(Map<String, dynamic> data) {
    return LinkedBankWithdrawalQuote(
      principal: (data['principal'] as num?)?.toDouble() ?? 0,
      fee: (data['fee'] as num?)?.toDouble() ?? 0,
      totalDebit: (data['totalDebit'] as num?)?.toDouble() ?? 0,
      availableBalance: (data['availableBalance'] as num?)?.toDouble() ?? 0,
      hasSufficientFunds: data['hasSufficientFunds'] as bool? ?? false,
    );
  }
}

class LinkedBankWithdrawalReceipt {
  const LinkedBankWithdrawalReceipt({
    required this.operationId,
    required this.cashWalletId,
    required this.cashWalletName,
    required this.principal,
    required this.fee,
    required this.totalDebit,
    required this.newBankBalance,
    required this.simulatorTransactionId,
  });

  final String operationId;
  final String cashWalletId;
  final String cashWalletName;
  final double principal;
  final double fee;
  final double totalDebit;
  final double newBankBalance;
  final String simulatorTransactionId;

  factory LinkedBankWithdrawalReceipt.fromMap(Map<String, dynamic> data) {
    return LinkedBankWithdrawalReceipt(
      operationId: data['operationId'] as String? ?? '',
      cashWalletId: data['cashWalletId'] as String? ?? '',
      cashWalletName: data['cashWalletName'] as String? ?? 'Cash wallet',
      principal: (data['principal'] as num?)?.toDouble() ?? 0,
      fee: (data['fee'] as num?)?.toDouble() ?? 0,
      totalDebit: (data['totalDebit'] as num?)?.toDouble() ?? 0,
      newBankBalance: (data['newBankBalance'] as num?)?.toDouble() ?? 0,
      simulatorTransactionId: data['simulatorTransactionId'] as String? ?? '',
    );
  }
}

class LinkedBankWithdrawalService {
  LinkedBankWithdrawalService({FirebaseFunctions? functions})
    : _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFunctions _functions;

  Future<LinkedBankWithdrawalQuote> quote({
    required String linkedBankId,
    required double amount,
  }) async {
    try {
      final result = await _functions
          .httpsCallable('quoteLinkedBankCashWithdrawal')
          .call({'linkedBankId': linkedBankId, 'amount': amount});
      return LinkedBankWithdrawalQuote.fromMap(
        Map<String, dynamic>.from(result.data as Map),
      );
    } on FirebaseFunctionsException catch (error) {
      throw Exception(
        error.message ?? 'Unable to retrieve a withdrawal quote.',
      );
    }
  }

  Future<LinkedBankWithdrawalReceipt> withdraw({
    required String operationId,
    required String linkedBankId,
    required String cashWalletId,
    required double amount,
  }) async {
    try {
      final result = await _functions
          .httpsCallable('withdrawLinkedBankToCash')
          .call({
            'operationId': operationId,
            'linkedBankId': linkedBankId,
            'cashWalletId': cashWalletId,
            'amount': amount,
          });
      return LinkedBankWithdrawalReceipt.fromMap(
        Map<String, dynamic>.from(result.data as Map),
      );
    } on FirebaseFunctionsException catch (error) {
      throw Exception(error.message ?? 'Cash withdrawal failed.');
    }
  }
}

final linkedBankWithdrawalServiceProvider = Provider(
  (ref) => LinkedBankWithdrawalService(),
);
