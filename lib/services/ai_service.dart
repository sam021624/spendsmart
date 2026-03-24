import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/models/bill_model.dart';
import 'package:spendsmart/models/goal_model.dart';
import 'package:spendsmart/models/transaction_model.dart';
import 'package:spendsmart/providers/bill_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/services/goal_service.dart';
import '../../models/envelope_model.dart';

class AIService {
  final String _apiKey = dotenv.env['OPENROUTER_API_KEY'] ?? "";
  final String _url = "https://openrouter.ai/api/v1/chat/completions";

  // Helper to generate a tip locally without calling any API
  String _generateLocalTip(List<EnvelopeModel> envelopes) {
    final overspent = envelopes.where((e) => e.remainingAmount <= 0).toList();
    if (overspent.isNotEmpty) {
      return "Budget for ${overspent.first.name} is empty. Adjust carefully!";
    }
    return "Track your expenses daily to stay within your limits.";
  }

  Future<String> getBudgetTip({
    required List<EnvelopeModel> envelopes,
    required List<TransactionModel> transactions,
    required List<BillModel> bills,
    required List<GoalModel> goals,
  }) async {
    if (envelopes.isEmpty && bills.isEmpty)
      return "Set up a budget to get started!";

    try {
      final response = await http
          .post(
            Uri.parse(_url),
            headers: {
              "Authorization": "Bearer $_apiKey",
              "Content-Type": "application/json",
              "HTTP-Referer":
                  "https://spendsmart.app", // Required by some providers
            },
            body: jsonEncode({
              "model": "openai/gpt-4o-mini",
              "messages": [
                {"role": "system", "content": "Coach. 10 words max."},
                {"role": "user", "content": "Env: ${envelopes.length} active."},
              ],
              "max_tokens": 10,
            }),
          )
          .timeout(const Duration(seconds: 5)); // Add a timeout

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['choices'][0]['message']['content'].toString().trim();
      } else {
        print("AI_ERROR: ${response.statusCode} - Returning Local Tip");
        return _generateLocalTip(envelopes);
      }
    } catch (e) {
      print("AI_CATCH_ERROR: $e");
      return _generateLocalTip(envelopes);
    }
  }
}

final aiServiceProvider = Provider((ref) => AIService());

final aiTipProvider = FutureProvider<String>((ref) async {
  final envelopes = ref.watch(envelopesStreamProvider).value ?? [];
  final bills = ref.watch(allBillsStreamProvider).value ?? [];
  final transactions = ref.watch(allTransactionsStreamProvider).value ?? [];
  final goals = ref.watch(goalsStreamProvider).value ?? [];

  return ref
      .read(aiServiceProvider)
      .getBudgetTip(
        envelopes: envelopes,
        bills: bills,
        transactions: transactions,
        goals: goals,
      );
});
