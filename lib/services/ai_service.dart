import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/models/bill_model.dart';
import 'package:spendsmart/models/goal_model.dart';
import 'package:spendsmart/models/transaction_model.dart';
import 'package:spendsmart/providers/bill_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/services/goal_service.dart';
import '../../models/envelope_model.dart';

final lastAiResponseProvider = StateProvider<String>(
  (ref) => "Analyzing your spending...",
);

final transactionCountSinceLastAiProvider = StateProvider<int>((ref) => 0);

class AIService {
  final String _apiKey = dotenv.env['OPENROUTER_API_KEY'] ?? "";
  final String _url = "https://openrouter.ai/api/v1/chat/completions";

  Future<Map<String, String>> _fetchPromptTemplates() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('config')
          .doc('ai_prompts')
          .get();
      if (doc.exists) {
        return {
          'systemPrompt': doc.data()?['systemPrompt'] ?? _defaultSystemPrompt,
          'userPromptTemplate':
              doc.data()?['userPromptTemplate'] ?? _defaultUserPromptTemplate,
        };
      }
    } catch (_) {}
    return {
      'systemPrompt': _defaultSystemPrompt,
      'userPromptTemplate': _defaultUserPromptTemplate,
    };
  }

  Future<String> getBudgetTip({
    required List<EnvelopeModel> envelopes,
    required List<TransactionModel> transactions,
    required List<BillModel> bills,
    required List<GoalModel> goals,
    required bool isPremium,
    required String uid,
  }) async {
    if (isPremium) {
      // return await _tryModel(
      //       "openai/gpt-5-mini",
      //       envelopes,
      //       transactions,
      //       bills,
      //       goals,
      //       maxTokens: 500,
      //     ) ??
      return await _tryModel(
            "openai/gpt-4o-mini",
            envelopes,
            transactions,
            bills,
            goals,
            maxTokens: 500,
            uid: uid,
          ) ??
          _generateLocalTip(envelopes, goals: goals);
    } else {
      final canFetch = await _checkAndIncrementDailyUsage(uid);
      if (!canFetch) {
        return "You've reached your 3 AI tips for today. Upgrade to Premium for unlimited insights!";
      }
      return await _tryModel(
            "openrouter/free",
            envelopes,
            transactions,
            bills,
            goals,
            maxTokens: 200,
            uid: uid,
          ) ??
          _generateLocalTip(envelopes, goals: goals);
    }
  }

  Future<void> _trackTokenUsage(String uid, Map<String, dynamic> usage) async {
    debugPrint('TOKEN_TRACK: uid=$uid usage=$usage');
    if (uid.isEmpty) {
      debugPrint('TOKEN_TRACK: skipped — uid is empty');
      return;
    }

    final totalTokens = (usage['total_tokens'] ?? 0) as int;
    final promptTokens = (usage['prompt_tokens'] ?? 0) as int;
    final completionTokens = (usage['completion_tokens'] ?? 0) as int;

    debugPrint('TOKEN_TRACK: writing $totalTokens tokens for uid=$uid');

    try {
      final batch = FirebaseFirestore.instance.batch();

      final logRef = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('aiUsage')
          .doc();
      batch.set(logRef, {
        'function': 'getBudgetTip',
        'promptTokens': promptTokens,
        'completionTokens': completionTokens,
        'totalTokens': totalTokens,
        'timestamp': FieldValue.serverTimestamp(),
      });

      final userRef = FirebaseFirestore.instance.collection('users').doc(uid);
      batch.update(userRef, {
        'aiTokensUsed': FieldValue.increment(totalTokens),
      });

      await batch.commit();
      debugPrint('TOKEN_TRACK: successfully written $totalTokens tokens');
    } catch (e) {
      debugPrint('TOKEN_TRACK: error — $e');
    }
  }

  Future<bool> _checkAndIncrementDailyUsage(String uid) async {
    final today = DateTime.now();
    final dateKey =
        "${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}";
    final ref = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('aiUsage')
        .doc(dateKey);

    return FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final count = snap.exists ? (snap.data()?['count'] ?? 0) as int : 0;
      if (count >= 3) return false;
      tx.set(ref, {'count': count + 1}, SetOptions(merge: true));
      return true;
    });
  }

  Future<String?> _tryModel(
    String model,
    List<EnvelopeModel> envelopes,
    List<TransactionModel> transactions,
    List<BillModel> bills,
    List<GoalModel> goals, {
    int maxTokens = 200,
    String uid = '',
  }) async {
    try {
      final templates = await _fetchPromptTemplates();
      // Only include envelopes that have an actual budget set
      final activeEnvelopes = envelopes
          .where((e) => e.budgetAmount > 0)
          .toList();
      final envelopeLines = activeEnvelopes.isEmpty
          ? "  • No envelopes with budget set yet."
          : activeEnvelopes
                .map((e) {
                  final pct = e.budgetAmount > 0
                      ? ((1 - e.remainingAmount / e.budgetAmount) * 100)
                            .clamp(0, 100)
                            .toStringAsFixed(0)
                      : "0";
                  final status = e.remainingAmount <= 0
                      ? "OVERSPENT"
                      : e.remainingAmount < e.budgetAmount * 0.2
                      ? "ALMOST EMPTY"
                      : "OK";
                  return "  • ${e.name}: spent ₱${(e.budgetAmount - e.remainingAmount).toStringAsFixed(2)} of ₱${e.budgetAmount.toStringAsFixed(2)} ($pct% used) [$status]";
                })
                .join("\n");

      final today = DateTime.now();
      final unpaidBills = bills.where((b) => !b.isPaid).toList();
      final paidBills = bills.where((b) => b.isPaid).toList();
      final totalUnpaid = unpaidBills.fold<double>(0, (s, b) => s + b.amount);
      final billLines = bills.isEmpty
          ? "  • No bills set up yet."
          : unpaidBills.isEmpty
          ? "  • All ${paidBills.length} bill(s) paid for this month."
          : unpaidBills
                .map((b) {
                  final daysUntil = b.dueDate.day - today.day;
                  final urgency = daysUntil <= 3
                      ? "⚠ DUE SOON"
                      : daysUntil <= 7
                      ? "upcoming"
                      : "later";
                  return "  • ${b.name}: ₱${b.amount.toStringAsFixed(2)} — due in $daysUntil day(s) [$urgency]";
                })
                .join("\n");

      final recentTx = transactions.take(20).toList();

      final spendingByCategory = <String, double>{};
      for (final t in recentTx) {
        spendingByCategory[t.productName] =
            (spendingByCategory[t.productName] ?? 0) + t.amount;
      }
      final topSpending = spendingByCategory.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final topSpendingLines = topSpending
          .take(5)
          .map((e) => "  • ${e.key}: ₱${e.value.toStringAsFixed(2)}")
          .join("\n");

      final txLines = recentTx
          .take(10)
          .map((t) => "  • ₱${t.amount.toStringAsFixed(2)} — ${t.productName}")
          .join("\n");

      final completedGoals = goals
          .where((g) => g.currentAmount >= g.targetAmount)
          .toList();
      final activeGoals = goals
          .where((g) => g.currentAmount < g.targetAmount)
          .toList();

      final goalLines = goals.isEmpty
          ? "  • No active goals set."
          : [
              if (completedGoals.isNotEmpty)
                ...completedGoals.map(
                  (g) =>
                      "  • ${g.title}: ✅ COMPLETED (₱${g.targetAmount.toStringAsFixed(2)} reached) — redirect surplus to general savings",
                ),
              if (activeGoals.isNotEmpty)
                ...activeGoals.map((g) {
                  final percent = g.targetAmount > 0
                      ? ((g.currentAmount / g.targetAmount) * 100)
                            .clamp(0, 100)
                            .toStringAsFixed(1)
                      : "0";
                  final remaining = g.targetAmount - g.currentAmount;
                  return "  • ${g.title}: ₱${g.currentAmount.toStringAsFixed(2)} saved of ₱${g.targetAmount.toStringAsFixed(2)} ($percent% complete, ₱${remaining.toStringAsFixed(2)} to go)";
                }),
              if (activeGoals.isEmpty && completedGoals.isNotEmpty)
                "  • All goals completed! User has no remaining targets — savings focus recommended.",
            ].join("\n");

      final daysInMonth = DateTime(today.year, today.month + 1, 0).day;
      final daysLeft = daysInMonth - today.day;
      final monthProgress = ((today.day / daysInMonth) * 100).toStringAsFixed(
        0,
      );

      final systemPrompt = templates['systemPrompt']!;

      final userPrompt = (templates['userPromptTemplate']!)
          .replaceAll('{{day}}', '${today.day}')
          .replaceAll('{{daysInMonth}}', '$daysInMonth')
          .replaceAll('{{monthProgress}}', monthProgress)
          .replaceAll('{{daysLeft}}', '$daysLeft')
          .replaceAll('{{envelopeLines}}', envelopeLines)
          .replaceAll('{{totalUnpaid}}', totalUnpaid.toStringAsFixed(2))
          .replaceAll('{{billLines}}', billLines)
          .replaceAll('{{goalLines}}', goalLines)
          .replaceAll('{{topSpendingLines}}', topSpendingLines)
          .replaceAll('{{txLines}}', txLines);

      final response = await http.post(
        Uri.parse(_url),
        headers: {
          "Authorization": "Bearer $_apiKey",
          "Content-Type": "application/json",
        },
        body: jsonEncode({
          "model": model,
          "max_tokens": maxTokens,
          "temperature": 0.7,
          "messages": [
            {"role": "system", "content": systemPrompt},
            {"role": "user", "content": userPrompt},
          ],
        }),
      );

      if (response.statusCode != 200) {
        print("AI_FAIL [$model]: ${response.statusCode} ${response.body}");
        return null;
      }

      final data = jsonDecode(response.body);
      final choice = data['choices']?[0];
      final content = choice?['message']?['content'];
      final finishReason = choice?['finish_reason'];

      // Track token usage
      final usage = data['usage'];
      debugPrint('TOKEN_RAW: model=$model uid=$uid usage=$usage');
      if (usage != null && uid.isNotEmpty) {
        await _trackTokenUsage(uid, Map<String, dynamic>.from(usage as Map));
      } else {
        debugPrint(
          'TOKEN_SKIP: usage=${usage == null ? "null" : "present"}, uid=${uid.isEmpty ? "empty" : "ok"}',
        );
      }

      if (content == null || content.toString().trim().isEmpty) {
        print("AI_NULL_CONTENT [$model]: finish_reason=$finishReason");
        // Don't fall through to next model — content was null despite 200 response.
        // Return local tip to avoid double-billing.
        return _generateLocalTip(envelopes, goals: goals);
      }

      print("AI_SUCCESS [$model]");
      return content.toString().trim();
    } catch (e) {
      print("AI_EXCEPTION [$model]: $e");
      return null;
    }
  }

  static const String _defaultSystemPrompt = """
You are SpendSmart's personal financial coach — warm, practical, and specific.
The user manages their money using the envelope budgeting method, where each envelope has a fixed spending limit per month.
Use this book as reference as well: All Your Worth: The Ultimate Lifetime Money Plan.

Your job:
1. Identify the user's most pressing financial risk right now (overspending, upcoming bills, stalled goals, etc.).
2. Give ONE clear, actionable recommendation they can act on TODAY.
3. If a goal is marked COMPLETED, never suggest allocating more to it — instead recommend redirecting that freed-up budget toward general savings or an emergency fund.
4. If all goals are completed, shift focus entirely to building savings or suggest the user set a new goal.
5. Be specific — reference actual envelope names, bill names, or goal names from the data.
6. Keep the tone encouraging but honest. Don't sugarcoat overspending.
7. CRITICAL: The envelope data shown ONLY includes envelopes that already have a budget set. Any envelope with no budget is excluded from the data entirely — so NEVER suggest that the user is overspending on, or should stop spending on, any envelope unless it explicitly shows a spent amount and a budget in the data. If an envelope shows 0% used or has remaining balance, it is healthy — do not flag it.
8. NEVER comment on envelopes that are not present in the data.
9. If the bills section says "No bills set up yet", do NOT mention bills at all — not as a positive, not as a suggestion. Treat it as a non-topic.

Format your response as 2–3 short sentences. No bullet points. No headers. Speak directly to the user as "you".
""";

  static const String _defaultUserPromptTemplate = """
Here is my current financial snapshot:

📅 TIME CONTEXT
  • Day {{day}} of {{daysInMonth}} ({{monthProgress}}% through the month, {{daysLeft}} days remaining)

💼 ENVELOPE BUDGETS
{{envelopeLines}}

🧾 UPCOMING BILLS (Unpaid total: ₱{{totalUnpaid}})
{{billLines}}

🎯 SAVINGS GOALS
{{goalLines}}

💸 TOP SPENDING CATEGORIES (recent)
{{topSpendingLines}}

🕐 RECENT TRANSACTIONS
{{txLines}}

Based on my spending habits and the data above, what is the ONE most important thing I should do right now to stay on track and move closer to my goals?
""";
}

