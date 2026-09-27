import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/wallet_transaction_model.dart';
import 'package:spendsmart/providers/wallet_provider.dart';

/// A model that combines a transaction with its wallet info.
class TransactionWithWallet {
  final WalletTransactionModel transaction;
  final String walletName;

  TransactionWithWallet({required this.transaction, required this.walletName});
}

/// Provider that fetches all transactions across all wallets, sorted by date.
final allWalletTransactionsProvider =
    FutureProvider.autoDispose<List<TransactionWithWallet>>((ref) async {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return [];

      // Wait for wallets to be available
      final walletsAsync = ref.watch(walletsStreamProvider);
      final wallets = walletsAsync.value;
      if (wallets == null || wallets.isEmpty) return [];

      final allTransactions = <TransactionWithWallet>[];

      for (final wallet in wallets) {
        final snapshot = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('wallets')
            .doc(wallet.id)
            .collection('transactions')
            .orderBy('date', descending: true)
            .limit(30)
            .get();

        for (final doc in snapshot.docs) {
          allTransactions.add(
            TransactionWithWallet(
              transaction: WalletTransactionModel.fromMap(doc.data(), doc.id),
              walletName: wallet.name,
            ),
          );
        }
      }

      allTransactions.sort(
        (a, b) => b.transaction.date.compareTo(a.transaction.date),
      );
      return allTransactions.take(100).toList();
    });

enum TransactionFilter {
  all,
  income,
  expense,
  walletExpense,
  envelopeExpense,
  billPayment,
}

extension TransactionFilterLabel on TransactionFilter {
  String get label {
    switch (this) {
      case TransactionFilter.all:
        return 'All';
      case TransactionFilter.income:
        return 'Income';
      case TransactionFilter.expense:
        return 'Expenses';
      case TransactionFilter.walletExpense:
        return 'Wallet expenses';
      case TransactionFilter.envelopeExpense:
        return 'Envelope expenses';
      case TransactionFilter.billPayment:
        return 'Bills';
    }
  }
}

/// Widget that displays transaction history grouped by day with filter chips.
class TransactionHistoryWidget extends ConsumerStatefulWidget {
  /// If provided, only transactions on or after this date are shown.
  final DateTime? startDate;

  const TransactionHistoryWidget({super.key, this.startDate});

  @override
  ConsumerState<TransactionHistoryWidget> createState() =>
      _TransactionHistoryWidgetState();
}

