import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:spendsmart/models/linked_bank_model.dart';
import 'package:spendsmart/providers/auth_provider.dart';

const String _baseUrl =
    'https://asia-southeast1-spendsmart-bank-simulator.cloudfunctions.net/api';

/// Service for interacting with the SpendSmart Bank Simulator API.
/// Persists linked bank data to Firestore subcollection: users/{uid}/linkedBanks/{bankId}
class BankSimulatorService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  /// Generates the login URL for the WebView.
  String getLoginUrl(String bankId) {
    const redirectUri =
        'https://spendsmart-bank-simulator.web.app/bank-callback';
    return 'https://spendsmart-bank-simulator.web.app/login?bank=$bankId&redirect_uri=$redirectUri';
  }

  /// Exchanges an authorization code for an access token and persists to Firestore.
  Future<LinkedBankModel> exchangeCodeAndLink(String code, String bankId) async {
    final uid = _uid;
    if (uid == null) throw Exception('Not authenticated');

    // Exchange code for token
    final response = await http.post(
      Uri.parse('$_baseUrl/auth/token'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'code': code, 'bankId': bankId}),
    );

    if (response.statusCode != 200) {
      final error = jsonDecode(response.body);
      throw Exception(error['error'] ?? 'Token exchange failed');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final accessToken = data['accessToken'] as String;
    final accountNumber = data['accountNumber'] as String? ?? '****';
    final bankName = data['bankName'] as String? ?? bankId;

    // Fetch initial balance
    double? balance;
    try {
      final balResp = await http.get(
        Uri.parse('$_baseUrl/accounts/balance'),
        headers: {'Authorization': 'Bearer $accessToken'},
      );
      if (balResp.statusCode == 200) {
        final balData = jsonDecode(balResp.body);
        balance = (balData['balance'] as num?)?.toDouble();
      }
    } catch (_) {}

    // Persist to Firestore
    final linkedBank = LinkedBankModel(
      id: bankId,
      bankId: bankId,
      bankName: bankName,
      accountNumber: accountNumber,
      accountName: data['accountName'] as String? ?? bankName,
      accessToken: accessToken,
      linkedAt: DateTime.now(),
      lastBalance: balance,
      lastSyncedAt: DateTime.now(),
    );

    await _firestore
        .collection('users')
        .doc(uid)
        .collection('linkedBanks')
        .doc(bankId)
        .set(linkedBank.toMap());

    return linkedBank;
  }

  /// Fetches the balance for a linked bank using its stored token.
  Future<double?> fetchBalance(String bankId) async {
    final uid = _uid;
    if (uid == null) return null;

    final doc = await _firestore
        .collection('users')
        .doc(uid)
        .collection('linkedBanks')
        .doc(bankId)
        .get();

    if (!doc.exists) return null;
    final token = doc.data()?['accessToken'] as String?;
    if (token == null) return null;

    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/accounts/balance'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final balance = (data['balance'] as num?)?.toDouble();

        // Update cached balance
        await _firestore
            .collection('users')
            .doc(uid)
            .collection('linkedBanks')
            .doc(bankId)
            .update({
          'lastBalance': balance,
          'lastSyncedAt': FieldValue.serverTimestamp(),
        });

        return balance;
      } else if (response.statusCode == 401) {
        debugPrint('[BankSim] Token expired for $bankId');
        return null;
      }
    } catch (e) {
      debugPrint('[BankSim] fetchBalance error: $e');
    }
    return null;
  }

  /// Fetches transactions for a linked bank.
  Future<List<Map<String, dynamic>>> fetchTransactions(String bankId,
      {int limit = 20}) async {
    final uid = _uid;
    if (uid == null) return [];

    final doc = await _firestore
        .collection('users')
        .doc(uid)
        .collection('linkedBanks')
        .doc(bankId)
        .get();

    if (!doc.exists) return [];
    final token = doc.data()?['accessToken'] as String?;
    if (token == null) return [];

    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/accounts/transactions?limit=$limit&offset=0'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return List<Map<String, dynamic>>.from(
          (data['transactions'] as List).map((t) => Map<String, dynamic>.from(t as Map)),
        );
      }
    } catch (e) {
      debugPrint('[BankSim] fetchTransactions error: $e');
    }
    return [];
  }

  /// Unlinks a bank account.
  Future<void> unlinkBank(String bankId) async {
    final uid = _uid;
    if (uid == null) return;

    await _firestore
        .collection('users')
        .doc(uid)
        .collection('linkedBanks')
        .doc(bankId)
        .delete();
  }

  /// Toggles includeInBudget for a linked bank.
  Future<void> toggleIncludeInBudget(String bankId, bool include) async {
    final uid = _uid;
    if (uid == null) return;

    await _firestore
        .collection('users')
        .doc(uid)
        .collection('linkedBanks')
        .doc(bankId)
        .update({'includeInBudget': include});
  }

  /// Streams all linked banks for the current user.
  Stream<List<LinkedBankModel>> watchLinkedBanks() {
    final uid = _uid;
    if (uid == null) return Stream.value([]);

    return _firestore
        .collection('users')
        .doc(uid)
        .collection('linkedBanks')
        .snapshots()
        .map((snap) => snap.docs
            .map((doc) => LinkedBankModel.fromMap(doc.data(), doc.id))
            .toList());
  }
}

final bankSimulatorServiceProvider = Provider((ref) => BankSimulatorService());

/// Stream provider for linked banks.
final linkedBanksStreamProvider = StreamProvider<List<LinkedBankModel>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value([]);
  return ref.watch(bankSimulatorServiceProvider).watchLinkedBanks();
});
