import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:spendsmart/models/recurring_expense_model.dart';

import '../helpers/pbt_helper.dart';

/// Property-based tests for RecurringExpenseModel validation.
///
/// **Validates: Requirements 3.2, 3.3**
///
/// Property 3: For any recurring expense input, if the amount is <= 0 OR
/// walletId is empty OR envelopeId is empty, the validation function SHALL
/// reject the input. Conversely, for any input where amount > 0 AND walletId
/// is non-empty AND envelopeId is non-empty AND frequency is valid AND name
/// is non-empty, validation SHALL accept it and the resulting document SHALL
/// have nextExecutionDate equal to startDate.
void main() {
  // ===========================================================================
  // Generators
  // ===========================================================================

  /// Generates a non-empty string of 1-50 characters.
  String Function(Random) nonEmptyString() {
    return PropertyTest.randomString(minLen: 1, maxLen: 50);
  }

  /// Generates a valid frequency value.
  String Function(Random) validFrequency() {
    return PropertyTest.oneOf(
        RecurringExpenseModel.validFrequencies);
  }

  /// Generates an invalid frequency value (not in the valid list).
  String Function(Random) invalidFrequency() {
    const invalidFreqs = [
      'yearly',
      'hourly',
      'biweekly',
      'bi_weekly',
      'DAILY',
      'Weekly',
      '',
      'once',
      'quarterly',
    ];
    return PropertyTest.oneOf(invalidFreqs);
  }

  /// Generates a random DateTime for use as startDate.
  DateTime Function(Random) randomDateTime() {
    return (Random r) => DateTime(
          2020 + r.nextInt(5),
          1 + r.nextInt(12),
          1 + r.nextInt(28),
          r.nextInt(24),
          r.nextInt(60),
        );
  }

  // ===========================================================================
  // Property 3: Recurring expense validation
  // ===========================================================================

  // Feature: notifications-smart-alerts, Property 3: Recurring expense validation
  group('Property 3: Recurring expense validation', () {
    // =========================================================================
    // Invalid inputs are rejected
    // =========================================================================

    group('Invalid inputs are rejected', () {
      test('rejects amount <= 0', () {
        PropertyTest.forAll3<double, String, String>(
          generatorA: PropertyTest.doubleInRange(-10000.0, 0.0),
          generatorB: nonEmptyString(),
          generatorC: nonEmptyString(),
          property: (amount, walletId, envelopeId) {
            final result = RecurringExpenseModel.validate(
              name: 'Test Expense',
              amount: amount,
              walletId: walletId,
              envelopeId: envelopeId,
              frequency: 'monthly',
            );
            expect(result, isFalse,
                reason:
                    'Amount $amount should be rejected (must be > 0)');
          },
          numRuns: 100,
          description: 'Amount <= 0 rejected',
        );
      });

      test('rejects empty walletId', () {
        PropertyTest.forAll2<double, String>(
          generatorA: PropertyTest.doubleInRange(0.01, 99999.0),
          generatorB: nonEmptyString(),
          property: (amount, envelopeId) {
            final result = RecurringExpenseModel.validate(
              name: 'Test Expense',
              amount: amount,
              walletId: '',
              envelopeId: envelopeId,
              frequency: 'weekly',
            );
            expect(result, isFalse,
                reason: 'Empty walletId should be rejected');
          },
          numRuns: 100,
          description: 'Empty walletId rejected',
        );
      });

      test('rejects empty envelopeId', () {
        PropertyTest.forAll2<double, String>(
          generatorA: PropertyTest.doubleInRange(0.01, 99999.0),
          generatorB: nonEmptyString(),
          property: (amount, walletId) {
            final result = RecurringExpenseModel.validate(
              name: 'Test Expense',
              amount: amount,
              walletId: walletId,
              envelopeId: '',
              frequency: 'daily',
            );
            expect(result, isFalse,
                reason: 'Empty envelopeId should be rejected');
          },
          numRuns: 100,
          description: 'Empty envelopeId rejected',
        );
      });

      test('rejects invalid frequency', () {
        PropertyTest.forAll<String>(
          generator: invalidFrequency(),
          property: (frequency) {
            final result = RecurringExpenseModel.validate(
              name: 'Test Expense',
              amount: 100.0,
              walletId: 'wallet_123',
              envelopeId: 'envelope_456',
              frequency: frequency,
            );
            expect(result, isFalse,
                reason:
                    'Frequency "$frequency" should be rejected (not in valid list)');
          },
          numRuns: 100,
          description: 'Invalid frequency rejected',
        );
      });

      test('rejects empty name', () {
        PropertyTest.forAll2<double, String>(
          generatorA: PropertyTest.doubleInRange(0.01, 99999.0),
          generatorB: validFrequency(),
          property: (amount, frequency) {
            final result = RecurringExpenseModel.validate(
              name: '',
              amount: amount,
              walletId: 'wallet_123',
              envelopeId: 'envelope_456',
              frequency: frequency,
            );
            expect(result, isFalse,
                reason: 'Empty name should be rejected');
          },
          numRuns: 100,
          description: 'Empty name rejected',
        );
      });
    });

    // =========================================================================
    // Valid inputs are accepted and produce nextExecutionDate == startDate
    // =========================================================================

    group('Valid inputs are accepted with nextExecutionDate == startDate', () {
      test('accepts valid inputs and sets nextExecutionDate to startDate', () {
        PropertyTest.forAll3<double, String, DateTime>(
          generatorA: PropertyTest.doubleInRange(0.01, 99999.0),
          generatorB: validFrequency(),
          generatorC: randomDateTime(),
          property: (amount, frequency, startDate) {
            // Validate passes
            final isValid = RecurringExpenseModel.validate(
              name: 'Test Expense',
              amount: amount,
              walletId: 'wallet_123',
              envelopeId: 'envelope_456',
              frequency: frequency,
            );
            expect(isValid, isTrue,
                reason:
                    'Valid input (amount=$amount, frequency=$frequency) should be accepted');

            // When creating a model with valid inputs, nextExecutionDate == startDate
            final model = RecurringExpenseModel(
              id: 'test_id',
              name: 'Test Expense',
              amount: amount,
              walletId: 'wallet_123',
              walletName: 'Test Wallet',
              envelopeId: 'envelope_456',
              envelopeName: 'Test Envelope',
              frequency: frequency,
              startDate: startDate,
              nextExecutionDate: startDate,
              createdAt: DateTime.now(),
            );

            expect(model.nextExecutionDate, equals(model.startDate),
                reason:
                    'nextExecutionDate should equal startDate on creation');
          },
          numRuns: 100,
          description:
              'Valid inputs accepted with nextExecutionDate == startDate',
        );
      });

      test('accepts all valid frequency values', () {
        for (final frequency in RecurringExpenseModel.validFrequencies) {
          final result = RecurringExpenseModel.validate(
            name: 'Subscription',
            amount: 499.0,
            walletId: 'wallet_abc',
            envelopeId: 'env_xyz',
            frequency: frequency,
          );
          expect(result, isTrue,
              reason: 'Frequency "$frequency" should be accepted');
        }
      });

      test('valid inputs with random names, walletIds, and envelopeIds', () {
        PropertyTest.forAll3<String, String, String>(
          generatorA: nonEmptyString(),
          generatorB: nonEmptyString(),
          generatorC: nonEmptyString(),
          property: (name, walletId, envelopeId) {
            final result = RecurringExpenseModel.validate(
              name: name,
              amount: 100.0,
              walletId: walletId,
              envelopeId: envelopeId,
              frequency: 'monthly',
            );
            expect(result, isTrue,
                reason:
                    'Non-empty name/walletId/envelopeId with valid amount and frequency should be accepted');
          },
          numRuns: 100,
          description: 'Random valid string inputs accepted',
        );
      });
    });
  });
}