class _TransactionHistoryWidgetState
    extends ConsumerState<TransactionHistoryWidget> {
  TransactionFilter _filter = TransactionFilter.all;

  List<TransactionWithWallet> _applyFilter(
    List<TransactionWithWallet> transactions,
  ) {
    var filtered = transactions;

    // Filter by date if startDate is provided
    if (widget.startDate != null) {
      filtered = filtered
          .where((t) => !t.transaction.date.isBefore(widget.startDate!))
          .toList();
    }

    // Filter by type
    switch (_filter) {
      case TransactionFilter.all:
        break;
      case TransactionFilter.income:
        filtered = filtered
            .where((t) => t.transaction.type == WalletTransactionType.income)
            .toList();
        break;
      case TransactionFilter.expense:
        filtered = filtered
            .where((t) => t.transaction.type == WalletTransactionType.expense)
            .toList();
        break;
      case TransactionFilter.walletExpense:
        filtered = filtered
            .where(
              (t) =>
                  t.transaction.type == WalletTransactionType.expense &&
                  t.transaction.operationType != 'envelopeExpense' &&
                  t.transaction.operationType != 'billPayment',
            )
            .toList();
        break;
      case TransactionFilter.envelopeExpense:
        filtered = filtered
            .where((t) => t.transaction.operationType == 'envelopeExpense')
            .toList();
        break;
      case TransactionFilter.billPayment:
        filtered = filtered
            .where((t) => t.transaction.operationType == 'billPayment')
            .toList();
        break;
    }

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final transactionsAsync = ref.watch(allWalletTransactionsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? Colors.grey.shade600 : AppColors.grey;

    return transactionsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => WidgetText(
        text: 'Unable to load transactions',
        fontSize: 12.sp,
        textColor: Colors.grey,
      ),
      data: (allTransactions) {
        if (allTransactions.isEmpty) {
          return Padding(
            padding: EdgeInsets.symmetric(vertical: 24.h),
            child: Center(
              child: WidgetText(
                text:
                    'No transactions yet. Record income or expenses to see them here.',
                fontSize: 12.sp,
                textColor: Colors.grey,
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        final transactions = _applyFilter(allTransactions);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Filter chips
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: TransactionFilter.values.map((filter) {
                final isSelected = _filter == filter;
                return GestureDetector(
                  onTap: () => setState(() => _filter = filter),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 14.w,
                      vertical: 8.h,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primary
                          : Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(20.r),
                      border: Border.all(
                        color: isSelected ? AppColors.primary : borderColor,
                      ),
                    ),
                    child: WidgetText(
                      text: filter.label,
                      fontSize: 12.sp,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.normal,
                      textColor: isSelected ? Colors.white : null,
                    ),
                  ),
                );
              }).toList(),
            ),
            SizedBox(height: 8.h),

            // Filtered content
            if (transactions.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 24.h),
                child: Center(
                  child: WidgetText(
                    text: 'No ${_filter.label.toLowerCase()} transactions',
                    fontSize: 12.sp,
                    textColor: Colors.grey,
                  ),
                ),
              )
            else
              ..._buildGroupedTransactions(transactions),
          ],
        );
      },
    );
  }

  List<Widget> _buildGroupedTransactions(
    List<TransactionWithWallet> transactions,
  ) {
    final grouped = <String, List<TransactionWithWallet>>{};
    for (final t in transactions) {
      final key = DateFormat('yyyy-MM-dd').format(t.transaction.date);
      grouped.putIfAbsent(key, () => []).add(t);
    }

    final sortedDays = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    return sortedDays.map((day) {
      final dayTransactions = grouped[day]!;
      final date = DateTime.parse(day);
      return _buildDayGroup(date, dayTransactions);
    }).toList();
  }

  Widget _buildDayGroup(
    DateTime date,
    List<TransactionWithWallet> transactions,
  ) {
    final dayLabel = _formatDayLabel(date);
    final dateLabel = DateFormat('MMM d, yyyy').format(date);

    final totalExpense = transactions
        .where((t) => t.transaction.type == WalletTransactionType.expense)
        .fold(0.0, (s, t) => s + t.transaction.amount);
    final totalIncome = transactions
        .where((t) => t.transaction.type == WalletTransactionType.income)
        .fold(0.0, (s, t) => s + t.transaction.amount);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Day header
        Padding(
          padding: EdgeInsets.only(top: 16.h, bottom: 8.h),
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WidgetText(
                    text: dayLabel,
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                  ),
                  WidgetText(
                    text: dateLabel,
                    fontSize: 11.sp,
                    textColor: Colors.grey,
                  ),
                ],
              ),
              const Spacer(),
              if (totalExpense > 0)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: WidgetText(
                    text: '-${formatPeso(totalExpense)}',
                    fontSize: 11.sp,
                    textColor: Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              SizedBox(width: 6.w),
              if (totalIncome > 0)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: WidgetText(
                    text: '+${formatPeso(totalIncome)}',
                    fontSize: 11.sp,
                    textColor: Colors.green,
                    fontWeight: FontWeight.bold,
                  ),
                ),
            ],
          ),
        ),

        // Transaction items with timeline
        ...transactions.map((t) => _buildTransactionItem(t)),
      ],
    );
  }

  Widget _buildTransactionItem(TransactionWithWallet item) {
    final tx = item.transaction;
    final isExpense = tx.type == WalletTransactionType.expense;
    final timeStr = DateFormat('h:mm a').format(tx.date);
    final icon = _getTransactionIcon(tx.description, isExpense);
    final iconColor = isExpense ? Colors.red : Colors.green;

    return Padding(
      padding: EdgeInsets.only(left: 8.w, bottom: 4.h),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Timeline
            Column(
              children: [
                Container(
                  width: 10.w,
                  height: 10.w,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.6),
                    shape: BoxShape.circle,
                  ),
                ),
                Expanded(
                  child: Container(
                    width: 1.5,
                    color: Colors.grey.withValues(alpha: 0.2),
                  ),
                ),
              ],
            ),
            SizedBox(width: 12.w),

            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WidgetText(
                    text: timeStr,
                    fontSize: 11.sp,
                    textColor: Colors.grey,
                  ),
                  SizedBox(height: 4.h),
                  GestureDetector(
                    onTap: () => _confirmAndDelete(item),
                    child: Container(
                      padding: EdgeInsets.all(12.w),
                      margin: EdgeInsets.only(bottom: 8.h),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(
                          color: Colors.grey.withValues(alpha: 0.1),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36.w,
                            height: 36.w,
                            decoration: BoxDecoration(
                              color: iconColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10.r),
                            ),
                            child: Icon(icon, size: 18.sp, color: iconColor),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: WidgetText(
                              text: tx.description,
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              WidgetText(
                                text:
                                    '${isExpense ? '-' : '+'}${formatPeso(tx.amount)}',
                                fontSize: 14.sp,
                                fontWeight: FontWeight.bold,
                                textColor: isExpense
                                    ? Colors.red
                                    : Colors.green,
                              ),
                              SizedBox(height: 2.h),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Ionicons.wallet_outline,
                                    size: 10.sp,
                                    color: Colors.grey,
                                  ),
                                  SizedBox(width: 3.w),
                                  WidgetText(
                                    text: item.walletName,
                                    fontSize: 10.sp,
                                    textColor: Colors.grey,
                                  ),
                                ],
                              ),
                            ],
                          ),
                          SizedBox(width: 8.w),
                          Icon(
                            Ionicons.trash_outline,
                            size: 16.sp,
                            color: Colors.grey.shade400,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmAndDelete(TransactionWithWallet item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Transaction'),
        content: Text(
          'Delete "${item.transaction.description}" for ${formatPeso(item.transaction.amount)}? '
          'The balance will be reverted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      // Look up wallet ID by name
      final walletsSnap = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('wallets')
          .where('name', isEqualTo: item.walletName)
          .limit(1)
          .get();

      if (walletsSnap.docs.isEmpty) return;
      final walletId = walletsSnap.docs.first.id;

      // Delete the transaction and revert balance
      final walletRef = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('wallets')
          .doc(walletId);
      final txRef = walletRef
          .collection('transactions')
          .doc(item.transaction.id);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final walletSnap = await transaction.get(walletRef);
        if (!walletSnap.exists) return;

        final latestBalance = (walletSnap.data()?['balance'] ?? 0.0).toDouble();
        final newBalance =
            item.transaction.type == WalletTransactionType.expense
            ? latestBalance + item.transaction.amount
            : latestBalance - item.transaction.amount;

        transaction.update(walletRef, {'balance': newBalance});
        transaction.delete(txRef);
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Transaction deleted. Balance reverted.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to delete: $e')));
      }
    }
  }

  String _formatDayLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final dateOnly = DateTime(date.year, date.month, date.day);

    if (dateOnly == today) return 'Today';
    if (dateOnly == yesterday) return 'Yesterday';
    return DateFormat('EEEE').format(date);
  }

  IconData _getTransactionIcon(String description, bool isExpense) {
    if (!isExpense) return Ionicons.add_circle_outline;

    final lower = description.toLowerCase();
    if (lower.contains('food') ||
        lower.contains('lunch') ||
        lower.contains('dinner') ||
        lower.contains('groceries')) {
      return Ionicons.restaurant_outline;
    }
    if (lower.contains('transport') ||
        lower.contains('grab') ||
        lower.contains('gas')) {
      return Ionicons.bus_outline;
    }
    if (lower.contains('shopping') || lower.contains('shop')) {
      return Ionicons.bag_outline;
    }
    if (lower.contains('bill') ||
        lower.contains('electric') ||
        lower.contains('water')) {
      return Ionicons.receipt_outline;
    }
    if (lower.contains('health') || lower.contains('medicine')) {
      return Ionicons.heart_outline;
    }
    if (lower.contains('savings')) {
      return Ionicons.trending_up_outline;
    }
    return Ionicons.remove_circle_outline;
  }
}
