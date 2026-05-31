import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/models/wallet_model.dart';
import 'package:spendsmart/models/wallet_transaction_model.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/providers/wallet_provider.dart';
import 'package:spendsmart/views/envelope/widgets/budget_modal.dart';
import 'package:spendsmart/views/envelope/widgets/delete_modal.dart';

class EnvelopeDetailScreen extends ConsumerStatefulWidget {
  final EnvelopeModel envelope;
  const EnvelopeDetailScreen({super.key, required this.envelope});

  @override
  ConsumerState<EnvelopeDetailScreen> createState() =>
      _EnvelopeDetailScreenState();
}

class _EnvelopeDetailScreenState extends ConsumerState<EnvelopeDetailScreen> {
  void _showLogExpenseModal() {
    final nameController = TextEditingController();
    final amountController = TextEditingController();
    WalletModel? selectedWallet;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (context) {
        final walletsAsync = ref.watch(walletsStreamProvider);

        return StatefulBuilder(
          builder: (context, setModalState) => Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
              left: 20.w,
              right: 20.w,
              top: 20.h,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WidgetText(
                    text: "Log Expense",
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                  ),
                  SizedBox(height: 4.h),
                  WidgetText(
                    text: "Logging to: ${widget.envelope.name}",
                    fontSize: 12.sp,
                    textColor: Colors.grey,
                  ),
                  SizedBox(height: 12.h),
                  WidgetTextField(
                    controller: nameController,
                    hintText: "What did you buy? (e.g. Starbucks)",
                    iconData: Ionicons.create_outline,
                  ),
                  SizedBox(height: 12.h),
                  WidgetTextField(
                    controller: amountController,
                    hintText: "0.00",
                    prefixText: "₱ ",
                    inputFormatters: [CurrencyInputFormatter()],
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    iconData: Ionicons.cash_outline,
                    onChanged: (_) => setModalState(() {}),
                    maxValue: 999999999,
                  ),
                  SizedBox(height: 12.h),

                  // Wallet selection
                  const WidgetText(
                    text: "Deduct from",
                    fontWeight: FontWeight.w500,
                  ),
                  SizedBox(height: 8.h),
                  walletsAsync.when(
                    data: (wallets) => Wrap(
                      spacing: 8.w,
                      runSpacing: 8.h,
                      children: wallets.map((wallet) {
                        final isSelected = selectedWallet?.id == wallet.id;
                        return GestureDetector(
                          onTap: () => setModalState(() => selectedWallet = wallet),
                          child: Container(
                            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary.withValues(alpha: 0.15)
                                  : Theme.of(context).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12.r),
                              border: Border.all(
                                color: isSelected ? AppColors.primary : Colors.transparent,
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Ionicons.wallet_outline,
                                  size: 18.sp,
                                  color: isSelected ? AppColors.primary : Colors.grey,
                                ),
                                SizedBox(width: 6.w),
                                WidgetText(
                                  text: wallet.name,
                                  fontSize: 12.sp,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                  textColor: isSelected ? AppColors.primary : null,
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    loading: () => const CircularProgressIndicator(),
                    error: (_, __) => const WidgetText(text: 'Failed to load wallets'),
                  ),
                  SizedBox(height: 16.h),

                  WidgetButton(
                    text: "Deduct from Envelope",
                    onPressed: (selectedWallet == null || amountController.text.isEmpty)
                        ? null
                        : () async {
                            final amount = CurrencyInputFormatter.parse(
                              amountController.text,
                            );
                            final name = nameController.text.trim();
                            if (amount <= 0 || name.isEmpty) return;

                            final envelopeService = ref.read(envelopeServiceProvider);
                            final walletService = ref.read(walletServiceProvider);
                            if (envelopeService == null || walletService == null) return;

                            // Deduct from envelope
                            await envelopeService.addTransaction(
                              envelopeId: widget.envelope.id,
                              amount: amount,
                              productName: name,
                            );

                            // Deduct from wallet
                            await walletService.addTransaction(
                              walletId: selectedWallet!.id,
                              type: WalletTransactionType.expense,
                              amount: amount,
                              description: name,
                              date: DateTime.now(),
                              currentBalance: selectedWallet!.balance,
                            );

                            if (context.mounted) Navigator.pop(context);
                          },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final transactionsAsync = ref.watch(
      transactionsStreamProvider(widget.envelope.id),
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: WidgetText(
          text: widget.envelope.name,
          fontWeight: FontWeight.bold,
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'edit') {
                showAdjustBudgetModal(context, ref, widget.envelope);
              } else if (value == 'delete') {
                confirmDeleteEnvelope(context, ref, widget.envelope.id);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Ionicons.create_outline, size: 18),
                    SizedBox(width: 8),
                    Text("Edit Envelope"),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Ionicons.trash_outline, color: Colors.red, size: 18),
                    SizedBox(width: 8),
                    Text("Delete", style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showLogExpenseModal,
        backgroundColor: AppColors.primary,
        label: const WidgetText(
          text: "Add Expense",
          textColor: AppColors.white,
        ),
        icon: const Icon(Ionicons.add, color: AppColors.white),
      ),
      body: transactionsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(
          child: WidgetText(
            text: "Error loading transactions",
            textColor: Colors.red,
            fontSize: 12.sp,
          ),
        ),
        data: (transactions) => CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 16.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12.h,
                  children: [
                    _buildHeaderCard(isDark),
                    const WidgetText(
                      text: "Transaction History",
                      fontWeight: FontWeight.bold,
                    ),
                  ],
                ),
              ),
            ),
            if (transactions.isEmpty)
              SliverFillRemaining(child: _buildEmptyState())
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 100.h),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final tx = transactions[index];
                    return Padding(
                      padding: EdgeInsets.only(bottom: 8.h),
                      child: ListTile(
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12.w,
                          vertical: 4.h,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        tileColor: Theme.of(context).cardColor,
                        leading: CircleAvatar(
                          backgroundColor: Colors.red.withValues(alpha: 0.1),
                          child: const Icon(
                            Ionicons.arrow_down,
                            color: Colors.red,
                            size: 20,
                          ),
                        ),
                        title: WidgetText(
                          text: tx.productName,
                          fontWeight: FontWeight.w600,
                        ),
                        subtitle: WidgetText(
                          text: DateFormat('MMM d, hh:mm a').format(tx.date),
                          fontSize: 12.sp,
                          textColor: Colors.grey,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            WidgetText(
                              text: "- ${formatPeso(tx.amount)}",
                              textColor: Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                            SizedBox(width: 8.w),
                            GestureDetector(
                              onTap: () => _confirmDeleteTransaction(tx),
                              child: Icon(
                                Ionicons.trash_outline,
                                size: 18.sp,
                                color: Colors.grey.shade400,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }, childCount: transactions.length),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCard(bool isDark) {
    final remaining = widget.envelope.remainingAmount;
    final budget = widget.envelope.budgetAmount;
    final progress = budget > 0
        ? (remaining / budget).clamp(0.0, 1.0)
        : 0.0;
    final percentLeft = budget > 0
        ? ((remaining / budget) * 100).toInt().clamp(0, 100)
        : 0;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.black,
        borderRadius: BorderRadius.circular(24.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const WidgetText(
            text: "Remaining Balance",
            textColor: Colors.white70,
          ),
          SizedBox(height: 4.h),
          WidgetText(
            text: formatPeso(remaining.clamp(0, double.infinity)),
            textColor: remaining < 0 ? Colors.red : Colors.white,
            fontSize: 28.sp,
            fontWeight: FontWeight.bold,
          ),
          if (remaining < 0) ...[
            SizedBox(height: 4.h),
            WidgetText(
              text: "Overspent by ${formatPeso(remaining.abs())}",
              textColor: Colors.red.shade300,
              fontSize: 12.sp,
            ),
          ],
          SizedBox(height: 16.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              WidgetText(
                text: "Budget: ${formatPeso(budget)}",
                textColor: Colors.white,
                fontSize: 12.sp,
              ),
              WidgetText(
                text: "$percentLeft% left",
                textColor: Colors.white,
                fontSize: 12.sp,
              ),
            ],
          ),
          SizedBox(height: 8.h),
          ClipRRect(
            borderRadius: BorderRadius.circular(10.r),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6.h,
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteTransaction(dynamic tx) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Transaction'),
        content: Text(
          'Delete "${tx.productName}" for ${formatPeso(tx.amount)}? '
          'The spending limit balance will be reverted.',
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

    try {
      final service = ref.read(envelopeServiceProvider);
      if (service == null) return;

      await service.deleteTransaction(
        transactionId: tx.id,
        envelopeId: widget.envelope.id,
        amount: tx.amount,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Transaction deleted. Balance reverted.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete: $e')),
        );
      }
    }
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Ionicons.receipt_outline,
            size: 50.sp,
            color: Colors.grey.shade300,
          ),
          SizedBox(height: 8.h),
          const WidgetText(text: "No transactions yet", textColor: Colors.grey),
        ],
      ),
    );
  }
}
