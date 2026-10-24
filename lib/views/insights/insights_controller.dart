import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/models/bill_model.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/providers/balance_provider.dart';
import 'package:spendsmart/providers/bill_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/services/goal_service.dart';

class InsightsSuggestionsState {
  final List<Map<String, dynamic>> suggestions;
  final bool isLoading;
  final bool isLoaded;
  final bool rateLimited;
  final bool actionInProgress;

  const InsightsSuggestionsState({
    this.suggestions = const [],
    this.isLoading = false,
    this.isLoaded = false,
    this.rateLimited = false,
    this.actionInProgress = false,
  });

  InsightsSuggestionsState copyWith({
    List<Map<String, dynamic>>? suggestions,
    bool? isLoading,
    bool? isLoaded,
    bool? rateLimited,
    bool? actionInProgress,
  }) => InsightsSuggestionsState(
    suggestions: suggestions ?? this.suggestions,
    isLoading: isLoading ?? this.isLoading,
    isLoaded: isLoaded ?? this.isLoaded,
    rateLimited: rateLimited ?? this.rateLimited,
    actionInProgress: actionInProgress ?? this.actionInProgress,
  );
}

class InsightsController extends Notifier<InsightsSuggestionsState> {
  @override
  InsightsSuggestionsState build() => const InsightsSuggestionsState();

  Future<void> loadSuggestions() async {
    if (state.isLoading) return;
    state = state.copyWith(isLoading: true, isLoaded: false);
    try {
      final callable = FirebaseFunctions.instance.httpsCallable(
        'getSmartSuggestions',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 120)),
      );
      final result = await callable.call();
      final data = result.data as Map<String, dynamic>;

      if (data['rateLimited'] == true) {
        state = state.copyWith(
          suggestions: [],
          isLoaded: true,
          rateLimited: true,
        );
        return;
      }
      final list = (data['suggestions'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      state = state.copyWith(
        suggestions: list,
        isLoaded: true,
        rateLimited: false,
      );
    } catch (e) {
      debugPrint('Smart suggestions error: $e');
      state = state.copyWith(isLoaded: true);
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<bool> _confirmAction(BuildContext context, String message) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Action'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> markBillPaid(BillModel bill, BuildContext context) async {
    if (state.actionInProgress) return;

    final confirmed = await _confirmAction(
      context,
      'Mark "${bill.name}" as paid?',
    );
    if (!confirmed) return;
    state = state.copyWith(actionInProgress: true);
    final service = ref.read(billServiceProvider);
    if (service == null) {
      state = state.copyWith(actionInProgress: false);
      return;
    }
    try {
      await service.payBill(bill: bill);
      if (context.mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message: "${bill.name} marked as paid!",
        );
        await loadSuggestions();
      }
    } catch (e) {
      if (context.mounted) {
        WidgetSnackbar.showError(context: context, message: "Error: $e");
      }
    } finally {
      state = state.copyWith(actionInProgress: false);
    }
  }

