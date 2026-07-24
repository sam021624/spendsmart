import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/providers/wallet_provider.dart';
import 'package:spendsmart/services/bank_simulator_service.dart';

/// Total balance across ALL wallets and ALL linked banks (for the "Total Balance" display).
final totalAvailableProvider = Provider<double>((ref) {
  final wallets = ref.watch(walletsStreamProvider).value ?? [];
  final linkedBanks = ref.watch(linkedBanksStreamProvider).value ?? [];

  final walletTotal = wallets
      .where((w) => w.isDebit)
      .fold(0.0, (sum, w) => sum + w.balance);
  final linkedTotal =
      linkedBanks.fold(0.0, (sum, b) => sum + (b.lastBalance ?? 0.0));

  return walletTotal + linkedTotal;
});

/// Computes unallocated (Ready to Assign) balance:
/// (included wallets + included linked banks) - envelope remaining
///
/// Only counts wallets/linked banks with includeInBudget = true.
final unallocatedBalanceProvider = Provider<double>((ref) {
  final wallets = ref.watch(walletsStreamProvider).value ?? [];
  final envelopes = ref.watch(envelopesStreamProvider).value ?? [];
  final linkedBanks = ref.watch(linkedBanksStreamProvider).value ?? [];

  final totalWalletBalance = wallets
      .where((w) => w.isDebit && w.includeInBudget)
      .fold(0.0, (sum, w) => sum + w.balance);

  final linkedBankBalance = linkedBanks
      .where((b) => b.includeInBudget)
      .fold(0.0, (sum, b) => sum + (b.lastBalance ?? 0.0));

  final totalEnvelopeRemaining = envelopes.fold(
      0.0, (sum, e) => sum + e.remainingAmount.clamp(0.0, double.infinity));

  final totalBalance = totalWalletBalance + linkedBankBalance;
  final result = totalBalance - totalEnvelopeRemaining;

  debugPrint("""
  ╔════════ BUDGET MATH LOG ════════╗
  ║ Wallet Total:       PHP ${totalWalletBalance.toStringAsFixed(2)}
  ║ Linked Banks:       PHP ${linkedBankBalance.toStringAsFixed(2)}
  ║ (-) Env Remaining:  PHP ${totalEnvelopeRemaining.toStringAsFixed(2)}
  ╠═════════════════════════════════╣
  ║ UNALLOCATED:        PHP ${result.toStringAsFixed(2)}
  ╚═════════════════════════════════╝
  """);

  return result;
});
