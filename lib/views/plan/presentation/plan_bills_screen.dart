import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/helper/date_formatter.dart';
import 'package:spendsmart/common/helper/envelope_balance_color.dart';
import 'package:spendsmart/common/widgets/month_filter.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/models/wallet_model.dart';
import 'package:spendsmart/models/wallet_transaction_model.dart';
import 'package:spendsmart/providers/balance_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/providers/wallet_provider.dart';

class PlanBillsScreen extends ConsumerStatefulWidget {
  const PlanBillsScreen({super.key});

  @override
  ConsumerState<PlanBillsScreen> createState() => _PlanBillsScreenState();
}

class _PlanBillsScreenState extends ConsumerState<PlanBillsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late DateTime _selectedMonth;
  var _activeTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this)
      ..addListener(_handleTabChange);
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month);
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(_handleTabChange)
      ..dispose();
    super.dispose();
  }

  void _handleTabChange() {
    if (mounted && _activeTabIndex != _tabController.index) {
      setState(() => _activeTabIndex = _tabController.index);
    }
  }

  Future<void> _selectMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedMonth,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      helpText: 'Select Bill Month',
    );
    if (picked != null && mounted) {
      setState(() => _selectedMonth = DateTime(picked.year, picked.month));
    }
  }

  bool _isInSelectedMonth(DateTime date) {
    return date.year == _selectedMonth.year &&
        date.month == _selectedMonth.month;
  }

  Widget _buildClassificationSelector(
    BuildContext context, {
    required String selectedClassification,
    required ValueChanged<String> onSelected,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const WidgetText(text: 'Type', fontWeight: FontWeight.bold),
        SizedBox(height: 8.h),
        Row(
          children: ['needs', 'wants'].map((classification) {
            final isSelected = selectedClassification == classification;
            final isNeeds = classification == 'needs';
            return Expanded(
              child: GestureDetector(
                onTap: () => onSelected(classification),
                child: Container(
                  margin: EdgeInsets.symmetric(horizontal: 4.w),
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primary
                        : Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isNeeds
                            ? Ionicons.shield_checkmark_outline
                            : Ionicons.heart_outline,
                        size: 16.sp,
                        color: isSelected ? Colors.white : Colors.grey,
                      ),
                      SizedBox(width: 6.w),
                      WidgetText(
                        text: isNeeds ? 'Needs' : 'Wants',
                        textColor: isSelected ? Colors.white : null,
                        fontSize: 13.sp,
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  void _showCreateBillEnvelopeModal() {
    final amountController = TextEditingController();
    final nameController = TextEditingController();
    DateTime? selectedDueDate;
    var isRecurringBill = false;
    var selectedClassification = 'needs';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final unallocated = ref.watch(unallocatedBalanceProvider);

            return Padding(
              padding: EdgeInsets.only(
                left: 20.w,
                right: 20.w,
                top: 20.h,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WidgetText(
                      text: "Add Bill",
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                    ),
                    SizedBox(height: 4.h),
                    WidgetText(
                      text:
                          "Set a budget for this bill. When paid, any remaining amount goes back to Ready to Assign.",
                      fontSize: 12.sp,
                      textColor: Colors.grey,
                    ),
                    SizedBox(height: 16.h),

                    // Ready to Assign balance
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: 12.w,
                        vertical: 10.h,
                      ),
                      decoration: BoxDecoration(
                        color: unallocated > 0
                            ? AppColors.primary.withValues(alpha: 0.08)
                            : Colors.red.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(
                          color: unallocated > 0
                              ? AppColors.primary.withValues(alpha: 0.3)
                              : Colors.red.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Ionicons.wallet_outline,
                            size: 18.sp,
                            color: unallocated > 0
                                ? AppColors.primary
                                : Colors.red,
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                WidgetText(
                                  text: 'Ready to Assign',
                                  fontSize: 11.sp,
                                  textColor: Colors.grey,
                                ),
                                WidgetText(
                                  text: formatPeso(unallocated),
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.bold,
                                  textColor: unallocated > 0
                                      ? AppColors.primary
                                      : Colors.red,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 16.h),

                    // Name field
                    WidgetTextField(
                      controller: nameController,
                      hintText: 'Bill name (e.g. Water, Electric, Internet)',
                      iconData: Ionicons.receipt_outline,
                      onChanged: (_) => setModalState(() {}),
                    ),
                    SizedBox(height: 16.h),

                    _buildClassificationSelector(
                      context,
                      selectedClassification: selectedClassification,
                      onSelected: (classification) => setModalState(
                        () => selectedClassification = classification,
                      ),
                    ),
                    SizedBox(height: 16.h),

                    // Amount field
                    WidgetTextField(
                      controller: amountController,
                      hintText: 'Estimated budget (e.g. 1500)',
                      prefixText: "₱ ",
                      inputFormatters: [CurrencyInputFormatter()],
                      keyboardType: TextInputType.number,
                      iconData: Ionicons.cash_outline,
                      onChanged: (_) => setModalState(() {}),
                      maxValue: 999999999,
                    ),
                    SizedBox(height: 16.h),

                    Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                      child: SwitchListTile(
                        secondary: Icon(
                          Ionicons.repeat_outline,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                        title: const WidgetText(
                          text: 'Repeat monthly',
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                        subtitle: const WidgetText(
                          text:
                              'Create a new bill every month on the due date.',
                          fontSize: 11,
                          textColor: Colors.grey,
                        ),
                        value: isRecurringBill,
                        activeThumbColor: AppColors.white,
                        onChanged: (value) =>
                            setModalState(() => isRecurringBill = value),
                      ),
                    ),
                    SizedBox(height: 8.h),

                    // Due date picker
                    GestureDetector(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDueDate ?? DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030),
                          helpText: 'Select Due Date',
                        );
                        if (picked != null) {
                          setModalState(() => selectedDueDate = picked);
                        }
                      },
                      child: Container(
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(
                          horizontal: 14.w,
                          vertical: 14.h,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12.r),
                          border: Border.all(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                ? Colors.grey.shade600
                                : Colors.grey.shade400,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Ionicons.calendar_outline,
                              size: 20.sp,
                              color: selectedDueDate != null
                                  ? AppColors.primary
                                  : Colors.grey,
                            ),
                            SizedBox(width: 12.w),
                            WidgetText(
                              text: selectedDueDate != null
                                  ? 'Due: ${formatDate(selectedDueDate!)}'
                                  : 'Set due date (optional)',
                              fontSize: 14.sp,
                              textColor: selectedDueDate != null
                                  ? null
                                  : Colors.grey,
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: 20.h),

                    // Save button
                    WidgetButton(
                      text: 'Create Bill',
                      onPressed:
                          (nameController.text.trim().isEmpty ||
                              amountController.text.isEmpty ||
                              (isRecurringBill && selectedDueDate == null))
                          ? null
                          : () async {
                              final amount = CurrencyInputFormatter.parse(
                                amountController.text,
                              );
                              if (amount <= 0) return;

                              if (amount > unallocated) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Insufficient Ready to Assign balance.',
                                    ),
                                  ),
                                );
                                return;
                              }

                              final name = nameController.text.trim();
                              final service = ref.read(envelopeServiceProvider);
                              if (service != null) {
                                await service.addEnvelopeFromReadyToAssign(
                                  name: name,
                                  amount: amount,
                                  type: 'bill',
                                  category: 'Bills',
                                  classification: selectedClassification,
                                  resetPeriod: 'monthly',
                                  dueDate: selectedDueDate,
                                  isRecurringBill: isRecurringBill,
                                );
                                if (context.mounted) Navigator.pop(context);
                              }
                            },
                    ),
                    SizedBox(height: 8.h),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showMarkAsPaidModal(EnvelopeModel envelope) {
    final amountController = TextEditingController();
    WalletModel? selectedWallet;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
      ),
      builder: (context) {
        final walletsAsync = ref.watch(walletsStreamProvider);

        return StatefulBuilder(
          builder: (context, setModalState) => Padding(
            padding: EdgeInsets.only(
              left: 20.w,
              right: 20.w,
              top: 20.h,
              bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WidgetText(
                    text: "Pay ${envelope.name}",
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                  ),
                  SizedBox(height: 4.h),
                  WidgetText(
                    text:
                        "Enter the actual amount and choose which wallet to deduct from.",
                    fontSize: 12.sp,
                    textColor: Colors.grey,
                  ),
                  SizedBox(height: 12.h),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 12.w,
                      vertical: 10.h,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        WidgetText(
                          text: 'Budgeted',
                          fontSize: 12.sp,
                          textColor: Colors.grey,
                        ),
                        WidgetText(
                          text: formatPeso(envelope.budgetAmount),
                          fontSize: 14.sp,
                          fontWeight: FontWeight.bold,
                          textColor: AppColors.primary,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 16.h),
                  WidgetTextField(
                    controller: amountController,
                    hintText: 'Actual amount paid',
                    prefixText: "₱ ",
                    inputFormatters: [CurrencyInputFormatter()],
                    keyboardType: TextInputType.number,
                    iconData: Ionicons.cash_outline,
                    onChanged: (_) => setModalState(() {}),
                  ),
                  SizedBox(height: 16.h),

                  // Wallet selection
                  const WidgetText(
                    text: "Deduct from",
                    fontWeight: FontWeight.w500,
                  ),
                  SizedBox(height: 8.h),
                  walletsAsync.when(
                    data: (wallets) {
                      final budgetWallets = wallets
                          .where((w) => w.includeInBudget)
                          .toList();
                      return Wrap(
                        spacing: 8.w,
                        runSpacing: 8.h,
                        children: budgetWallets.map((wallet) {
                          final isSelected = selectedWallet?.id == wallet.id;
                          return GestureDetector(
                            onTap: () =>
                                setModalState(() => selectedWallet = wallet),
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
                                    size: 18.sp,
                                    color: isSelected
                                        ? AppColors.primary
                                        : Colors.grey,
                                  ),
                                  SizedBox(width: 6.w),
                                  WidgetText(
                                    text: wallet.name,
                                    fontSize: 12.sp,
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    textColor: isSelected
                                        ? AppColors.primary
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      );
                    },
                    loading: () => const CircularProgressIndicator(),
                    error: (_, __) =>
                        const WidgetText(text: 'Failed to load wallets'),
                  ),
                  SizedBox(height: 20.h),
                  WidgetButton(
                    text: 'Confirm Payment',
                    onPressed:
                        (selectedWallet == null ||
                            amountController.text.isEmpty)
                        ? null
                        : () async {
                            final paidAmount = CurrencyInputFormatter.parse(
                              amountController.text,
                            );
                            if (paidAmount <= 0) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Enter a valid amount.'),
                                ),
                              );
                              return;
                            }

                            if (paidAmount > envelope.budgetAmount) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Amount exceeds the budgeted amount.',
                                  ),
                                ),
                              );
                              return;
                            }

                            final envelopeService = ref.read(
                              envelopeServiceProvider,
                            );
                            if (envelopeService == null) return;

                            await envelopeService.recordBillPayment(
                              envelopeId: envelope.id,
                              walletId: selectedWallet!.id,
                              amount: paidAmount,
                              description: 'Bill: ${envelope.name}',
                              date: DateTime.now(),
                            );

                            if (context.mounted) Navigator.pop(context);
                          },
                  ),
                  SizedBox(height: 8.h),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _confirmDelete(EnvelopeModel envelope) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        title: const WidgetText(
          text: 'Delete Bill',
          fontWeight: FontWeight.bold,
        ),
        content: WidgetText(
          text: envelope.remainingAmount <= 0
              ? 'Delete "${envelope.name}"? The payment will be reversed and the amount refunded to your wallet.'
              : 'Delete "${envelope.name}"? The remaining budget will return to Ready to Assign.',
          fontSize: 13.sp,
          textColor: Colors.grey,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(context);

              final envelopeService = ref.read(envelopeServiceProvider);
              final walletService = ref.read(walletServiceProvider);
              if (envelopeService == null) return;

              // If this was a paid bill, revert the wallet transaction
              if (envelope.paidFromWalletId != null &&
                  envelope.paidWalletTransactionId != null &&
                  walletService != null) {
                await walletService.deleteTransaction(
                  walletId: envelope.paidFromWalletId!,
                  transactionId: envelope.paidWalletTransactionId!,
                  type: WalletTransactionType.expense,
                  amount: envelope.budgetAmount,
                );
              }

              // Delete the envelope
              await envelopeService.deleteEnvelope(envelope.id);
            },
            child: const WidgetText(text: 'Delete', textColor: Colors.white),
          ),
        ],
      ),
    );
  }

  void _showEditBillModal(EnvelopeModel envelope) {
    final nameController = TextEditingController(text: envelope.name);
    final amountController = TextEditingController(
      text: envelope.budgetAmount > 0
          ? envelope.budgetAmount.toStringAsFixed(0)
          : '',
    );
    DateTime? selectedDueDate = envelope.dueDate;
    final normalizedClassification = envelope.classification
        .trim()
        .toLowerCase();
    var selectedClassification = normalizedClassification == 'wants'
        ? 'wants'
        : 'needs';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) => Padding(
            padding: EdgeInsets.only(
              left: 20.w,
              right: 20.w,
              top: 20.h,
              bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WidgetText(
                    text: "Edit Bill",
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                  ),
                  SizedBox(height: 16.h),

                  // Name field
                  WidgetTextField(
                    controller: nameController,
                    hintText: 'Bill name',
                    iconData: Ionicons.receipt_outline,
                    onChanged: (_) => setModalState(() {}),
                  ),
                  SizedBox(height: 12.h),

                  // Amount field
                  WidgetTextField(
                    controller: amountController,
                    hintText: 'Budget amount',
                    prefixText: "₱ ",
                    inputFormatters: [CurrencyInputFormatter()],
                    keyboardType: TextInputType.number,
                    iconData: Ionicons.cash_outline,
                    onChanged: (_) => setModalState(() {}),
                    maxValue: 999999999,
                  ),
                  SizedBox(height: 16.h),

                  _buildClassificationSelector(
                    context,
                    selectedClassification: selectedClassification,
                    onSelected: (classification) => setModalState(
                      () => selectedClassification = classification,
                    ),
                  ),
                  SizedBox(height: 16.h),

                  // Due date picker
                  GestureDetector(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDueDate ?? DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2030),
                        helpText: 'Select Due Date',
                      );
                      if (picked != null) {
                        setModalState(() => selectedDueDate = picked);
                      }
                    },
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: 14.w,
                        vertical: 14.h,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(
                          color:
                              Theme.of(this.context).brightness ==
                                  Brightness.dark
                              ? Colors.grey.shade600
                              : Colors.grey.shade400,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Ionicons.calendar_outline,
                            size: 20.sp,
                            color: selectedDueDate != null
                                ? AppColors.primary
                                : Colors.grey,
                          ),
                          SizedBox(width: 12.w),
                          WidgetText(
                            text: selectedDueDate != null
                                ? 'Due: ${formatDate(selectedDueDate!)}'
                                : 'Set due date (optional)',
                            fontSize: 14.sp,
                            textColor: selectedDueDate != null
                                ? null
                                : Colors.grey,
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 20.h),

                  // Save button
                  WidgetButton(
                    text: 'Save Changes',
                    onPressed: nameController.text.trim().isEmpty
                        ? null
                        : () async {
                            final name = nameController.text.trim();
                            final amount = CurrencyInputFormatter.parse(
                              amountController.text,
                            );

                            final service = ref.read(envelopeServiceProvider);
                            if (service == null) return;

                            await service.updateEnvelopeDetails(
                              id: envelope.id,
                              name: name,
                              type: 'bill',
                              classification: selectedClassification,
                            );

                            // Update budget if changed
                            if (amount > 0 && amount != envelope.budgetAmount) {
                              final diff = amount - envelope.budgetAmount;
                              await service.updateEnvelopeBudget(
                                id: envelope.id,
                                newBudget: amount,
                                newRemaining: envelope.remainingAmount + diff,
                              );
                            }

                            // Update due date
                            if (selectedDueDate != envelope.dueDate) {
                              await FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(FirebaseAuth.instance.currentUser?.uid)
                                  .collection('envelopes')
                                  .doc(envelope.id)
                                  .update({
                                    'dueDate': selectedDueDate
                                        ?.toIso8601String(),
                                  });
                            }

                            if (context.mounted) Navigator.pop(context);
                          },
                  ),
                  SizedBox(height: 8.h),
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
    final envelopesAsync = ref.watch(envelopesStreamProvider);

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: const WidgetText(text: 'Bills', fontWeight: FontWeight.bold),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primary,
          labelColor: AppColors.primary,
          unselectedLabelColor: Colors.grey,
          labelStyle: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600),
          unselectedLabelStyle: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.normal,
          ),
          tabs: const [
            Tab(text: 'Pending'),
            Tab(text: 'Overdue'),
            Tab(text: 'Completed'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateBillEnvelopeModal,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Ionicons.add, size: 18),
        label: const Text('Add Bill'),
      ),
      body: envelopesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (envelopes) {
          final allBillEnvelopes = envelopes
              .where((envelope) => envelope.type == 'bill')
              .toList();

          if (allBillEnvelopes.isEmpty) {
            return _buildEmptyState();
          }

          final billEnvelopes = allBillEnvelopes
              .where((envelope) => _isInSelectedMonth(envelope.createdAt))
              .toList();

          // Pending: still has remaining budget (not yet paid)
          final pendingBills = billEnvelopes
              .where((e) => e.remainingAmount > 0)
              .toList();

          // Completed: fully paid (remaining == 0 and budget was used)
          final completedBills = billEnvelopes
              .where((e) => e.remainingAmount <= 0 && e.budgetAmount > 0)
              .toList();

          // Overdue: unpaid bills with a due date before today, across all months.
          final today = DateUtils.dateOnly(DateTime.now());
          final overdueBills =
              allBillEnvelopes
                  .where(
                    (e) =>
                        e.remainingAmount > 0 &&
                        e.dueDate != null &&
                        DateUtils.dateOnly(e.dueDate!).isBefore(today),
                  )
                  .toList()
                ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
          final overdueBillsByMonth = <DateTime, List<EnvelopeModel>>{};
          for (final bill in overdueBills) {
            final dueDate = bill.dueDate!;
            final dueMonth = DateTime(dueDate.year, dueDate.month);
            overdueBillsByMonth.putIfAbsent(dueMonth, () => []).add(bill);
          }

          return Column(
            children: [
              if (_activeTabIndex != 1)
                MonthFilter(selectedMonth: _selectedMonth, onTap: _selectMonth),
              // Tab content
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Pending tab
                    pendingBills.isEmpty
                        ? _buildTabEmptyState(
                            icon: Ionicons.receipt_outline,
                            title: 'No pending bills',
                            subtitle: 'All bills are paid this month!',
                          )
                        : ListView.builder(
                            padding: EdgeInsets.all(16.w),
                            itemCount: pendingBills.length,
                            itemBuilder: (context, index) => _buildBillCard(
                              pendingBills[index],
                              isPending: true,
                            ),
                          ),
                    // Overdue tab
                    overdueBills.isEmpty
                        ? _buildTabEmptyState(
                            icon: Ionicons.alert_circle_outline,
                            title: 'No overdue bills',
                            subtitle: 'You are all caught up on your bills.',
                          )
                        : ListView(
                            padding: EdgeInsets.all(16.w),
                            children: overdueBillsByMonth.entries.expand((
                              entry,
                            ) {
                              return [
                                Container(
                                  width: double.infinity,
                                  margin: EdgeInsets.only(bottom: 10.h),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 14.w,
                                    vertical: 12.h,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(12.r),
                                  ),
                                  child: WidgetText(
                                    text: DateFormat(
                                      'MMMM yyyy',
                                    ).format(entry.key),
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                ...entry.value.map(
                                  (bill) =>
                                      _buildBillCard(bill, isPending: true),
                                ),
                              ];
                            }).toList(),
                          ),
                    // Completed tab
                    completedBills.isEmpty
                        ? _buildTabEmptyState(
                            icon: Ionicons.checkmark_done_circle_outline,
                            title: 'No completed bills',
                            subtitle:
                                'Bills will appear here once you mark them as paid.',
                          )
                        : ListView.builder(
                            padding: EdgeInsets.all(16.w),
                            itemCount: completedBills.length,
                            itemBuilder: (context, index) => _buildBillCard(
                              completedBills[index],
                              isPending: false,
                            ),
                          ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Ionicons.receipt_outline,
              size: 80.sp,
              color: Colors.grey.shade400,
            ),
            SizedBox(height: 16.h),
            WidgetText(
              text: 'No bills yet',
              fontSize: 18.sp,
              fontWeight: FontWeight.w600,
            ),
            SizedBox(height: 8.h),
            WidgetText(
              text:
                  'Add your monthly bills like Water, Electric, or Internet. Set a budget and mark them as paid when due.',
              fontSize: 13.sp,
              textColor: Colors.grey,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 64.sp, color: Colors.grey.shade400),
            SizedBox(height: 16.h),
            WidgetText(
              text: title,
              fontSize: 18.sp,
              fontWeight: FontWeight.w600,
            ),
            SizedBox(height: 8.h),
            WidgetText(
              text: subtitle,
              fontSize: 13.sp,
              textColor: Colors.grey,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBillCard(EnvelopeModel envelope, {required bool isPending}) {
    final progress = envelope.budgetAmount > 0
        ? ((envelope.budgetAmount - envelope.remainingAmount) /
                  envelope.budgetAmount)
              .clamp(0.0, 1.0)
        : 0.0;
    final isWants = envelope.classification.trim().toLowerCase() == 'wants';
    final classificationLabel = isWants ? 'Wants' : 'Needs';

    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: isPending
            ? Theme.of(context).cardColor
            : Colors.green.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: isPending
              ? Theme.of(context).colorScheme.outlineVariant
              : Colors.green.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(10.w),
                decoration: BoxDecoration(
                  color: isPending
                      ? AppColors.primary.withValues(alpha: 0.1)
                      : Colors.green.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isPending
                      ? Ionicons.receipt_outline
                      : Ionicons.checkmark_done,
                  color: isPending ? AppColors.primary : Colors.green,
                  size: 20.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WidgetText(
                      text: envelope.name,
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                    ),
                    SizedBox(height: 4.h),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 6.w,
                        vertical: 2.h,
                      ),
                      decoration: BoxDecoration(
                        color: (isWants ? Colors.orange : AppColors.primary)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isWants
                                ? Ionicons.heart_outline
                                : Ionicons.shield_checkmark_outline,
                            size: 11.sp,
                            color: isWants ? Colors.orange : AppColors.primary,
                          ),
                          SizedBox(width: 4.w),
                          WidgetText(
                            text: classificationLabel,
                            fontSize: 10.sp,
                            fontWeight: FontWeight.w600,
                            textColor: isWants
                                ? Colors.orange
                                : AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 4.h),
                    WidgetText(
                      text: isPending
                          ? 'Budget: ${formatPeso(envelope.budgetAmount)}'
                          : 'Paid: ${formatPeso(envelope.budgetAmount)}',
                      fontSize: 12.sp,
                      textColor: isPending ? Colors.grey : Colors.green,
                    ),
                    if (isPending && envelope.dueDate != null) ...[
                      SizedBox(height: 2.h),
                      WidgetText(
                        text:
                            DateUtils.dateOnly(
                              envelope.dueDate!,
                            ).isBefore(DateUtils.dateOnly(DateTime.now()))
                            ? 'Overdue: ${formatDate(envelope.dueDate!)}'
                            : 'Due: ${formatDate(envelope.dueDate!)}',
                        fontSize: 11.sp,
                        textColor:
                            DateUtils.dateOnly(
                              envelope.dueDate!,
                            ).isBefore(DateUtils.dateOnly(DateTime.now()))
                            ? Colors.red
                            : Colors.orange,
                      ),
                    ],
                    if (!isPending) ...[
                      if (envelope.paidAt != null) ...[
                        SizedBox(height: 2.h),
                        WidgetText(
                          text: 'Paid on: ${formatDate(envelope.paidAt!)}',
                          fontSize: 11.sp,
                          textColor: Colors.green,
                        ),
                      ],
                      if (envelope.dueDate != null) ...[
                        SizedBox(height: 2.h),
                        WidgetText(
                          text: 'Due: ${formatDate(envelope.dueDate!)}',
                          fontSize: 11.sp,
                          textColor: Colors.grey,
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              // Edit & Delete buttons
              if (isPending)
                IconButton(
                  onPressed: () => _showEditBillModal(envelope),
                  icon: Icon(
                    Ionicons.create_outline,
                    size: 18.sp,
                    color: Colors.grey,
                  ),
                  tooltip: 'Edit',
                ),
              IconButton(
                onPressed: () => _confirmDelete(envelope),
                icon: Icon(
                  Ionicons.trash_outline,
                  size: 18.sp,
                  color: Colors.grey,
                ),
                tooltip: 'Delete',
              ),
            ],
          ),
          SizedBox(height: 12.h),

          // Progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(6.r),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6.h,
              backgroundColor: isPending
                  ? envelopeRemainingColor(
                      remainingAmount: envelope.remainingAmount,
                      budgetAmount: envelope.budgetAmount,
                    ).withValues(alpha: 0.2)
                  : Colors.green.withValues(alpha: 0.15),
              valueColor: AlwaysStoppedAnimation<Color>(
                isPending
                    ? envelopeRemainingColor(
                        remainingAmount: envelope.remainingAmount,
                        budgetAmount: envelope.budgetAmount,
                      )
                    : Colors.green,
              ),
            ),
          ),
          SizedBox(height: 8.h),

          // Budget info
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              WidgetText(
                text: isPending
                    ? '${formatPeso(envelope.remainingAmount)} remaining'
                    : 'Completed',
                fontSize: 12.sp,
                textColor: isPending ? AppColors.primary : Colors.green,
                fontWeight: FontWeight.w500,
              ),
              if (!isPending)
                WidgetText(
                  text: formatPeso(envelope.budgetAmount),
                  fontSize: 12.sp,
                  textColor: Colors.grey,
                ),
            ],
          ),

          // Mark as Paid button (only for pending)
          if (isPending) ...[
            SizedBox(height: 12.h),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _showMarkAsPaidModal(envelope),
                icon: Icon(Ionicons.checkmark_circle_outline, size: 18.sp),
                label: const Text('Mark as Paid'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
