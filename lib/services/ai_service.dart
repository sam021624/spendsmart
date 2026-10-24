import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:spendsmart/models/transaction_model.dart';
import 'package:spendsmart/providers/balance_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/providers/auth_provider.dart';

final lastAiResponseProvider = StateProvider<String>(
  (ref) => "Analyzing your spending...",
);

final transactionCountSinceLastAiProvider = StateProvider<int>((ref) => 0);

class AIService {
  Future<String> getBudgetTip({required String uid, double? readyToAssign}) async {
    try {
      final callable = FirebaseFunctions.instance.httpsCallable(
        'getBudgetTip',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 120)),
      );
      final result = await callable.call(
        readyToAssign != null ? {'readyToAssign': readyToAssign} : null,
      );
      final data = result.data as Map<String, dynamic>;
      return data['tip'] as String? ??
          "You're on track! Keep monitoring your envelopes.";
    } on FirebaseFunctionsException catch (e) {
      debugPrint('getBudgetTip error: ${e.code} — ${e.message}');
      return "Unable to load tip right now. Pull down to try again.";
    } catch (e) {
      debugPrint('getBudgetTip error: $e');
      return "Unable to load tip right now. Pull down to try again.";
    }
  }
}

final aiServiceProvider = Provider((ref) => AIService());

class AiTipNotifier extends StateNotifier<AsyncValue<String>> {
  AiTipNotifier(this._ref) : super(const AsyncValue.loading()) {
    _init();
  }
  final Ref _ref;
  bool _isFetching = false;

  void _init() {
    _ref.listen<AsyncValue<List<TransactionModel>>>(
      allTransactionsStreamProvider,
      (previous, next) {
        final transactions = next.value ?? [];
        if (transactions.isEmpty) return;

        final user = _ref.read(userDataProvider).value;
        if (user == null) return;

        final lastCount = _ref.read(transactionCountSinceLastAiProvider);
        final currentCount = transactions.length;

        final isFirstRun =
            _ref.read(lastAiResponseProvider) == "Analyzing your spending...";
        final thresholdMet = currentCount >= (lastCount + 5);

        if ((isFirstRun || thresholdMet) && !_isFetching) {
          fetchNewTip(transactions);
        }
      },
      fireImmediately: true,
    );
  }

  Future<void> fetchNewTip(List<TransactionModel> transactions) async {
    _isFetching = true;
    state = const AsyncValue.loading();

    final user = _ref.read(userDataProvider).value;
    final uid = user?.uid ?? '';

    if (uid.isEmpty) {
      state = const AsyncValue.data("Sign in to get personalized tips.");
      _isFetching = false;
      return;
    }

    try {
      final newTip = await _ref.read(aiServiceProvider).getBudgetTip(
        uid: uid,
        readyToAssign: _ref.read(unallocatedBalanceProvider),
      );

      _ref.read(lastAiResponseProvider.notifier).state = newTip;
      _ref.read(transactionCountSinceLastAiProvider.notifier).state =
          transactions.length;

      state = AsyncValue.data(newTip);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    } finally {
      _isFetching = false;
    }
  }
}

final aiTipProvider = StateNotifierProvider<AiTipNotifier, AsyncValue<String>>((
  ref,
) {
  return AiTipNotifier(ref);
});
