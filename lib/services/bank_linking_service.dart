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

  /// Initiates payment mandate setup via Finverse Link UI.
  Future<Map<String, dynamic>> initiatePaymentSetup() async {
    try {
      final callable = _functions.httpsCallable('initiatePaymentSetup');
      final result = await callable.call();
      return {
        'loginUrl': result.data['loginUrl'] as String,
        'referenceId': result.data['referenceId'] as String,
      };
    } on FirebaseFunctionsException catch (e) {
      debugPrint('[BankLinkingService] Payment setup error: ${e.message}');
      rethrow;
    }
  }

  /// Completes payment mandate setup after user authorizes.
  Future<Map<String, dynamic>> completePaymentSetup(String code) async {
    try {
      final callable = _functions.httpsCallable('completePaymentSetup');
      final result = await callable.call({'code': code});
      return {
        'success': result.data['success'] as bool,
        'paymentMethodId': result.data['paymentMethodId'] as String?,
        'message': result.data['message'] as String? ?? '',
      };
    } on FirebaseFunctionsException catch (e) {
      debugPrint('[BankLinkingService] Payment setup complete error: ${e.message}');
      rethrow;
    }
  }

  /// Initiates a payment via Finverse from the linked bank account.
  Future<Map<String, dynamic>> initiatePayment({
    required double amount,
    required String currency,
    required String description,
    required String recipientName,
    required String recipientAccountNumber,
    String? recipientBankCode,
  }) async {
    try {
      final callable = _functions.httpsCallable('initiatePayment');
      final result = await callable.call({
        'amount': amount,
        'currency': currency,
        'description': description,
        'recipientName': recipientName,
        'recipientAccountNumber': recipientAccountNumber,
        if (recipientBankCode != null) 'recipientBankCode': recipientBankCode,
      });
      return {
        'success': result.data['success'] as bool,
        'paymentId': result.data['paymentId'] as String? ?? '',
        'status': result.data['status'] as String? ?? 'unknown',
      };
    } on FirebaseFunctionsException catch (e) {
      debugPrint('[BankLinkingService] Payment error: ${e.message}');
      rethrow;
    }
  }

  /// Gets the status of a previously initiated payment.
  Future<Map<String, dynamic>> getPaymentStatus(String paymentId) async {
    try {
      final callable = _functions.httpsCallable('getPaymentStatus');
      final result = await callable.call({'paymentId': paymentId});
      return {
        'paymentId': result.data['paymentId'] as String? ?? '',
        'status': result.data['status'] as String? ?? 'unknown',
      };
    } on FirebaseFunctionsException catch (e) {
      debugPrint('[BankLinkingService] Status error: ${e.message}');
      rethrow;
    }
  }
}

final bankLinkingServiceProvider = Provider((ref) => BankLinkingService());
