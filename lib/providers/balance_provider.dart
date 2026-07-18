import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/providers/wallet_provider.dart';
import 'package:spendsmart/services/goal_service.dart';

/// Sums only debit wallet balances that are included in the budget.
/// Returns 0.0 when wallets are loading or unavailable.
final totalAvailableProvider = Provider<double>((ref) {
  final wallets = ref.watch(walletsStreamProvider).value ?? [];
  final debitWallets = wallets.where((w) => w.isDebit && w.includeInBudget);
  return debitWallets.fold(0.0, (sum, w) => sum + w.balance);
});

/// Computes unallocated balance as:
/// totalWalletBalance (included wallets only) - totalEnvelopeRemaining - totalGoals - vault
///
/// Uses remainingAmount (unspent budget) rather than budgetAmount so that
/// spending from an envelope doesn't cause Ready to Assign to go negative.
/// When you spend ₱10 from an envelope, the wallet drops by ₱10 and the
/// envelope's remaining drops by ₱10 — keeping this value stable.
///
/// Allows negative values for over-budget indicator.
/// Returns 0.0 when streams are loading or unavailable.
final unallocatedBalanceProvider = Provider<double>((ref) {
  final wallets = ref.watch(walletsStreamProvider).value ?? [];
  final envelopes = ref.watch(envelopesStreamProvider).value ?? [];
  final goals = ref.watch(goalsStreamProvider).value ?? [];
  final user = ref.watch(userDataProvider).value;

  final totalWalletBalance = wallets
      .where((w) => w.isDebit && w.includeInBudget)
      .fold(0.0, (sum, w) => sum + w.balance);

  final totalEnvelopeRemaining =
      envelopes.fold(0.0, (sum, e) => sum + e.remainingAmount.clamp(0.0, double.infinity));
  final totalGoals = goals.fold(0.0, (sum, g) => sum + g.currentAmount);
  final vault = user?.totalSavings ?? 0.0;

  final result = totalWalletBalance - totalEnvelopeRemaining - totalGoals - vault;

  debugPrint("""
  ╔════════ BUDGET MATH LOG ════════╗
  ║ Wallet Total:       PHP ${totalWalletBalance.toStringAsFixed(2)}
  ║ (-) Env Remaining:  PHP ${totalEnvelopeRemaining.toStringAsFixed(2)}
  ║ (-) Goals:          PHP ${totalGoals.toStringAsFixed(2)}
  ║ (-) Vault:          PHP ${vault.toStringAsFixed(2)}
  ╠═════════════════════════════════╣
  ║ UNALLOCATED:        PHP ${result.toStringAsFixed(2)}
  ╚═════════════════════════════════╝
  """);

  return result;
});
