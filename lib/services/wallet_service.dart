import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:spendsmart/models/wallet_model.dart';
import 'package:spendsmart/models/wallet_transaction_model.dart';

class WalletService {
  final FirebaseFirestore _firestore;
  final String uid;

  WalletService(this.uid, {FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  // ---------------------------------------------------------------------------
  // Wallet CRUD
  // ---------------------------------------------------------------------------

  /// Streams all wallets for the current user, ordered by createdAt ascending.
  ///
  /// Sorting happens after reading so legacy wallet documents that do not yet
  /// contain `createdAt` remain visible.
  Stream<List<WalletModel>> watchWallets() {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('wallets')
        .snapshots()
        .map((snapshot) {
          final wallets = snapshot.docs
              .map((doc) => WalletModel.fromMap(doc.data(), doc.id))
              .toList();
          wallets.sort(
            (first, second) => first.createdAt.compareTo(second.createdAt),
          );
          return wallets;
        });
  }

  /// Creates a new wallet with an initial balance of 0.00 (or optional starting balance).
  ///
  /// Validates:
  /// - [name] must be non-empty and at most 50 characters.
  /// - [interestRate] if provided must be between 0 and 100.
  /// - [initialBalance] if provided must be >= 0.
  Future<void> createWallet({
    required WalletType type,
    required AccountClassification accountClassification,
    required String name,
    bool includeInBudget = true,
    double? interestRate,
    double? initialBalance,
  }) async {
    if (name.trim().isEmpty) {
      throw ArgumentError('Wallet name must not be empty.');
    }
    if (name.length > 50) {
      throw ArgumentError('Wallet name must be 50 characters or fewer.');
    }
    if (interestRate != null && (interestRate < 0 || interestRate > 100)) {
      throw ArgumentError('Interest rate must be between 0% and 100%.');
    }
    if (initialBalance != null && initialBalance < 0) {
      throw ArgumentError('Starting balance cannot be negative.');
    }

    final docRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('wallets')
        .doc();

    final startingBalance = initialBalance ?? 0.0;

    final data = <String, dynamic>{
      'type': type.name,
      'accountClassification': accountClassification.name,
      'name': name,
      'balance': startingBalance,
      'includeInBudget': includeInBudget,
      'createdAt': FieldValue.serverTimestamp(),
    };

    if (interestRate != null) {
      data['interestRate'] = interestRate;
    }

    await docRef.set(data);

    // If initial balance > 0, record it as an income transaction
    if (startingBalance > 0) {
      await docRef.collection('transactions').doc().set({
        'type': WalletTransactionType.income.name,
        'amount': startingBalance,
        'description': 'Starting balance',
        'date': Timestamp.fromDate(DateTime.now()),
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  /// Updates the display name of an existing wallet.
  ///
  /// Validates:
  /// - [name] must be non-empty, non-whitespace-only, and at most 100 characters.
  Future<void> updateWalletName({
    required String walletId,
    required String name,
  }) async {
    if (name.trim().isEmpty) {
      throw ArgumentError('Wallet name must not be empty or whitespace only.');
    }
    if (name.length > 100) {
      throw ArgumentError('Wallet name must be 100 characters or fewer.');
    }

    await _firestore
        .collection('users')
        .doc(uid)
        .collection('wallets')
        .doc(walletId)
        .update({'name': name});
  }

  /// Updates whether a wallet is included in the Ready To Assign calculation.
  Future<void> updateWalletBudgetInclusion({
    required String walletId,
    required bool includeInBudget,
  }) async {
    await _firestore
        .collection('users')
        .doc(uid)
        .collection('wallets')
        .doc(walletId)
        .update({'includeInBudget': includeInBudget});
  }

  /// Updates (or removes) the interest rate of a wallet.
  ///
  /// Pass `null` to remove the interest rate.
  /// Validates:
  /// - If provided, [interestRate] must be between 0 and 100.
  Future<void> updateWalletInterestRate({
    required String walletId,
    required double? interestRate,
  }) async {
    if (interestRate != null && (interestRate < 0 || interestRate > 100)) {
      throw ArgumentError('Interest rate must be between 0% and 100%.');
    }

    await _firestore
        .collection('users')
        .doc(uid)
        .collection('wallets')
        .doc(walletId)
        .update({
          'interestRate':
              interestRate, // Firestore stores null as field removal
        });
  }

  /// Directly sets the balance of a wallet (not a transaction delta).
  ///
  /// Validates:
  /// - [balance] must be between 0.0 and 9,999,999.99 inclusive.
  /// - [balance] must have at most 2 decimal places.
  Future<void> updateWalletBalance({
    required String walletId,
    required double balance,
  }) async {
    if (balance < 0.0) {
      throw ArgumentError('Balance must be non-negative.');
    }
    if (balance > 9999999.99) {
      throw ArgumentError('Balance must not exceed 9,999,999.99.');
    }
    // Check max 2 decimal places by rounding and comparing.
    if ((balance * 100).round() / 100 != balance) {
      throw ArgumentError('Balance must have at most 2 decimal places.');
    }

    await _firestore
        .collection('users')
        .doc(uid)
        .collection('wallets')
        .doc(walletId)
        .update({'balance': balance});
  }

  /// Deletes a wallet and all its transaction sub-documents in a single batch.
  Future<void> deleteWallet(String walletId) async {
    final walletRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('wallets')
        .doc(walletId);

    final txSnap = await walletRef.collection('transactions').get();
    final batch = _firestore.batch();
    for (final doc in txSnap.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(walletRef);
    await batch.commit();
  }

  // ---------------------------------------------------------------------------
  // Transaction CRUD
  // ---------------------------------------------------------------------------

  /// Streams all transactions for a wallet, ordered by date descending.
  Stream<List<WalletTransactionModel>> watchTransactions(String walletId) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('wallets')
        .doc(walletId)
        .collection('transactions')
        .orderBy('date', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => WalletTransactionModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  /// Validates the inputs for [addTransaction] and throws [ArgumentError] if
  /// any constraint is violated.
  ///
  /// Extracted as a static method so it can be unit-tested without a Firestore
  /// connection.
  ///
  /// Validates (Req 3.1, 3.4, 3.5, 3.6, 3.7):
  /// - [amount] must be between 0.01 and 9,999,999.99 inclusive.
  /// - [description] must be non-empty and at most 200 characters.
  /// - [date] must not be in the future (date-only comparison).
  /// - For [WalletTransactionType.expense], [amount] must not exceed
  ///   [currentBalance].
  static void validateAddTransaction({
    required WalletTransactionType type,
    required double amount,
    required String description,
    required DateTime date,
    required double currentBalance,
  }) {
    if (amount < 0.01) {
      throw ArgumentError('Transaction amount must be at least 0.01.');
    }
    if (amount > 9999999.99) {
      throw ArgumentError('Transaction amount must not exceed 9,999,999.99.');
    }
    if (description.trim().isEmpty) {
      throw ArgumentError('Description must not be empty.');
    }
    if (description.length > 200) {
      throw ArgumentError('Description must be 200 characters or fewer.');
    }

    // Strip time component so a transaction dated "today" is always accepted
    // regardless of the time of day.
    final today = DateTime.now();
    final todayDateOnly = DateTime(today.year, today.month, today.day);
    final txDateOnly = DateTime(date.year, date.month, date.day);
    if (txDateOnly.isAfter(todayDateOnly)) {
      throw ArgumentError('Transaction date must not be in the future.');
    }

    // Expense pre-check against the caller-supplied balance (fast path).
    // The authoritative check is repeated inside runTransaction below.
    if (type == WalletTransactionType.expense && amount > currentBalance) {
      throw ArgumentError('Expense amount exceeds the current wallet balance.');
    }
  }

  /// Validates the inputs for [transferBetweenWallets] and throws
  /// [ArgumentError] if any constraint is violated.
  ///
  /// Extracted as a static method so it can be unit-tested without a Firestore
  /// connection.
  ///
  /// Validates (Req 8.5, 8.6, 8.7):
  /// - [fromWalletId] must differ from [toWalletId].
  /// - [amount] must be greater than 0.
  /// - [fee] must be non-negative.
  /// - [amount] + [fee] must not exceed [fromBalance].
  static void validateTransfer({
    required double amount,
    required double fee,
    required double fromBalance,
    required String fromWalletId,
    required String toWalletId,
  }) {
    if (fromWalletId == toWalletId) {
      throw ArgumentError('From and To wallets must be different accounts.');
    }
    if (amount <= 0) {
      throw ArgumentError('Transfer amount must be greater than zero.');
    }
    if (fee < 0) {
      throw ArgumentError('Transfer fee must be non-negative.');
    }
    if (amount + fee > fromBalance) {
      throw ArgumentError(
        'Transfer amount plus fee exceeds the available balance.',
      );
    }
  }

  /// Atomically transfers [amount] from one wallet to another, optionally
  /// deducting a [fee] from the source wallet.
  ///
  /// Uses [FirebaseFirestore.runTransaction] to:
  /// 1. Read the latest [fromWallet] balance (authoritative check).
  /// 2. Verify [amount] + [fee] ≤ latestBalance.
  /// 3. Deduct [amount] + [fee] from [fromWallet].
  /// 4. Add [amount] to [toWallet].
  /// 5. Write an `expense` transaction record under [fromWallet]/transactions.
  /// 6. Write an `income` transaction record under [toWallet]/transactions.
  ///
  /// Throws [ArgumentError] on validation failure (pre-flight and inside
  /// the transaction for stale-balance protection).
  Future<void> transferBetweenWallets({
    required String fromWalletId,
    required String toWalletId,
    required double amount,
    required double fee,
    required String description,
    required DateTime date,
    required double fromCurrentBalance,
  }) async {
    // Pre-flight validation (throws ArgumentError on invalid input).
    validateTransfer(
      amount: amount,
      fee: fee,
      fromBalance: fromCurrentBalance,
      fromWalletId: fromWalletId,
      toWalletId: toWalletId,
    );

    final walletsRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('wallets');

    final fromWalletRef = walletsRef.doc(fromWalletId);
    final toWalletRef = walletsRef.doc(toWalletId);
    final fromTxRef = fromWalletRef.collection('transactions').doc();
    final toTxRef = toWalletRef.collection('transactions').doc();

    final txDate = Timestamp.fromDate(date);

    await _firestore.runTransaction((transaction) async {
      final fromSnap = await transaction.get(fromWalletRef);
      if (!fromSnap.exists) {
        throw Exception('Source wallet not found.');
      }

      final latestFromBalance = (fromSnap.data()?['balance'] ?? 0.0).toDouble();

      // Authoritative balance check inside the transaction.
      if (amount + fee > latestFromBalance) {
        throw ArgumentError(
          'Transfer amount plus fee exceeds the available balance.',
        );
      }

      final newFromBalance = latestFromBalance - amount - fee;
      final toSnap = await transaction.get(toWalletRef);
      if (!toSnap.exists) {
        throw Exception('Destination wallet not found.');
      }
      final latestToBalance = (toSnap.data()?['balance'] ?? 0.0).toDouble();
      final newToBalance = latestToBalance + amount;

      // Update balances.
      transaction.update(fromWalletRef, {'balance': newFromBalance});
      transaction.update(toWalletRef, {'balance': newToBalance});

      // Write expense record under from-wallet.
      transaction.set(fromTxRef, {
        'type': WalletTransactionType.expense.name,
        'amount': amount + fee,
        'description': description,
        'date': txDate,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Write income record under to-wallet.
      transaction.set(toTxRef, {
        'type': WalletTransactionType.income.name,
        'amount': amount,
        'description': description,
        'date': txDate,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Logs a wallet transaction and atomically updates the wallet balance.
  ///
  /// Validates (Req 3.1):
  /// - [amount] must be between 0.01 and 9,999,999.99 inclusive.
  /// - [description] must be non-empty and at most 200 characters.
  /// - [date] must not be in the future.
  /// - For [WalletTransactionType.expense], [amount] must not exceed
  ///   the wallet's current balance as read inside the Firestore transaction
  ///   (guards against stale [currentBalance] passed by the caller).
  ///
  /// Uses [FirebaseFirestore.runTransaction] to atomically:
  /// - Write the transaction sub-document under
  ///   `users/{uid}/wallets/{walletId}/transactions/{transactionId}`.
  /// - Update the wallet `balance` field (Req 3.2, 3.3, 3.10).
  Future<String> addTransaction({
    required String walletId,
    required WalletTransactionType type,
    required double amount,
    required String description,
    required DateTime date,
    required double currentBalance,
  }) async {
    // Pre-flight validation (throws ArgumentError on invalid input).
    validateAddTransaction(
      type: type,
      amount: amount,
      description: description,
      date: date,
      currentBalance: currentBalance,
    );

    // --- Atomic Firestore write (Req 3.2, 3.3, 3.8, 3.10) ------------------

    final walletRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('wallets')
        .doc(walletId);
    final txRef = walletRef.collection('transactions').doc();

    await _firestore.runTransaction((transaction) async {
      final walletSnap = await transaction.get(walletRef);
      if (!walletSnap.exists) {
        throw Exception('Wallet not found.');
      }

      final latestBalance = (walletSnap.data()?['balance'] ?? 0.0).toDouble();

      // Authoritative balance check inside the transaction (Req 3.4).
      if (type == WalletTransactionType.expense && amount > latestBalance) {
        throw ArgumentError(
          'Expense amount exceeds the current wallet balance.',
        );
      }

      final newBalance = type == WalletTransactionType.income
          ? latestBalance + amount
          : latestBalance - amount;

      transaction.update(walletRef, {'balance': newBalance});
      transaction.set(txRef, {
        'type': type.name,
        'amount': amount,
        'description': description,
        'date': Timestamp.fromDate(date),
        'createdAt': FieldValue.serverTimestamp(),
      });
    });

    return txRef.id;
  }

  /// Updates a wallet transaction and every record linked to it.
  ///
  /// Standalone wallet transactions update their own balance. Linked envelope
  /// expenses and bill payments update the wallet, envelope, and root record
  /// in one transaction so their balances cannot diverge.
  Future<void> updateTransaction({
    required String walletId,
    required String transactionId,
    required double amount,
    required String description,
  }) async {
    if (amount < 0.01 || amount > 9999999.99) {
      throw ArgumentError(
        'Transaction amount must be between ₱0.01 and ₱9,999,999.99.',
      );
    }
    if ((amount * 100).round() / 100 != amount) {
      throw ArgumentError(
        'Transaction amount must have at most two decimal places.',
      );
    }
    if (description.trim().isEmpty || description.length > 200) {
      throw ArgumentError('Description must be between 1 and 200 characters.');
    }

    final userDoc = _firestore.collection('users').doc(uid);
    final walletRef = userDoc.collection('wallets').doc(walletId);
    final walletTransactionRef = walletRef
        .collection('transactions')
        .doc(transactionId);

    await _firestore.runTransaction((transaction) async {
      final walletSnapshot = await transaction.get(walletRef);
      final walletTransactionSnapshot = await transaction.get(
        walletTransactionRef,
      );
      if (!walletSnapshot.exists) throw Exception('Wallet not found.');
      if (!walletTransactionSnapshot.exists) {
        throw Exception('Transaction not found.');
      }

      final transactionData = walletTransactionSnapshot.data()!;
      final previousAmount = ((transactionData['amount'] ?? 0.0) as num)
          .toDouble();
      final transactionType = transactionData['type'] as String? ?? 'expense';
      final operationType = transactionData['operationType'] as String?;
      final operationId = transactionData['operationId'] as String?;
      final walletBalance = ((walletSnapshot.data()?['balance'] ?? 0.0) as num)
          .toDouble();

      if (operationId != null && operationId.isNotEmpty) {
        throw ArgumentError(
          'Auto-allocated income must be adjusted from its original income entry.',
        );
      }

      if (operationType == 'envelopeExpense' ||
          operationType == 'billPayment') {
        final envelopeId = transactionData['envelopeId'] as String?;
        final rootTransactionId =
            transactionData['rootTransactionId'] as String?;
        if (envelopeId == null || rootTransactionId == null) {
          throw Exception('The linked transaction reference is missing.');
        }

        final envelopeRef = userDoc.collection('envelopes').doc(envelopeId);
        final rootTransactionRef = userDoc
            .collection('transactions')
            .doc(rootTransactionId);
        final envelopeSnapshot = await transaction.get(envelopeRef);
        final rootTransactionSnapshot = await transaction.get(
          rootTransactionRef,
        );
        if (!envelopeSnapshot.exists) {
          throw Exception('Linked envelope not found.');
        }
        if (!rootTransactionSnapshot.exists) {
          throw Exception('Linked transaction record not found.');
        }

        final revisedWalletBalance = walletBalance + previousAmount - amount;
        if (revisedWalletBalance < 0) {
          throw ArgumentError(
            'Updated amount exceeds the available wallet balance.',
          );
        }

        if (operationType == 'envelopeExpense') {
          final remainingAmount =
              ((envelopeSnapshot.data()?['remainingAmount'] ?? 0.0) as num)
                  .toDouble();
          final revisedRemaining = remainingAmount + previousAmount - amount;
          transaction.update(envelopeRef, {
            'remainingAmount': revisedRemaining,
          });
        } else {
          final originalBudget =
              ((transactionData['previousBudgetAmount'] ?? 0.0) as num)
                  .toDouble();
          if (amount > originalBudget) {
            throw ArgumentError(
              'Updated payment amount exceeds the bill budget.',
            );
          }
          transaction.update(envelopeRef, {
            'budgetAmount': amount,
            'remainingAmount': 0.0,
          });
        }

        transaction.update(walletRef, {'balance': revisedWalletBalance});
        transaction.update(walletTransactionRef, {
          'amount': amount,
          'description': description.trim(),
        });
        transaction.update(rootTransactionRef, {
          'amount': amount,
          'productName': description.trim(),
        });
        return;
      }

      final revisedWalletBalance =
          transactionType == WalletTransactionType.expense.name
          ? walletBalance + previousAmount - amount
          : walletBalance - previousAmount + amount;
      if (revisedWalletBalance < 0) {
        throw ArgumentError(
          'Updated amount would make the wallet balance negative.',
        );
      }

      transaction.update(walletRef, {'balance': revisedWalletBalance});
      transaction.update(walletTransactionRef, {
        'amount': amount,
        'description': description.trim(),
      });
    });
  }

  /// Updates a standalone wallet transaction, including its type, occurrence
  /// time, and account. Linked envelope, bill, and allocation records retain
  /// their dedicated multi-document update flows.
  Future<void> updateStandaloneTransaction({
    required String sourceWalletId,
    required String transactionId,
    required String destinationWalletId,
    required WalletTransactionType type,
    required double amount,
    required String description,
    required DateTime date,
  }) async {
    if (!amount.isFinite || amount < 0.01 || amount > 9999999.99) {
      throw ArgumentError(
        'Transaction amount must be between ₱0.01 and ₱9,999,999.99.',
      );
    }
    if ((amount * 100).round() / 100 != amount) {
      throw ArgumentError(
        'Transaction amount must have at most two decimal places.',
      );
    }
    final trimmedDescription = description.trim();
    if (trimmedDescription.isEmpty || trimmedDescription.length > 200) {
      throw ArgumentError('Description must be between 1 and 200 characters.');
    }
    if (date.isAfter(DateTime.now())) {
      throw ArgumentError('Transaction date and time cannot be in the future.');
    }

    final userDoc = _firestore.collection('users').doc(uid);
    final sourceWalletRef = userDoc.collection('wallets').doc(sourceWalletId);
    final destinationWalletRef = userDoc
        .collection('wallets')
        .doc(destinationWalletId);
    final sourceTransactionRef = sourceWalletRef
        .collection('transactions')
        .doc(transactionId);

    await _firestore.runTransaction((transaction) async {
      final sourceWalletSnapshot = await transaction.get(sourceWalletRef);
      final destinationWalletSnapshot = sourceWalletId == destinationWalletId
          ? sourceWalletSnapshot
          : await transaction.get(destinationWalletRef);
      final sourceTransactionSnapshot = await transaction.get(
        sourceTransactionRef,
      );
      if (!sourceWalletSnapshot.exists || !destinationWalletSnapshot.exists) {
        throw Exception('Wallet not found.');
      }
      if (!sourceTransactionSnapshot.exists) {
        throw Exception('Transaction not found.');
      }

      final transactionData = sourceTransactionSnapshot.data()!;
      if (transactionData['operationType'] != null ||
          transactionData['operationId'] != null) {
        throw ArgumentError(
          'Linked transactions must be edited from their original flow.',
        );
      }

      final previousAmount = ((transactionData['amount'] ?? 0.0) as num)
          .toDouble();
      final previousType = transactionData['type'] as String? ?? 'expense';
      final sourceBalance =
          ((sourceWalletSnapshot.data()?['balance'] ?? 0.0) as num).toDouble();
      final destinationBalance =
          ((destinationWalletSnapshot.data()?['balance'] ?? 0.0) as num)
              .toDouble();
      final sourceAfterReversal =
          previousType == WalletTransactionType.expense.name
          ? sourceBalance + previousAmount
          : sourceBalance - previousAmount;
      if (sourceAfterReversal < 0) {
        throw ArgumentError(
          'The source account no longer has the original income amount.',
        );
      }

      final targetBase = sourceWalletId == destinationWalletId
          ? sourceAfterReversal
          : destinationBalance;
      final targetFinal = type == WalletTransactionType.expense
          ? targetBase - amount
          : targetBase + amount;
      if (targetFinal < 0) {
        throw ArgumentError(
          'Updated expense amount exceeds the selected account balance.',
        );
      }

      final updatedTransaction = <String, dynamic>{
        ...transactionData,
        'type': type.name,
        'amount': amount,
        'description': trimmedDescription,
        'date': Timestamp.fromDate(date),
      };
      if (sourceWalletId == destinationWalletId) {
        transaction.update(sourceWalletRef, {'balance': targetFinal});
        transaction.update(sourceTransactionRef, updatedTransaction);
      } else {
        final destinationTransactionRef = destinationWalletRef
            .collection('transactions')
            .doc();
        transaction.update(sourceWalletRef, {'balance': sourceAfterReversal});
        transaction.update(destinationWalletRef, {'balance': targetFinal});
        transaction.delete(sourceTransactionRef);
        transaction.set(destinationTransactionRef, updatedTransaction);
      }
    });
  }

  /// Deletes a wallet transaction and reverses any linked operation.
  ///
  /// Linked expenses, bill payments, and auto-allocated income are reverted
  /// across every affected document in one Firestore transaction. Legacy
  /// transactions without a link keep the original wallet-only behavior.
  Future<void> deleteTransaction({
    required String walletId,
    required String transactionId,
    required WalletTransactionType type,
    required double amount,
  }) async {
    final userDoc = _firestore.collection('users').doc(uid);
    final walletRef = userDoc.collection('wallets').doc(walletId);
    final txRef = walletRef.collection('transactions').doc(transactionId);

    // Records created before wallet/root IDs were linked can still be
    // reconciled when exactly one envelope transaction matches. Ambiguous
    // matches deliberately fall back to wallet-only deletion.
    DocumentReference<Map<String, dynamic>>? legacyRootTransactionRef;
    final existingWalletTransaction = await txRef.get();
    if (existingWalletTransaction.exists) {
      final existingData = existingWalletTransaction.data()!;
      final isLegacyExpense =
          existingData['type'] == WalletTransactionType.expense.name &&
          existingData['operationId'] == null &&
          existingData['operationType'] == null;
      if (isLegacyExpense) {
        final legacyAmount = ((existingData['amount'] ?? 0.0) as num)
            .toDouble();
        final legacyDescription = existingData['description'] as String? ?? '';
        final rootCandidates = await userDoc
            .collection('transactions')
            .where('walletId', isEqualTo: walletId)
            .get();
        final matches = rootCandidates.docs.where((doc) {
          final data = doc.data();
          return ((data['amount'] ?? 0.0) as num).toDouble() == legacyAmount &&
              data['productName'] == legacyDescription;
        }).toList();
        if (matches.length == 1) {
          legacyRootTransactionRef = matches.single.reference;
        }
      }
    }

    await _firestore.runTransaction((transaction) async {
      final walletSnap = await transaction.get(walletRef);
      final txSnap = await transaction.get(txRef);
      if (!walletSnap.exists) throw Exception('Wallet not found.');
      if (!txSnap.exists) throw Exception('Transaction not found.');

      final txData = txSnap.data()!;
      final transactionAmount = ((txData['amount'] ?? 0.0) as num).toDouble();
      final transactionType = txData['type'] as String? ?? type.name;
      final walletBalance = ((walletSnap.data()?['balance'] ?? 0.0) as num)
          .toDouble();
      final operationId = txData['operationId'] as String?;

      if (operationId != null && operationId.isNotEmpty) {
        final operationRef = userDoc
            .collection('walletOperations')
            .doc(operationId);
        final operationSnap = await transaction.get(operationRef);
        if (!operationSnap.exists) {
          throw Exception('The linked transaction operation was not found.');
        }

        final operationData = operationSnap.data()!;
        if (operationData['type'] == 'incomeAllocation') {
          final rawLegs = (operationData['walletLegs'] as List? ?? [])
              .whereType<Map>()
              .map((leg) => Map<String, dynamic>.from(leg))
              .toList();
          final rawDeltas = Map<String, dynamic>.from(
            operationData['envelopeDeltas'] as Map? ?? const {},
          );
          final savingsPortion =
              ((operationData['savingsPortion'] ?? 0.0) as num).toDouble();
          final legWalletRefs =
              <String, DocumentReference<Map<String, dynamic>>>{
                for (final leg in rawLegs)
                  leg['walletId'] as String: userDoc
                      .collection('wallets')
                      .doc(leg['walletId'] as String),
              };
          final legWalletSnapshots =
              <String, DocumentSnapshot<Map<String, dynamic>>>{
                for (final entry in legWalletRefs.entries)
                  entry.key: await transaction.get(entry.value),
              };
          final legTransactionRefs = <DocumentReference<Map<String, dynamic>>>[
            for (final leg in rawLegs)
              legWalletRefs[leg['walletId'] as String]!
                  .collection('transactions')
                  .doc(leg['transactionId'] as String),
          ];
          final envelopeRefs =
              <String, DocumentReference<Map<String, dynamic>>>{
                for (final envelopeId in rawDeltas.keys)
                  envelopeId: userDoc.collection('envelopes').doc(envelopeId),
              };
          final envelopeSnapshots =
              <String, DocumentSnapshot<Map<String, dynamic>>>{
                for (final entry in envelopeRefs.entries)
                  entry.key: await transaction.get(entry.value),
              };
          final userSnap = await transaction.get(userDoc);

          if (!userSnap.exists) throw Exception('User not found.');
          for (final entry in legWalletSnapshots.entries) {
            if (!entry.value.exists) {
              throw Exception('A linked wallet no longer exists.');
            }
          }
          for (final entry in envelopeSnapshots.entries) {
            if (!entry.value.exists) {
              throw Exception('A linked envelope no longer exists.');
            }
          }

          final amountsByWallet = <String, double>{};
          for (final leg in rawLegs) {
            final legWalletId = leg['walletId'] as String;
            final legAmount = ((leg['amount'] ?? 0.0) as num).toDouble();
            amountsByWallet.update(
              legWalletId,
              (current) => current + legAmount,
              ifAbsent: () => legAmount,
            );
          }
          for (final entry in amountsByWallet.entries) {
            final balance =
                ((legWalletSnapshots[entry.key]?.data()?['balance'] ?? 0.0)
                        as num)
                    .toDouble();
            if (balance < entry.value) {
              throw ArgumentError(
                'Cannot delete this income because ${entry.key == walletId ? 'this wallet' : 'a linked wallet'} no longer has the deposited amount.',
              );
            }
          }
          for (final entry in rawDeltas.entries) {
            final remaining =
                ((envelopeSnapshots[entry.key]?.data()?['remainingAmount'] ??
                            0.0)
                        as num)
                    .toDouble();
            final delta = (entry.value as num).toDouble();
            if (remaining < delta) {
              throw ArgumentError(
                'Cannot delete this income because funds allocated to an envelope have already been spent.',
              );
            }
          }
          final totalSavings =
              ((userSnap.data()?['totalSavings'] ?? 0.0) as num).toDouble();
          if (totalSavings < savingsPortion) {
            throw ArgumentError(
              'Cannot delete this income because its savings allocation has already been used.',
            );
          }

          for (final entry in amountsByWallet.entries) {
            final balance =
                ((legWalletSnapshots[entry.key]?.data()?['balance'] ?? 0.0)
                        as num)
                    .toDouble();
            transaction.update(legWalletRefs[entry.key]!, {
              'balance': balance - entry.value,
            });
          }
          for (final entry in rawDeltas.entries) {
            final remaining =
                ((envelopeSnapshots[entry.key]?.data()?['remainingAmount'] ??
                            0.0)
                        as num)
                    .toDouble();
            transaction.update(envelopeRefs[entry.key]!, {
              'remainingAmount': remaining - (entry.value as num).toDouble(),
            });
          }
          transaction.update(userDoc, {
            'totalSavings': totalSavings - savingsPortion,
          });
          for (final legTransactionRef in legTransactionRefs) {
            transaction.delete(legTransactionRef);
          }
          transaction.delete(operationRef);
          return;
        }
      }

      final operationType = txData['operationType'] as String?;
      if (operationType == 'envelopeExpense' ||
          operationType == 'billPayment') {
        final envelopeId = txData['envelopeId'] as String?;
        if (envelopeId == null || envelopeId.isEmpty) {
          throw Exception('The linked envelope reference is missing.');
        }
        final envelopeRef = userDoc.collection('envelopes').doc(envelopeId);
        final rootTransactionId = txData['rootTransactionId'] as String?;
        final rootTransactionRef = rootTransactionId == null
            ? null
            : userDoc.collection('transactions').doc(rootTransactionId);
        final envelopeSnap = await transaction.get(envelopeRef);
        final rootTransactionSnap = rootTransactionRef == null
            ? null
            : await transaction.get(rootTransactionRef);
        if (!envelopeSnap.exists) throw Exception('Linked envelope not found.');

        if (operationType == 'envelopeExpense') {
          final currentRemaining =
              ((envelopeSnap.data()?['remainingAmount'] ?? 0.0) as num)
                  .toDouble();
          final budgetAmount =
              ((envelopeSnap.data()?['budgetAmount'] ?? 0.0) as num).toDouble();
          transaction.update(envelopeRef, {
            'remainingAmount': (currentRemaining + transactionAmount).clamp(
              0.0,
              budgetAmount,
            ),
          });
        } else {
          final previousBudget =
              ((txData['previousBudgetAmount'] ?? 0.0) as num).toDouble();
          final previousRemaining =
              ((txData['previousRemainingAmount'] ?? 0.0) as num).toDouble();
          transaction.update(envelopeRef, {
            'budgetAmount': previousBudget,
            'remainingAmount': previousRemaining,
            'paidFromWalletId': FieldValue.delete(),
            'paidWalletTransactionId': FieldValue.delete(),
            'paidAt': FieldValue.delete(),
          });
        }

        transaction.update(walletRef, {
          'balance': walletBalance + transactionAmount,
        });
        transaction.delete(txRef);
        if (rootTransactionRef != null && rootTransactionSnap!.exists) {
          transaction.delete(rootTransactionRef);
        }
        return;
      }

      if (legacyRootTransactionRef != null) {
        final legacyRootSnapshot = await transaction.get(
          legacyRootTransactionRef,
        );
        if (legacyRootSnapshot.exists) {
          final rootData = legacyRootSnapshot.data()!;
          final envelopeId = rootData['envelopeId'] as String?;
          final isExactMatch =
              rootData['walletId'] == walletId &&
              ((rootData['amount'] ?? 0.0) as num).toDouble() ==
                  transactionAmount &&
              rootData['productName'] == txData['description'];
          if (envelopeId != null && envelopeId.isNotEmpty && isExactMatch) {
            final envelopeRef = userDoc.collection('envelopes').doc(envelopeId);
            final envelopeSnapshot = await transaction.get(envelopeRef);
            if (envelopeSnapshot.exists) {
              final currentRemaining =
                  ((envelopeSnapshot.data()?['remainingAmount'] ?? 0.0) as num)
                      .toDouble();
              final budgetAmount =
                  ((envelopeSnapshot.data()?['budgetAmount'] ?? 0.0) as num)
                      .toDouble();
              transaction.update(envelopeRef, {
                'remainingAmount': (currentRemaining + transactionAmount)
                    .clamp(0.0, budgetAmount)
                    .toDouble(),
              });
              transaction.update(walletRef, {
                'balance': walletBalance + transactionAmount,
              });
              transaction.delete(txRef);
              transaction.delete(legacyRootTransactionRef);
              return;
            }
          }
        }
      }

      final newBalance = transactionType == WalletTransactionType.expense.name
          ? walletBalance + transactionAmount
          : walletBalance - transactionAmount;
      if (newBalance < 0) {
        throw ArgumentError(
          'Cannot delete this income because the wallet balance would become negative.',
        );
      }
      transaction.update(walletRef, {'balance': newBalance});
      transaction.delete(txRef);
    });
  }
}
