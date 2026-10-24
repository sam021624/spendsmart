import 'package:flutter_test/flutter_test.dart';
import 'package:spendsmart/models/wallet_model.dart';

/// Unit tests for WalletModel: fromMap/toMap round-trip, netWorthContribution,
/// and convenience getters.
void main() {
  group('WalletModel.fromMap / toMap round-trip', () {
    test('round-trips all wallet types correctly', () {
      for (final type in WalletType.values) {
        final original = WalletModel(
          id: 'test_id',
          type: type,
          accountClassification: AccountClassification.debit,
          name: 'Test Wallet',
          balance: 1234.56,
          createdAt: DateTime(2024, 6, 15),
        );

        final map = original.toMap();
        expect(map['type'], type.name);
        expect(map['accountClassification'], 'debit');
        expect(map['name'], 'Test Wallet');
        expect(map['balance'], 1234.56);
      }
    });

    test('round-trips both account classifications', () {
      for (final classification in AccountClassification.values) {
        final original = WalletModel(
          id: 'id_123',
          type: WalletType.gcash,
          accountClassification: classification,
          name: 'My Wallet',
          balance: 500.0,
          createdAt: DateTime(2024, 1, 1),
        );

        final map = original.toMap();
        // Simulate Firestore returning the data (without FieldValue)
        final restoredMap = {
          'type': map['type'],
          'accountClassification': map['accountClassification'],
          'name': map['name'],
          'balance': map['balance'],
          'createdAt': null, // Firestore timestamp not available in unit test
        };

        final restored = WalletModel.fromMap(restoredMap, original.id);
        expect(restored.id, original.id);
        expect(restored.type, original.type);
        expect(restored.accountClassification, original.accountClassification);
        expect(restored.name, original.name);
        expect(restored.balance, original.balance);
      }
    });

    test('fromMap falls back to debit when accountClassification is absent', () {
      final map = {
        'type': 'gcash',
        'name': 'Old Wallet',
        'balance': 100.0,
        'createdAt': null,
      };

      final model = WalletModel.fromMap(map, 'legacy_id');
      expect(model.accountClassification, AccountClassification.debit);
    });

    test('fromMap falls back to gcash when type is unknown', () {
      final map = {
        'type': 'unknown_type',
        'accountClassification': 'debit',
        'name': 'Unknown',
        'balance': 0.0,
        'createdAt': null,
      };

      final model = WalletModel.fromMap(map, 'id');
      expect(model.type, WalletType.gcash);
    });

    test('fromMap handles null balance as 0.0', () {
      final map = {
        'type': 'cash',
        'accountClassification': 'debit',
        'name': 'Cash',
        'balance': null,
        'createdAt': null,
      };

      final model = WalletModel.fromMap(map, 'id');
      expect(model.balance, 0.0);
    });

    test('fromMap handles null name as empty string', () {
      final map = {
        'type': 'cash',
        'accountClassification': 'debit',
        'name': null,
        'balance': 100.0,
        'createdAt': null,
      };

      final model = WalletModel.fromMap(map, 'id');
      expect(model.name, '');
    });
  });

  group('WalletModel.netWorthContribution', () {
    test('returns positive balance for debit accounts', () {
      final wallet = WalletModel(
        id: 'id',
        type: WalletType.cash,
        accountClassification: AccountClassification.debit,
        name: 'Cash',
        balance: 5000.0,
        createdAt: DateTime.now(),
      );

      expect(wallet.netWorthContribution, 5000.0);
    });

    test('returns negative balance for credit accounts', () {
      final wallet = WalletModel(
        id: 'id',
        type: WalletType.bpi,
        accountClassification: AccountClassification.credit,
        name: 'BPI Credit',
        balance: 3000.0,
        createdAt: DateTime.now(),
      );

      expect(wallet.netWorthContribution, -3000.0);
    });

    test('returns 0 for zero-balance debit account', () {
      final wallet = WalletModel(
        id: 'id',
        type: WalletType.gcash,
        accountClassification: AccountClassification.debit,
        name: 'GCash',
        balance: 0.0,
        createdAt: DateTime.now(),
      );

      expect(wallet.netWorthContribution, 0.0);
    });

    test('returns 0 for zero-balance credit account', () {
      final wallet = WalletModel(
        id: 'id',
        type: WalletType.maya,
        accountClassification: AccountClassification.credit,
        name: 'Maya Credit',
        balance: 0.0,
        createdAt: DateTime.now(),
      );

      expect(wallet.netWorthContribution, 0.0);
    });
  });

  group('WalletModel convenience getters', () {
    test('isDebit returns true for debit classification', () {
      final wallet = WalletModel(
        id: 'id',
        type: WalletType.cash,
        accountClassification: AccountClassification.debit,
        name: 'Cash',
        balance: 100.0,
        createdAt: DateTime.now(),
      );

      expect(wallet.isDebit, isTrue);
      expect(wallet.isCredit, isFalse);
    });

    test('isCredit returns true for credit classification', () {
      final wallet = WalletModel(
        id: 'id',
        type: WalletType.bpi,
        accountClassification: AccountClassification.credit,
        name: 'BPI Credit',
        balance: 100.0,
        createdAt: DateTime.now(),
      );

      expect(wallet.isDebit, isFalse);
      expect(wallet.isCredit, isTrue);
    });
  });

  group('WalletModel.copyWith', () {
    test('copies with new name', () {
      final original = WalletModel(
        id: 'id',
        type: WalletType.cash,
        accountClassification: AccountClassification.debit,
        name: 'Original',
        balance: 100.0,
        createdAt: DateTime(2024, 1, 1),
      );

      final copied = original.copyWith(name: 'Updated');
      expect(copied.name, 'Updated');
      expect(copied.id, original.id);
      expect(copied.type, original.type);
      expect(copied.balance, original.balance);
    });

    test('copies with new balance', () {
      final original = WalletModel(
        id: 'id',
        type: WalletType.gcash,
        accountClassification: AccountClassification.debit,
        name: 'GCash',
        balance: 100.0,
        createdAt: DateTime(2024, 1, 1),
      );

      final copied = original.copyWith(balance: 500.0);
      expect(copied.balance, 500.0);
      expect(copied.name, original.name);
    });
  });
}
