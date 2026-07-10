import 'package:flutter_test/flutter_test.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/services/envelope_service.dart';

/// Unit tests for [EnvelopeService.compute5030Allocation].
void main() {
  group('EnvelopeService.compute5030Allocation', () {
    test('single Needs envelope gets full 50% portion', () {
      final needs = [
        EnvelopeModel(
          id: 'env1',
          name: 'Rent',
          budgetAmount: 10000.0,
          remainingAmount: 5000.0,
          category: 'Needs',
        ),
      ];

      final result = EnvelopeService.compute5030Allocation(
        incomeAmount: 1000.0,
        needsEnvelopes: needs,
        wantsEnvelopes: [],
      );

      expect(result.needsDeltas['env1'], 500.0); // 50% of 1000
      expect(result.wantsDeltas, isEmpty);
      expect(result.savingsPortion, 200.0); // 20% of 1000
    });

    test('multiple Needs envelopes distribute proportionally by budget', () {
      final needs = [
        EnvelopeModel(
          id: 'env1',
          name: 'Rent',
          budgetAmount: 6000.0,
          remainingAmount: 3000.0,
          category: 'Needs',
        ),
        EnvelopeModel(
          id: 'env2',
          name: 'Food',
          budgetAmount: 4000.0,
          remainingAmount: 2000.0,
          category: 'Needs',
        ),
      ];

      final result = EnvelopeService.compute5030Allocation(
        incomeAmount: 1000.0,
        needsEnvelopes: needs,
        wantsEnvelopes: [],
      );

      // 50% of 1000 = 500
      // env1: 500 * (6000/10000) = 300
      // env2: 500 * (4000/10000) = 200
      expect(result.needsDeltas['env1'], 300.0);
      expect(result.needsDeltas['env2'], 200.0);
    });

    test('multiple Wants envelopes distribute proportionally by budget', () {
      final wants = [
        EnvelopeModel(
          id: 'env1',
          name: 'Entertainment',
          budgetAmount: 3000.0,
          remainingAmount: 1500.0,
          category: 'Wants',
        ),
        EnvelopeModel(
          id: 'env2',
          name: 'Shopping',
          budgetAmount: 7000.0,
          remainingAmount: 3500.0,
          category: 'Wants',
        ),
      ];

      final result = EnvelopeService.compute5030Allocation(
        incomeAmount: 1000.0,
        needsEnvelopes: [],
        wantsEnvelopes: wants,
      );

      // 30% of 1000 = 300
      // env1: 300 * (3000/10000) = 90
      // env2: 300 * (7000/10000) = 210
      expect(result.wantsDeltas['env1'], 90.0);
      expect(result.wantsDeltas['env2'], 210.0);
      expect(result.needsDeltas, isEmpty);
    });

    test('empty Needs list returns empty needsDeltas map', () {
      final result = EnvelopeService.compute5030Allocation(
        incomeAmount: 5000.0,
        needsEnvelopes: [],
        wantsEnvelopes: [
          EnvelopeModel(
            id: 'env1',
            name: 'Fun',
            budgetAmount: 1000.0,
            remainingAmount: 500.0,
            category: 'Wants',
          ),
        ],
      );

      expect(result.needsDeltas, isEmpty);
      expect(result.wantsDeltas, isNotEmpty);
    });

    test('empty Wants list returns empty wantsDeltas map', () {
      final result = EnvelopeService.compute5030Allocation(
        incomeAmount: 5000.0,
        needsEnvelopes: [
          EnvelopeModel(
            id: 'env1',
            name: 'Rent',
            budgetAmount: 1000.0,
            remainingAmount: 500.0,
            category: 'Needs',
          ),
        ],
        wantsEnvelopes: [],
      );

      expect(result.wantsDeltas, isEmpty);
      expect(result.needsDeltas, isNotEmpty);
    });

    test('both empty lists return empty maps', () {
      final result = EnvelopeService.compute5030Allocation(
        incomeAmount: 5000.0,
        needsEnvelopes: [],
        wantsEnvelopes: [],
      );

      expect(result.needsDeltas, isEmpty);
      expect(result.wantsDeltas, isEmpty);
      expect(result.savingsPortion, 1000.0); // 20% of 5000
    });

    test('income of 0.01 distributes correctly', () {
      final needs = [
        EnvelopeModel(
          id: 'env1',
          name: 'Rent',
          budgetAmount: 1000.0,
          remainingAmount: 500.0,
          category: 'Needs',
        ),
      ];

      final result = EnvelopeService.compute5030Allocation(
        incomeAmount: 0.01,
        needsEnvelopes: needs,
        wantsEnvelopes: [],
      );

      // 50% of 0.01 = 0.005 → rounds to 0.01
      // 20% of 0.01 = 0.002 → rounds to 0.0
      expect(result.needsDeltas['env1'], closeTo(0.01, 0.01));
      expect(result.savingsPortion, closeTo(0.0, 0.01));
    });

    test('savings portion is always 20% rounded to 2 decimal places', () {
      final result = EnvelopeService.compute5030Allocation(
        incomeAmount: 333.33,
        needsEnvelopes: [],
        wantsEnvelopes: [],
      );

      // 20% of 333.33 = 66.666 → rounds to 66.67
      expect(result.savingsPortion, 66.67);
    });

    test('envelopes with zero budget get equal distribution', () {
      final needs = [
        EnvelopeModel(
          id: 'env1',
          name: 'A',
          budgetAmount: 0.0,
          remainingAmount: 0.0,
          category: 'Needs',
        ),
        EnvelopeModel(
          id: 'env2',
          name: 'B',
          budgetAmount: 0.0,
          remainingAmount: 0.0,
          category: 'Needs',
        ),
      ];

      final result = EnvelopeService.compute5030Allocation(
        incomeAmount: 1000.0,
        needsEnvelopes: needs,
        wantsEnvelopes: [],
      );

      // 50% of 1000 = 500, split equally = 250 each
      expect(result.needsDeltas['env1'], 250.0);
      expect(result.needsDeltas['env2'], 250.0);
    });
  });
}