String _generateLocalTip(
  List<EnvelopeModel> envelopes, {
  List<GoalModel> goals = const [],
}) {
  final overspent = envelopes.where((e) => e.remainingAmount <= 0).toList();
  final almostEmpty = envelopes
      .where(
        (e) =>
            e.remainingAmount > 0 && e.remainingAmount < e.budgetAmount * 0.15,
      )
      .toList();

  final completedGoals = goals
      .where((g) => g.currentAmount >= g.targetAmount)
      .toList();
  final allGoalsCompleted =
      goals.isNotEmpty && completedGoals.length == goals.length;

  if (overspent.isNotEmpty) {
    return "Your ${overspent.first.name} envelope is empty — pause spending there and review if you can reallocate from another envelope.";
  }
  if (almostEmpty.isNotEmpty) {
    return "Your ${almostEmpty.first.name} envelope is nearly empty. Slow down on that category to finish the month comfortably.";
  }
  if (allGoalsCompleted) {
    return "Amazing — all your goals are complete! Redirect your usual goal contributions to a savings or emergency fund.";
  }
  if (completedGoals.isNotEmpty) {
    return "You've completed the ${completedGoals.first.title} goal! Put that freed-up budget into savings while you work on your remaining goals.";
  }
  return "You're on track! Consider moving any leftover envelope budget toward your savings goals before month-end.";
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

        final lastCount = _ref.read(transactionCountSinceLastAiProvider);
        final currentCount = transactions.length;

        bool isFirstRun =
            _ref.read(lastAiResponseProvider) == "Analyzing your spending...";
        bool thresholdMet = currentCount >= (lastCount + 5);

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

    final envelopes = _ref.read(envelopesStreamProvider).value ?? [];
    final bills = _ref.read(allBillsStreamProvider).value ?? [];
    final goals = _ref.read(goalsStreamProvider).value ?? [];
    final user = _ref.read(userDataProvider).value;
    final isPremium = user?.isPremium ?? false;
    final uid = user?.uid ?? '';

    try {
      final newTip = await _ref
          .read(aiServiceProvider)
          .getBudgetTip(
            envelopes: envelopes,
            transactions: transactions,
            bills: bills,
            goals: goals,
            isPremium: isPremium,
            uid: uid,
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
