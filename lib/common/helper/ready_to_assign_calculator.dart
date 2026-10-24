/// Calculates money available to assign to envelopes.
///
/// Savings and goal totals are tracked separately. Their impact on this value
/// is determined by the source wallet's `includeInBudget` setting.
double calculateReadyToAssign({
  required double walletBalance,
  required double linkedBankBalance,
  required Iterable<double> envelopeRemainingAmounts,
}) {
  final envelopeBalance = envelopeRemainingAmounts.fold<double>(
    0,
    (total, amount) => total + amount.clamp(0, double.infinity).toDouble(),
  );

  return walletBalance + linkedBankBalance - envelopeBalance;
}
