import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/common/helper/ready_to_assign_calculator.dart';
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
  final linkedTotal = linkedBanks.fold(
    0.0,
    (sum, b) => sum + (b.lastBalance ?? 0.0),
  );

  return walletTotal + linkedTotal;
});

/// Computes Ready to Assign from budget-included wallets and linked banks.
final unallocatedBalanceProvider = Provider<double>((ref) {
  final wallets = ref.watch(walletsStreamProvider).value ?? [];
  final envelopes = ref.watch(envelopesStreamProvider).value ?? [];
  final linkedBanks = ref.watch(linkedBanksStreamProvider).value ?? [];

  final walletBalance = wallets
      .where((wallet) => wallet.isDebit && wallet.includeInBudget)
      .fold(0.0, (sum, wallet) => sum + wallet.balance);
  final linkedBankBalance = linkedBanks
      .where((bank) => bank.includeInBudget)
      .fold(0.0, (sum, bank) => sum + (bank.lastBalance ?? 0.0));

  return calculateReadyToAssign(
    walletBalance: walletBalance,
    linkedBankBalance: linkedBankBalance,
    envelopeRemainingAmounts: envelopes.map(
      (envelope) => envelope.remainingAmount,
    ),
  );
});
