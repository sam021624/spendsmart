import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/wallet_model.dart';
import 'package:spendsmart/models/wallet_transaction_model.dart';
import 'package:spendsmart/providers/wallet_provider.dart';

/// Displays wallet name, current balance, and a chronological list of
/// wallet transactions ordered by date descending.
/// Reactively updates when new transactions arrive via the stream.
class WalletDetailScreen extends ConsumerWidget {
  const WalletDetailScreen({super.key, required this.wallet});

  final WalletModel wallet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactionsAsync = ref.watch(walletTransactionsProvider(wallet.id));

    return Scaffold(
      appBar: AppBar(
        title: WidgetText(
          text: wallet.name,
          fontSize: 18.sp,
          fontWeight: FontWeight.bold,
        ),
      ),
      body: Column(
        children: [
          // ─── Wallet Balance Header ───────────────────────────────────
          _buildBalanceHeader(context),

          // ─── Transaction List ────────────────────────────────────────
          Expanded(
            child: transactionsAsync.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: WidgetText(
                  text: 'Error loading transactions',
                  fontSize: 14.sp,
                  textColor: Colors.red,
                ),
              ),
              data: (transactions) {
                if (transactions.isEmpty) {
                  return _buildEmptyState();
                }

                // Sort by date descending
                final sorted = List<WalletTransactionModel>.from(transactions)
                  ..sort((a, b) => b.date.compareTo(a.date));

                return ListView.separated(
                  padding: EdgeInsets.symmetric(
                    horizontal: 16.w,
                    vertical: 12.h,
                  ),
                  itemCount: sorted.length,
                  separatorBuilder: (_, __) => Divider(height: 1.h),
                  itemBuilder: (context, index) {
                    final tx = sorted[index];
                    return _buildTransactionRow(context, ref, tx);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ─── Balance Header ──────────────────────────────────────────────────────

  Widget _buildBalanceHeader(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 20.h),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(16.r),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          WidgetText(
            text: 'Current Balance',
            fontSize: 13.sp,
            textColor: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          SizedBox(height: 4.h),
          WidgetText(
            text: formatPeso(wallet.balance),
            fontSize: 28.sp,
            fontWeight: FontWeight.bold,
          ),
          // Interest Rate (reference only)
          if (wallet.interestRate != null) ...[
            SizedBox(height: 8.h),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Ionicons.trending_up_outline,
                    size: 14.sp,
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                  SizedBox(width: 4.w),
                  WidgetText(
                    text:
                        '${wallet.interestRate!.toStringAsFixed(2)}% p.a.',
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w500,
                    textColor:
                        Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ─── Empty State ─────────────────────────────────────────────────────────

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Ionicons.receipt_outline,
            size: 56.sp,
            color: Colors.grey.shade400,
          ),
          SizedBox(height: 12.h),
          WidgetText(
            text: 'No transactions yet',
            fontSize: 15.sp,
            fontWeight: FontWeight.w500,
            textColor: Colors.grey,
          ),
          SizedBox(height: 4.h),
          WidgetText(
            text: 'Transactions will appear here once recorded.',
            fontSize: 12.sp,
            textColor: Colors.grey.shade500,
          ),
        ],
      ),
    );
  }

  // ─── Transaction Row ─────────────────────────────────────────────────────

  Widget _buildTransactionRow(
    BuildContext context,
    WidgetRef ref,
    WalletTransactionModel transaction,
  ) {
    final isIncome = transaction.type == WalletTransactionType.income;
    final icon = isIncome
        ? Ionicons.arrow_down_outline
        : Ionicons.arrow_up_outline;
    final iconColor = isIncome ? Colors.green : Colors.red;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 12.h),
      child: Row(
        children: [
          // Type icon
          Container(
            width: 36.w,
            height: 36.h,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Icon(icon, size: 18.sp, color: iconColor),
          ),
          SizedBox(width: 12.w),

          // Description and date
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WidgetText(
                  text: transaction.description.isNotEmpty
                      ? transaction.description
                      : (isIncome ? 'Income' : 'Expense'),
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: 2.h),
                WidgetText(
                  text: DateFormat('MMM d, yyyy').format(transaction.date),
                  fontSize: 11.sp,
                  textColor: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),

          // Formatted amount
          WidgetText(
            text: _formatTransactionAmount(transaction),
            fontSize: 14.sp,
            fontWeight: FontWeight.w600,
            textColor: _amountColor(transaction),
          ),
          SizedBox(width: 8.w),

          // Delete icon
          GestureDetector(
            onTap: () => _confirmAndDeleteTransaction(context, ref, transaction),
            child: Icon(
              Ionicons.trash_outline,
              size: 18.sp,
              color: Colors.grey.shade400,
            ),
          ),
        ],
      ),
    );
  }

  void _confirmAndDeleteTransaction(
    BuildContext context,
    WidgetRef ref,
    WalletTransactionModel transaction,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Transaction'),
        content: Text(
          'Delete "${transaction.description}" for ${formatPeso(transaction.amount)}? '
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

    if (confirmed != true || !context.mounted) return;

    try {
      final walletService = ref.read(walletServiceProvider);
      if (walletService == null) return;

      await walletService.deleteTransaction(
        walletId: wallet.id,
        transactionId: transaction.id,
        type: transaction.type,
        amount: transaction.amount,
      );

      if (context.mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message: 'Transaction deleted. Balance reverted.',
        );
      }
    } catch (e) {
      if (context.mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: 'Failed to delete: $e',
        );
      }
    }
  }

  // ─── Amount Formatting ───────────────────────────────────────────────────

  /// Formats the transaction amount:
  /// - income with amount > 0 → `+₱X.XX`
  /// - expense with amount > 0 → `-₱X.XX`
  /// - amount == 0 → `₱0.00`
  String _formatTransactionAmount(WalletTransactionModel transaction) {
    if (transaction.amount == 0) {
      return '₱0.00';
    }

    final formatted = transaction.amount.toStringAsFixed(2);

    if (transaction.type == WalletTransactionType.income) {
      return '+₱$formatted';
    } else {
      return '-₱$formatted';
    }
  }

  Color _amountColor(WalletTransactionModel transaction) {
    if (transaction.amount == 0) return Colors.grey;
    if (transaction.type == WalletTransactionType.income) return Colors.green;
    return Colors.red;
  }
}
