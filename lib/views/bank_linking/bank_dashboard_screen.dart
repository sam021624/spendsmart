import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:intl/intl.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/constants/app_sizes.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/services/bank_linking_service.dart';
import 'package:spendsmart/providers/auth_provider.dart';

class BankDashboardScreen extends ConsumerStatefulWidget {
  const BankDashboardScreen({super.key});

  @override
  ConsumerState<BankDashboardScreen> createState() =>
      _BankDashboardScreenState();
}

class _BankDashboardScreenState extends ConsumerState<BankDashboardScreen> {
  bool _isLoading = false;
  bool _isRefreshing = false;
  double? _balance;
  String? _currency;
  List<Map<String, dynamic>> _transactions = [];
  DateTime? _lastSynced;

  @override
  void initState() {
    super.initState();
    _loadBankData();
  }

  Future<void> _loadBankData() async {
    setState(() => _isLoading = true);

    try {
      final bankLinkingService = ref.read(bankLinkingServiceProvider);
      final data = await bankLinkingService.getBankData();

      setState(() {
        _balance = data['balance'] as double;
        _currency = data['currency'] as String;
        _transactions = data['transactions'] as List<Map<String, dynamic>>;
        _lastSynced = DateTime.now();
      });
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: "Failed to load bank data: $e",
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _refreshBankData() async {
    setState(() => _isRefreshing = true);

    try {
      final bankLinkingService = ref.read(bankLinkingServiceProvider);
      final data = await bankLinkingService.getBankData();

      setState(() {
        _balance = data['balance'] as double;
        _currency = data['currency'] as String;
        _transactions = data['transactions'] as List<Map<String, dynamic>>;
        _lastSynced = DateTime.now();
      });

      if (mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message: "Bank data refreshed successfully!",
        );
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: "Failed to refresh: $e",
        );
      }
    } finally {
      setState(() => _isRefreshing = false);
    }
  }

  Future<void> _unlinkAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Unlink Bank Account'),
        content: const Text(
          'Are you sure you want to unlink your bank account? '
          'You will need to link it again to sync transactions.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Unlink'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isLoading = true);

    try {
      final bankLinkingService = ref.read(bankLinkingServiceProvider);
      final success = await bankLinkingService.unlinkBankAccount();

      if (success && mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message: "Bank account unlinked successfully!",
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: "Failed to unlink account: $e",
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatCurrency(double amount, String currency) {
    final formatter = NumberFormat.currency(
      symbol: currency == 'PHP' ? '₱' : currency,
      decimalDigits: 2,
    );
    return formatter.format(amount);
  }

  String _formatDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat('MMM dd, yyyy').format(date);
    } catch (e) {
      return dateStr;
    }
  }

  String _getRelativeTime(DateTime? dateTime) {
    if (dateTime == null) return 'Never';

    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inSeconds < 60) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return '${difference.inDays}d ago';
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userDataProvider).value;

    return Scaffold(
      appBar: AppBar(
        title: const WidgetText(
          text: "Bank Dashboard",
          fontWeight: FontWeight.bold,
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: _isRefreshing
                ? SizedBox(
                    width: 20.w,
                    height: 20.w,
                    child: const CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Ionicons.refresh_outline),
            onPressed: _isRefreshing ? null : _refreshBankData,
            tooltip: 'Refresh',
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'unlink') {
                _unlinkAccount();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'unlink',
                child: Row(
                  children: [
                    Icon(Ionicons.unlink_outline, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Unlink Account', style: TextStyle(color: Colors.red)),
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
              onRefresh: _refreshBankData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.all(AppSizes.defaultPaddingh),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Bank Info Card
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
                                text: user?.finverseBankName ?? 'Bank Account',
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
                            text: user?.finverseAccountNumber ?? '****',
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
                                ? _formatCurrency(_balance!, _currency ?? 'PHP')
                                : '---',
                            fontSize: 32.sp,
                            fontWeight: FontWeight.bold,
                            textColor: Colors.white,
                          ),
                          SizedBox(height: 12.h),
                          Row(
                            children: [
                              Icon(
                                Ionicons.time_outline,
                                size: 12.sp,
                                color: Colors.white70,
                              ),
                              SizedBox(width: 4.w),
                              WidgetText(
                                text:
                                    'Last synced: ${_getRelativeTime(_lastSynced)}',
                                fontSize: 10.sp,
                                textColor: Colors.white70,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 24.h),

                    // Transactions Section
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        WidgetText(
                          text: 'Recent Transactions',
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                        ),
                        WidgetText(
                          text: '${_transactions.length} total',
                          fontSize: 12.sp,
                          textColor: Colors.grey,
                        ),
                      ],
                    ),
                    SizedBox(height: 12.h),

                    if (_transactions.isEmpty)
                      Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 40.h),
                          child: Column(
                            children: [
                              Icon(
                                Ionicons.receipt_outline,
                                size: 48.sp,
                                color: Colors.grey,
                              ),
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
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _transactions.length,
                        separatorBuilder: (_, __) => SizedBox(height: 8.h),
                        itemBuilder: (context, index) {
                          final tx = _transactions[index];
                          return _buildTransactionTile(tx);
                        },
                      ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildTransactionTile(Map<String, dynamic> transaction) {
    final isDebit = transaction['type'] == 'debit';
    final amount = transaction['amount'] as num;
    final description = transaction['description'] as String? ?? 'Transaction';
    final date = transaction['date'] as String? ?? '';
    final category = transaction['category'] as String? ?? '';

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.grey.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          // Icon
          Container(
            width: 40.w,
            height: 40.w,
            decoration: BoxDecoration(
              color: isDebit
                  ? Colors.red.withValues(alpha: 0.1)
                  : Colors.green.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isDebit ? Ionicons.arrow_up_outline : Ionicons.arrow_down_outline,
              color: isDebit ? Colors.red : Colors.green,
              size: 20.sp,
            ),
          ),
          SizedBox(width: 12.w),

          // Details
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
                SizedBox(height: 2.h),
                Row(
                  children: [
                    if (category.isNotEmpty) ...[
                      WidgetText(
                        text: category,
                        fontSize: 11.sp,
                        textColor: Colors.grey,
                      ),
                      WidgetText(
                        text: ' • ',
                        fontSize: 11.sp,
                        textColor: Colors.grey,
                      ),
                    ],
                    WidgetText(
                      text: _formatDate(date),
                      fontSize: 11.sp,
                      textColor: Colors.grey,
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Amount
          WidgetText(
            text:
                '${isDebit ? '-' : '+'} ${_formatCurrency(amount.toDouble(), _currency ?? 'PHP')}',
            fontSize: 14.sp,
            fontWeight: FontWeight.bold,
            textColor: isDebit ? Colors.red : Colors.green,
          ),
        ],
      ),
    );
  }
}
