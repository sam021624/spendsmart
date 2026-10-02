import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/models/wallet_model.dart';
import 'package:spendsmart/models/wallet_transaction_model.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/providers/wallet_provider.dart';

/// Displays wallet name, current balance, and a chronological list of
/// wallet transactions ordered by date descending.
/// Reactively updates when new transactions arrive via the stream.
class WalletDetailScreen extends ConsumerStatefulWidget {
  const WalletDetailScreen({super.key, required this.wallet});

  final WalletModel wallet;

  @override
  ConsumerState<WalletDetailScreen> createState() => _WalletDetailScreenState();
}

class _WalletDetailScreenState extends ConsumerState<WalletDetailScreen> {
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  /// null = All, income = Income only, expense = Expense only, 'bill' = Bills only
  WalletTransactionType? _typeFilter;
  bool _billsOnly = false;

  WalletModel get wallet => widget.wallet;

  @override
  Widget build(BuildContext context) {
    final transactionsAsync = ref.watch(walletTransactionsProvider(wallet.id));
    final envelopes =
        ref.watch(envelopesStreamProvider).value ?? const <EnvelopeModel>[];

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
              loading: () => const Center(child: CircularProgressIndicator()),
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

                // Filter by selected month
                final filtered = transactions.where((tx) {
                  final matchesMonth =
                      tx.date.year == _selectedMonth.year &&
                      tx.date.month == _selectedMonth.month;
                  final matchesType = _billsOnly
                      ? tx.operationType == 'billPayment'
                      : (_typeFilter == null || tx.type == _typeFilter);
                  return matchesMonth && matchesType;
                }).toList();

                // Sort by date descending
                filtered.sort((a, b) => b.date.compareTo(a.date));

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Month selector
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16.w,
                        vertical: 8.h,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          WidgetText(
                            text: 'Transactions',
                            fontSize: 14.sp,
                            fontWeight: FontWeight.bold,
                          ),
                          _buildMonthSelector(),
                        ],
                      ),
                    ),
                    // Type filter chips
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16.w),
                      child: _buildTypeFilterChips(),
                    ),
                    SizedBox(height: 8.h),
                    Expanded(
                      child: filtered.isEmpty
                          ? Center(
                              child: WidgetText(
                                text:
                                    'No transactions for ${DateFormat('MMMM yyyy').format(_selectedMonth)}',
                                fontSize: 13.sp,
                                textColor: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            )
                          : ListView.separated(
                              padding: EdgeInsets.symmetric(
                                horizontal: 16.w,
                                vertical: 4.h,
                              ),
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) =>
                                  SizedBox(height: 4.h),
                              itemBuilder: (context, index) {
                                final tx = filtered[index];
                                return _buildTransactionRow(
                                  context,
                                  ref,
                                  tx,
                                  envelopes,
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ─── Type Filter Chips ───────────────────────────────────────────────────

  Widget _buildTypeFilterChips() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? Colors.grey.shade600 : Colors.grey.shade400;

    // label, typeFilter value, billsOnly flag
    final options = <({String label, WalletTransactionType? type, bool bills})>[
      (label: 'All',      type: null,                            bills: false),
      (label: 'Income',   type: WalletTransactionType.income,    bills: false),
      (label: 'Expenses', type: WalletTransactionType.expense,   bills: false),
      (label: 'Bills',    type: WalletTransactionType.expense,   bills: true),
    ];

    return Wrap(
      spacing: 8.w,
      runSpacing: 8.h,
      children: options.map((option) {
        final isSelected = _billsOnly == option.bills &&
            _typeFilter == option.type;
        return GestureDetector(
          onTap: () => setState(() {
            _typeFilter = option.type;
            _billsOnly = option.bills;
          }),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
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
              text: option.label,
              fontSize: 12.sp,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              textColor: isSelected ? Colors.white : null,
            ),
          ),
        );
      }).toList(),
    );
  }

  // ─── Balance Header ──────────────────────────────────────────────────────

  Widget _buildMonthSelector() {
    final colorScheme = Theme.of(context).colorScheme;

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
          color: colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Ionicons.calendar_outline,
              size: 14.sp,
              color: colorScheme.onPrimaryContainer,
            ),
            SizedBox(width: 6.w),
            WidgetText(
              text: DateFormat('MMM yyyy').format(_selectedMonth),
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              textColor: colorScheme.onPrimaryContainer,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBalanceHeader(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 20.h),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(16.r)),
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
                    text: '${wallet.interestRate!.toStringAsFixed(2)}% p.a.',
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w500,
                    textColor: Theme.of(context).colorScheme.onPrimaryContainer,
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
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Ionicons.receipt_outline,
            size: 56.sp,
            color: colorScheme.onSurfaceVariant,
          ),
          SizedBox(height: 12.h),
          WidgetText(
            text: 'No transactions yet',
            fontSize: 15.sp,
            fontWeight: FontWeight.w500,
            textColor: colorScheme.onSurfaceVariant,
          ),
          SizedBox(height: 4.h),
          WidgetText(
            text: 'Transactions will appear here once recorded.',
            fontSize: 12.sp,
            textColor: colorScheme.onSurfaceVariant,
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
    List<EnvelopeModel> envelopes,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final isIncome = transaction.type == WalletTransactionType.income;
    final icon = isIncome
        ? Ionicons.arrow_down_outline
        : Ionicons.arrow_up_outline;
    final iconColor = isIncome ? colorScheme.primary : colorScheme.error;
    final iconBackground = isIncome
        ? colorScheme.primaryContainer
        : colorScheme.errorContainer;

    return Padding(
      padding: EdgeInsets.only(bottom: 8.h),
      child: ListTile(
        onTap: () =>
            _showTransactionDetailModal(context, ref, transaction, envelopes),
        contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.r),
        ),
        tileColor: Theme.of(context).cardColor,
        leading: CircleAvatar(
          backgroundColor: iconBackground,
          child: Icon(icon, color: iconColor, size: 20),
        ),
        title: WidgetText(
          text: transaction.description.isNotEmpty
              ? transaction.description
              : (isIncome ? 'Income' : 'Expense'),
          fontWeight: FontWeight.w600,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: WidgetText(
          text: DateFormat('MMM d, yyyy').format(transaction.date),
          fontSize: 12.sp,
          textColor: colorScheme.onSurfaceVariant,
        ),
        trailing: WidgetText(
          text: _formatTransactionAmount(transaction),
          textColor: _amountColor(context, transaction),
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  void _showTransactionDetailModal(
    BuildContext context,
    WidgetRef ref,
    WalletTransactionModel transaction,
    List<EnvelopeModel> envelopes,
  ) {
    final descriptionController = TextEditingController(
      text: transaction.description,
    );
    final amountController = TextEditingController(
      text: transaction.amount.toStringAsFixed(2),
    );
    EnvelopeModel? linkedEnvelope;
    for (final envelope in envelopes) {
      if (envelope.id == transaction.envelopeId) {
        linkedEnvelope = envelope;
        break;
      }
    }

    final isIncome = transaction.type == WalletTransactionType.income;
    final isLocalEnvelopeExpense =
        transaction.operationType == 'envelopeExpense' &&
        transaction.rootTransactionId != null;
    final isStandalone =
        transaction.operationType == null && transaction.envelopeId == null;
    final canEdit =
        transaction.operationType != 'incomeAllocation' &&
        (isStandalone || isLocalEnvelopeExpense);
    final linkedLabel = linkedEnvelope == null
        ? null
        : linkedEnvelope.type == 'bill'
        ? 'Bill'
        : 'Envelope';
    final wallets = ref.read(walletsStreamProvider).value ?? <WalletModel>[];
    WalletModel? selectedWallet;
    for (final candidate in wallets) {
      if (candidate.id == wallet.id) {
        selectedWallet = candidate;
        break;
      }
    }
    selectedWallet ??= wallet;
    EnvelopeModel? selectedEnvelope = linkedEnvelope;
    var selectedType = transaction.type;
    var selectedDate = DateTime(
      transaction.date.year,
      transaction.date.month,
      transaction.date.day,
    );
    var selectedTime = TimeOfDay.fromDateTime(transaction.date);
    var isEditing = false;
    var isSaving = false;
    String? editError;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setModalState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              left: 20.w,
              right: 20.w,
              top: 16.h,
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20.h,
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
                      if (!isEditing && canEdit)
                        IconButton(
                          onPressed: () =>
                              setModalState(() => isEditing = true),
                          icon: Icon(
                            Ionicons.create_outline,
                            color: AppColors.primary,
                            size: 20.sp,
                          ),
                          tooltip: 'Edit transaction',
                        ),
                    ],
                  ),
                  SizedBox(height: 20.h),
                  _buildDetailItem(
                    'Description',
                    transaction.description.isNotEmpty
                        ? transaction.description
                        : (isIncome ? 'Income' : 'Expense'),
                    editingController: isEditing ? descriptionController : null,
                  ),
                  _buildDetailItem(
                    'Amount',
                    _formatTransactionAmount(transaction),
                    valueColor: _amountColor(context, transaction),
                    editingController: isEditing ? amountController : null,
                    isAmount: true,
                  ),
                  if (isEditing && isStandalone)
                    _buildSelectionDetail<WalletTransactionType>(
                      label: 'Type',
                      value: selectedType,
                      options: WalletTransactionType.values,
                      optionLabel: (type) =>
                          type == WalletTransactionType.income
                          ? 'Income'
                          : 'Expense',
                      onChanged: (type) => setModalState(
                        () => selectedType = type ?? selectedType,
                      ),
                    )
                  else
                    _buildDetailItem('Type', isIncome ? 'Income' : 'Expense'),
                  if (isEditing && canEdit)
                    _buildDateTimeDetail(
                      context: sheetContext,
                      date: selectedDate,
                      time: selectedTime,
                      onChanged: (date, time) => setModalState(() {
                        selectedDate = date;
                        selectedTime = time;
                      }),
                    )
                  else
                    _buildDetailItem(
                      'Date',
                      DateFormat(
                        'EEEE, MMM d, yyyy • h:mm a',
                      ).format(transaction.date),
                    ),
                  if (isEditing && canEdit)
                    _buildSelectionDetail<WalletModel>(
                      label: 'Account',
                      value: selectedWallet,
                      options: isLocalEnvelopeExpense
                          ? wallets
                                .where((candidate) => candidate.includeInBudget)
                                .toList()
                          : wallets,
                      optionLabel: (candidate) => candidate.name,
                      onChanged: (candidate) =>
                          setModalState(() => selectedWallet = candidate),
                    )
                  else
                    _buildDetailItem('Account', wallet.name),
                  if (isLocalEnvelopeExpense && isEditing)
                    _buildSelectionDetail<EnvelopeModel>(
                      label: 'Envelope',
                      value: selectedEnvelope,
                      options: envelopes
                          .where((envelope) => envelope.type != 'bill')
                          .toList(),
                      optionLabel: (envelope) => envelope.name,
                      onChanged: (envelope) =>
                          setModalState(() => selectedEnvelope = envelope),
                    )
                  else if (linkedEnvelope != null)
                    _buildDetailItem(linkedLabel!, linkedEnvelope.name)
                  else if (transaction.operationType == 'incomeAllocation')
                    _buildDetailItem(
                      'Allocation',
                      'Auto-allocated using the 50/30/20 rule',
                    )
                  else
                    _buildDetailItem('Envelope', 'Not linked'),
                  if (transaction.envelopeId != null && linkedEnvelope == null)
                    _buildDetailItem(
                      linkedLabel ?? 'Linked envelope',
                      'Deleted envelope',
                    ),
                  if (editError != null) ...[
                    SizedBox(height: 4.h),
                    WidgetText(
                      text: editError!,
                      fontSize: 12.sp,
                      textColor: Colors.red,
                    ),
                  ],
                  if (!canEdit) ...[
                    SizedBox(height: 4.h),
                    const WidgetText(
                      text:
                          'Auto-allocated income must be adjusted from its original income entry.',
                      fontSize: 12,
                      textColor: Colors.grey,
                    ),
                  ],
                  SizedBox(height: 20.h),
                  if (isEditing)
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: isSaving
                                ? null
                                : () {
                                    setModalState(() {
                                      isEditing = false;
                                      editError = null;
                                      descriptionController.text =
                                          transaction.description;
                                      amountController.text = transaction.amount
                                          .toStringAsFixed(2);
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
                            onPressed: isSaving
                                ? null
                                : () async {
                                    final amount = CurrencyInputFormatter.parse(
                                      amountController.text,
                                    );
                                    final description = descriptionController
                                        .text
                                        .trim();
                                    if (amount <= 0 || description.isEmpty) {
                                      setModalState(() {
                                        editError =
                                            'Enter a description and an amount greater than ₱0.';
                                      });
                                      return;
                                    }

                                    setModalState(() {
                                      isSaving = true;
                                      editError = null;
                                    });
                                    try {
                                      final selectedDateTime = DateTime(
                                        selectedDate.year,
                                        selectedDate.month,
                                        selectedDate.day,
                                        selectedTime.hour,
                                        selectedTime.minute,
                                      );
                                      if (selectedDateTime.isAfter(
                                        DateTime.now(),
                                      )) {
                                        setModalState(() {
                                          editError =
                                              'Transaction date and time cannot be in the future.';
                                        });
                                        return;
                                      }
                                      if (selectedWallet == null ||
                                          (isLocalEnvelopeExpense &&
                                              selectedEnvelope == null)) {
                                        setModalState(() {
                                          editError =
                                              'Select the required account and envelope.';
                                        });
                                        return;
                                      }
                                      if (isLocalEnvelopeExpense) {
                                        final envelopeService = ref.read(
                                          envelopeServiceProvider,
                                        );
                                        if (envelopeService == null) {
                                          throw Exception(
                                            'Service unavailable.',
                                          );
                                        }
                                        await envelopeService.updateTransaction(
                                          transactionId:
                                              transaction.rootTransactionId!,
                                          envelopeId: selectedEnvelope!.id,
                                          walletId: selectedWallet!.id,
                                          walletName: selectedWallet!.name,
                                          amount: amount,
                                          productName: description,
                                          date: selectedDateTime,
                                        );
                                      } else {
                                        final walletService = ref.read(
                                          walletServiceProvider,
                                        );
                                        if (walletService == null) {
                                          throw Exception(
                                            'Service unavailable.',
                                          );
                                        }
                                        await walletService
                                            .updateStandaloneTransaction(
                                              sourceWalletId: wallet.id,
                                              transactionId: transaction.id,
                                              destinationWalletId:
                                                  selectedWallet!.id,
                                              type: selectedType,
                                              amount: amount,
                                              description: description,
                                              date: selectedDateTime,
                                            );
                                      }
                                      if (sheetContext.mounted) {
                                        Navigator.pop(sheetContext);
                                      }
                                      if (context.mounted) {
                                        WidgetSnackbar.showSuccess(
                                          context: context,
                                          message: 'Transaction updated.',
                                        );
                                      }
                                    } catch (error) {
                                      if (sheetContext.mounted) {
                                        setModalState(() {
                                          editError = error
                                              .toString()
                                              .replaceFirst(
                                                'ArgumentError: ',
                                                '',
                                              )
                                              .replaceFirst('Exception: ', '');
                                        });
                                      }
                                    } finally {
                                      if (sheetContext.mounted) {
                                        setModalState(() => isSaving = false);
                                      }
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
                            child: isSaving
                                ? SizedBox(
                                    width: 18.w,
                                    height: 18.w,
                                    child: const CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('Save'),
                          ),
                        ),
                      ],
                    )
                  else
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          _confirmAndDeleteTransaction(
                            context,
                            ref,
                            transaction,
                          );
                        },
                        icon: const Icon(
                          Ionicons.trash_outline,
                          color: Colors.red,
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
        ),
      ),
    );
  }

  Widget _buildDetailItem(
    String label,
    String value, {
    Color? valueColor,
    TextEditingController? editingController,
    bool isAmount = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: 16.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WidgetText(
            text: label,
            fontSize: 13.sp,
            fontWeight: FontWeight.w500,
            textColor: Colors.grey,
          ),
          SizedBox(height: 6.h),
          if (editingController != null)
            TextField(
              controller: editingController,
              keyboardType: isAmount
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : TextInputType.text,
              inputFormatters: isAmount ? [CurrencyInputFormatter()] : null,
              maxLength: isAmount ? null : 200,
              decoration: InputDecoration(
                prefixText: isAmount ? '₱ ' : null,
                counterText: '',
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12.w,
                  vertical: 12.h,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10.r),
                ),
              ),
            )
          else
            WidgetText(
              text: value,
              fontSize: 15.sp,
              fontWeight: isAmount ? FontWeight.w600 : FontWeight.normal,
              textColor: valueColor,
            ),
        ],
      ),
    );
  }

  Widget _buildSelectionDetail<T>({
    required String label,
    required T? value,
    required List<T> options,
    required String Function(T option) optionLabel,
    required ValueChanged<T?> onChanged,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: 16.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WidgetText(
            text: label,
            fontSize: 13.sp,
            fontWeight: FontWeight.w500,
            textColor: Colors.grey,
          ),
          SizedBox(height: 6.h),
          DropdownButtonFormField<T>(
            initialValue: options.contains(value) ? value : null,
            isExpanded: true,
            items: options
                .map(
                  (option) => DropdownMenuItem<T>(
                    value: option,
                    child: WidgetText(text: optionLabel(option)),
                  ),
                )
                .toList(),
            onChanged: options.isEmpty ? null : onChanged,
            decoration: InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12.w,
                vertical: 12.h,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10.r),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateTimeDetail({
    required BuildContext context,
    required DateTime date,
    required TimeOfDay time,
    required void Function(DateTime date, TimeOfDay time) onChanged,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: 16.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WidgetText(
            text: 'Date & Time',
            fontSize: 13.sp,
            fontWeight: FontWeight.w500,
            textColor: Colors.grey,
          ),
          SizedBox(height: 6.h),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final selected = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (selected != null) onChanged(selected, time);
                  },
                  icon: Icon(Ionicons.calendar_outline, size: 16.sp),
                  label: WidgetText(
                    text: DateFormat('M/d/yyyy').format(date),
                    fontSize: 13.sp,
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final selected = await showTimePicker(
                      context: context,
                      initialTime: time,
                    );
                    if (selected != null) onChanged(date, selected);
                  },
                  icon: Icon(Ionicons.time_outline, size: 16.sp),
                  label: WidgetText(
                    text: time.format(context),
                    fontSize: 13.sp,
                  ),
                ),
              ),
            ],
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
    final formatted = formatPeso(transaction.amount);
    if (transaction.amount == 0) return formatted;
    return transaction.type == WalletTransactionType.income
        ? '+$formatted'
        : '-$formatted';
  }

  Color _amountColor(BuildContext context, WalletTransactionModel transaction) {
    final colorScheme = Theme.of(context).colorScheme;
    if (transaction.amount == 0) return colorScheme.onSurfaceVariant;
    if (transaction.type == WalletTransactionType.income) {
      return colorScheme.primary;
    }
    return colorScheme.error;
  }
}
