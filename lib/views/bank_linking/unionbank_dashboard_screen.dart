import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/services/unionbank_service.dart';
import 'package:spendsmart/providers/auth_provider.dart';

class UnionBankDashboardScreen extends ConsumerStatefulWidget {
  const UnionBankDashboardScreen({super.key});

  @override
  ConsumerState<UnionBankDashboardScreen> createState() =>
      _UnionBankDashboardScreenState();
}

class _UnionBankDashboardScreenState
    extends ConsumerState<UnionBankDashboardScreen> {
  bool _isLoading = false;
  double? _balance;
  final double _totalTransferred = 0;
  List<Map<String, dynamic>> _transactions = [];
  final List<Map<String, dynamic>> _localTransactions = [];
  DateTime? _lastSynced;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);

    try {
      final ubpService = ref.read(unionBankServiceProvider);
      final data = await ubpService.getBankData();

      // Load stored transfers from Firestore
      final user = ref.read(userDataProvider).value;
      List<Map<String, dynamic>> storedTransfers = [];
      if (user != null) {
        final snapshot = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('ubpTransfers')
            .orderBy('createdAt', descending: true)
            .limit(20)
            .get();

        storedTransfers = snapshot.docs.map((doc) {
          final d = doc.data();
          return {
            'id': d['ubpTranId'] ?? d['paymentId'] ?? '',
            'date': (d['createdAt'] as Timestamp?)?.toDate().toIso8601String() ?? '',
            'description': d['description'] ?? 'Transfer to ${d['recipientName'] ?? 'Recipient'}',
            'amount': (d['amount'] as num?)?.toDouble() ?? 0,
            'type': 'debit',
            'currency': 'PHP',
            'category': d['category'] ?? 'Other',
          };
        }).toList();
      }

      setState(() {
        _balance = data['balance'] as double;
        final apiTransactions = data['transactions'] as List<Map<String, dynamic>>;
        // Firestore has the persisted data, so clear local once loaded
        _localTransactions.clear();
        _transactions = [
          ...storedTransfers,
          ...apiTransactions,
        ];
        _lastSynced = DateTime.now();
      });
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: "Failed to load UnionBank data: $e",
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showTransferModal() {
    final amountController = TextEditingController(text: '1');
    final recipientController = TextEditingController(text: '109594480006');
    final nameController = TextEditingController(text: 'Jollibee');
    String selectedCategory = 'Food';
    bool isSubmitting = false;

    final categories = [
      'Food',
      'Shopping',
      'Transport',
      'Bills',
      'Personal Care',
      'Entertainment',
      'Health',
      'Education',
      'Transfer',
      'Other',
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 20.w,
            right: 20.w,
            top: 20.h,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20.h,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: WidgetText(
                    text: 'Send Payment',
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 4.h),
                Center(
                  child: WidgetText(
                    text: 'Transfer via UnionBank (Sandbox)',
                    fontSize: 12.sp,
                    textColor: Colors.grey,
                  ),
                ),
                SizedBox(height: 20.h),

                WidgetText(text: 'Amount (PHP)', fontSize: 13.sp, fontWeight: FontWeight.w500),
                SizedBox(height: 6.h),
                TextFormField(
                  controller: amountController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    prefixText: '₱ ',
                    hintText: '0.00',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                  ),
                ),
                SizedBox(height: 12.h),

                WidgetText(text: 'Merchant / Store Name', fontSize: 13.sp, fontWeight: FontWeight.w500),
                SizedBox(height: 6.h),
                TextFormField(
                  controller: nameController,
                  decoration: InputDecoration(
                    hintText: 'e.g. Jollibee, Grab, SM Store',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                  ),
                ),
                SizedBox(height: 12.h),

                WidgetText(text: 'Category', fontSize: 13.sp, fontWeight: FontWeight.w500),
                SizedBox(height: 6.h),
                DropdownButtonFormField<String>(
                  initialValue: selectedCategory,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                  ),
                  items: categories.map((cat) => DropdownMenuItem(
                    value: cat,
                    child: Text(cat),
                  )).toList(),
                  onChanged: (val) {
                    if (val != null) setModalState(() => selectedCategory = val);
                  },
                ),
                SizedBox(height: 12.h),

                WidgetText(text: 'Recipient Account Number', fontSize: 13.sp, fontWeight: FontWeight.w500),
                SizedBox(height: 6.h),
                TextFormField(
                  controller: recipientController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    hintText: 'e.g. 109594480006',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                  ),
                ),
                SizedBox(height: 20.h),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            final amount = double.tryParse(amountController.text);
                            if (amount == null || amount <= 0) {
                              WidgetSnackbar.showError(context: ctx, message: 'Enter a valid amount');
                              return;
                            }

                            setModalState(() => isSubmitting = true);

                            try {
                              final ubpService = ref.read(unionBankServiceProvider);
                              final result = await ubpService.transfer(
                                amount: amount,
                                accountNumber: recipientController.text.trim(),
                                recipientName: nameController.text.trim(),
                                transferType: 'ubp',
                                remarks: '$selectedCategory - ${nameController.text.trim()}',
                              );

                              if (ctx.mounted) Navigator.pop(ctx);

                              if (result['success'] == true) {
                                WidgetSnackbar.showSuccess(
                                  context: context,
                                  message: 'Payment successful! (${result['ubpTranId']})',
                                );
                                // Add transaction locally for immediate display
                                setState(() {
                                  _localTransactions.insert(0, {
                                    'id': result['ubpTranId'] ?? '',
                                    'date': DateTime.now().toIso8601String(),
                                    'description': '${nameController.text.trim()} - $selectedCategory',
                                    'amount': amount,
                                    'type': 'debit',
                                    'currency': 'PHP',
                                    'category': selectedCategory,
                                  });
                                });
                                // Refresh balance from API
                                _loadData();
                              } else {
                                WidgetSnackbar.showError(
                                  context: context,
                                  message: 'Transfer status: ${result['status']}',
                                );
                              }
                            } catch (e) {
                              setModalState(() => isSubmitting = false);
                              if (mounted) {
                                WidgetSnackbar.showError(
                                  context: context,
                                  message: 'Transfer failed: $e',
                                );
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D47A1),
                      padding: EdgeInsets.symmetric(vertical: 14.h),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                    ),
                    child: isSubmitting
                        ? SizedBox(
                            width: 20.w,
                            height: 20.h,
                            child: const CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : WidgetText(
                            text: 'Send Transfer',
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w600,
                            textColor: Colors.white,
                          ),
                  ),
                ),
                SizedBox(height: 12.h),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _unlinkAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unlink UnionBank?'),
        content:
            const Text('This will disconnect your UnionBank account from SpendSmart.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Unlink', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final ubpService = ref.read(unionBankServiceProvider);
      await ubpService.unlinkAccount();
      if (mounted) {
        WidgetSnackbar.showSuccess(context: context, message: "UnionBank account unlinked.");
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(context: context, message: "Failed to unlink: $e");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final userData = ref.watch(userDataProvider).value;
    final accountNumber = userData?.ubpAccountNumber ?? '****';

    return Scaffold(
      appBar: AppBar(
        title: const WidgetText(
          text: 'UnionBank',
          fontWeight: FontWeight.w600,
        ),
        actions: [
          IconButton(
            onPressed: _unlinkAccount,
            icon: Icon(Ionicons.unlink_outline, size: 20.sp),
            tooltip: 'Unlink Account',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView(
                padding: EdgeInsets.all(16.w),
                children: [
                  // Balance card
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(20.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0D47A1),
                      borderRadius: BorderRadius.circular(16.r),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            WidgetText(
                              text: 'UnionBank',
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w600,
                              textColor: Colors.white,
                            ),
                            Icon(Ionicons.business_outline,
                                color: Colors.white, size: 24.sp),
                          ],
                        ),
                        SizedBox(height: 4.h),
                        WidgetText(
                          text: '••••$accountNumber',
                          fontSize: 13.sp,
                          textColor: Colors.white70,
                        ),
                        SizedBox(height: 16.h),
                        WidgetText(
                          text: 'Available Balance',
                          fontSize: 12.sp,
                          textColor: Colors.white60,
                        ),
                        SizedBox(height: 4.h),
                        WidgetText(
                          text: _balance != null
                              ? formatPeso(_balance!)
                              : '---',
                          fontSize: 28.sp,
                          fontWeight: FontWeight.bold,
                          textColor: Colors.white,
                        ),
                        SizedBox(height: 8.h),
                        if (_lastSynced != null)
                          WidgetText(
                            text:
                                'Last synced: ${DateFormat('MMM d, h:mm a').format(_lastSynced!)}',
                            fontSize: 11.sp,
                            textColor: Colors.white54,
                          ),
                      ],
                    ),
                  ),
                  SizedBox(height: 24.h),

                  // Send Payment button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _showTransferModal,
                      icon: Icon(Ionicons.send_outline, size: 18.sp),
                      label: WidgetText(
                        text: 'Send Payment',
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w600,
                        textColor: Colors.white,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D47A1),
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 24.h),

                  // Transactions header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      WidgetText(
                        text: 'Recent Transactions',
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                      ),
                      WidgetText(
                        text: '${_transactions.length} total',
                        fontSize: 13.sp,
                        textColor: Colors.grey,
                      ),
                    ],
                  ),
                  SizedBox(height: 12.h),

                  // Transaction list
                  if (_transactions.isEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 40.h),
                      child: Column(
                        children: [
                          Icon(Ionicons.receipt_outline,
                              size: 48.sp, color: Colors.grey.shade400),
                          SizedBox(height: 12.h),
                          WidgetText(
                            text: 'No transactions found',
                            fontSize: 14.sp,
                            textColor: Colors.grey,
                          ),
                          SizedBox(height: 4.h),
                          WidgetText(
                            text: 'Sandbox transactions will appear here',
                            fontSize: 12.sp,
                            textColor: Colors.grey.shade500,
                          ),
                        ],
                      ),
                    )
                  else
                    ...(_transactions.map((tx) => _buildTransactionTile(tx))),
                ],
              ),
            ),
    );
  }

  Widget _buildTransactionTile(Map<String, dynamic> tx) {
    final amount = (tx['amount'] as num?)?.toDouble() ?? 0;
    final type = tx['type'] as String? ?? 'credit';
    final description = tx['description'] as String? ?? 'Transaction';
    final date = tx['date'] as String? ?? '';
    final isDebit = type == 'debit';

    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36.w,
            height: 36.w,
            decoration: BoxDecoration(
              color: isDebit
                  ? Colors.red.withValues(alpha: 0.1)
                  : Colors.green.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Icon(
              isDebit ? Ionicons.arrow_up_outline : Ionicons.arrow_down_outline,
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
                  fontWeight: FontWeight.w500,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (date.isNotEmpty)
                  WidgetText(
                    text: date,
                    fontSize: 11.sp,
                    textColor: Colors.grey,
                  ),
              ],
            ),
          ),
          WidgetText(
            text: '${isDebit ? '-' : '+'}${formatPeso(amount)}',
            fontSize: 14.sp,
            fontWeight: FontWeight.w600,
            textColor: isDebit ? Colors.red : Colors.green,
          ),
        ],
      ),
    );
  }
}
