import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class BankLinkingService {
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  /// Initiates bank account linking flow
  /// Returns login URL and reference ID
  Future<Map<String, dynamic>> initiateBankLinking(String bankCode) async {
    try {
      final callable = _functions.httpsCallable('initiateBankLinking');
      final result = await callable.call({'bankCode': bankCode});
      return {
        'loginUrl': result.data['loginUrl'] as String,
        'referenceId': result.data['referenceId'] as String,
      };
    } on FirebaseFunctionsException catch (e) {
      debugPrint('[BankLinkingService] Error: ${e.message}');
      rethrow;
    }
  }

  /// Completes bank account linking after user authenticates
  Future<bool> completeBankLinking(String referenceId) async {
    try {
      final callable = _functions.httpsCallable('completeBankLinking');
      final result = await callable.call({'referenceId': referenceId});
      return result.data['success'] as bool;
    } on FirebaseFunctionsException catch (e) {
      debugPrint('[BankLinkingService] Error: ${e.message}');
      rethrow;
    }
  }

  /// Fetches bank account balance and transactions
  Future<Map<String, dynamic>> getBankData() async {
    try {
      final callable = _functions.httpsCallable('getBankData');
      final result = await callable.call();
      return {
        'balance': result.data['balance'] as double,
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

  /// Unlinks bank account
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
