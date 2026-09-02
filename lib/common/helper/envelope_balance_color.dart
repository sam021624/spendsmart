import 'package:flutter/material.dart';

/// Returns the envelope bar color from the percentage of budget remaining.
/// Exactly 50% is blue so there is no gap between the configured ranges.
Color envelopeRemainingColor({
  required double remainingAmount,
  required double budgetAmount,
}) {
  if (!remainingAmount.isFinite ||
      !budgetAmount.isFinite ||
      budgetAmount <= 0) {
    return Colors.red;
  }

  final remainingPercentage = remainingAmount / budgetAmount;
  if (remainingPercentage <= 0.20) return Colors.red;
  if (remainingPercentage < 0.50) return Colors.orange;
  return Colors.blue;
}
