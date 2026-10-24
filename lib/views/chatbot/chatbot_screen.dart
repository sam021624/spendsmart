import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/providers/balance_provider.dart';
import 'package:spendsmart/providers/wallet_provider.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/models/wallet_model.dart';
import 'package:spendsmart/models/wallet_transaction_model.dart';
import 'package:spendsmart/services/activity_log_service.dart';
import 'package:spendsmart/views/chatbot/widgets/chat_action_bubble.dart';
import 'package:spendsmart/views/chatbot/widgets/chat_guide_sheet.dart';

class _ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;

  _ChatMessage({required this.text, required this.isUser, DateTime? timestamp})
    : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    'text': text,
    'isUser': isUser,
    'timestamp': Timestamp.fromDate(timestamp),
  };

  factory _ChatMessage.fromMap(Map<String, dynamic> map) => _ChatMessage(
    text: map['text'] ?? '',
    isUser: map['isUser'] ?? false,
    timestamp: (map['timestamp'] as Timestamp?)?.toDate(),
  );
}

class ChatbotScreen extends ConsumerStatefulWidget {
  const ChatbotScreen({super.key});

  @override
  ConsumerState<ChatbotScreen> createState() => _ChatbotScreenState();
}

/// Tracks a partially-collected expense when the AI asks follow-up questions.
class _PendingExpense {
  double? amount;
  String? item;

  bool get isComplete => amount != null && item != null;

  /// Try to extract an amount from a raw string like "200", "₱150", "300 pesos".
  static double? _parseAmount(String text) {
    final cleaned = text.replaceAll('₱', '').replaceAll(',', '').trim();
    final match = RegExp(r'\d+(\.\d+)?').firstMatch(cleaned);
    if (match == null) return null;
    final value = double.tryParse(match.group(0)!);
    return (value != null && value > 0) ? value : null;
  }


  /// Returns true if the text looks like a bare item name with no amount.
  static bool looksLikeItemOnly(String text) {
    final hasNumber = RegExp(r'\d').hasMatch(text);
    return !hasNumber && text.trim().split(' ').length <= 4;
  }

  /// Absorb the user reply given what we're still waiting for.
  /// Returns true if something was absorbed.
  bool absorb(String text) {
    if (amount == null && _parseAmount(text) != null) {
      amount = _parseAmount(text);
      // Also check if there's an item in the same message
      if (item == null) {
        final withoutNumber = text.replaceAll(RegExp(r'[\d₱,.]+'), '').replaceAll(RegExp(r'\s+'), ' ').trim();
        final stopWords = {'cash', 'gcash', 'maya', 'pesos', 'php', 'on', 'for', 'spent', 'paid', 'bought', 'the', 'a', 'an'};
        final words = withoutNumber.split(' ').where((w) => w.length > 1 && !stopWords.contains(w.toLowerCase())).toList();
        if (words.isNotEmpty) item = words.join(' ');
      }
      return true;
    }
    if (item == null && looksLikeItemOnly(text)) {
      item = text.trim();
      return true;
    }
    return false;
  }

  /// Build the synthesized message to send to the AI.
  String toMessage() {
    return 'I spent ₱${amount!.toStringAsFixed(0)} on ${item!}';
  }
}

class _ChatbotScreenState extends ConsumerState<ChatbotScreen> {
  final TextEditingController _controller = TextEditingController();
  final TextEditingController _chatController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _expenseFocusNode = FocusNode();
  final FocusNode _chatFocusNode = FocusNode();
  final List<_ChatMessage> _messages = [];
  bool _isLoading = false;
  bool _isLoadingHistory = true;
  bool _isSelectingExpenseWallet = false;
  WalletModel? _guidedExpenseWallet;
  int _todayMessageCount = 0;
  static const int _dailyLimit = 20;

  // Pending expense accumulator — set when the AI asked a follow-up question
  // about a partial expense (missing amount or item name).
  _PendingExpense? _pendingExpense;

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  CollectionReference<Map<String, dynamic>>? get _chatRef {
    final uid = _uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('chatHistory');
  }

