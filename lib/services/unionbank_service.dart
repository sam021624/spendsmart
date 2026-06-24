import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Service for interacting with UnionBank APIs via Firebase Cloud Functions.
class UnionBankService {
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  /// Initiates bank account linking via UnionBank OAuth2.
  /// Returns loginUrl (UBP Online Login page) and referenceId.
  Future<Map<String, dynamic>> initiateLinking() async {
    try {
      final callable = _functions.httpsCallable('initiateUnionBankLinking');
      final result = await callable.call();
      return {
        'loginUrl': result.data['loginUrl'] as String?,
        'referenceId': result.data['referenceId'] as String?,
      };
    } on FirebaseFunctionsException catch (e) {
      debugPrint('[UnionBankService] initiateLinking error: ${e.message}');
      rethrow;
    }
  }

  /// Completes bank account linking after user authenticates via UnionBank Online.
  /// Pass the authorization code returned in the callback URL.
  Future<Map<String, dynamic>> completeLinking(String code) async {
    try {
      final callable = _functions.httpsCallable('completeUnionBankLinking');
      final result = await callable.call({'code': code});
      return {
        'success': result.data['success'] as bool,
        'bankName': result.data['bankName'] as String? ?? 'UnionBank',
        'accountNumber': result.data['accountNumber'] as String? ?? '****',
      };
    } on FirebaseFunctionsException catch (e) {
      debugPrint('[UnionBankService] completeLinking error: ${e.message}');
      rethrow;
    }
  }

  /// Fetches bank account balance and recent transactions from UnionBank.
  Future<Map<String, dynamic>> getBankData() async {
    try {
      final callable = _functions.httpsCallable('getUnionBankData');
      final result = await callable.call();
      return {
        'balance': (result.data['balance'] as num).toDouble(),
        'currency': result.data['currency'] as String,
        'transactions': List<Map<String, dynamic>>.from(
          (result.data['transactions'] as List).map(
            (tx) => Map<String, dynamic>.from(tx as Map),
          ),
        ),
      };
    } on FirebaseFunctionsException catch (e) {
      debugPrint('[UnionBankService] getBankData error: ${e.message}');
      rethrow;
    }
  }

  /// Transfers funds via UnionBank (UBP-to-UBP, InstaPay, or PESONet).
  Future<Map<String, dynamic>> transfer({
    required double amount,
    required String accountNumber,
    String? recipientName,
    String transferType = 'ubp', // 'ubp' | 'instapay' | 'pesonet'
    String? receivingBankCode,
    String? remarks,
  }) async {
    try {
      final callable = _functions.httpsCallable('unionBankTransfer');
      final result = await callable.call({
        'amount': amount,
        'currency': 'PHP',
        'accountNumber': accountNumber,
        'recipientName': recipientName ?? 'Recipient',
        'transferType': transferType,
        if (receivingBankCode != null) 'receivingBankCode': receivingBankCode,
        if (remarks != null) 'remarks': remarks,
      });
      return {
        'success': result.data['success'] as bool,
        'paymentId': result.data['paymentId'] as String? ?? '',
        'status': result.data['status'] as String? ?? 'unknown',
        'ubpTranId': result.data['ubpTranId'] as String? ?? '',
      };
    } on FirebaseFunctionsException catch (e) {
      debugPrint('[UnionBankService] transfer error: ${e.message}');
      rethrow;
    }
  }

  /// Unlinks UnionBank account.
  Future<bool> unlinkAccount() async {
    try {
      final callable = _functions.httpsCallable('unlinkUnionBank');
      final result = await callable.call();
      return result.data['success'] as bool;
    } on FirebaseFunctionsException catch (e) {
      debugPrint('[UnionBankService] unlinkAccount error: ${e.message}');
      rethrow;
    }
  }
}

final unionBankServiceProvider = Provider((ref) => UnionBankService());