  Future<void> reallocateToEnvelope(
    EnvelopeModel envelope,
    double amount,
    BuildContext context,
  ) async {
    if (state.actionInProgress) return;

    final confirmed = await _confirmAction(
      context,
      'Allocate ${formatPeso(amount)} to "${envelope.name}"?',
    );
    if (!confirmed) return;
    state = state.copyWith(actionInProgress: true);
    final service = ref.read(envelopeServiceProvider);
    if (service == null) {
      state = state.copyWith(actionInProgress: false);
      return;
    }
    final unallocated = ref.read(unallocatedBalanceProvider);
    final toAdd = amount > unallocated ? unallocated : amount;
    if (toAdd <= 0) {
      if (context.mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: "No unallocated funds available.",
        );
      }
      state = state.copyWith(actionInProgress: false);
      return;
    }
    try {
      await service.updateEnvelopeBudget(
        id: envelope.id,
        newBudget: envelope.budgetAmount + toAdd,
        newRemaining: envelope.remainingAmount + toAdd,
      );
      if (context.mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message: "${formatPesoInt(toAdd)} added to ${envelope.name}!",
        );
        await loadSuggestions();
      }
    } catch (e) {
      if (context.mounted) {
        WidgetSnackbar.showError(context: context, message: "Error: $e");
      }
    } finally {
      state = state.copyWith(actionInProgress: false);
    }
  }

  Future<void> moveToVault(double amount, BuildContext context) async {
    if (state.actionInProgress) return;

    final confirmed = await _confirmAction(
      context,
      'Move ${formatPeso(amount)} to your savings vault?',
    );
    if (!confirmed) return;
    state = state.copyWith(actionInProgress: true);
    final goalService = ref.read(goalServiceProvider);
    if (goalService == null) {
      state = state.copyWith(actionInProgress: false);
      return;
    }
    final unallocated = ref.read(unallocatedBalanceProvider);
    if (amount > unallocated) {
      if (context.mounted) {
        WidgetSnackbar.showError(
          context: context,
          message:
              "Not enough unallocated funds. You only have ${formatPeso(unallocated)} available.",
        );
      }
      state = state.copyWith(actionInProgress: false);
      return;
    }
    try {
      await goalService.updateGlobalSavings(amount);
      if (context.mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message: "${formatPesoInt(amount)} moved to your savings vault!",
        );
        await loadSuggestions();
      }
    } catch (e) {
      if (context.mounted) {
        WidgetSnackbar.showError(context: context, message: "Error: $e");
      }
    } finally {
      state = state.copyWith(actionInProgress: false);
    }
  }

  Future<void> moveRemainingToVault(
    EnvelopeModel envelope,
    BuildContext context,
  ) async {
    if (state.actionInProgress) return;

    final confirmed = await _confirmAction(
      context,
      'Move ${formatPeso(envelope.remainingAmount)} remaining from "${envelope.name}" to savings vault?',
    );
    if (!confirmed) return;
    state = state.copyWith(actionInProgress: true);
    final remaining = envelope.remainingAmount;
    if (remaining <= 0) {
      if (context.mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: "No remaining balance in ${envelope.name}.",
        );
      }
      state = state.copyWith(actionInProgress: false);
      return;
    }
    final service = ref.read(envelopeServiceProvider);
    final goalService = ref.read(goalServiceProvider);
    if (service == null || goalService == null) {
      state = state.copyWith(actionInProgress: false);
      return;
    }
    try {
      await service.updateEnvelopeBudget(
        id: envelope.id,
        newBudget: envelope.budgetAmount - remaining,
        newRemaining: 0,
      );
      await goalService.updateGlobalSavings(remaining);
      if (context.mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message:
              "${formatPeso(remaining)} from ${envelope.name} moved to savings!",
        );
        await loadSuggestions();
      }
    } catch (e) {
      if (context.mounted) {
        WidgetSnackbar.showError(context: context, message: "Error: $e");
      }
    } finally {
      state = state.copyWith(actionInProgress: false);
    }
  }

  Future<void> savingsToEnvelope(
    EnvelopeModel envelope,
    double amount,
    BuildContext context,
  ) async {
    if (state.actionInProgress) return;

    final confirmed = await _confirmAction(
      context,
      'Move ${formatPeso(amount)} from savings vault to "${envelope.name}"?',
    );
    if (!confirmed) return;
    state = state.copyWith(actionInProgress: true);
    final service = ref.read(envelopeServiceProvider);
    final goalService = ref.read(goalServiceProvider);
    if (service == null || goalService == null) {
      state = state.copyWith(actionInProgress: false);
      return;
    }
    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(FirebaseAuth.instance.currentUser?.uid)
        .get();
    final currentSavings = (userDoc.data()?['totalSavings'] ?? 0.0).toDouble();
    if (amount > currentSavings) {
      if (context.mounted) {
        WidgetSnackbar.showError(
          context: context,
          message:
              "Not enough in savings vault. You have ${formatPeso(currentSavings)}.",
        );
      }
      state = state.copyWith(actionInProgress: false);
      return;
    }
    try {
      await goalService.updateGlobalSavings(-amount);
      await service.updateEnvelopeBudget(
        id: envelope.id,
        newBudget: envelope.budgetAmount + amount,
        newRemaining: envelope.remainingAmount + amount,
      );
      if (context.mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message:
              "${formatPeso(amount)} from savings added to ${envelope.name}!",
        );
        await loadSuggestions();
      }
    } catch (e) {
      if (context.mounted) {
        WidgetSnackbar.showError(context: context, message: "Error: $e");
      }
    } finally {
      state = state.copyWith(actionInProgress: false);
    }
  }
}

final insightsControllerProvider =
    NotifierProvider.autoDispose<InsightsController, InsightsSuggestionsState>(
      InsightsController.new,
    );
