import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/linked_bank_model.dart';
import 'package:spendsmart/services/bank_simulator_service.dart';

class LinkedBankDetailScreen extends ConsumerStatefulWidget {
  final LinkedBankModel bank;

  const LinkedBankDetailScreen({super.key, required this.bank});

  @override
  ConsumerState<LinkedBankDetailScreen> createState() =>
      _LinkedBankDetailScreenState();
}

class _LinkedBankDetailScreenState
    extends ConsumerState<LinkedBankDetailScreen> {
  bool _isLoading = true;
  double? _balance;
  List<Map<String, dynamic>> _transactions = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final service = ref.read(bankSimulatorServiceProvider);

    try {
      final balance = await service.fetchBalance(widget.bank.bankId);
      final transactions =
          await service.fetchTransactions(widget.bank.bankId, limit: 50);

      if (mounted) {
        setState(() {
          _balance = balance;
          _transactions = transactions;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        WidgetSnackbar.showError(
          context: context,
          message: 'Failed to load data: $e',
        );
      }
    }
  }

  Future<void> _unlink() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: WidgetText(
          text: 'Unlink ${widget.bank.bankName}?',
          fontWeight: FontWeight.bold,
        ),
        content: const WidgetText(
          text: 'This will remove the linked bank account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child:
                const WidgetText(text: 'Unlink', textColor: Colors.white),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref
          .read(bankSimulatorServiceProvider)
          .unlinkBank(widget.bank.bankId);
      if (mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message: '${widget.bank.bankName} unlinked.',
        );
        Navigator.pop(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: WidgetText(
          text: widget.bank.bankName,
          fontWeight: FontWeight.bold,
        ),
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _loadData,
            icon: const Icon(Ionicons.refresh_outline),
            tooltip: 'Refresh',
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'unlink') _unlink();
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'unlink',
                child: Row(
                  children: [
                    Icon(Ionicons.unlink_outline, color: Colors.red, size: 18),
                    SizedBox(width: 8),
                    Text('Unlink', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.all(16.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Balance card
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(20.w),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppColors.primary,
                            AppColors.primary.withValues(alpha: 0.7),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16.r),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              WidgetText(
                                text: widget.bank.bankName,
                                fontSize: 14.sp,
                                textColor: Colors.white70,
                              ),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8.w,
                                  vertical: 4.h,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Ionicons.checkmark_circle,
                                      color: Colors.white,
                                      size: 12.sp,
                                    ),
                                    SizedBox(width: 4.w),
                                    WidgetText(
                                      text: 'Linked',
                                      fontSize: 10.sp,
                                      textColor: Colors.white,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 8.h),
                          WidgetText(
                            text: widget.bank.accountNumber,
                            fontSize: 12.sp,
                            textColor: Colors.white70,
                          ),
                          SizedBox(height: 20.h),
                          WidgetText(
                            text: 'Available Balance',
                            fontSize: 12.sp,
                            textColor: Colors.white70,
                          ),
                          SizedBox(height: 4.h),
                          WidgetText(
                            text: _balance != null
                                ? formatPeso(_balance!)
                                : '---',
                            fontSize: 32.sp,
                            fontWeight: FontWeight.bold,
                            textColor: Colors.white,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 24.h),

                    // Include in Budget toggle
                    Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                      child: Consumer(
                        builder: (context, ref, _) {
                          final banks = ref.watch(linkedBanksStreamProvider).value ?? [];
                          final currentBank = banks.where((b) => b.bankId == widget.bank.bankId).firstOrNull;
                          final isIncluded = currentBank?.includeInBudget ?? widget.bank.includeInBudget;

                          return SwitchListTile(
                            secondary: Icon(
                              Ionicons.wallet_outline,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                            title: WidgetText(
                              text: 'Include in Budget',
                              fontWeight: FontWeight.w600,
                              fontSize: 14.sp,
                            ),
                            subtitle: WidgetText(
                              text: 'Count this balance in Ready to Assign',
                              fontSize: 11.sp,
                              textColor: Colors.grey,
                            ),
                            value: isIncluded,
                            activeThumbColor: AppColors.white,
                            onChanged: (value) async {
                              await ref
                                  .read(bankSimulatorServiceProvider)
                                  .toggleIncludeInBudget(
                                      widget.bank.bankId, value);
                            },
                          );
                        },
                      ),
                    ),
                    SizedBox(height: 24.h),

                    // Transactions
                    WidgetText(
                      text: 'Transactions',
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                    ),
                    SizedBox(height: 12.h),

                    if (_transactions.isEmpty)
                      Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 40.h),
                          child: Column(
                            children: [
                              Icon(Ionicons.receipt_outline,
                                  size: 48.sp, color: Colors.grey),
                              SizedBox(height: 12.h),
                              WidgetText(
                                text: 'No transactions found',
                                fontSize: 14.sp,
                                textColor: Colors.grey,
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ...List.generate(_transactions.length, (index) {
                        final tx = _transactions[index];
                        return _buildTransactionTile(tx);
                      }),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildTransactionTile(Map<String, dynamic> tx) {
    final isDebit = tx['type'] == 'debit';
    final amount = (tx['amount'] as num).toDouble();
    final description = tx['description'] as String? ?? 'Transaction';
    final counterparty = tx['counterparty'] as String? ?? '';

    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: (isDebit ? Colors.red : Colors.green)
                .withValues(alpha: 0.1),
            radius: 18.r,
            child: Icon(
              isDebit
                  ? Ionicons.arrow_up_outline
                  : Ionicons.arrow_down_outline,
              color: isDebit ? Colors.red : Colors.green,
              size: 18.sp,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WidgetText(
                  text: description,
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (counterparty.isNotEmpty)
                  WidgetText(
                    text: counterparty,
                    fontSize: 11.sp,
                    textColor: Colors.grey,
                  ),
              ],
            ),
          ),
          WidgetText(
            text:
                '${isDebit ? '-' : '+'}${formatPeso(amount)}',
            fontSize: 13.sp,
            fontWeight: FontWeight.bold,
            textColor: isDebit ? Colors.red : Colors.green,
          ),
        ],
      ),
    );
  }
}
