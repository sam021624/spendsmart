import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/models/linked_bank_model.dart';
import 'package:spendsmart/services/bank_simulator_service.dart';
import 'package:spendsmart/services/linked_bank_transaction_service.dart';
import 'package:spendsmart/services/envelope_service.dart';
import 'package:spendsmart/services/biometric_service.dart';
import 'package:spendsmart/views/bank_linking/widgets/bank_logo.dart';

enum _BankTransactionFilter { all, categorized, uncategorized }

class LinkedBankDetailScreen extends ConsumerStatefulWidget {
  final LinkedBankModel bank;

  const LinkedBankDetailScreen({super.key, required this.bank});

  @override
  ConsumerState<LinkedBankDetailScreen> createState() =>
      _LinkedBankDetailScreenState();
}

class _LinkedBankDetailScreenState
    extends ConsumerState<LinkedBankDetailScreen> {
  static const _cacheLifetime = Duration(minutes: 2);

  bool _isLoading = true;
  bool _isUpdatingBudgetInclusion = false;
  bool? _budgetInclusionOverride;
  _BankTransactionFilter _transactionFilter = _BankTransactionFilter.all;
  double? _balance;
  List<Map<String, dynamic>> _transactions = [];

  @override
  void initState() {
    super.initState();
    _balance = widget.bank.lastBalance;
    _isLoading = _balance == null;
    _loadData();
  }

  Future<void> _loadData({bool forceRefresh = false}) async {
    final service = ref.read(bankSimulatorServiceProvider);
    final transactionService = ref.read(linkedBankTransactionServiceProvider);
    final linkedBanks = ref.read(linkedBanksStreamProvider).value ?? [];
    final cachedBank =
        linkedBanks
            .where((bank) => bank.bankId == widget.bank.bankId)
            .firstOrNull ??
        widget.bank;

    var cachedTransactions = <Map<String, dynamic>>[];
    try {
      cachedTransactions = await transactionService
          .getCachedDisplayTransactions(widget.bank.bankId);
    } catch (e) {
      debugPrint('[BankSim] cached transaction read error: $e');
    }

    final hasCachedData =
        cachedBank.lastBalance != null || cachedTransactions.isNotEmpty;
    if (hasCachedData && mounted) {
      setState(() {
        _balance = cachedBank.lastBalance ?? _balance;
        if (cachedTransactions.isNotEmpty) {
          _transactions = cachedTransactions;
        }
        _isLoading = false;
      });
    }

    final isCacheFresh =
        cachedBank.lastSyncedAt != null &&
        DateTime.now().difference(cachedBank.lastSyncedAt!) < _cacheLifetime;
    if (!forceRefresh && hasCachedData && isCacheFresh) return;

    try {
      final balance = await service.fetchBalance(widget.bank.bankId);
      final transactions = await service.fetchTransactions(
        widget.bank.bankId,
        limit: 50,
      );
      final liveLinkedBanks = ref.read(linkedBanksStreamProvider).value ?? [];
      final currentBank = liveLinkedBanks
          .where((bank) => bank.bankId == widget.bank.bankId)
          .firstOrNull;
      final isIncluded =
          _budgetInclusionOverride ??
          currentBank?.includeInBudget ??
          widget.bank.includeInBudget;

      try {
        if (isIncluded) {
          await transactionService.syncAndAutoCategorize(
            bankId: widget.bank.bankId,
            transactions: transactions,
          );
        } else {
          await transactionService.syncTransactions(
            bankId: widget.bank.bankId,
            transactions: transactions,
          );
        }
      } catch (e) {
        debugPrint('[BankSim] transaction categorization error: $e');
      }
      final displayTransactions = await transactionService
          .getDisplayTransactions(
            bankId: widget.bank.bankId,
            transactions: transactions,
          );

      if (mounted) {
        setState(() {
          _balance = balance;
          _transactions = displayTransactions;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        if (!hasCachedData || forceRefresh) {
          WidgetSnackbar.showError(
            context: context,
            message: 'Failed to load data: $e',
          );
        }
      }
    }
  }

  Future<void> _setIncludeInBudget(bool include) async {
    if (_isUpdatingBudgetInclusion) return;

    setState(() {
      _isUpdatingBudgetInclusion = true;
      _budgetInclusionOverride = include;
    });

    final bankService = ref.read(bankSimulatorServiceProvider);
    final transactionService = ref.read(linkedBankTransactionServiceProvider);
    final envelopeService = ref.read(envelopeServiceProvider);

    try {
      if (include) {
        await bankService.toggleIncludeInBudget(widget.bank.bankId, true);
        final transactions = await bankService.fetchTransactions(
          widget.bank.bankId,
          limit: 50,
        );
        await transactionService.syncAndAutoCategorize(
          bankId: widget.bank.bankId,
          transactions: transactions,
        );
        if (mounted) {
          WidgetSnackbar.showSuccess(
            context: context,
            message:
                'Budget tracking enabled. Matching debit transactions were categorized.',
          );
        }
      } else {
        if (envelopeService == null) {
          throw Exception('Envelope service is not available.');
        }
        await transactionService.removeCategorizations(
          bankId: widget.bank.bankId,
          envelopeService: envelopeService,
        );
        await bankService.toggleIncludeInBudget(widget.bank.bankId, false);
        if (mounted) {
          WidgetSnackbar.showSuccess(
            context: context,
            message:
                'Budget tracking disabled. Imported transactions were removed from envelopes.',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _budgetInclusionOverride = null);
        WidgetSnackbar.showError(
          context: context,
          message: 'Failed to update budget tracking: $e',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdatingBudgetInclusion = false);
      }
    }
  }

  Future<void> _showTransactionEnvelopePicker(
    Map<String, dynamic> transaction,
  ) async {
    if (transaction['type'] != 'debit') return;

    final linkedBanks = ref.read(linkedBanksStreamProvider).value ?? [];
    final currentBank = linkedBanks
        .where((bank) => bank.bankId == widget.bank.bankId)
        .firstOrNull;
    final isIncluded =
        _budgetInclusionOverride ??
        currentBank?.includeInBudget ??
        widget.bank.includeInBudget;
    if (!isIncluded) {
      WidgetSnackbar.showError(
        context: context,
        message: 'Enable Include in Budget before categorizing transactions.',
      );
      return;
    }

    final envelopeService = ref.read(envelopeServiceProvider);
    if (envelopeService == null) return;
    final envelopes = (await envelopeService.getEnvelopes().first)
        .where((envelope) => envelope.type == 'spending')
        .toList();
    if (!mounted) return;
    if (envelopes.isEmpty) {
      WidgetSnackbar.showError(
        context: context,
        message: 'Create a spending envelope before categorizing transactions.',
      );
      return;
    }

    final selectedEnvelope = await showModalBottomSheet<EnvelopeModel>(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: EdgeInsets.all(20.w),
          children: [
            WidgetText(
              text: 'Choose an envelope',
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
            ),
            SizedBox(height: 4.h),
            WidgetText(
              text: transaction['description'] as String? ?? 'Transaction',
              fontSize: 13.sp,
              textColor: Colors.grey,
            ),
            SizedBox(height: 12.h),
            ...envelopes.map(
              (envelope) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Ionicons.wallet_outline,
                  color: AppColors.primary,
                ),
                title: WidgetText(
                  text: envelope.name,
                  fontWeight: FontWeight.w600,
                ),
                subtitle: WidgetText(
                  text: envelope.category,
                  fontSize: 12.sp,
                  textColor: Colors.grey,
                ),
                trailing: transaction['envelopeId'] == envelope.id
                    ? Icon(Ionicons.checkmark_circle, color: AppColors.primary)
                    : null,
                onTap: () => Navigator.pop(sheetContext, envelope),
              ),
            ),
          ],
        ),
      ),
    );
    if (selectedEnvelope == null) return;

    try {
      await ref
          .read(linkedBankTransactionServiceProvider)
          .assignTransactionToEnvelope(
            bankId: widget.bank.bankId,
            transaction: transaction,
            envelope: selectedEnvelope,
            envelopeService: envelopeService,
          );
      await _loadData();
      if (mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message: 'Added to ${selectedEnvelope.name}.',
        );
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: 'Failed to categorize transaction: $e',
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
            child: const WidgetText(text: 'Unlink', textColor: Colors.white),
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

  Future<void> _showBankTransferSheet() async {
    final linkedBanks = ref.read(linkedBanksStreamProvider).value ?? [];
    final sourceBank =
        linkedBanks
            .where((bank) => bank.bankId == widget.bank.bankId)
            .firstOrNull ??
        widget.bank;
    final destinations = linkedBanks
        .where((bank) => bank.bankId != sourceBank.bankId)
        .toList();

    if (destinations.isEmpty) {
      WidgetSnackbar.showError(
        context: context,
        message: 'Link another bank account before making a bank transfer.',
      );
      return;
    }

    final amountController = TextEditingController();
    final descriptionController = TextEditingController();
    LinkedBankModel? destinationBank;
    String? amountError;
    var isSubmitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20.w,
            20.h,
            20.w,
            MediaQuery.of(context).viewInsets.bottom + 20.h,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WidgetText(
                  text: 'Transfer to linked bank',
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                ),
                SizedBox(height: 6.h),
                WidgetText(
                  text: 'Transfer from ${sourceBank.bankName}.',
                  fontSize: 13.sp,
                  textColor: Colors.grey,
                ),
                SizedBox(height: 20.h),
                WidgetText(
                  text: 'Destination bank',
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                ),
                SizedBox(height: 8.h),
                ...destinations.map((bank) {
                  final isSelected = destinationBank?.bankId == bank.bankId;
                  final maskedAccount = bank.accountNumber.length > 4
                      ? '••••${bank.accountNumber.substring(bank.accountNumber.length - 4)}'
                      : bank.accountNumber;

                  return Padding(
                    padding: EdgeInsets.only(bottom: 8.h),
                    child: InkWell(
                      onTap: isSubmitting
                          ? null
                          : () => setSheetState(() => destinationBank = bank),
                      borderRadius: BorderRadius.circular(12.r),
                      child: Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(12.w),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary.withValues(alpha: 0.12)
                              : Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(12.r),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : Theme.of(context).colorScheme.outlineVariant,
                          ),
                        ),
                        child: Row(
                          children: [
                            BankLogo(bankId: bank.bankId, size: 28.sp),
                            SizedBox(width: 12.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  WidgetText(
                                    text: bank.bankName,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  WidgetText(
                                    text: maskedAccount,
                                    fontSize: 12.sp,
                                    textColor: Colors.grey,
                                  ),
                                ],
                              ),
                            ),
                            if (isSelected)
                              Icon(
                                Ionicons.checkmark_circle,
                                color: AppColors.primary,
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                SizedBox(height: 6.h),
                TextField(
                  controller: amountController,
                  enabled: !isSubmitting,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [CurrencyInputFormatter()],
                  decoration: InputDecoration(
                    labelText: 'Amount',
                    prefixText: '₱ ',
                    errorText: amountError,
                    border: const OutlineInputBorder(),
                  ),
                ),
                SizedBox(height: 14.h),
                TextField(
                  controller: descriptionController,
                  enabled: !isSubmitting,
                  maxLength: 200,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                SizedBox(height: 8.h),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: destinationBank == null || isSubmitting
                        ? null
                        : () async {
                            final amount = CurrencyInputFormatter.parse(
                              amountController.text,
                            );
                            if (amount <= 0) {
                              setSheetState(() {
                                amountError =
                                    'Enter a transfer amount greater than ₱0.00.';
                              });
                              return;
                            }
                            if (_balance != null && amount > _balance!) {
                              setSheetState(() {
                                amountError =
                                    'Amount exceeds the available balance.';
                              });
                              return;
                            }

                            setSheetState(() {
                              amountError = null;
                              isSubmitting = true;
                            });

                            final authorized = await _authorizeBankTransfer();
                            if (!authorized) {
                              if (sheetContext.mounted) {
                                setSheetState(() => isSubmitting = false);
                              }
                              return;
                            }

                            try {
                              final destination = destinationBank!;
                              final description = descriptionController.text
                                  .trim();
                              await ref
                                  .read(bankSimulatorServiceProvider)
                                  .transferToLinkedBank(
                                    sourceBank: sourceBank,
                                    destinationBank: destination,
                                    amount: amount,
                                    description: description.isEmpty
                                        ? 'Transfer to ${destination.bankName}'
                                        : description,
                                  );

                              if (!sheetContext.mounted) return;
                              Navigator.pop(sheetContext);
                              await _loadData();
                              if (mounted) {
                                WidgetSnackbar.showSuccess(
                                  context: this.context,
                                  message:
                                      '${formatPeso(amount)} sent to ${destination.bankName}.',
                                );
                              }
                            } catch (e) {
                              if (sheetContext.mounted) {
                                setSheetState(() => isSubmitting = false);
                              }
                              if (mounted) {
                                WidgetSnackbar.showError(
                                  context: this.context,
                                  message: 'Transfer failed: $e',
                                );
                              }
                            }
                          },
                    icon: isSubmitting
                        ? SizedBox(
                            width: 18.w,
                            height: 18.w,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Ionicons.swap_horizontal_outline),
                    label: Text(isSubmitting ? 'Transferring...' : 'Transfer'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 14.h),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // These controllers are only referenced by the dismissed bottom sheet.
    // Let them be collected after Flutter has finished unmounting the route.
  }

  Future<bool> _authorizeBankTransfer() async {
    if (await BiometricService.hasEnrolledBiometrics()) {
      final authenticated =
          await BiometricService.authenticateForBankTransfer();
      if (!authenticated && mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: 'Biometric authentication was not completed.',
        );
      }
      return authenticated;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: 'Sign in again to confirm this bank transfer.',
        );
      }
      return false;
    }

    final password = await _promptTransferPassword();
    if (password == null || password.isEmpty) return false;

    try {
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: password,
      );
      await user.reauthenticateWithCredential(credential);
      return true;
    } on FirebaseAuthException {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: 'Incorrect password. Transfer was not completed.',
        );
      }
      return false;
    }
  }

  Future<String?> _promptTransferPassword() {
    return showDialog<String>(
      context: context,
      builder: (_) => const _BankTransferPasswordDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredTransactions = _transactions.where((transaction) {
      final isCategorized = transaction['isCategorized'] == true;
      return switch (_transactionFilter) {
        _BankTransactionFilter.all => true,
        _BankTransactionFilter.categorized => isCategorized,
        _BankTransactionFilter.uncategorized => !isCategorized,
      };
    }).toList();

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: WidgetText(
          text: widget.bank.bankName,
          fontWeight: FontWeight.bold,
        ),
        actions: [
          IconButton(
            onPressed: _isLoading ? null : () => _loadData(forceRefresh: true),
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
              onRefresh: () => _loadData(forceRefresh: true),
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
                              Row(
                                children: [
                                  BankLogo(
                                    bankId: widget.bank.bankId,
                                    size: 28.sp,
                                  ),
                                  SizedBox(width: 8.w),
                                  WidgetText(
                                    text: widget.bank.bankName,
                                    fontSize: 14.sp,
                                    textColor: Colors.white70,
                                  ),
                                ],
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
                          final banks =
                              ref.watch(linkedBanksStreamProvider).value ?? [];
                          final currentBank = banks
                              .where((b) => b.bankId == widget.bank.bankId)
                              .firstOrNull;
                          final isIncluded =
                              _budgetInclusionOverride ??
                              currentBank?.includeInBudget ??
                              widget.bank.includeInBudget;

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
                            onChanged: _isUpdatingBudgetInclusion
                                ? null
                                : _setIncludeInBudget,
                          );
                        },
                      ),
                    ),
                    SizedBox(height: 16.h),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _showBankTransferSheet,
                        icon: const Icon(Ionicons.swap_horizontal_outline),
                        label: const Text('Transfer to bank'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: 24.h),

                    // Transactions
                    WidgetText(
                      text: 'Transactions',
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                    ),
                    SizedBox(height: 10.h),
                    Wrap(
                      spacing: 8.w,
                      children: [
                        _buildTransactionFilterChip(
                          label: 'All',
                          filter: _BankTransactionFilter.all,
                        ),
                        _buildTransactionFilterChip(
                          label: 'Categorized',
                          filter: _BankTransactionFilter.categorized,
                        ),
                        _buildTransactionFilterChip(
                          label: 'Uncategorized',
                          filter: _BankTransactionFilter.uncategorized,
                        ),
                      ],
                    ),
                    SizedBox(height: 12.h),

                    if (filteredTransactions.isEmpty)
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
                                text: _transactions.isEmpty
                                    ? 'No transactions found'
                                    : 'No ${_transactionFilter.name} transactions',
                                fontSize: 14.sp,
                                textColor: Colors.grey,
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ...List.generate(filteredTransactions.length, (index) {
                        final tx = filteredTransactions[index];
                        final isDebit = tx['type'] == 'debit';
                        return GestureDetector(
                          onTap: isDebit
                              ? () => _showTransactionEnvelopePicker(tx)
                              : null,
                          child: _buildTransactionTile(tx),
                        );
                      }),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildTransactionFilterChip({
    required String label,
    required _BankTransactionFilter filter,
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: _transactionFilter == filter,
      selectedColor: AppColors.primary.withValues(alpha: 0.18),
      onSelected: (_) => setState(() => _transactionFilter = filter),
    );
  }

  Widget _buildTransactionTile(Map<String, dynamic> tx) {
    final isDebit = tx['type'] == 'debit';
    final amount = (tx['amount'] as num).toDouble();
    final description = tx['description'] as String? ?? 'Transaction';
    final counterparty = tx['counterparty'] as String? ?? '';
    final isCategorized = tx['isCategorized'] == true;
    final envelopeName = tx['envelopeName'] as String?;

    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: (isDebit ? Colors.red : Colors.green).withValues(
              alpha: 0.1,
            ),
            radius: 18.r,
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
                if (isDebit) ...[
                  SizedBox(height: 4.h),
                  Row(
                    children: [
                      Icon(
                        isCategorized
                            ? Ionicons.checkmark_circle_outline
                            : Ionicons.pricetag_outline,
                        size: 13.sp,
                        color: isCategorized ? AppColors.primary : Colors.grey,
                      ),
                      SizedBox(width: 4.w),
                      Expanded(
                        child: WidgetText(
                          text: isCategorized
                              ? envelopeName ?? 'Categorized'
                              : 'Uncategorized · Tap to assign',
                          fontSize: 11.sp,
                          textColor: isCategorized
                              ? AppColors.primary
                              : Colors.grey,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          WidgetText(
            text: '${isDebit ? '-' : '+'}${formatPeso(amount)}',
            fontSize: 13.sp,
            fontWeight: FontWeight.bold,
            textColor: isDebit ? Colors.red : Colors.green,
          ),
        ],
      ),
    );
  }
}

class _BankTransferPasswordDialog extends StatefulWidget {
  const _BankTransferPasswordDialog();

  @override
  State<_BankTransferPasswordDialog> createState() =>
      _BankTransferPasswordDialogState();
}

class _BankTransferPasswordDialogState
    extends State<_BankTransferPasswordDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirm() => Navigator.pop(context, _controller.text);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Confirm bank transfer'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        obscureText: true,
        onSubmitted: (_) => _confirm(),
        decoration: const InputDecoration(hintText: 'Enter your app password'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(onPressed: _confirm, child: const Text('Confirm')),
      ],
    );
  }
}
