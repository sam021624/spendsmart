import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/models/ubp_transaction_model.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/services/ubp_transaction_service.dart';
import 'package:spendsmart/services/unionbank_service.dart';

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
      final txService = ref.read(ubpTransactionServiceProvider);
      final data = await ubpService.getBankData();

      // Sync API transactions into Firestore (preserves existing categorization)
      if (txService != null) {
        final apiTxs =
            data['transactions'] as List<Map<String, dynamic>>? ?? [];
        await txService.syncApiTransactions(apiTxs);
      }

      if (mounted) {
        setState(() {
          _balance = (data['balance'] as num?)?.toDouble();
          _lastSynced = DateTime.now();
        });
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: 'Failed to load UnionBank data: $e',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ---------------------------------------------------------------------------
  // Transfer modal
  // ---------------------------------------------------------------------------

  void _showTransferModal() {
    final amountController = TextEditingController(text: '1');
    final recipientController = TextEditingController(text: '109594480006');
    final nameController = TextEditingController(text: 'Jollibee');
    String selectedCategory = 'Food';
    bool isSubmitting = false;

    const categories = [
      'Food', 'Shopping', 'Transport', 'Bills',
      'Personal Care', 'Entertainment', 'Health', 'Education',
      'Transfer', 'Other',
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
            left: 20.w, right: 20.w, top: 20.h,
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
                  value: selectedCategory,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                  ),
                  items: categories.map((cat) => DropdownMenuItem(value: cat, child: Text(cat))).toList(),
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
                                // Persist transfer as an UBP transaction for categorization
                                final txService = ref.read(ubpTransactionServiceProvider);
                                if (txService != null) {
                                  final txId = result['ubpTranId'] as String? ?? result['paymentId'] as String? ?? DateTime.now().millisecondsSinceEpoch.toString();
                                  final newTx = UbpTransactionModel(
                                      id: txId,
                                      description: '${nameController.text.trim()} · $selectedCategory',
                                      amount: amount,
                                      type: 'debit',
                                      currency: 'PHP',
                                      date: DateTime.now(),
                                      source: 'transfer',
                                    );
                                  await txService.saveTransferTransaction(newTx);
                                  // Auto-categorize to matching envelope if one exists
                                  await _autoCategorize(newTx, selectedCategory);
                                }
                                if (mounted) {
                                  WidgetSnackbar.showSuccess(
                                    context: context,
                                    message: 'Payment successful! (${result['ubpTranId']})',
                                  );
                                  _loadData();
                                }
                              } else {
                                if (mounted) {
                                  WidgetSnackbar.showError(
                                    context: context,
                                    message: 'Transfer status: ${result['status']}',
                                  );
                                }
                              }
                            } catch (e) {
                              setModalState(() => isSubmitting = false);
                              if (mounted) {
                                WidgetSnackbar.showError(context: context, message: 'Transfer failed: $e');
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
                            width: 20.w, height: 20.h,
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

  // ---------------------------------------------------------------------------
  // Categorize transaction bottom sheet
  // ---------------------------------------------------------------------------

  void _showCategorizeSheet(UbpTransactionModel tx) {
    final envelopes = ref.read(envelopesStreamProvider).value ?? [];
    final spendingEnvelopes = envelopes.where((e) => e.type == 'spending').toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (ctx, scrollCtrl) => Column(
          children: [
            // Handle
            Container(
              margin: EdgeInsets.symmetric(vertical: 8.h),
              width: 40.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2.r),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 20.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WidgetText(
                    text: 'Categorize Transaction',
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                  ),
                  SizedBox(height: 4.h),
                  WidgetText(
                    text: tx.description,
                    fontSize: 13.sp,
                    textColor: Colors.grey,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: 2.h),
                  WidgetText(
                    text: '- ${formatPeso(tx.amount)}',
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    textColor: Colors.red,
                  ),
                  SizedBox(height: 12.h),
                  Divider(height: 1.h),
                ],
              ),
            ),
            Expanded(
              child: spendingEnvelopes.isEmpty
                  ? Center(
                      child: Padding(
                        padding: EdgeInsets.all(24.w),
                        child: WidgetText(
                          text: 'No envelopes yet. Create a spending envelope first.',
                          fontSize: 14.sp,
                          textColor: Colors.grey,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView(
                      controller: scrollCtrl,
                      padding: EdgeInsets.symmetric(vertical: 8.h),
                      children: [
                        // "Uncategorize" option if already assigned
                        if (tx.isCategorized)
                          ListTile(
                            leading: Container(
                              width: 36.w, height: 36.w,
                              decoration: BoxDecoration(
                                color: Colors.grey.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                              child: Icon(Ionicons.close_circle_outline,
                                  color: Colors.grey, size: 18.sp),
                            ),
                            title: WidgetText(
                              text: 'Remove category',
                              fontSize: 14.sp,
                              textColor: Colors.grey,
                            ),
                            onTap: () async {
                              Navigator.pop(ctx);
                              await _categorize(tx, null, null);
                            },
                          ),
                        ...spendingEnvelopes.map(
                          (env) => _buildEnvelopeOption(ctx, tx, env),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEnvelopeOption(
    BuildContext ctx,
    UbpTransactionModel tx,
    EnvelopeModel env,
  ) {
    final isSelected = tx.envelopeId == env.id;
    final remaining = env.remainingAmount;
    final isOver = remaining < 0;

    return ListTile(
      leading: Container(
        width: 36.w, height: 36.w,
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF0D47A1).withValues(alpha: 0.15)
              : Colors.grey.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Icon(
          isSelected ? Ionicons.checkmark_circle : Ionicons.wallet_outline,
          color: isSelected ? const Color(0xFF0D47A1) : Colors.grey,
          size: 18.sp,
        ),
      ),
      title: WidgetText(
        text: env.name,
        fontSize: 14.sp,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
      ),
      subtitle: WidgetText(
        text: '${env.category} · ${formatPeso(remaining)} left',
        fontSize: 11.sp,
        textColor: isOver ? Colors.orange : Colors.grey,
      ),
      onTap: () async {
        Navigator.pop(ctx);
        await _categorize(tx, env.id, env.name);
      },
    );
  }

  Future<void> _categorize(
    UbpTransactionModel tx,
    String? envelopeId,
    String? envelopeName,
  ) async {
    final txService = ref.read(ubpTransactionServiceProvider);
    final envelopeService = ref.read(envelopeServiceProvider);
    final userData = ref.read(userDataProvider).value;
    if (txService == null || envelopeService == null) return;
    try {
      await txService.categorize(
        tx: tx,
        envelopeId: envelopeId,
        envelopeName: envelopeName,
        envelopeService: envelopeService,
        includeInBudget: userData?.ubpIncludeInBudget ?? false,
      );
      if (mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message: envelopeId != null
              ? 'Added to "$envelopeName" envelope'
              : 'Category removed',
        );
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(context: context, message: 'Failed to categorize: $e');
      }
    }
  }

  void _showBudgetToggleSheet(bool currentValue) {
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.all(24.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WidgetText(
                  text: 'UnionBank Settings',
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                ),
                SizedBox(height: 20.h),
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(
                      color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
                    ),
                  ),
                  child: SwitchListTile(
                    value: currentValue,
                    onChanged: (val) async {
                      setSheet(() => currentValue = val);
                      await _toggleIncludeInBudget(val);
                      if (val) {
                        if (ctx.mounted) Navigator.pop(ctx);
                        await Future.delayed(const Duration(milliseconds: 200));
                        await _autoCategorizePending();
                      } else {
                        if (ctx.mounted) Navigator.pop(ctx);
                        await Future.delayed(const Duration(milliseconds: 200));
                        await _removeAllCategorizations();
                      }
                    },
                    title: WidgetText(
                      text: 'Include in Budget',
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                    ),
                    subtitle: WidgetText(
                      text: currentValue
                          ? 'Categorizing a transaction deducts from the envelope budget'
                          : 'Transactions are recorded for reference only — no budget impact',
                      fontSize: 12.sp,
                      textColor: Colors.grey,
                    ),
                    activeColor: const Color(0xFF0D47A1),
                  ),
                ),
                SizedBox(height: 12.h),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4.w),
                  child: WidgetText(
                    text: 'When enabled, all uncategorized transactions will be automatically matched to envelopes by category. Transactions with no matching envelope stay uncategorized.',
                    fontSize: 11.sp,
                    textColor: Colors.grey,
                  ),
                ),
                SizedBox(height: 8.h),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _toggleIncludeInBudget(bool value) async {
    final user = ref.read(userDataProvider).value;
    if (user == null) return;
    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .update({'ubpIncludeInBudget': value});
  }

  Future<void> _autoCategorizePending() async {
    final txService = ref.read(ubpTransactionServiceProvider);
    final envelopeService = ref.read(envelopeServiceProvider);
    if (txService == null || envelopeService == null) return;

    // Get fresh data directly from Firestore rather than relying on the stream cache
    final envelopes = ref.read(envelopesStreamProvider).value ?? [];
    if (envelopes.isEmpty) {
      if (mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message: 'Budget tracking enabled — create envelopes to start categorizing',
        );
      }
      return;
    }

    // Read latest transactions fresh from service
    final allTxs = await txService.watchTransactions().first;
    final uncategorized = allTxs
        .where((tx) => tx.isDebit && !tx.isCategorized)
        .toList();

    if (uncategorized.isEmpty) {
      if (mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message: 'Budget tracking enabled — no pending transactions to categorize',
        );
      }
      return;
    }

    // Build a lowercase map of category → envelope for fast lookup
    final Map<String, EnvelopeModel> categoryMap = {
      for (final e in envelopes.where((e) => e.type == 'spending'))
        e.category.toLowerCase(): e,
    };

    int matched = 0;
    int skipped = 0;

    for (final tx in uncategorized) {
      final category = _extractCategory(tx.description);
      final envelope = category != null ? categoryMap[category] : null;

      if (envelope != null) {
        try {
          await txService.categorize(
            tx: tx,
            envelopeId: envelope.id,
            envelopeName: envelope.name,
            envelopeService: envelopeService,
            includeInBudget: true,
          );
          matched++;
        } catch (_) {
          skipped++;
        }
      } else {
        skipped++;
      }
    }

    if (mounted) {
      final msg = skipped == 0
          ? '$matched transaction${matched == 1 ? '' : 's'} categorized'
          : '$matched categorized, $skipped with no matching envelope';
      WidgetSnackbar.showSuccess(context: context, message: msg);
    }
  }

  /// Removes all envelope categorizations for bank transactions.
  /// Called when the user turns off "Include in Budget".
  /// Reverses envelope deductions and clears categorization markers.
  Future<void> _removeAllCategorizations() async {
    final txService = ref.read(ubpTransactionServiceProvider);
    final envelopeService = ref.read(envelopeServiceProvider);
    if (txService == null || envelopeService == null) return;

    final allTxs = await txService.watchTransactions().first;
    final categorized = allTxs
        .where((tx) => tx.isDebit && tx.isCategorized)
        .toList();

    if (categorized.isEmpty) {
      if (mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message: 'Budget tracking disabled',
        );
      }
      return;
    }

    int removed = 0;
    for (final tx in categorized) {
      try {
        await txService.categorize(
          tx: tx,
          envelopeId: null,
          envelopeName: null,
          envelopeService: envelopeService,
          includeInBudget: true,
        );
        removed++;
      } catch (_) {
        // Best effort — continue with the rest
      }
    }

    if (mounted) {
      WidgetSnackbar.showSuccess(
        context: context,
        message: 'Budget tracking disabled — $removed transaction${removed == 1 ? '' : 's'} removed from envelopes',
      );
    }
  }

  /// Extracts the category from a transaction description.
  /// Handles multiple formats:
  /// - "Jollibee · Food"       → "food"
  /// - "Food - MCDONALD"       → "food"
  /// - "Transfer - Sam"        → "transfer"
  /// - "Food"                  → "food"
  String? _extractCategory(String description) {
    // Format: "Merchant · Category" (dot separator, category is last part)
    if (description.contains('·')) {
      return description.split('·').last.trim().toLowerCase();
    }
    // Format: "Category - Detail" (dash separator, category is first part)
    if (description.contains(' - ')) {
      return description.split(' - ').first.trim().toLowerCase();
    }
    // Format: bare category name (e.g. "Food")
    return description.trim().toLowerCase();
  }

  /// After sending a payment, try to auto-categorize the resulting transaction
  /// by finding an envelope whose category matches [categoryName].
  Future<void> _autoCategorize(
    UbpTransactionModel tx,
    String categoryName,
  ) async {
    final envelopes = ref.read(envelopesStreamProvider).value ?? [];
    final match = envelopes
        .where((e) =>
            e.type == 'spending' &&
            e.category.toLowerCase() == categoryName.toLowerCase())
        .toList();
    if (match.isEmpty) return;
    await _categorize(tx, match.first.id, match.first.name);
  }



  Future<void> _unlinkAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unlink UnionBank?'),
        content: const Text(
            'This will disconnect your UnionBank account from SpendSmart.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Unlink', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      final ubpService = ref.read(unionBankServiceProvider);
      await ubpService.unlinkAccount();
      if (mounted) {
        WidgetSnackbar.showSuccess(
            context: context, message: 'UnionBank account unlinked.');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(
            context: context, message: 'Failed to unlink: $e');
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final userData = ref.watch(userDataProvider).value;
    final accountNumber = userData?.ubpAccountNumber ?? '****';
    final includeInBudget = userData?.ubpIncludeInBudget ?? false;
    final transactions = ref.watch(ubpTransactionsStreamProvider).value ?? [];

    final uncategorized = transactions
        .where((tx) => tx.isDebit && !tx.isCategorized)
        .toList();
    final categorized = transactions
        .where((tx) => tx.isDebit && tx.isCategorized)
        .toList();
    final credits = transactions.where((tx) => !tx.isDebit).toList();

    // "Ready to Assign" = bank balance minus total uncategorized debit amount
    final totalUncategorized =
        uncategorized.fold(0.0, (sum, tx) => sum + tx.amount);
    final readyToAssign = (_balance ?? 0) - totalUncategorized;

    return Scaffold(
      appBar: AppBar(
        title: const WidgetText(text: 'UnionBank', fontWeight: FontWeight.w600),
        actions: [
          IconButton(
            onPressed: _loadData,
            icon: Icon(Ionicons.refresh_outline, size: 20.sp),
            tooltip: 'Refresh',
          ),
          IconButton(
            onPressed: () => _showBudgetToggleSheet(includeInBudget),
            icon: Icon(Ionicons.settings_outline, size: 20.sp),
            tooltip: 'Settings',
          ),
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
                  _buildBalanceCard(accountNumber),
                  SizedBox(height: 16.h),
                  _buildReadyToAssignCard(readyToAssign, uncategorized.length, includeInBudget),
                  SizedBox(height: 20.h),
                  _buildSendButton(),
                  SizedBox(height: 24.h),
                  if (uncategorized.isNotEmpty) ...[
                    _buildSectionHeader(
                      'Uncategorized',
                      uncategorized.length,
                      icon: Ionicons.alert_circle_outline,
                      iconColor: Colors.orange,
                    ),
                    SizedBox(height: 8.h),
                    ...uncategorized.map((tx) => _buildTransactionTile(tx)),
                    SizedBox(height: 16.h),
                  ],
                  if (categorized.isNotEmpty) ...[
                    _buildSectionHeader(
                      'Categorized',
                      categorized.length,
                      icon: Ionicons.checkmark_circle_outline,
                      iconColor: Colors.green,
                    ),
                    SizedBox(height: 8.h),
                    ...categorized.map((tx) => _buildTransactionTile(tx)),
                    SizedBox(height: 16.h),
                  ],
                  if (credits.isNotEmpty) ...[
                    _buildSectionHeader(
                      'Incoming',
                      credits.length,
                      icon: Ionicons.arrow_down_circle_outline,
                      iconColor: Colors.blue,
                    ),
                    SizedBox(height: 8.h),
                    ...credits.map((tx) => _buildTransactionTile(tx)),
                    SizedBox(height: 16.h),
                  ],
                  if (transactions.isEmpty)
                    _buildEmptyTransactions(),
                  SizedBox(height: 40.h),
                ],
              ),
            ),
    );
  }

  // ---------------------------------------------------------------------------
  // Widget helpers
  // ---------------------------------------------------------------------------

  Widget _buildBalanceCard(String accountNumber) {
    return Container(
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
              Image.asset(
                'assets/icons/unionbank.png',
                width: 28.w,
                height: 28.w,
                errorBuilder: (_, __, ___) =>
                    Icon(Ionicons.business_outline, color: Colors.white, size: 24.sp),
              ),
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
            text: _balance != null ? formatPeso(_balance!) : '---',
            fontSize: 28.sp,
            fontWeight: FontWeight.bold,
            textColor: Colors.white,
          ),
          SizedBox(height: 8.h),
          if (_lastSynced != null)
            WidgetText(
              text: 'Last synced: ${DateFormat('MMM d, h:mm a').format(_lastSynced!)}',
              fontSize: 11.sp,
              textColor: Colors.white54,
            ),
        ],
      ),
    );
  }

  Widget _buildReadyToAssignCard(double readyToAssign, int uncategorizedCount, bool includeInBudget) {
    final isNegative = readyToAssign < 0;
    // When not in budget mode, label it differently
    final label = includeInBudget ? 'Ready to Assign' : 'Recorded Transactions';
    final sublabel = includeInBudget
        ? null
        : 'Enable "Include in Budget" to track against envelopes';

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: includeInBudget
            ? (isNegative
                ? Colors.orange.withValues(alpha: 0.1)
                : Colors.green.withValues(alpha: 0.08))
            : Colors.grey.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: includeInBudget
              ? (isNegative
                  ? Colors.orange.withValues(alpha: 0.3)
                  : Colors.green.withValues(alpha: 0.3))
              : Colors.grey.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        children: [
          Icon(
            includeInBudget
                ? (isNegative ? Ionicons.warning_outline : Ionicons.checkmark_done_outline)
                : Ionicons.file_tray_outline,
            color: includeInBudget
                ? (isNegative ? Colors.orange : Colors.green)
                : Colors.grey,
            size: 24.sp,
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WidgetText(
                  text: label,
                  fontSize: 12.sp,
                  textColor: Colors.grey,
                ),
                SizedBox(height: 2.h),
                if (includeInBudget)
                  WidgetText(
                    text: formatPeso(readyToAssign.abs()),
                    fontSize: 20.sp,
                    fontWeight: FontWeight.bold,
                    textColor: isNegative ? Colors.orange : Colors.green,
                  )
                else if (sublabel != null)
                  WidgetText(
                    text: sublabel,
                    fontSize: 11.sp,
                    textColor: Colors.grey,
                  ),
              ],
            ),
          ),
          if (uncategorizedCount > 0 && includeInBudget)
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: WidgetText(
                text: '$uncategorizedCount to assign',
                fontSize: 11.sp,
                textColor: Colors.orange,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSendButton() {
    return SizedBox(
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
    );
  }

  Widget _buildSectionHeader(
    String title,
    int count, {
    required IconData icon,
    required Color iconColor,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18.sp, color: iconColor),
        SizedBox(width: 6.w),
        WidgetText(
          text: title,
          fontSize: 15.sp,
          fontWeight: FontWeight.w600,
        ),
        SizedBox(width: 6.w),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(6.r),
          ),
          child: WidgetText(
            text: '$count',
            fontSize: 11.sp,
            textColor: iconColor,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyTransactions() {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 40.h),
      child: Column(
        children: [
          Icon(Ionicons.receipt_outline, size: 48.sp, color: Colors.grey.shade400),
          SizedBox(height: 12.h),
          WidgetText(text: 'No transactions found', fontSize: 14.sp, textColor: Colors.grey),
          SizedBox(height: 4.h),
          WidgetText(
            text: 'Pull to refresh or send a payment to get started',
            fontSize: 12.sp,
            textColor: Colors.grey.shade500,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionTile(UbpTransactionModel tx) {
    final isDebit = tx.isDebit;
    String dateLabel = '';
    try {
      dateLabel = DateFormat('MMM d, y').format(tx.date);
    } catch (_) {}

    return GestureDetector(
      onTap: isDebit ? () => _showCategorizeSheet(tx) : null,
      child: Container(
        margin: EdgeInsets.only(bottom: 8.h),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(
            color: tx.isCategorized
                ? Colors.green.withValues(alpha: 0.25)
                : Theme.of(context).dividerColor.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36.w, height: 36.w,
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
                    text: tx.description,
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w500,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: 2.h),
                  Row(
                    children: [
                      if (dateLabel.isNotEmpty)
                        WidgetText(
                          text: dateLabel,
                          fontSize: 11.sp,
                          textColor: Colors.grey,
                        ),
                      if (tx.isCategorized && tx.envelopeName != null) ...[
                        WidgetText(text: ' · ', fontSize: 11.sp, textColor: Colors.grey),
                        Icon(Ionicons.pricetag_outline, size: 10.sp, color: Colors.green),
                        SizedBox(width: 2.w),
                        WidgetText(
                          text: tx.envelopeName!,
                          fontSize: 11.sp,
                          textColor: Colors.green,
                          fontWeight: FontWeight.w500,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                WidgetText(
                  text: '${isDebit ? '-' : '+'}${formatPeso(tx.amount)}',
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                  textColor: isDebit ? Colors.red : Colors.green,
                ),
                if (isDebit)
                  Padding(
                    padding: EdgeInsets.only(top: 2.h),
                    child: Icon(
                      tx.isCategorized
                          ? Ionicons.checkmark_circle
                          : Ionicons.ellipse_outline,
                      size: 12.sp,
                      color: tx.isCategorized ? Colors.green : Colors.orange,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
