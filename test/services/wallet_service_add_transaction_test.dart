import 'package:flutter_test/flutter_test.dart';
import 'package:spendsmart/models/wallet_transaction_model.dart';
import 'package:spendsmart/services/wallet_service.dart';

/// Unit tests for [WalletService.validateAddTransaction].
///
/// These tests exercise the pure validation logic that runs before any
/// Firestore call, covering Requirements 3.1, 3.4, 3.5, 3.6, 3.7.
///
/// The atomic Firestore write (Req 3.2, 3.3, 3.8, 3.10) is verified by
/// integration / emulator tests.
void main() {
  // Helper that calls validateAddTransaction and expects an ArgumentError
  // whose message contains [messagePart].
  void expectValidationError(
    void Function() call,
    String messagePart,
  ) {
    expect(
      call,
      throwsA(
        isA<ArgumentError>().having(
          (e) => e.message,
          'message',
          contains(messagePart),
        ),
      ),
    );
  }

  // Helper that calls validateAddTransaction and expects NO ArgumentError.
  void expectNoValidationError(void Function() call) {
    expect(call, returnsNormally);
  }

  // ---------------------------------------------------------------------------
  // Amount validation (Req 3.1, 3.5)
  // ---------------------------------------------------------------------------

  group('amount validation', () {
    test('throws when amount is zero', () {
      expectValidationError(
        () => WalletService.validateAddTransaction(
          type: WalletTransactionType.income,
          amount: 0.0,
          description: 'Test',
          date: DateTime.now(),
          currentBalance: 100.0,
        ),
        'at least 0.01',
      );
    });

    test('throws when amount is negative', () {
      expectValidationError(
        () => WalletService.validateAddTransaction(
          type: WalletTransactionType.income,
          amount: -1.0,
          description: 'Test',
          date: DateTime.now(),
          currentBalance: 100.0,
        ),
        'at least 0.01',
      );
    });

    test('throws when amount exceeds 9,999,999.99', () {
      expectValidationError(
        () => WalletService.validateAddTransaction(
          type: WalletTransactionType.income,
          amount: 10000000.0,
          description: 'Test',
          date: DateTime.now(),
          currentBalance: 0.0,
        ),
        'must not exceed 9,999,999.99',
      );
    });

    test('accepts minimum valid amount 0.01', () {
      expectNoValidationError(
        () => WalletService.validateAddTransaction(
          type: WalletTransactionType.income,
          amount: 0.01,
          description: 'Test',
          date: DateTime.now(),
          currentBalance: 0.0,
        ),
      );
    });

    test('accepts maximum valid amount 9,999,999.99', () {
      expectNoValidationError(
        () => WalletService.validateAddTransaction(
          type: WalletTransactionType.income,
          amount: 9999999.99,
          description: 'Test',
          date: DateTime.now(),
          currentBalance: 0.0,
        ),
      );
    });
  });

  // ---------------------------------------------------------------------------
  // Description validation (Req 3.1, 3.6)
  // ---------------------------------------------------------------------------

  group('description validation', () {
    test('throws when description is empty', () {
      expectValidationError(
        () => WalletService.validateAddTransaction(
          type: WalletTransactionType.income,
          amount: 100.0,
          description: '',
          date: DateTime.now(),
          currentBalance: 0.0,
        ),
        'must not be empty',
      );
    });

    test('throws when description is whitespace only', () {
      expectValidationError(
        () => WalletService.validateAddTransaction(
          type: WalletTransactionType.income,
          amount: 100.0,
          description: '   ',
          date: DateTime.now(),
          currentBalance: 0.0,
        ),
        'must not be empty',
      );
    });

    test('throws when description exceeds 200 characters', () {
      final longDesc = 'a' * 201;
      expectValidationError(
        () => WalletService.validateAddTransaction(
          type: WalletTransactionType.income,
          amount: 100.0,
          description: longDesc,
          date: DateTime.now(),
          currentBalance: 0.0,
        ),
        '200 characters or fewer',
      );
    });

    test('accepts description of exactly 200 characters', () {
      final maxDesc = 'a' * 200;
      expectNoValidationError(
        () => WalletService.validateAddTransaction(
          type: WalletTransactionType.income,
          amount: 100.0,
          description: maxDesc,
          date: DateTime.now(),
          currentBalance: 0.0,
        ),
      );
    });

    test('accepts description of 1 character', () {
      expectNoValidationError(
        () => WalletService.validateAddTransaction(
          type: WalletTransactionType.income,
          amount: 100.0,
          description: 'x',
          date: DateTime.now(),
          currentBalance: 0.0,
        ),
      );
    });
  });

  // ---------------------------------------------------------------------------
  // Date validation (Req 3.1, 3.7)
  // ---------------------------------------------------------------------------

  group('date validation', () {
    test('throws when date is in the future', () {
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      expectValidationError(
        () => WalletService.validateAddTransaction(
          type: WalletTransactionType.income,
          amount: 100.0,
          description: 'Test',
          date: tomorrow,
          currentBalance: 0.0,
        ),
        'must not be in the future',
      );
    });

    test('accepts today as a valid date', () {
      expectNoValidationError(
        () => WalletService.validateAddTransaction(
          type: WalletTransactionType.income,
          amount: 100.0,
          description: 'Test',
          date: DateTime.now(),
          currentBalance: 0.0,
        ),
      );
    });

    test('accepts a past date', () {
      final lastYear = DateTime.now().subtract(const Duration(days: 365));
      expectNoValidationError(
        () => WalletService.validateAddTransaction(
          type: WalletTransactionType.income,
          amount: 100.0,
          description: 'Test',
          date: lastYear,
          currentBalance: 0.0,
        ),
      );
    });
  });

  // ---------------------------------------------------------------------------
  // Expense balance check (Req 3.4)
  // ---------------------------------------------------------------------------

  group('expense balance validation', () {
    test('throws when expense amount exceeds current balance', () {
      expectValidationError(
        () => WalletService.validateAddTransaction(
          type: WalletTransactionType.expense,
          amount: 500.0,
          description: 'Groceries',
          date: DateTime.now(),
          currentBalance: 100.0,
        ),
        'Expense amount exceeds',
      );
    });

    test('throws when expense amount is greater than zero balance', () {
      expectValidationError(
        () => WalletService.validateAddTransaction(
          type: WalletTransactionType.expense,
          amount: 0.01,
          description: 'Groceries',
          date: DateTime.now(),
          currentBalance: 0.0,
        ),
        'Expense amount exceeds',
      );
    });

    test('accepts expense equal to current balance', () {
      expectNoValidationError(
        () => WalletService.validateAddTransaction(
          type: WalletTransactionType.expense,
          amount: 100.0,
          description: 'Groceries',
          date: DateTime.now(),
          currentBalance: 100.0,
        ),
      );
    });

    test('accepts expense less than current balance', () {
      expectNoValidationError(
        () => WalletService.validateAddTransaction(
          type: WalletTransactionType.expense,
          amount: 50.0,
          description: 'Groceries',
          date: DateTime.now(),
          currentBalance: 100.0,
        ),
      );
    });

    test('income type is not subject to balance check', () {
      // Income with amount > currentBalance should NOT throw ArgumentError.
      expectNoValidationError(
        () => WalletService.validateAddTransaction(
          type: WalletTransactionType.income,
          amount: 9999999.99,
          description: 'Salary',
          date: DateTime.now(),
          currentBalance: 0.0,
        ),
      );
    });
  });
}
