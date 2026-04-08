import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/services/goal_service.dart';

final unallocatedBalanceProvider = Provider<double>((ref) {
  final user = ref.watch(userDataProvider).value;
  final envelopes = ref.watch(envelopesStreamProvider).value ?? [];
  final goals = ref.watch(goalsStreamProvider).value ?? [];

  if (user == null) {
    debugPrint("--- UnallocatedProvider: User is NULL ---");
    return 0.0;
  }

  // 1. Static Salary
  final income = user.monthlyIncome;

  // 2. Total Budgeted in Envelopes
  final totalEnvelopes = envelopes.fold(0.0, (sum, e) => sum + e.budgetAmount);

  // 3. Total Progress in all Goals
  final totalInGoals = goals.fold(0.0, (sum, g) => sum + g.currentAmount);

  // 4. Loose Vault Cash (totalSavings field in DB)
  final vault = user.totalSavings;

  // Calculation
  final result = income - totalEnvelopes - totalInGoals - vault;

  // --- THE LOGS ---
  debugPrint("""
  ╔════════ BUDGET MATH LOG ════════╗
  ║ Income:        PHP ${income.toStringAsFixed(2)}
  ║ (-) Envelopes: PHP ${totalEnvelopes.toStringAsFixed(2)}
  ║ (-) Goals:     PHP ${totalInGoals.toStringAsFixed(2)}
  ║ (-) Vault:     PHP ${vault.toStringAsFixed(2)}
  ╠═════════════════════════════════╣
  ║ UNALLOCATED:   PHP ${result.toStringAsFixed(2)}
  ╚═════════════════════════════════╝
  """);

  return result < 0 ? 0.0 : result;
});
