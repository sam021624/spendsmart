import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/models/bill_model.dart';
import 'package:spendsmart/models/goal_model.dart';
import 'package:spendsmart/models/transaction_model.dart';
import 'package:spendsmart/providers/bill_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/services/goal_service.dart';
import '../../models/envelope_model.dart';

// Holds the last successful response from the AI
final lastAiResponseProvider = StateProvider<String>(
  (ref) => "Analyzing your spending...",
);

// Tracks how many transactions have happened since the last refresh
final transactionCountSinceLastAiProvider = StateProvider<int>((ref) => 0);

class AIService {
  final String _apiKey = dotenv.env['OPENROUTER_API_KEY'] ?? "";
  final String _url = "https://openrouter.ai/api/v1/chat/completions";

  Future<String> getBudgetTip({
    required List<EnvelopeModel> envelopes,
    required List<TransactionModel> transactions,
    required List<BillModel> bills,
    required List<GoalModel> goals,
  }) async {
    return await _tryModel(
          "openai/gpt-5-mini",
          envelopes,
          transactions,
          bills,
          goals,
        ) ??
        await _tryModel(
          "openai/gpt-4o-mini",
          envelopes,
          transactions,
          bills,
          goals,
        ) ??
        _generateLocalTip(envelopes);
  }

  Future<String?> _tryModel(
    String model,
    List<EnvelopeModel> envelopes,
    List<TransactionModel> transactions,
    List<BillModel> bills,
    List<GoalModel> goals,
  ) async {
    try {
      final envelopeStatus = envelopes
          .map((e) => "${e.name}: ₱${e.remainingAmount}/${e.budgetAmount}")
          .join(", ");

      final unpaidBills = bills.where((b) => !b.isPaid).toList();
      final billStatus = unpaidBills.isEmpty
          ? "All bills paid!"
          : unpaidBills
                .map(
                  (b) => "${b.name} (Due Day ${b.dueDate.day}): ₱${b.amount}",
                )
                .join(", ");

      final recentTx = transactions
          .take(10)
          .map((t) => "- ₱${t.amount} on ${t.productName}")
          .join("\n");

      final daysLeft =
          DateTime(DateTime.now().year, DateTime.now().month + 1, 0).day -
          DateTime.now().day;

      final goalSummary = goals
          .map((g) {
            double percent = (g.currentAmount / g.targetAmount) * 100;
            return "${g.title} (${percent.toStringAsFixed(0)}% done)";
          })
          .join(", ");

      final response = await http.post(
        Uri.parse(_url),
        headers: {
          "Authorization": "Bearer $_apiKey",
          "Content-Type": "application/json",
        },
        body: jsonEncode({
          "model": model,
          "max_tokens": model.contains("gpt-5") ? 1000 : 100,
          "messages": [
            {
              "role": "system",
              "content":
                  "You are a financial coach. Reply with exactly ONE sentence under 15 words. "
                  "Be direct. No explanation needed.",
            },
            {
              "role": "user",
              "content":
                  "Envelopes: $envelopeStatus\n"
                  "Bills due: $billStatus\n"
                  "Goals: $goalSummary\n"
                  "Days left in month: $daysLeft\n"
                  "Recent transactions: $recentTx\n\n"
                  "Give one coaching sentence under 15 words.",
            },
          ],
        }),
      );

      if (response.statusCode != 200) {
        print("AI_FAIL [$model]: ${response.statusCode} ${response.body}");
        return null;
      }

      final data = jsonDecode(response.body);
      final content = data['choices']?[0]?['message']?['content'];

      if (content == null) {
        print(
          "AI_NULL_CONTENT [$model]: finish_reason=${data['choices']?[0]?['finish_reason']}",
        );
        return null;
      }

      print("AI_SUCCESS [$model]");
      return content.toString().trim();
    } catch (e) {
      print("AI_EXCEPTION [$model]: $e");
      return null;
    }
  }
}

String _generateLocalTip(List<EnvelopeModel> envelopes) {
  final overspent = envelopes.where((e) => e.remainingAmount <= 0).toList();
  if (overspent.isNotEmpty) {
    return "Budget for ${overspent.first.name} is empty. Adjust carefully!";
  }
  return "Track your expenses daily to stay within your limits.";
}

final aiServiceProvider = Provider((ref) => AIService());

final aiTipProvider = FutureProvider<String>((ref) async {
  ref.keepAlive();

  final envelopes = ref.watch(envelopesStreamProvider).value ?? [];
  final bills = ref.watch(allBillsStreamProvider).value ?? [];
  final transactions = ref.watch(allTransactionsStreamProvider).value ?? [];
  final goals = ref.watch(goalsStreamProvider).value ?? [];

  final lastResponse = ref.read(lastAiResponseProvider);
  final countSinceLast = ref.read(transactionCountSinceLastAiProvider);

  bool shouldRefresh =
      lastResponse == "Analyzing your spending..." ||
      transactions.length >= (countSinceLast + 5);

  if (!shouldRefresh) {
    return lastResponse;
  }

  final newTip = await ref
      .read(aiServiceProvider)
      .getBudgetTip(
        envelopes: envelopes,
        bills: bills,
        transactions: transactions,
        goals: goals,
      );

  // Update State
  ref.read(lastAiResponseProvider.notifier).state = newTip;
  ref.read(transactionCountSinceLastAiProvider.notifier).state =
      transactions.length;

  return newTip;
});
