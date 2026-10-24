import 'package:flutter_test/flutter_test.dart';
import 'package:spendsmart/services/wallet_service.dart';

/// Unit tests for [WalletService.validateTransfer] edge cases.
void main() {
  group('WalletService.validateTransfer', () {
    test('rejects same wallet IDs', () {
      expect(
        () => WalletService.validateTransfer(
          amount: 100.0,
          fee: 0.0,
          fromBalance: 500.0,
          fromWalletId: 'wallet_a',
          toWalletId: 'wallet_a',
        ),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('different accounts'),
          ),
        ),
      );
    });

    test('rejects zero amount', () {
      expect(
        () => WalletService.validateTransfer(
          amount: 0.0,
          fee: 0.0,
          fromBalance: 500.0,
          fromWalletId: 'wallet_a',
          toWalletId: 'wallet_b',
        ),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('greater than zero'),
          ),
        ),
      );
    });

    test('rejects negative amount', () {
      expect(
        () => WalletService.validateTransfer(
          amount: -10.0,
          fee: 0.0,
          fromBalance: 500.0,
          fromWalletId: 'wallet_a',
          toWalletId: 'wallet_b',
        ),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('greater than zero'),
          ),
        ),
      );
    });

    test('rejects negative fee', () {
      expect(
        () => WalletService.validateTransfer(
          amount: 100.0,
          fee: -5.0,
          fromBalance: 500.0,
          fromWalletId: 'wallet_a',
          toWalletId: 'wallet_b',
        ),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('non-negative'),
          ),
        ),
      );
    });

    test('rejects when amount + fee exceeds balance', () {
      expect(
        () => WalletService.validateTransfer(
          amount: 400.0,
          fee: 150.0,
          fromBalance: 500.0,
          fromWalletId: 'wallet_a',
          toWalletId: 'wallet_b',
        ),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('exceeds the available balance'),
          ),
        ),
      );
    });

    test('rejects when amount + fee exceeds balance by 0.01', () {
      expect(
        () => WalletService.validateTransfer(
          amount: 500.0,
          fee: 0.01,
          fromBalance: 500.0,
          fromWalletId: 'wallet_a',
          toWalletId: 'wallet_b',
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('accepts when amount + fee exactly equals balance', () {
      expect(
        () => WalletService.validateTransfer(
          amount: 490.0,
          fee: 10.0,
          fromBalance: 500.0,
          fromWalletId: 'wallet_a',
          toWalletId: 'wallet_b',
        ),
        returnsNormally,
      );
    });

    test('accepts when amount + fee is less than balance', () {
      expect(
        () => WalletService.validateTransfer(
          amount: 100.0,
          fee: 5.0,
          fromBalance: 500.0,
          fromWalletId: 'wallet_a',
          toWalletId: 'wallet_b',
        ),
        returnsNormally,
      );
    });

    test('accepts zero fee', () {
      expect(
        () => WalletService.validateTransfer(
          amount: 100.0,
          fee: 0.0,
          fromBalance: 500.0,
          fromWalletId: 'wallet_a',
          toWalletId: 'wallet_b',
        ),
        returnsNormally,
      );
    });
  });
}
