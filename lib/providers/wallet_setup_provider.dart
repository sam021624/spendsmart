import 'package:flutter_riverpod/legacy.dart';
import 'package:spendsmart/models/wallet_model.dart';

// ---------------------------------------------------------------------------
// WalletSetupState
// ---------------------------------------------------------------------------

class WalletSetupState {
  final Map<WalletType, double?> selectedWallets;
  final Map<WalletType, String?> balanceErrors;

  const WalletSetupState({
    this.selectedWallets = const {},
    this.balanceErrors = const {},
  });

  WalletSetupState copyWith({
    Map<WalletType, double?>? selectedWallets,
    Map<WalletType, String?>? balanceErrors,
  }) =>
      WalletSetupState(
        selectedWallets: selectedWallets ?? this.selectedWallets,
        balanceErrors: balanceErrors ?? this.balanceErrors,
      );
}

// ---------------------------------------------------------------------------
// WalletSetupNotifier
// ---------------------------------------------------------------------------

class WalletSetupNotifier extends StateNotifier<WalletSetupState> {
  WalletSetupNotifier()
      : super(const WalletSetupState(
          selectedWallets: {WalletType.cash: null},
        ));

  /// Toggles a wallet template selection on/off.
  /// Adding sets balance to null; removing clears the balance and any error.
  void toggleWallet(WalletType type) {
    final wallets = Map<WalletType, double?>.from(state.selectedWallets);
    final errors = Map<WalletType, String?>.from(state.balanceErrors);

    if (wallets.containsKey(type)) {
      wallets.remove(type);
      errors.remove(type);
    } else {
      wallets[type] = null;
    }

    state = state.copyWith(selectedWallets: wallets, balanceErrors: errors);
  }

  /// Parses and validates a balance input string for a given wallet type.
  /// Updates the balance value and sets/clears errors accordingly.
  void setBalance(WalletType type, String input) {
    final wallets = Map<WalletType, double?>.from(state.selectedWallets);
    final errors = Map<WalletType, String?>.from(state.balanceErrors);

    final trimmed = input.trim();

    if (trimmed.isEmpty) {
      wallets[type] = null;
      errors.remove(type);
      state = state.copyWith(selectedWallets: wallets, balanceErrors: errors);
      return;
    }

    final parsed = double.tryParse(trimmed);

    if (parsed == null) {
      errors[type] = 'Please enter a valid number';
      state = state.copyWith(balanceErrors: errors);
      return;
    }

    if (parsed < 0) {
      errors[type] = 'Balance cannot be negative';
      state = state.copyWith(balanceErrors: errors);
      return;
    }

    if (parsed > 9999999.99) {
      errors[type] = 'Balance cannot exceed 9,999,999.99';
      state = state.copyWith(balanceErrors: errors);
      return;
    }

    wallets[type] = parsed;
    errors.remove(type);
    state = state.copyWith(selectedWallets: wallets, balanceErrors: errors);
  }

  /// Validates all selected wallets that have entered balance values.
  /// Returns true if there are no validation errors among selected wallets.
  bool validateAll() {
    final errors = Map<WalletType, String?>.from(state.balanceErrors);
    bool isValid = true;

    for (final entry in state.selectedWallets.entries) {
      final type = entry.key;
      final balance = entry.value;

      // If a balance was entered, it's already validated by setBalance.
      // Check if there's a pre-existing error.
      if (errors[type] != null) {
        isValid = false;
      }

      // If balance is null (no input), that's acceptable — wallet will be
      // created with 0 balance.
      if (balance != null && (balance < 0 || balance > 9999999.99)) {
        errors[type] = balance < 0
            ? 'Balance cannot be negative'
            : 'Balance cannot exceed 9,999,999.99';
        isValid = false;
      }
    }

    state = state.copyWith(balanceErrors: errors);
    return isValid;
  }
}

// ---------------------------------------------------------------------------
// Provider
// ---------------------------------------------------------------------------

final walletSetupProvider =
    StateNotifierProvider.autoDispose<WalletSetupNotifier, WalletSetupState>(
  (ref) => WalletSetupNotifier(),
);
