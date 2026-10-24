import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/models/ubp_transaction_model.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/services/envelope_service.dart';

/// Manages persisted UnionBank transactions in Firestore.
///
/// Firestore path: users/{uid}/ubpTransactions/{txId}
///
/// These records are created the first time a UBP transaction is seen
/// (synced from the API or generated from a local transfer) and can be
/// updated later to assign them to an envelope.
class UbpTransactionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String uid;

  UbpTransactionService(this.uid);

  CollectionReference<Map<String, dynamic>> get _col => _firestore
      .collection('users')
      .doc(uid)
      .collection('ubpTransactions');

  CollectionReference<Map<String, dynamic>> get _transfersCol => _firestore
      .collection('users')
      .doc(uid)
      .collection('ubpTransfers');

  /// Streams all stored UBP transactions ordered by date descending.
  /// Also merges legacy records from the old `ubpTransfers` collection
  /// so that data from before this feature exists is never lost.
  Stream<List<UbpTransactionModel>> watchTransactions() {
    return _col.orderBy('date', descending: true).snapshots().asyncMap(
      (snap) async {
        final newTxs = snap.docs
            .map((doc) => UbpTransactionModel.fromMap(doc.data()))
            .toList();

        // Fetch legacy ubpTransfers and merge any that aren't already present
        final legacySnap = await _transfersCol
            .orderBy('createdAt', descending: true)
            .limit(50)
            .get();

        final existingIds = newTxs.map((t) => t.id).toSet();

        final legacyTxs = legacySnap.docs.map((doc) {
          final d = doc.data();
          return UbpTransactionModel(
            id: d['ubpTranId'] ?? d['paymentId'] ?? doc.id,
            description: d['description'] ??
                'Transfer to ${d['recipientName'] ?? 'Recipient'}',
            amount: (d['amount'] as num?)?.toDouble() ?? 0,
            type: 'debit',
            currency: 'PHP',
            date: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
            envelopeId: d['envelopeId'] as String?,
            envelopeName: d['envelopeName'] as String?,
            source: 'transfer',
          );
        }).where((t) => !existingIds.contains(t.id)).toList();

        final combined = [...newTxs, ...legacyTxs];
        combined.sort((a, b) => b.date.compareTo(a.date));
        return combined;
      },
    );
  }

  /// Upserts a list of transactions from the API.
  /// Existing documents (matched by id) are NOT overwritten so that
  /// user-assigned envelope data is preserved.
  Future<void> syncApiTransactions(
    List<Map<String, dynamic>> apiTransactions,
  ) async {
    if (apiTransactions.isEmpty) return;

    final batch = _firestore.batch();

    for (final tx in apiTransactions) {
      // Build a stable ID: prefer the API-provided id, fall back to a hash
      // of description+date so the same transaction always maps to the same doc.
      String id = (tx['id'] as String? ?? '').trim();
      if (id.isEmpty) {
        final desc = (tx['description'] as String? ?? '').replaceAll(' ', '_');
        final date = (tx['date'] as String? ?? DateTime.now().toIso8601String())
            .substring(0, 10);
        final amount = ((tx['amount'] as num?) ?? 0).toStringAsFixed(2);
        id = 'api_${date}_${desc}_$amount'.hashCode.abs().toString();
      }

      final docRef = _col.doc(id);
      final snap = await docRef.get();

      // Only create — never overwrite an existing record so categorization
      // set by the user is preserved.
      if (!snap.exists) {
        DateTime parseDate(dynamic raw) {
          if (raw is Timestamp) return raw.toDate();
          if (raw is String && raw.isNotEmpty) {
            return DateTime.tryParse(raw) ?? DateTime.now();
          }
          return DateTime.now();
        }

        final model = UbpTransactionModel(
          id: id,
          description: tx['description'] as String? ?? 'Transaction',
          amount: (tx['amount'] as num?)?.toDouble() ?? 0,
          type: tx['type'] as String? ?? 'debit',
          currency: tx['currency'] as String? ?? 'PHP',
          date: parseDate(tx['date']),
          source: 'api',
        );
        batch.set(docRef, model.toMap());
      }
    }

    await batch.commit();
  }

  /// Creates or upserts a single transfer transaction (generated locally).
  Future<void> saveTransferTransaction(UbpTransactionModel tx) async {
    await _col.doc(tx.id).set(tx.toMap(), SetOptions(merge: true));
  }

  /// Assigns a bank transaction to an envelope.
  ///
  /// - Writes a record to `users/{uid}/transactions` so it shows up in the
  ///   envelope detail screen alongside manually-logged expenses.
  /// - Decrements `envelope.remainingAmount` by the transaction amount.
  /// - Marks the UBP transaction doc with `envelopeId` / `envelopeName`.
  ///
  /// Pass null [envelopeId] to remove an existing assignment (reverses all
  /// of the above).
  Future<void> categorize({
    required UbpTransactionModel tx,
    required String? envelopeId,
    required String? envelopeName,
    required EnvelopeService envelopeService,
    bool includeInBudget = false,
  }) async {
    // Locate the UBP transaction doc (new collection first, then legacy).
    final newRef = _col.doc(tx.id);
    final newSnap = await newRef.get();

    DocumentReference<Map<String, dynamic>> ubpRef;
    Map<String, dynamic>? ubpData;

    if (newSnap.exists) {
      ubpRef = newRef;
      ubpData = newSnap.data();
    } else {
      final legacyRef = _transfersCol.doc(tx.id);
      final legacySnap = await legacyRef.get();
      if (legacySnap.exists) {
        ubpRef = legacyRef;
        ubpData = legacySnap.data();
      } else {
        // Doc doesn't exist in either collection — use new collection, will be created.
        ubpRef = newRef;
        ubpData = null;
      }
    }

    final existingEnvTxId = ubpData?['envTransactionId'] as String?;

    if (envelopeId != null) {
      // --- Assign to envelope ---

      // Remove previous envelope assignment if switching envelopes.
      if (existingEnvTxId != null &&
          tx.envelopeId != null &&
          tx.envelopeId != envelopeId) {
        await envelopeService.deleteTransaction(
          transactionId: existingEnvTxId,
          envelopeId: tx.envelopeId!,
          amount: tx.amount,
        );
      }

      final envTxRef = _firestore
          .collection('users')
          .doc(uid)
          .collection('transactions')
          .doc();

      await _firestore.runTransaction((t) async {
        final envelopeRef = _firestore
            .collection('users')
            .doc(uid)
            .collection('envelopes')
            .doc(envelopeId);

        // Only touch the envelope budget if the user opted UBP into budgeting.
        if (includeInBudget) {
          final envSnap = await t.get(envelopeRef);
          if (!envSnap.exists) throw Exception('Envelope not found.');
          final currentRemaining =
              (envSnap.data()?['remainingAmount'] ?? 0.0).toDouble();
          t.update(envelopeRef, {
            'remainingAmount': currentRemaining - tx.amount,
          });
        }

        // Always write the transaction record so it appears in the envelope.
        t.set(envTxRef, {
          'id': envTxRef.id,
          'envelopeId': envelopeId,
          'amount': tx.amount,
          'productName': tx.description,
          'walletId': null,
          'source': 'bank',
          'ubpTransactionId': tx.id,
          'timestamp': FieldValue.serverTimestamp(),
        });

        // Mark the UBP doc as categorized.
        t.set(
          ubpRef,
          {
            'id': tx.id,
            'envelopeId': envelopeId,
            'envelopeName': envelopeName,
            'envTransactionId': envTxRef.id,
            'description': tx.description,
            'amount': tx.amount,
            'type': tx.type,
            'currency': tx.currency,
            'date': Timestamp.fromDate(tx.date),
            'source': tx.source,
          },
          SetOptions(merge: true),
        );
      });
    } else {
      // --- Remove assignment ---

      if (existingEnvTxId != null && tx.envelopeId != null) {
        if (includeInBudget) {
          await envelopeService.deleteTransaction(
            transactionId: existingEnvTxId,
            envelopeId: tx.envelopeId!,
            amount: tx.amount,
          );
        } else {
          // Record-only mode — just delete the transaction record,
          // no envelope balance to restore.
          await _firestore
              .collection('users')
              .doc(uid)
              .collection('transactions')
              .doc(existingEnvTxId)
              .delete();
        }
      }

      await ubpRef.set(
        {
          'envelopeId': FieldValue.delete(),
          'envelopeName': FieldValue.delete(),
          'envTransactionId': FieldValue.delete(),
        },
        SetOptions(merge: true),
      );
    }
  }
}

// ---------------------------------------------------------------------------
// Providers
// ---------------------------------------------------------------------------

final ubpTransactionServiceProvider = Provider<UbpTransactionService?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return null;
  return UbpTransactionService(user.uid);
});

final ubpTransactionsStreamProvider =
    StreamProvider<List<UbpTransactionModel>>((ref) {
  final service = ref.watch(ubpTransactionServiceProvider);
  if (service == null) return Stream.value([]);
  return service.watchTransactions();
});
