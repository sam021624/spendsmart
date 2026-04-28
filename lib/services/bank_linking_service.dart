import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class BankLinkingService {
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  /// Initiates bank account linking via Finverse.
  /// Returns loginUrl (Finverse Link UI) and referenceId (link token).
  /// Pass optional institutionId to pre-select a bank.
  Future<Map<String, dynamic>> initiateBankLinking({
    String? institutionId,
  }) async {
    try {
      final callable = _functions.httpsCallable('initiateBankLinking');
      final result = await callable.call({
        if (institutionId != null) 'institutionId': institutionId,
      });
      return {
        'loginUrl': result.data['loginUrl'] as String,
        'referenceId': result.data['referenceId'] as String,
      };
    } on FirebaseFunctionsException catch (e) {
      debugPrint('[BankLinkingService] Error: ${e.message}');
      rethrow;
    }
  }

  /// Completes bank account linking after user authenticates via Finverse Link UI.
  /// Pass the authorization code returned in the callback URL.
  Future<Map<String, dynamic>> completeBankLinking(String code) async {
    try {
      final callable = _functions.httpsCallable('completeBankLinking');
      final result = await callable.call({'code': code});
      return {
        'success': result.data['success'] as bool,
        'bankName': result.data['bankName'] as String? ?? '',
        'accountNumber': result.data['accountNumber'] as String? ?? '',
      };
    } on FirebaseFunctionsException catch (e) {
      debugPrint('[BankLinkingService] Error: ${e.message}');
      rethrow;
    }
  }

  /// Fetches bank account balance and recent transactions from Finverse.
  Future<Map<String, dynamic>> getBankData() async {
    try {
      final callable = _functions.httpsCallable('getBankData');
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
      debugPrint('[BankLinkingService] Error: ${e.message}');
      rethrow;
    }
  }

  /// Unlinks bank account (removes Finverse tokens).
  Future<bool> unlinkBankAccount() async {
    try {
      final callable = _functions.httpsCallable('unlinkBankAccount');
      final result = await callable.call();
      return result.data['success'] as bool;
    } on FirebaseFunctionsException catch (e) {
      debugPrint('[BankLinkingService] Error: ${e.message}');
      rethrow;
    }
  }
}

final bankLinkingServiceProvider = Provider((ref) => BankLinkingService());
