import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/helper/envelope_balance_color.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/services/bank_simulator_service.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/models/transaction_model.dart';
import 'package:spendsmart/models/wallet_model.dart';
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
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  void _showLogExpenseModal(EnvelopeModel envelope) {
    final nameController = TextEditingController();
    final amountController = TextEditingController();
    final openedAt = DateTime.now();
    DateTime selectedDate = openedAt;
    TimeOfDay selectedTime = TimeOfDay.fromDateTime(openedAt);
    WalletModel? selectedWallet;

    double currentAmount() =>
        CurrencyInputFormatter.parse(amountController.text);

    DateTime selectedDateTime() => DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      selectedTime.hour,
      selectedTime.minute,
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (context) {
        final walletsAsync = ref.watch(walletsStreamProvider);

        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final borderColor = isDark ? Colors.grey.shade600 : AppColors.grey;

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
                  left: 20.w,
                  right: 20.w,
                  top: 16.h,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40.w,
                          height: 4.h,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(2.r),
                          ),
                        ),
                      ),
                      SizedBox(height: 16.h),
                      Center(
                        child: WidgetText(
                          text: 'Log Expense',
                          fontSize: 18.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Center(
                        child: WidgetText(
                          text: 'Logging to: ${envelope.name}',
                          fontSize: 12.sp,
                          textColor: Colors.grey,
                        ),
                      ),
                      SizedBox(height: 20.h),
                      WidgetText(
                        text: 'Amount',
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w500,
                      ),
                      SizedBox(height: 8.h),
                      TextField(
                        controller: amountController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [CurrencyInputFormatter()],
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 16.sp,
                        ),
                        decoration: InputDecoration(
                          prefixText: '₱ ',
                          prefixStyle: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 16.sp,
                          ),
                          hintText: '0.00',
                          hintStyle: TextStyle(color: borderColor),
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: borderColor),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderSide: const BorderSide(
                              color: AppColors.primary,
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                        onChanged: (_) => setModalState(() {}),
                      ),
                      if (amountController.text.isNotEmpty &&
                          (!currentAmount().isFinite ||
                              currentAmount() < 0.01 ||
                              currentAmount() > 9999999.99))
                        Padding(
                          padding: EdgeInsets.only(top: 6.h),
                          child: WidgetText(
                            text:
                                'Enter an amount between ₱0.01 and ₱9,999,999.99.',
                            fontSize: 11.sp,
                            textColor: Colors.red,
                          ),
                        ),
                      SizedBox(height: 16.h),
                      WidgetText(
                        text: 'Account',
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w500,
                      ),
                      SizedBox(height: 8.h),
                      walletsAsync.when(
                        data: (wallets) {
                          final budgetWallets = wallets
                              .where((wallet) => wallet.includeInBudget)
                              .toList();
                          if (budgetWallets.isEmpty) {
                            return WidgetText(
                              text:
                                  'No accounts are included in your budget. Enable one in wallet settings to log an expense.',
                              fontSize: 12.sp,
                              textColor: Colors.grey,
                            );
                          }

                          return Wrap(
                            spacing: 8.w,
                            runSpacing: 8.h,
                            children: budgetWallets.map((wallet) {
                              final isSelected =
                                  selectedWallet?.id == wallet.id;
                              return GestureDetector(
                                onTap: () => setModalState(
                                  () => selectedWallet = wallet,
                                ),
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12.w,
                                    vertical: 8.h,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.primary.withValues(
                                            alpha: 0.15,
                                          )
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
                            const WidgetText(text: 'Failed to load accounts'),
                      ),
                      if (selectedWallet != null &&
                          currentAmount().isFinite &&
                          currentAmount() > selectedWallet!.balance)
                        Padding(
                          padding: EdgeInsets.only(top: 8.h),
                          child: WidgetText(
                            text:
                                'Exceeds ${selectedWallet!.name} balance (${formatPeso(selectedWallet!.balance)} available).',
                            fontSize: 11.sp,
                            textColor: Colors.red,
                          ),
                        ),
                      SizedBox(height: 16.h),
                      WidgetText(
                        text: 'Note (optional)',
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w500,
                      ),
                      SizedBox(height: 8.h),
                      TextField(
                        controller: nameController,
                        maxLength: 200,
                        maxLines: 2,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 14.sp,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Add a note...',
                          hintStyle: TextStyle(color: borderColor),
                          counterText: '',
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: borderColor),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderSide: const BorderSide(
                              color: AppColors.primary,
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                        onChanged: (_) => setModalState(() {}),
                      ),
                      SizedBox(height: 16.h),
                      WidgetText(
                        text: 'Date & Time',
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w500,
                      ),
                      SizedBox(height: 8.h),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: selectedDate,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime.now(),
                                );
                                if (picked != null) {
                                  setModalState(() => selectedDate = picked);
                                }
                              },
                              borderRadius: BorderRadius.circular(12.r),
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 12.w,
                                  vertical: 14.h,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(color: borderColor),
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Ionicons.calendar_outline,
                                      size: 18.sp,
                                      color: borderColor,
                                    ),
                                    SizedBox(width: 8.w),
                                    WidgetText(
                                      text:
                                          '${selectedDate.month}/${selectedDate.day}/${selectedDate.year}',
                                      fontSize: 14.sp,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                final picked = await showTimePicker(
                                  context: context,
                                  initialTime: selectedTime,
                                );
                                if (picked == null) return;

                                final proposedDateTime = DateTime(
                                  selectedDate.year,
                                  selectedDate.month,
                                  selectedDate.day,
                                  picked.hour,
                                  picked.minute,
                                );
                                if (proposedDateTime.isAfter(DateTime.now())) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'The expense date and time cannot be in the future.',
                                        ),
                                      ),
                                    );
                                  }
                                  return;
                                }

                                setModalState(() => selectedTime = picked);
                              },
                              borderRadius: BorderRadius.circular(12.r),
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 12.w,
                                  vertical: 14.h,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(color: borderColor),
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Ionicons.time_outline,
                                      size: 18.sp,
                                      color: borderColor,
                                    ),
                                    SizedBox(width: 8.w),
                                    WidgetText(
                                      text: selectedTime.format(context),
                                      fontSize: 14.sp,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 24.h),
                      SizedBox(
                        width: double.infinity,
                        height: 50.h,
                        child: WidgetButton(
                          text: 'Log Expense',
                          onPressed:
                              selectedWallet == null ||
                                  selectedWallet?.includeInBudget != true ||
                                  nameController.text.trim().length > 200 ||
                                  !currentAmount().isFinite ||
                                  currentAmount() < 0.01 ||
                                  currentAmount() > 9999999.99 ||
                                  currentAmount() > selectedWallet!.balance
                              ? null
                              : () async {
                                  final transactionDate = selectedDateTime();
                                  if (transactionDate.isAfter(DateTime.now())) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'The expense date and time cannot be in the future.',
                                        ),
                                      ),
                                    );
                                    return;
                                  }

                                  final wallet = selectedWallet!;
                                  final envelopeService = ref.read(
                                    envelopeServiceProvider,
                                  );
                                  if (envelopeService == null) return;

                                  try {
                                    await envelopeService.recordExpense(
                                      envelopeId: envelope.id,
                                      amount: currentAmount(),
                                      productName:
                                          nameController.text.trim().isEmpty
                                          ? envelope.name
                                          : nameController.text.trim(),
                                      walletId: wallet.id,
                                      walletName: wallet.name,
                                      date: transactionDate,
                                    );
                                    ref.invalidate(
                                      envelopeStreamProvider(envelope.id),
                                    );
                                    await ref.read(
                                      envelopeStreamProvider(
                                        envelope.id,
                                      ).future,
                                    );
                                    if (context.mounted) Navigator.pop(context);
                                  } on ArgumentError catch (error) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            error.message?.toString() ??
                                                'Unable to log this expense.',
                                          ),
                                        ),
                                      );
                                    }
                                  } catch (_) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Unable to log this expense. Please try again.',
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final envelopeAsync = ref.watch(envelopeStreamProvider(widget.envelope.id));
    final envelope = envelopeAsync.value ?? widget.envelope;
    final transactionsAsync = ref.watch(
      transactionsStreamProvider(envelope.id),
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: WidgetText(text: envelope.name, fontWeight: FontWeight.bold),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'edit') {
                showAdjustBudgetModal(context, ref, envelope);
              } else if (value == 'delete') {
                confirmDeleteEnvelope(
                  context,
                  ref,
                  envelope.id,
                  popAfterDelete: true,
                );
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
        onPressed: () => _showLogExpenseModal(envelope),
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
        data: (transactions) {
          // Filter by selected month
          final filtered = transactions.where((tx) {
            return tx.date.year == _selectedMonth.year &&
                tx.date.month == _selectedMonth.month;
          }).toList();

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 16.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 12.h,
                    children: [
                      _buildHeaderCard(isDark, envelope),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const WidgetText(
                            text: "Transaction History",
                            fontWeight: FontWeight.bold,
                          ),
                          _buildMonthSelector(),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (filtered.isEmpty)
                SliverFillRemaining(child: _buildEmptyState())
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 100.h),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final tx = filtered[index];
                      return Padding(
                        padding: EdgeInsets.only(bottom: 8.h),
                        child: ListTile(
                          onTap: () =>
                              _showTransactionDetailModal(tx, envelope),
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
                          trailing: WidgetText(
                            text: "- ${formatPeso(tx.amount)}",
                            textColor: Colors.red,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                    }, childCount: filtered.length),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildMonthSelector() {
    return GestureDetector(
      onTap: () async {
        final now = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: _selectedMonth,
          firstDate: DateTime(2024),
          lastDate: now,
          initialEntryMode: DatePickerEntryMode.calendarOnly,
          helpText: 'Select Month',
        );
        if (picked != null) {
          setState(() {
            _selectedMonth = DateTime(picked.year, picked.month);
          });
        }
      },
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Ionicons.calendar_outline,
              size: 14.sp,
              color: AppColors.primary,
            ),
            SizedBox(width: 6.w),
            WidgetText(
              text: DateFormat('MMM yyyy').format(_selectedMonth),
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              textColor: AppColors.primary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCard(bool isDark, EnvelopeModel envelope) {
    final remaining = envelope.remainingAmount;
    final budget = envelope.budgetAmount;
    final progress = budget > 0 ? (remaining / budget).clamp(0.0, 1.0) : 0.0;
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
            text: formatPeso(remaining),
            textColor: remaining < 0 ? AppColors.red : AppColors.white,
            fontSize: 28.sp,
            fontWeight: FontWeight.bold,
          ),
          if (remaining < 0) ...[
            SizedBox(height: 4.h),
            WidgetText(
              text: "Overspent by ${formatPeso(remaining.abs())}",
              textColor: AppColors.red,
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
              backgroundColor: envelopeRemainingColor(
                remainingAmount: remaining,
                budgetAmount: budget,
              ).withValues(alpha: 0.2),
              valueColor: AlwaysStoppedAnimation<Color>(
                envelopeRemainingColor(
                  remainingAmount: remaining,
                  budgetAmount: budget,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showTransactionDetailModal(dynamic tx, EnvelopeModel envelope) {
    final nameController = TextEditingController(text: tx.productName);
    final amountController = TextEditingController(
      text: tx.amount.toStringAsFixed(2),
    );
    final originalDate = tx.date as DateTime;
    final originalEnvelopeId = (tx.envelopeId as String?) ?? envelope.id;
    final originalWalletId = tx.walletId as String?;
    DateTime selectedDate = DateTime(
      originalDate.year,
      originalDate.month,
      originalDate.day,
    );
    TimeOfDay selectedTime = TimeOfDay.fromDateTime(originalDate);
    bool isEditing = false;
    final isLinkedBankTransaction =
        tx is TransactionModel &&
        (tx.isSimulatorLinkedBankTransaction ||
            tx.source == 'bank' ||
            tx.linkedBankId != null ||
            tx.linkedBankTransactionId != null);

    // Initialize selections from the persisted transaction where available.
    final initialEnvelopes = ref.read(envelopesStreamProvider).value ?? [];
    EnvelopeModel? selectedEnvelope = initialEnvelopes
        .where((envelope) => envelope.id == originalEnvelopeId)
        .firstOrNull;
    selectedEnvelope ??= envelope;

    // Look up the local wallet or linked bank that funded the expense.
    final wallets = ref.read(walletsStreamProvider).value ?? [];
    WalletModel? selectedWallet = originalWalletId == null
        ? null
        : wallets.where((wallet) => wallet.id == originalWalletId).firstOrNull;
    final walletName = tx.walletId != null
        ? wallets
                  .where((w) => w.id == tx.walletId)
                  .map((w) => w.name)
                  .firstOrNull ??
              (tx.walletName != null ? '${tx.walletName} (Deleted)' : 'Unknown')
        : null;
    final linkedBanks = ref.read(linkedBanksStreamProvider).value ?? [];
    final linkedBankName = tx is TransactionModel && tx.linkedBankId != null
        ? linkedBanks
                  .where((bank) => bank.bankId == tx.linkedBankId)
                  .map((bank) => bank.bankName)
                  .firstOrNull ??
              'Linked bank (Unlinked)'
        : null;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final borderColor = isDark ? Colors.grey.shade600 : AppColors.grey;
            final envelopesAsync = ref.watch(envelopesStreamProvider);
            final walletsAsync = ref.watch(walletsStreamProvider);

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 20.w,
                  right: 20.w,
                  top: 16.h,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Handle bar
                      Center(
                        child: Container(
                          width: 40.w,
                          height: 4.h,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(2.r),
                          ),
                        ),
                      ),
                      SizedBox(height: 16.h),

                      // Header with edit toggle
                      Row(
                        children: [
                          Expanded(
                            child: WidgetText(
                              text: isEditing
                                  ? 'Edit Transaction'
                                  : 'Transaction Details',
                              fontSize: 18.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (!isEditing && !isLinkedBankTransaction)
                            IconButton(
                              onPressed: () =>
                                  setModalState(() => isEditing = true),
                              icon: Icon(
                                Ionicons.create_outline,
                                size: 20.sp,
                                color: AppColors.primary,
                              ),
                            ),
                        ],
                      ),
                      if (isLinkedBankTransaction) ...[
                        SizedBox(height: 8.h),
                        const WidgetText(
                          text:
                              'Linked bank transactions cannot be edited here.',
                          fontSize: 12,
                          textColor: Colors.grey,
                        ),
                      ],
                      SizedBox(height: 20.h),

                      // Description / Name
                      WidgetText(
                        text: 'Description',
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w500,
                        textColor: Colors.grey,
                      ),
                      SizedBox(height: 6.h),
                      if (isEditing)
                        TextField(
                          controller: nameController,
                          maxLength: 200,
                          onChanged: (_) => setModalState(() {}),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 16.sp,
                          ),
                          decoration: InputDecoration(
                            hintText: 'What did you buy?',
                            hintStyle: TextStyle(color: borderColor),
                            enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(color: borderColor),
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderSide: const BorderSide(
                                color: AppColors.primary,
                                width: 1.5,
                              ),
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                          ),
                        )
                      else
                        WidgetText(
                          text: tx.productName,
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      SizedBox(height: 16.h),

                      // Amount
                      WidgetText(
                        text: 'Amount',
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w500,
                        textColor: Colors.grey,
                      ),
                      SizedBox(height: 6.h),
                      if (isEditing)
                        TextField(
                          controller: amountController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [CurrencyInputFormatter()],
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 16.sp,
                          ),
                          decoration: InputDecoration(
                            prefixText: '₱ ',
                            prefixStyle: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 16.sp,
                            ),
                            hintText: '0.00',
                            hintStyle: TextStyle(color: borderColor),
                            enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(color: borderColor),
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderSide: const BorderSide(
                                color: AppColors.primary,
                                width: 1.5,
                              ),
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                          ),
                        )
                      else
                        WidgetText(
                          text: "- ${formatPeso(tx.amount)}",
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                          textColor: Colors.red,
                        ),
                      SizedBox(height: 16.h),

                      // Date & time
                      WidgetText(
                        text: isEditing ? 'Date & Time' : 'Date',
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w500,
                        textColor: Colors.grey,
                      ),
                      SizedBox(height: 6.h),
                      if (isEditing)
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: selectedDate,
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime.now(),
                                  );
                                  if (picked == null) return;
                                  final proposed = DateTime(
                                    picked.year,
                                    picked.month,
                                    picked.day,
                                    selectedTime.hour,
                                    selectedTime.minute,
                                  );
                                  if (proposed.isAfter(DateTime.now())) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'The expense date and time cannot be in the future.',
                                          ),
                                        ),
                                      );
                                    }
                                    return;
                                  }
                                  setModalState(() => selectedDate = picked);
                                },
                                borderRadius: BorderRadius.circular(12.r),
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12.w,
                                    vertical: 14.h,
                                  ),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: borderColor),
                                    borderRadius: BorderRadius.circular(12.r),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Ionicons.calendar_outline,
                                        size: 18.sp,
                                        color: borderColor,
                                      ),
                                      SizedBox(width: 8.w),
                                      WidgetText(
                                        text: DateFormat(
                                          'M/d/yyyy',
                                        ).format(selectedDate),
                                        fontSize: 14.sp,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: 12.w),
                            Expanded(
                              child: InkWell(
                                onTap: () async {
                                  final picked = await showTimePicker(
                                    context: context,
                                    initialTime: selectedTime,
                                  );
                                  if (picked == null) return;
                                  final proposed = DateTime(
                                    selectedDate.year,
                                    selectedDate.month,
                                    selectedDate.day,
                                    picked.hour,
                                    picked.minute,
                                  );
                                  if (proposed.isAfter(DateTime.now())) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'The expense date and time cannot be in the future.',
                                          ),
                                        ),
                                      );
                                    }
                                    return;
                                  }
                                  setModalState(() => selectedTime = picked);
                                },
                                borderRadius: BorderRadius.circular(12.r),
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12.w,
                                    vertical: 14.h,
                                  ),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: borderColor),
                                    borderRadius: BorderRadius.circular(12.r),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Ionicons.time_outline,
                                        size: 18.sp,
                                        color: borderColor,
                                      ),
                                      SizedBox(width: 8.w),
                                      WidgetText(
                                        text: selectedTime.format(context),
                                        fontSize: 14.sp,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        WidgetText(
                          text: DateFormat(
                            'EEEE, MMM d, yyyy • h:mm a',
                          ).format(tx.date),
                          fontSize: 14.sp,
                        ),
                      SizedBox(height: 16.h),

                      WidgetText(
                        text: 'Envelope',
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w500,
                        textColor: Colors.grey,
                      ),
                      SizedBox(height: 6.h),
                      if (isEditing)
                        envelopesAsync.when(
                          data: (envelopes) {
                            final spendingEnvelopes = envelopes
                                .where((envelope) => envelope.type != 'bill')
                                .toList();
                            if (selectedEnvelope != null &&
                                !spendingEnvelopes.contains(selectedEnvelope)) {
                              selectedEnvelope = spendingEnvelopes
                                  .where(
                                    (envelope) =>
                                        envelope.id == selectedEnvelope!.id,
                                  )
                                  .firstOrNull;
                            }
                            if (spendingEnvelopes.isEmpty) {
                              return const WidgetText(
                                text: 'No spending envelopes are available.',
                                fontSize: 12,
                                textColor: Colors.grey,
                              );
                            }
                            return Wrap(
                              spacing: 8.w,
                              runSpacing: 8.h,
                              children: spendingEnvelopes.map((envelope) {
                                final isSelected =
                                    selectedEnvelope?.id == envelope.id;
                                return GestureDetector(
                                  onTap: () => setModalState(
                                    () => selectedEnvelope = envelope,
                                  ),
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 12.w,
                                      vertical: 8.h,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? AppColors.primary.withValues(
                                              alpha: 0.15,
                                            )
                                          : Theme.of(context)
                                                .colorScheme
                                                .surfaceContainerHighest,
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
                                          text: envelope.name,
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
                          error: (_, __) => const WidgetText(
                            text: 'Failed to load envelopes',
                          ),
                        )
                      else
                        WidgetText(text: envelope.name, fontSize: 14.sp),
                      SizedBox(height: 16.h),

                      WidgetText(
                        text: walletName != null
                            ? 'Deducted from wallet'
                            : 'Linked bank account',
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w500,
                        textColor: Colors.grey,
                      ),
                      SizedBox(height: 6.h),
                      if (isEditing)
                        walletsAsync.when(
                          data: (availableWallets) {
                            final budgetWallets = availableWallets
                                .where((wallet) => wallet.includeInBudget)
                                .toList();
                            if (selectedWallet != null &&
                                !budgetWallets.contains(selectedWallet)) {
                              selectedWallet = budgetWallets
                                  .where(
                                    (wallet) => wallet.id == selectedWallet!.id,
                                  )
                                  .firstOrNull;
                            }
                            if (budgetWallets.isEmpty) {
                              return const WidgetText(
                                text: 'No wallets are included in your budget.',
                                fontSize: 12,
                                textColor: Colors.grey,
                              );
                            }
                            return Wrap(
                              spacing: 8.w,
                              runSpacing: 8.h,
                              children: budgetWallets.map((wallet) {
                                final isSelected =
                                    selectedWallet?.id == wallet.id;
                                return GestureDetector(
                                  onTap: () => setModalState(
                                    () => selectedWallet = wallet,
                                  ),
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 12.w,
                                      vertical: 8.h,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? AppColors.primary.withValues(
                                              alpha: 0.15,
                                            )
                                          : Theme.of(context)
                                                .colorScheme
                                                .surfaceContainerHighest,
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
                        )
                      else
                        WidgetText(
                          text: walletName ?? linkedBankName ?? 'Unknown',
                          fontSize: 14.sp,
                        ),
                      SizedBox(height: 16.h),

                      SizedBox(height: 24.h),

                      // Action buttons
                      if (isEditing)
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () {
                                  setModalState(() {
                                    isEditing = false;
                                    nameController.text = tx.productName;
                                    amountController.text = tx.amount
                                        .toStringAsFixed(2);
                                    selectedDate = DateTime(
                                      originalDate.year,
                                      originalDate.month,
                                      originalDate.day,
                                    );
                                    selectedTime = TimeOfDay.fromDateTime(
                                      originalDate,
                                    );
                                    selectedEnvelope =
                                        initialEnvelopes
                                            .where(
                                              (envelope) =>
                                                  envelope.id ==
                                                  originalEnvelopeId,
                                            )
                                            .firstOrNull ??
                                        envelope;
                                    selectedWallet = originalWalletId == null
                                        ? null
                                        : wallets
                                              .where(
                                                (wallet) =>
                                                    wallet.id ==
                                                    originalWalletId,
                                              )
                                              .firstOrNull;
                                  });
                                },
                                style: OutlinedButton.styleFrom(
                                  padding: EdgeInsets.symmetric(vertical: 14.h),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12.r),
                                  ),
                                ),
                                child: const Text('Cancel'),
                              ),
                            ),
                            SizedBox(width: 12.w),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () async {
                                  final newName = nameController.text.trim();
                                  final newAmount =
                                      CurrencyInputFormatter.parse(
                                        amountController.text,
                                      );
                                  final selectedDateTime = DateTime(
                                    selectedDate.year,
                                    selectedDate.month,
                                    selectedDate.day,
                                    selectedTime.hour,
                                    selectedTime.minute,
                                  );
                                  final scaffoldMessenger =
                                      ScaffoldMessenger.of(context);

                                  if (newName.isEmpty ||
                                      newName.length > 200 ||
                                      !newAmount.isFinite ||
                                      newAmount < 0.01 ||
                                      newAmount > 9999999.99 ||
                                      selectedEnvelope == null ||
                                      selectedWallet == null ||
                                      selectedDateTime.isAfter(
                                        DateTime.now(),
                                      )) {
                                    scaffoldMessenger.showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Enter a description (1–200 characters), an amount from ₱0.01 to ₱9,999,999.99, a spending envelope, a budget wallet, and a non-future date.',
                                        ),
                                      ),
                                    );
                                    return;
                                  }

                                  final service = ref.read(
                                    envelopeServiceProvider,
                                  );
                                  if (service == null) return;

                                  try {
                                    await service.updateTransaction(
                                      transactionId: tx.id,
                                      envelopeId: selectedEnvelope!.id,
                                      walletId: selectedWallet!.id,
                                      walletName: selectedWallet!.name,
                                      amount: newAmount,
                                      productName: newName,
                                      date: selectedDateTime,
                                    );

                                    if (!context.mounted) return;
                                    Navigator.pop(context);
                                    scaffoldMessenger.showSnackBar(
                                      const SnackBar(
                                        content: Text('Transaction updated'),
                                      ),
                                    );
                                  } catch (e) {
                                    scaffoldMessenger.showSnackBar(
                                      SnackBar(
                                        content: Text('Failed to update: $e'),
                                      ),
                                    );
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  padding: EdgeInsets.symmetric(vertical: 14.h),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12.r),
                                  ),
                                ),
                                child: const Text('Save'),
                              ),
                            ),
                          ],
                        )
                      else
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(context);
                              _confirmDeleteTransaction(tx, envelope);
                            },
                            icon: const Icon(
                              Ionicons.trash_outline,
                              color: Colors.red,
                              size: 18,
                            ),
                            label: const Text(
                              'Delete Transaction',
                              style: TextStyle(color: Colors.red),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.symmetric(vertical: 14.h),
                              side: const BorderSide(color: Colors.red),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                            ),
                          ),
                        ),
                      SizedBox(height: 8.h),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _confirmDeleteTransaction(dynamic tx, EnvelopeModel envelope) async {
    final isLinkedBankTransaction =
        tx is TransactionModel && tx.isSimulatorLinkedBankTransaction;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          isLinkedBankTransaction
              ? 'Remove Linked Bank Record?'
              : 'Delete Transaction',
        ),
        content: Text(
          isLinkedBankTransaction
              ? 'Remove "${tx.productName}" for ${formatPeso(tx.amount)} from this envelope? '
                    'Only the envelope record will be deleted. Your linked bank account balance will not change, and the bank transaction will become uncategorized.'
              : 'Delete "${tx.productName}" for ${formatPeso(tx.amount)}? '
                    'The envelope balance will be reverted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(isLinkedBankTransaction ? 'Remove' : 'Delete'),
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
        envelopeId: envelope.id,
        amount: tx.amount,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isLinkedBankTransaction
                  ? 'Linked bank record removed and transaction uncategorized.'
                  : 'Transaction deleted. Balance reverted.',
            ),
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