  int get _remainingCredits =>
      (_dailyLimit - _todayMessageCount).clamp(0, _dailyLimit);

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _loadTodayCount();
  }

  @override
  void dispose() {
    _controller.dispose();
    _chatController.dispose();
    _scrollController.dispose();
    _expenseFocusNode.dispose();
    _chatFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadTodayCount() async {
    final ref = _chatRef;
    if (ref == null) return;

    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);

    final snap = await ref
        .where('isUser', isEqualTo: true)
        .where(
          'timestamp',
          isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay),
        )
        .get();

    if (mounted) {
      setState(() => _todayMessageCount = snap.docs.length);
    }
  }

  Future<void> _loadHistory() async {
    final ref = _chatRef;
    if (ref == null) return;
    final snap = await ref.orderBy('timestamp', descending: false).get();
    final loaded = snap.docs
        .map((d) => _ChatMessage.fromMap(d.data()))
        .toList();
    setState(() {
      _messages.clear();
      if (loaded.isEmpty) {
        _messages.add(
          _ChatMessage(
            text: "Hi! Type anything to chat, or use the quick actions below to log an expense or learn about SpendSmart.",
            isUser: false,
          ),
        );
      } else {
        _messages.addAll(loaded);
      }
      _isLoadingHistory = false;
    });
    _scrollToBottom();
  }

  Future<void> _saveMessage(_ChatMessage msg) async {
    await _chatRef?.add(msg.toMap());
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<bool?> _showCreateEnvelopeDialog(String suggestedName) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("No matching envelope"),
        content: Text(
          "I couldn't find an envelope for this. Would you like me to create a \"$suggestedName\" envelope?",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("No thanks"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Create & Log"),
          ),
        ],
      ),
    );
  }

  Future<double?> _showBudgetDialog(
    String envelopeName,
    double unallocated,
  ) async {
    final controller = TextEditingController();
    return showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Budget for \"$envelopeName\""),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "You have ${formatPeso(unallocated)} unallocated.",
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 12),
            WidgetTextField(
              hintText: 'Enter budget amount',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              iconData: Ionicons.cash_outline,
              prefixText: "₱ ",
              inputFormatters: [CurrencyInputFormatter()],
              controller: controller,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () {
              final val = CurrencyInputFormatter.parse(controller.text);
              if (val <= 0 || val > unallocated) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      val <= 0
                          ? 'Enter a budget greater than ₱0.'
                          : 'Budget exceeds Ready to Assign.',
                    ),
                  ),
                );
                return;
              }
              Navigator.pop(context, val);
            },
            child: const Text("Set Budget"),
          ),
        ],
      ),
    );
  }

  Future<void> _askAboutFeatures() async {
    if (_isLoading || _remainingCredits == 0) return;
    setState(() {
      _isSelectingExpenseWallet = false;
      _guidedExpenseWallet = null;
    });
    _controller.text = 'What are the features of SpendSmart?';
    await _sendMessage();
  }

  Future<void> _sendFreeChat() async {
    final text = _chatController.text.trim();
    if (text.isEmpty || _isLoading || _remainingCredits == 0) return;
    _chatFocusNode.unfocus();

    // If we have a pending expense accumulation in progress, try to absorb
    // this reply before sending anything to the AI.
    if (_pendingExpense != null) {
      final pending = _pendingExpense!;
      pending.absorb(text);

      // Show the user's reply in the chat immediately.
      final userMsg = _ChatMessage(text: text, isUser: true);
      setState(() {
        _messages.add(userMsg);
        _todayMessageCount++;
      });
      await _saveMessage(userMsg);
      _chatController.clear();
      _scrollToBottom();

      if (pending.isComplete) {
        // We have everything — send the synthesized message to the AI.
        _pendingExpense = null;
        _controller.text = pending.toMessage();
        await _sendMessage();
      } else {
        // Still missing a piece — ask again with a local message, no AI call.
        final missingAmount = pending.amount == null;
        final askMsg = _ChatMessage(
          text: missingAmount
              ? 'How much did you spend on ${pending.item ?? 'that'}?'
              : 'What did you buy or spend on?',
          isUser: false,
        );
        setState(() => _messages.add(askMsg));
        await _saveMessage(askMsg);
        _scrollToBottom();
      }
      return;
    }

    // Route through _sendMessage by copying text into _controller,
    // ensuring the guided wallet state is cleared so it's treated as plain chat.
    setState(() {
      _isSelectingExpenseWallet = false;
      _guidedExpenseWallet = null;
    });
    _controller.text = text;
    _chatController.clear();
    await _sendMessage();
  }

  void _startExpenseLogging() {
    if (_isLoading || _remainingCredits == 0) return;
    _controller.clear();
    _expenseFocusNode.unfocus();
    setState(() {
      _guidedExpenseWallet = null;
      _isSelectingExpenseWallet = true;
    });
  }

  void _selectExpenseWallet(WalletModel wallet) {
    setState(() {
      _guidedExpenseWallet = wallet;
      _isSelectingExpenseWallet = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _expenseFocusNode.requestFocus();
    });
  }

  void _cancelExpenseLogging() {
    _controller.clear();
    _expenseFocusNode.unfocus();
    setState(() {
      _guidedExpenseWallet = null;
      _isSelectingExpenseWallet = false;
    });
  }

  List<WalletModel> _eligibleWallets(List<WalletModel> wallets) => wallets
      .where((wallet) => wallet.isDebit && wallet.includeInBudget)
      .toList();

  /// Shows a two-step confirmation:
  /// 1. Select wallet to deduct from
  /// 2. Summary with final "Confirm" button
  /// Returns the selected wallet, or null if cancelled.
  Future<WalletModel?> _confirmExpenseWithWallet({
    required String productName,
    required double amount,
    required String envelopeName,
  }) async {
    final wallets = _eligibleWallets(
      ref.read(walletsStreamProvider).value ?? const <WalletModel>[],
    );
    if (wallets.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('No wallets available')));
      }
      return null;
    }

    WalletModel? selectedWallet;
    final guidedWalletId = _guidedExpenseWallet?.id;
    for (final wallet in wallets) {
      if (wallet.id == guidedWalletId) {
        selectedWallet = wallet;
        break;
      }
    }
    selectedWallet ??= wallets.first;
    bool showingSummary =
        guidedWalletId != null && selectedWallet.id == guidedWalletId;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          if (!showingSummary) {
            // Step 1: Wallet selection
            return AlertDialog(
              title: const Text('Select Account'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Which account should be deducted?',
                    style: TextStyle(fontSize: 13.sp, color: Colors.grey),
                  ),
                  SizedBox(height: 12.h),
                  Wrap(
                    spacing: 8.w,
                    runSpacing: 8.h,
                    children: wallets.map((wallet) {
                      final isSelected = selectedWallet?.id == wallet.id;
                      return GestureDetector(
                        onTap: () =>
                            setDialogState(() => selectedWallet = wallet),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 12.w,
                            vertical: 8.h,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primary.withValues(alpha: 0.15)
                                : Theme.of(
                                    context,
                                  ).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12.r),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primary
                                  : Colors.transparent,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Ionicons.wallet_outline,
                                size: 16.sp,
                                color: isSelected
                                    ? AppColors.primary
                                    : Colors.grey,
                              ),
                              SizedBox(width: 6.w),
                              Text(
                                wallet.name,
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: isSelected ? AppColors.primary : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => setDialogState(() => showingSummary = true),
                  child: const Text('Next'),
                ),
              ],
            );
          } else {
            // Step 2: Summary confirmation
            return AlertDialog(
              title: const Text('Confirm Expense'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _summaryRow('Item', productName),
                  SizedBox(height: 8.h),
                  _summaryRow('Amount', formatPeso(amount)),
                  SizedBox(height: 8.h),
                  _summaryRow('Envelope', envelopeName),
                  SizedBox(height: 8.h),
                  _summaryRow('Deduct from', selectedWallet?.name ?? ''),
                  SizedBox(height: 16.h),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Text(
                      'This will deduct ${formatPeso(amount)} from your ${selectedWallet?.name} wallet.',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.orange.shade700,
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => setDialogState(() => showingSummary = false),
                  child: const Text('Back'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Confirm'),
                ),
              ],
            );
          }
        },
      ),
    );

    if (confirmed == true) return selectedWallet;
    return null;
  }

  Widget _summaryRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 13.sp, color: Colors.grey),
        ),
        Text(
          value,
          style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isLoading) return;

    // Check daily limit
    if (_todayMessageCount >= _dailyLimit) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Daily limit reached ($_dailyLimit/$_dailyLimit). Try again tomorrow.',
          ),
        ),
      );
      return;
    }

    _controller.clear();
    final userMsg = _ChatMessage(text: text, isUser: true);
    setState(() {
      _messages.add(userMsg);
      _isLoading = true;
      _todayMessageCount++;
    });
    _scrollToBottom();

    try {
      await _saveMessage(userMsg);
      final callable = FirebaseFunctions.instance.httpsCallable(
        'parseExpenseChat',
      );

      // Build conversation history from the last 10 messages (5 exchanges),
      // excluding the message we just added so we send it as the current turn.
      final historyMessages = _messages.length > 1
          ? _messages
                .sublist(0, _messages.length - 1) // exclude the just-added user msg
                .where((m) => m.text.isNotEmpty)
                .toList()
                .reversed
                .take(10)
                .toList()
                .reversed
                .toList()
          : <_ChatMessage>[];
      final history = historyMessages
          .map((m) => {
                'role': m.isUser ? 'user' : 'assistant',
                'content': m.text,
              })
          .toList();

      final result = await callable.call({'message': text, 'history': history});
      final data = result.data as Map<String, dynamic>;
      final type = data['type'] as String? ?? 'chat';

      if (type == 'log') {
        _pendingExpense = null; // clear any pending accumulation on success
        final amount = (data['amount'] as num).toDouble();
        final productName = data['productName'] as String;
        final envelopeId = data['envelopeId'] as String;
        final reply = data['reply'] as String;
        if (!amount.isFinite ||
            amount < 0.01 ||
            amount > 9999999.99 ||
            productName.trim().isEmpty ||
            envelopeId.isEmpty) {
          throw const FormatException('The AI returned an invalid expense.');
        }

        final service = ref.read(envelopeServiceProvider);
        if (service == null) {
          throw Exception('Expense service is unavailable.');
        }
        final envelopes =
            ref.read(envelopesStreamProvider).value ?? <EnvelopeModel>[];
        EnvelopeModel? matchedEnv;
        for (final envelope in envelopes) {
          if (envelope.id == envelopeId) {
            matchedEnv = envelope;
            break;
          }
        }
        if (matchedEnv == null) {
          final noMatchMessage = _ChatMessage(
            text:
                "I couldn't safely match that expense to an existing envelope. Please try again.",
            isUser: false,
          );
          setState(() => _messages.add(noMatchMessage));
          await _saveMessage(noMatchMessage);
          return;
        }

        // If envelope is unallocated, ask for budget first
        if (matchedEnv.budgetAmount <= 0 && mounted) {
          final unallocated = ref.read(unallocatedBalanceProvider);
          final previewMsg = _ChatMessage(
            text:
                "\"${matchedEnv.name}\" has no budget set yet. How much would you like to allocate from Ready to Assign? You have ${formatPeso(unallocated)} available.",
            isUser: false,
          );
          setState(() => _messages.add(previewMsg));
          await _saveMessage(previewMsg);

          final budget = await _showBudgetDialog(matchedEnv.name, unallocated);
          if (budget != null && budget > 0) {
            if (budget > unallocated) {
              final errMsg = _ChatMessage(
                text: "Insufficient Ready to Assign balance.",
                isUser: false,
              );
              setState(() => _messages.add(errMsg));
              await _saveMessage(errMsg);
            } else {
              await service.fundEnvelopeFromReadyToAssign(
                envelopeId: envelopeId,
                amount: budget,
              );
            }
          }
        }

        {
          // Confirm before logging — includes wallet selection
          if (!mounted) return;
          final selectedWallet = await _confirmExpenseWithWallet(
            productName: productName,
            amount: amount,
            envelopeName: matchedEnv.name,
          );
          if (selectedWallet == null) {
            final cancelMsg = _ChatMessage(
              text: "Cancelled. The expense was not logged.",
              isUser: false,
            );
            setState(() {
              _guidedExpenseWallet = null;
              _isSelectingExpenseWallet = false;
              _messages.add(cancelMsg);
            });
            await _saveMessage(cancelMsg);
            return;
          }

          await service.recordExpense(
            envelopeId: envelopeId,
            amount: amount,
            productName: productName,
            walletId: selectedWallet.id,
            walletName: selectedWallet.name,
            date: DateTime.now(),
          );
          if (mounted) {
            setState(() {
              _guidedExpenseWallet = null;
              _isSelectingExpenseWallet = false;
            });
          }
        }
        final botMsg = _ChatMessage(text: reply, isUser: false);
        setState(() => _messages.add(botMsg));
        await _saveMessage(botMsg);
      } else if (type == 'no_match') {
        _pendingExpense = null; // clear any pending accumulation
        final amount = (data['amount'] as num).toDouble();
        final productName = data['productName'] as String;
        final suggestedName = data['suggestedEnvelopeName'] as String;
        final reply = data['reply'] as String;

        final botMsg = _ChatMessage(text: reply, isUser: false);
        setState(() => _messages.add(botMsg));
        await _saveMessage(botMsg);

        if (!mounted) return;
        final confirmed = await _showCreateEnvelopeDialog(suggestedName);

        if (confirmed == true && mounted) {
          final unallocated = ref.read(unallocatedBalanceProvider);
          final budget = await _showBudgetDialog(suggestedName, unallocated);
          if (budget == null) {
            final cancelMsg = _ChatMessage(
              text: 'Cancelled. The expense was not logged.',
              isUser: false,
            );
            setState(() {
              _guidedExpenseWallet = null;
              _isSelectingExpenseWallet = false;
              _messages.add(cancelMsg);
            });
            await _saveMessage(cancelMsg);
            return;
          }
          final service = ref.read(envelopeServiceProvider);

          if (service != null) {
            final budgetAmount = budget;

            // Validate against Ready to Assign
            if (budgetAmount > 0 && budgetAmount > unallocated) {
              final errMsg = _ChatMessage(
                text:
                    "Insufficient Ready to Assign balance. You have ${formatPeso(unallocated)} available but tried to allocate ${formatPeso(budgetAmount)}.",
                isUser: false,
              );
              setState(() => _messages.add(errMsg));
              await _saveMessage(errMsg);
            } else {
              // Create envelope from Ready to Assign
              await service.addEnvelopeFromReadyToAssign(
                name: suggestedName,
                amount: budgetAmount,
                type: 'spending',
                category: suggestedName,
              );

              // Fetch the new envelope ID directly from Firestore
              final uid = FirebaseAuth.instance.currentUser?.uid;
              String? newEnvelopeId;
              if (uid != null) {
                final snap = await FirebaseFirestore.instance
                    .collection('users')
                    .doc(uid)
                    .collection('envelopes')
                    .where('name', isEqualTo: suggestedName)
                    .limit(1)
                    .get();
                if (snap.docs.isNotEmpty) {
                  newEnvelopeId = snap.docs.first.id;
                }
              }

              if (newEnvelopeId == null) {
                final errMsg = _ChatMessage(
                  text:
                      "Envelope was created but I couldn't log the expense. Please log it manually.",
                  isUser: false,
                );
                setState(() => _messages.add(errMsg));
                await _saveMessage(errMsg);
                return;
              }

              // Ask which wallet to deduct from
              if (!mounted) return;
              final selectedWallet = await _confirmExpenseWithWallet(
                productName: productName,
                amount: amount,
                envelopeName: suggestedName,
              );
              if (selectedWallet == null) {
                final cancelMsg = _ChatMessage(
                  text: "Envelope was created but the expense was not logged.",
                  isUser: false,
                );
                setState(() {
                  _guidedExpenseWallet = null;
                  _isSelectingExpenseWallet = false;
                  _messages.add(cancelMsg);
                });
                await _saveMessage(cancelMsg);
                return;
              }

              await service.recordExpense(
                envelopeId: newEnvelopeId,
                amount: amount,
                productName: productName,
                walletId: selectedWallet.id,
                walletName: selectedWallet.name,
                date: DateTime.now(),
              );
              if (mounted) {
                setState(() {
                  _guidedExpenseWallet = null;
                  _isSelectingExpenseWallet = false;
                });
              }
              final budgetNote = (budgetAmount > 0)
                  ? " with a ${formatPesoInt(budgetAmount)} budget from Ready to Assign"
                  : " (unallocated — you can set a budget anytime)";
              final confirmMsg = _ChatMessage(
                text:
                    "Done! Created \"$suggestedName\" envelope$budgetNote and logged ${formatPeso(amount)} for $productName.",
                isUser: false,
              );
              setState(() => _messages.add(confirmMsg));
              await _saveMessage(confirmMsg);
            }
          }
        } else if (mounted) {
          final cancelMsg = _ChatMessage(
            text:
                "No problem! The expense wasn't logged. You can create an envelope manually and try again.",
            isUser: false,
          );
          setState(() {
            _guidedExpenseWallet = null;
            _isSelectingExpenseWallet = false;
            _messages.add(cancelMsg);
          });
          await _saveMessage(cancelMsg);
        }
      } else if (type == 'create_envelope') {
        final envelopeName = data['envelopeName'] as String;
        final reply = data['reply'] as String? ?? "Sure! Let me set that up.";

        final botMsg = _ChatMessage(text: reply, isUser: false);
        setState(() => _messages.add(botMsg));
        await _saveMessage(botMsg);

        if (!mounted) return;
        final unallocated = ref.read(unallocatedBalanceProvider);
        final budget = await _showBudgetDialog(envelopeName, unallocated);
        if (budget == null) {
          final cancelMsg = _ChatMessage(
            text: 'Cancelled. The envelope was not created.',
            isUser: false,
          );
          setState(() => _messages.add(cancelMsg));
          await _saveMessage(cancelMsg);
          return;
        }
        final service = ref.read(envelopeServiceProvider);
        if (service != null) {
          final budgetAmount = budget;

          if (budgetAmount > 0 && budgetAmount > unallocated) {
            final errMsg = _ChatMessage(
              text:
                  "Insufficient Ready to Assign balance. You have ${formatPeso(unallocated)} available.",
              isUser: false,
            );
            setState(() => _messages.add(errMsg));
            await _saveMessage(errMsg);
          } else {
            await service.addEnvelopeFromReadyToAssign(
              name: envelopeName,
              amount: budgetAmount,
              type: 'spending',
              category: envelopeName,
            );
            final budgetNote = (budgetAmount > 0)
                ? " with a ${formatPesoInt(budgetAmount)} budget from Ready to Assign"
                : " (unallocated — you can set a budget anytime)";
            final confirmMsg = _ChatMessage(
              text: "Done! Created the \"$envelopeName\" envelope$budgetNote.",
              isUser: false,
            );
            setState(() => _messages.add(confirmMsg));
            await _saveMessage(confirmMsg);
          }
        }
      } else if (type == 'log_income') {
        // ── Income logging ─────────────────────────────────────────────────
        final amount = (data['amount'] as num).toDouble();
        final description = data['description'] as String? ?? 'Income';
        final walletId = data['walletId'] as String?;
        final reply = data['reply'] as String? ?? 'Income recorded!';

        final wallets =
            ref.read(walletsStreamProvider).value ?? <WalletModel>[];

        if (wallets.isEmpty || !mounted) {
          final errMsg = _ChatMessage(
            text: 'No wallet found to record the income.',
            isUser: false,
          );
          setState(() => _messages.add(errMsg));
          await _saveMessage(errMsg);
          return;
        }

        // Pre-select the wallet the AI suggested, fall back to first wallet.
        WalletModel? aiSuggestedWallet;
        if (walletId != null && walletId.isNotEmpty) {
          for (final w in wallets) {
            if (w.id == walletId) {
              aiSuggestedWallet = w;
              break;
            }
          }
        }
        aiSuggestedWallet ??= wallets.first;

        // Show confirmation dialog with an editable wallet dropdown.
        final selectedWallet = await showDialog<WalletModel>(
          context: context,
          builder: (ctx) {
            WalletModel picked = aiSuggestedWallet!;
            final isDark =
                Theme.of(ctx).brightness == Brightness.dark;
            final borderColor = isDark
                ? Colors.grey.shade600
                : Colors.grey.shade300;
            return StatefulBuilder(
              builder: (ctx, setDialogState) => AlertDialog(
                title: const Text('Record Income'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _summaryRow('Amount', formatPeso(amount)),
                    SizedBox(height: 8.h),
                    _summaryRow('Description', description),
                    SizedBox(height: 16.h),
                    Text(
                      'Add to wallet',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.grey,
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12.w,
                        vertical: 4.h,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: borderColor),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<WalletModel>(
                          value: picked,
                          isExpanded: true,
                          items: wallets.map((wallet) {
                            return DropdownMenuItem<WalletModel>(
                              value: wallet,
                              child: Row(
                                children: [
                                  Icon(
                                    Ionicons.wallet_outline,
                                    size: 16.sp,
                                    color: AppColors.primary,
                                  ),
                                  SizedBox(width: 8.w),
                                  Expanded(
                                    child: WidgetText(
                                      text: wallet.name,
                                      fontSize: 13.sp,
                                    ),
                                  ),
                                  WidgetText(
                                    text: formatPeso(wallet.balance),
                                    fontSize: 11.sp,
                                    textColor: Colors.grey,
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (wallet) {
                            if (wallet != null) {
                              setDialogState(() => picked = wallet);
                            }
                          },
                        ),
                      ),
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(ctx, picked),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Confirm'),
                  ),
                ],
              ),
            );
          },
        );

        if (selectedWallet == null || !mounted) {
          final cancelMsg = _ChatMessage(
            text: 'Cancelled. Income was not recorded.',
            isUser: false,
          );
          setState(() => _messages.add(cancelMsg));
          await _saveMessage(cancelMsg);
          return;
        }

        final walletService = ref.read(walletServiceProvider);
        if (walletService == null) throw Exception('Wallet service unavailable.');
        await walletService.addTransaction(
          walletId: selectedWallet.id,
          type: WalletTransactionType.income,
          amount: amount,
          description: description,
          date: DateTime.now(),
          currentBalance: selectedWallet.balance,
        );
        await ActivityLogService.log(
          type: ActivityType.incomeDeposited,
          description:
              'Recorded income "${formatPeso(amount)}" to ${selectedWallet.name}',
          metadata: {
            'amount': amount,
            'walletId': selectedWallet.id,
            'walletName': selectedWallet.name,
          },
        );

        final botMsg = _ChatMessage(text: reply, isUser: false);
        setState(() => _messages.add(botMsg));
        await _saveMessage(botMsg);
      } else if (type == 'wallet_transfer') {
        // ── Wallet-to-wallet transfer ───────────────────────────────────────
        final amount = (data['amount'] as num).toDouble();
        final fromWalletId = data['fromWalletId'] as String? ?? '';
        final toWalletId = data['toWalletId'] as String? ?? '';
        final reply = data['reply'] as String? ?? 'Transfer done!';

        final wallets =
            ref.read(walletsStreamProvider).value ?? <WalletModel>[];
        WalletModel? fromWallet;
        WalletModel? toWallet;
        for (final w in wallets) {
          if (w.id == fromWalletId) fromWallet = w;
          if (w.id == toWalletId) toWallet = w;
        }

        if (fromWallet == null || toWallet == null || !mounted) {
          final errMsg = _ChatMessage(
            text: fromWallet == null
                ? "I couldn't find the source wallet. Please try again."
                : "I couldn't find the destination wallet. Please try again.",
            isUser: false,
          );
          setState(() => _messages.add(errMsg));
          await _saveMessage(errMsg);
          return;
        }

        // Guard: source wallet must have enough balance (fee is 0 for AI transfers)
        if (amount > fromWallet.balance) {
          final errMsg = _ChatMessage(
            text: "Not enough balance in ${fromWallet.name}. "
                "It only has ${formatPeso(fromWallet.balance)}, "
                "but you tried to transfer ${formatPeso(amount)}.",
            isUser: false,
          );
          setState(() => _messages.add(errMsg));
          await _saveMessage(errMsg);
          return;
        }

        // Confirm before transferring
        final confirmedTransfer = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Confirm Transfer'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _summaryRow('Amount', formatPeso(amount)),
                SizedBox(height: 8.h),
                _summaryRow('From', fromWallet!.name),
                SizedBox(height: 8.h),
                _summaryRow('To', toWallet!.name),
                SizedBox(height: 16.h),
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Text(
                    '${formatPeso(amount)} will be moved from ${fromWallet.name} to ${toWallet.name}.',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.orange.shade700,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Transfer'),
              ),
            ],
          ),
        );

        if (confirmedTransfer != true || !mounted) {
          final cancelMsg = _ChatMessage(
            text: 'Transfer cancelled.',
            isUser: false,
          );
          setState(() => _messages.add(cancelMsg));
          await _saveMessage(cancelMsg);
          return;
        }

        final walletService = ref.read(walletServiceProvider);
        if (walletService == null) throw Exception('Wallet service unavailable.');
        await walletService.transferBetweenWallets(
          fromWalletId: fromWallet.id,
          toWalletId: toWallet.id,
          amount: amount,
          fee: 0,
          description: 'Transfer via AI assistant',
          date: DateTime.now(),
          fromCurrentBalance: fromWallet.balance,
        );

        final botMsg = _ChatMessage(text: reply, isUser: false);
        setState(() => _messages.add(botMsg));
        await _saveMessage(botMsg);
      } else if (type == 'envelope_transfer') {
        // ── Envelope-to-envelope transfer ──────────────────────────────────
        final amount = (data['amount'] as num).toDouble();
        final fromEnvelopeId = data['fromEnvelopeId'] as String? ?? '';
        final toEnvelopeId = data['toEnvelopeId'] as String? ?? '';
        final reply = data['reply'] as String? ?? 'Budget moved!';

        final envelopes =
            ref.read(envelopesStreamProvider).value ?? <EnvelopeModel>[];
        EnvelopeModel? fromEnvelope;
        EnvelopeModel? toEnvelope;
        for (final e in envelopes) {
          if (e.id == fromEnvelopeId) fromEnvelope = e;
          if (e.id == toEnvelopeId) toEnvelope = e;
        }

        if (fromEnvelope == null || toEnvelope == null || !mounted) {
          final errMsg = _ChatMessage(
            text: fromEnvelope == null
                ? "I couldn't find the source envelope. Please try again."
                : "I couldn't find the destination envelope. Please try again.",
            isUser: false,
          );
          setState(() => _messages.add(errMsg));
          await _saveMessage(errMsg);
          return;
        }

        // Guard: source envelope must have enough remaining balance
        if (amount > fromEnvelope.remainingAmount) {
          final errMsg = _ChatMessage(
            text: "Not enough balance in ${fromEnvelope.name}. "
                "It only has ${formatPeso(fromEnvelope.remainingAmount)} remaining, "
                "but you tried to move ${formatPeso(amount)}.",
            isUser: false,
          );
          setState(() => _messages.add(errMsg));
          await _saveMessage(errMsg);
          return;
        }

        // Confirm before transferring
        final confirmedEnvTransfer = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Move Envelope Budget'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _summaryRow('Amount', formatPeso(amount)),
                SizedBox(height: 8.h),
                _summaryRow('From envelope', fromEnvelope!.name),
                SizedBox(height: 8.h),
                _summaryRow('To envelope', toEnvelope!.name),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Move'),
              ),
            ],
          ),
        );

        if (confirmedEnvTransfer != true || !mounted) {
          final cancelMsg = _ChatMessage(
            text: 'Budget move cancelled.',
            isUser: false,
          );
          setState(() => _messages.add(cancelMsg));
          await _saveMessage(cancelMsg);
          return;
        }

        final envelopeService = ref.read(envelopeServiceProvider);
        if (envelopeService == null) throw Exception('Envelope service unavailable.');
        await envelopeService.transferBetweenEnvelopes(
          from: fromEnvelope,
          to: toEnvelope,
          amount: amount,
        );

        final botMsg = _ChatMessage(text: reply, isUser: false);
        setState(() => _messages.add(botMsg));
        await _saveMessage(botMsg);
      } else {
        // type == 'chat'
        final reply = data['reply'] as String? ?? "I'm here to help!";
        final botMsg = _ChatMessage(text: reply, isUser: false);
        setState(() => _messages.add(botMsg));
        await _saveMessage(botMsg);

        // Detect if the AI is asking a follow-up question to collect
        // expense details (amount or item name). If so, start accumulating.
        final replyLower = reply.toLowerCase();
        final isAskingForAmount = replyLower.contains('how much') ||
            replyLower.contains('what amount') ||
            replyLower.contains('how much did you spend') ||
            replyLower.contains('what was the amount');
        final isAskingForItem = replyLower.contains('what did you buy') ||
            replyLower.contains('what did you spend') ||
            replyLower.contains('what was it for') ||
            replyLower.contains('what item') ||
            replyLower.contains('spend it on') ||
            replyLower.contains('spent on') && replyLower.contains('?');

        if (isAskingForAmount || isAskingForItem) {
          // Seed the pending expense with whatever the user already told us.
          // Scan the last few user messages for clues.
          final pending = _PendingExpense();
          final recentUserMsgs = _messages
              .where((m) => m.isUser)
              .toList()
              .reversed
              .take(5)
              .toList();
          for (final m in recentUserMsgs) {
            if (pending.isComplete) break;
            pending.absorb(m.text);
          }
          // Don't activate if somehow it's already complete (shouldn't happen).
          if (!pending.isComplete) {
            setState(() => _pendingExpense = pending);
          }
        }
      }
    } on FirebaseFunctionsException catch (e) {
      final errMsg = e.code == 'permission-denied'
          ? "This feature is for Premium users only."
          : "Something went wrong. Please try again.";
      debugPrint(
        'FirebaseFunctionsException: ${e.code} — ${e.message} — ${e.details}',
      );
      final botMsg = _ChatMessage(text: errMsg, isUser: false);
      setState(() => _messages.add(botMsg));
      await _saveMessage(botMsg);
    } catch (e) {
      debugPrint('Chatbot error: $e');
      final botMsg = _ChatMessage(text: e.toString(), isUser: false);
      setState(() => _messages.add(botMsg));
      await _saveMessage(botMsg);
    } finally {
      if (mounted) setState(() => _isLoading = false);
      _scrollToBottom();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final walletsAsync = ref.watch(walletsStreamProvider);

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: const WidgetText(
          text: "AI Expense Logger",
          fontWeight: FontWeight.bold,
        ),
        actions: [
          IconButton(
            icon: Icon(
              Icons.help_outline_rounded,
              size: 22.sp,
              color: AppColors.primary,
            ),
            tooltip: 'Chat guide',
            onPressed: () => showChatGuideSheet(context),
          ),
          Container(
            margin: EdgeInsets.only(right: 12.w),
            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
            decoration: BoxDecoration(
              color: _remainingCredits > 0
                  ? AppColors.primary.withValues(alpha: 0.1)
                  : AppColors.red.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20.r),
            ),
            child: Row(
              children: [
                Icon(
                  Ionicons.flash,
                  size: 12.sp,
                  color: _remainingCredits > 0
                      ? AppColors.primary
                      : AppColors.red,
                ),
                SizedBox(width: 4.w),
                WidgetText(
                  text: "$_remainingCredits credits",
                  fontSize: 11.sp,
                  textColor: _remainingCredits > 0
                      ? AppColors.primary
                      : AppColors.red,
                  fontWeight: FontWeight.w600,
                ),
              ],
            ),
          ),
        ],
      ),
      body: _isLoadingHistory
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: EdgeInsets.all(16.w),
                    itemCount: _messages.length + (_isLoading ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _messages.length) {
                        return _buildTypingIndicator();
                      }
                      return _buildBubble(_messages[index], isDark);
                    },
                  ),
                ),
                _buildGuidedControls(walletsAsync),
              ],
            ),
    );
  }

  Widget _buildBubble(_ChatMessage msg, bool isDark) {
    final isUser = msg.isUser;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(bottom: 10.h),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
        constraints: BoxConstraints(maxWidth: 0.75.sw),
        decoration: BoxDecoration(
          color: isUser
              ? AppColors.primary
              : (isDark ? const Color(0xFF2C2C2C) : Colors.grey.shade100),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(16.r),
            topRight: Radius.circular(16.r),
            bottomLeft: Radius.circular(isUser ? 16.r : 4.r),
            bottomRight: Radius.circular(isUser ? 4.r : 16.r),
          ),
        ),
        child: WidgetText(
          text: msg.text,
          fontSize: 13.sp,
          textColor: isUser ? Colors.white : null,
        ),
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(bottom: 10.h),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4.w,
          children: List.generate(
            3,
            (i) => _Dot(delay: Duration(milliseconds: i * 200)),
          ),
        ),
      ),
    );
  }

  Widget _buildGuidedControls(AsyncValue<List<WalletModel>> walletsAsync) {
    return SafeArea(
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          border: Border(
            top: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        ),
        child: _guidedExpenseWallet != null
            ? _buildExpenseComposer(_guidedExpenseWallet!)
            : _isSelectingExpenseWallet
            ? _buildWalletChoices(walletsAsync)
            : _buildPromptActions(),
      ),
    );
  }

  Widget _buildPromptActions() {
    final canAsk = !_isLoading && _remainingCredits > 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WidgetText(
          text: 'Quick actions',
          fontSize: 12.sp,
          fontWeight: FontWeight.w600,
        ),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 8.w,
          runSpacing: 8.h,
          children: [
            ChatActionBubble(
              icon: Ionicons.sparkles_outline,
              label: 'What are the features of SpendSmart?',
              onTap: canAsk ? _askAboutFeatures : null,
            ),
            ChatActionBubble(
              icon: Ionicons.receipt_outline,
              label: 'Log an expense',
              onTap: canAsk ? _startExpenseLogging : null,
            ),
          ],
        ),
        SizedBox(height: 8.h),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: TextField(
                controller: _chatController,
                focusNode: _chatFocusNode,
                onSubmitted: (_) {
                  if (canAsk) _sendFreeChat();
                },
                maxLines: 2,
                minLines: 1,
                textInputAction: TextInputAction.send,
                enabled: canAsk,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                maxLength: 150,
                decoration: InputDecoration(
                  hintText: _remainingCredits > 0
                      ? 'Ask me anything…'
                      : 'Daily limit reached',
                  counterText: '',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 16.w,
                    vertical: 12.h,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24.r),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor:
                      Theme.of(context).colorScheme.surfaceContainerHighest,
                ),
              ),
            ),
            SizedBox(width: 8.w),
            IconButton(
              tooltip: 'Send message',
              onPressed: canAsk ? _sendFreeChat : null,
              style: IconButton.styleFrom(
                backgroundColor: canAsk ? AppColors.primary : AppColors.grey,
                foregroundColor: AppColors.white,
              ),
              icon: Icon(Ionicons.send, size: 18.sp),
            ),
          ],
        ),
        if (_remainingCredits == 0) ...[
          SizedBox(height: 8.h),
          WidgetText(
            text: 'Daily limit reached. Try again tomorrow.',
            fontSize: 11.sp,
            textColor: AppColors.red,
          ),
        ],
      ],
    );
  }

  Widget _buildWalletChoices(AsyncValue<List<WalletModel>> walletsAsync) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WidgetText(
          text: 'Which wallet should be used?',
          fontSize: 13.sp,
          fontWeight: FontWeight.w600,
        ),
        SizedBox(height: 8.h),
        walletsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => WidgetText(
            text: 'Unable to load wallets. Please try again.',
            fontSize: 12.sp,
            textColor: AppColors.red,
          ),
          data: (wallets) {
            final eligibleWallets = _eligibleWallets(wallets);
            if (eligibleWallets.isEmpty) {
              return WidgetText(
                text: 'No debit wallets included in your budget are available.',
                fontSize: 12.sp,
                textColor: Theme.of(context).colorScheme.onSurfaceVariant,
              );
            }
            return Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: eligibleWallets
                  .map(
                    (wallet) => ChatActionBubble(
                      icon: Ionicons.wallet_outline,
                      label: '${wallet.name} • ${formatPeso(wallet.balance)}',
                      onTap: () => _selectExpenseWallet(wallet),
                    ),
                  )
                  .toList(),
            );
          },
        ),
        SizedBox(height: 8.h),
        ChatActionBubble(
          icon: Ionicons.close_outline,
          label: 'Cancel',
          onTap: _cancelExpenseLogging,
        ),
      ],
    );
  }

  Widget _buildExpenseComposer(WalletModel wallet) {
    final canSend = !_isLoading && _remainingCredits > 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WidgetText(
          text: 'Describe your expense',
          fontSize: 12.sp,
          fontWeight: FontWeight.w600,
        ),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 8.w,
          runSpacing: 8.h,
          children: [
            ChatActionBubble(
              icon: Ionicons.wallet_outline,
              label: '${wallet.name} • ${formatPeso(wallet.balance)}',
              isSelected: true,
              onTap: _startExpenseLogging,
            ),
            ChatActionBubble(
              icon: Ionicons.close_outline,
              label: 'Cancel',
              onTap: _cancelExpenseLogging,
            ),
          ],
        ),
        SizedBox(height: 8.h),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _expenseFocusNode,
                onSubmitted: (_) {
                  if (canSend) _sendMessage();
                },
                maxLines: 2,
                minLines: 1,
                textInputAction: TextInputAction.done,
                enabled: canSend,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                maxLength: 150,
                decoration: InputDecoration(
                  hintText: _remainingCredits > 0
                      ? 'e.g. ₱150 on groceries'
                      : 'Daily limit reached',
                  counterText: '',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 16.w,
                    vertical: 12.h,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24.r),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Theme.of(
                    context,
                  ).colorScheme.surfaceContainerHighest,
                ),
              ),
            ),
            SizedBox(width: 8.w),
            IconButton(
              tooltip: 'Send expense',
              onPressed: canSend ? _sendMessage : null,
              style: IconButton.styleFrom(
                backgroundColor: canSend ? AppColors.primary : AppColors.grey,
                foregroundColor: AppColors.white,
              ),
              icon: Icon(Ionicons.send, size: 18.sp),
            ),
          ],
        ),
        SizedBox(height: 8.h),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Ionicons.information_circle_outline,
              size: 12.sp,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            SizedBox(width: 8.w),
            WidgetText(
              text: 'AI may make mistakes',
              fontSize: 10.sp,
              textColor: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ],
    );
  }
}

class _Dot extends StatefulWidget {
  final Duration delay;
  const _Dot({required this.delay});

  @override
  State<_Dot> createState() => _DotState();
}

class _DotState extends State<_Dot> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    Future.delayed(widget.delay, () {
      if (mounted) _ctrl.repeat(reverse: true);
    });
    _anim = Tween(begin: 0.4, end: 1.0).animate(_ctrl);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _anim,
      child: Container(
        width: 7.w,
        height: 7.w,
        decoration: const BoxDecoration(
          color: Colors.grey,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
