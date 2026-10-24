import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/models/recurring_expense_model.dart';
import 'package:spendsmart/providers/auth_provider.dart';

// ---------------------------------------------------------------------------
// RecurringExpenseService — handles CRUD operations for recurring expenses
// ---------------------------------------------------------------------------

class RecurringExpenseService {
  RecurringExpenseService(this.uid);

  final String uid;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection('users').doc(uid).collection('recurringExpenses');

  /// Streams all recurring expenses ordered by createdAt descending.
  Stream<List<RecurringExpenseModel>> watchRecurringExpenses() {
    return _collection.orderBy('createdAt', descending: true).snapshots().map(
          (snapshot) => snapshot.docs
              .map((doc) => RecurringExpenseModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  /// Creates a new recurring expense after validation.
  Future<void> create(RecurringExpenseModel expense) async {
    _validate(
      name: expense.name,
      amount: expense.amount,
      walletId: expense.walletId,
      envelopeId: expense.envelopeId,
    );

    final docRef = _collection.doc();
    await docRef.set(expense.toMap());
  }

  /// Updates fields of an existing recurring expense.
  /// If frequency is changed, recalculates nextExecutionDate from current date.
  Future<void> update(String id, Map<String, dynamic> data) async {
    // Validate fields if they are being updated
    if (data.containsKey('amount')) {
      final amount = (data['amount'] as num).toDouble();
      if (amount <= 0) {
        throw ArgumentError('Amount must be greater than zero');
      }
    }
    if (data.containsKey('walletId') &&
        (data['walletId'] as String).isEmpty) {
      throw ArgumentError('Wallet must be selected');
    }
    if (data.containsKey('envelopeId') &&
        (data['envelopeId'] as String).isEmpty) {
      throw ArgumentError('Envelope must be selected');
    }
    if (data.containsKey('name') && (data['name'] as String).isEmpty) {
      throw ArgumentError('Name must not be empty');
    }

    // If frequency is being changed, recalculate nextExecutionDate
    if (data.containsKey('frequency')) {
      final newFrequency = data['frequency'] as String;
      final nextDate = _calculateNextExecutionDate(DateTime.now(), newFrequency);
      data['nextExecutionDate'] = Timestamp.fromDate(nextDate);
    }

    await _collection.doc(id).update(data);
  }

  /// Deletes a recurring expense document.
  Future<void> delete(String id) async {
    await _collection.doc(id).delete();
  }

  /// Toggles the isPaused flag on a recurring expense.
  Future<void> togglePause(String id, bool isPaused) async {
    await _collection.doc(id).update({'isPaused': isPaused});
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  /// Validates recurring expense input fields.
  void _validate({
    required String name,
    required double amount,
    required String walletId,
    required String envelopeId,
  }) {
    if (name.isEmpty) {
      throw ArgumentError('Name must not be empty');
    }
    if (amount <= 0) {
      throw ArgumentError('Amount must be greater than zero');
    }
    if (walletId.isEmpty) {
      throw ArgumentError('Wallet must be selected');
    }
    if (envelopeId.isEmpty) {
      throw ArgumentError('Envelope must be selected');
    }
  }

  /// Calculates the next execution date based on frequency from a given date.
  DateTime _calculateNextExecutionDate(DateTime fromDate, String frequency) {
    switch (frequency) {
      case 'daily':
        return fromDate.add(const Duration(days: 1));
      case 'weekly':
        return fromDate.add(const Duration(days: 7));
      case 'bi-weekly':
        return fromDate.add(const Duration(days: 14));
      case 'monthly':
        final nextMonth = fromDate.month + 1;
        final nextYear = nextMonth > 12 ? fromDate.year + 1 : fromDate.year;
        final adjustedMonth = nextMonth > 12 ? nextMonth - 12 : nextMonth;
        // Clamp day to the last day of the target month
        final lastDayOfMonth =
            DateTime(nextYear, adjustedMonth + 1, 0).day;
        final clampedDay =
            fromDate.day > lastDayOfMonth ? lastDayOfMonth : fromDate.day;
        return DateTime(nextYear, adjustedMonth, clampedDay);
      default:
        return fromDate.add(const Duration(days: 30));
    }
  }
}

// ---------------------------------------------------------------------------
// Riverpod Providers
// ---------------------------------------------------------------------------

/// Provides the RecurringExpenseService scoped to the current user.
final recurringExpenseServiceProvider =
    Provider<RecurringExpenseService?>((ref) {
  final authState = ref.watch(authStateProvider);
  final user = authState.value;
  if (user == null) return null;
  return RecurringExpenseService(user.uid);
});

/// Streams all recurring expenses for the current user, ordered by createdAt.
final recurringExpensesStreamProvider =
    StreamProvider<List<RecurringExpenseModel>>((ref) {
  final service = ref.watch(recurringExpenseServiceProvider);
  if (service == null) return Stream.value([]);
  return service.watchRecurringExpenses();
});
