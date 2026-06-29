import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/wallet_model.dart';
import 'package:spendsmart/models/wallet_transaction_model.dart';
import 'package:spendsmart/providers/wallet_provider.dart';
import 'package:spendsmart/services/activity_log_service.dart';
import 'package:spendsmart/services/envelope_service.dart';
import 'package:spendsmart/views/home/widgets/allocation_preview_widget.dart';

/// Shows the IncomeModal as a modal bottom sheet.
Future<void> showIncomeModal(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
    ),
    builder: (context) => const IncomeModal(),
  );
}

class IncomeModal extends ConsumerStatefulWidget {
  const IncomeModal({super.key});

  @override
  ConsumerState<IncomeModal> createState() => _IncomeModalState();
}

class _IncomeModalState extends ConsumerState<IncomeModal> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  WalletModel? _selectedWallet;
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();

  bool _isSubmitting = false;
  double _previewAmount = 0.0;
  bool _enableSavings = false;

  // Inline error messages
  String? _amountError;
  String? _walletError;

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  double get _parsedAmount {
    final text = _amountController.text.replaceAll(',', '');
    return double.tryParse(text) ?? 0.0;
  }

  bool _validate() {
    bool isValid = true;

    // Amount validation
    if (_parsedAmount <= 0) {
      setState(() => _amountError = 'Amount must be greater than ₱0.00');
      isValid = false;
    } else {
      setState(() => _amountError = null);
    }

    // Wallet validation
    if (_selectedWallet == null) {
      setState(() => _walletError = 'Please select an account');
      isValid = false;
    } else {
      setState(() => _walletError = null);
    }

    return isValid;
  }

  Future<void> _submit() async {
    if (!_validate()) return;

    // Only show savings wallet selector if savings is enabled
    WalletModel? savingsWallet;
    if (_enableSavings) {
      savingsWallet = await _showSavingsWalletSelector();
      if (savingsWallet == null) return; // User cancelled
    }

    setState(() => _isSubmitting = true);

    try {
      final walletService = ref.read(walletServiceProvider);
      final envelopeService = ref.read(envelopeServiceProvider);

      if (walletService == null || envelopeService == null) {
        throw Exception('Services not available. Please try again.');
      }

      final amount = _parsedAmount;
      final wallet = _selectedWallet!;
      final note = _noteController.text.trim().isEmpty
          ? 'Income'
          : _noteController.text.trim();

      final transactionDate = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

      if (_enableSavings && savingsWallet != null) {
        // Compute 50/30/20 allocation
        final envelopes = ref.read(envelopesStreamProvider).value ?? [];
        final needsEnvelopes =
            envelopes.where((e) => e.category == 'Needs').toList();
        final wantsEnvelopes =
            envelopes.where((e) => e.category == 'Wants').toList();

        final allocation = EnvelopeService.compute5030Allocation(
          incomeAmount: amount,
          needsEnvelopes: needsEnvelopes,
          wantsEnvelopes: wantsEnvelopes,
        );

        final savingsAmount = allocation.savingsPortion;
        final isSameWallet = savingsWallet.id == wallet.id;
        final walletIncomeAmount = isSameWallet ? amount : amount - savingsAmount;

        await walletService.addTransaction(
          walletId: wallet.id,
          type: WalletTransactionType.income,
          amount: walletIncomeAmount,
          description: note,
          date: transactionDate,
          currentBalance: wallet.balance,
        );

        // Add 20% savings to the savings wallet (only if different)
        if (!isSameWallet && savingsAmount > 0) {
          await walletService.addTransaction(
            walletId: savingsWallet.id,
            type: WalletTransactionType.income,
            amount: savingsAmount,
            description: '20% Savings from income',
            date: transactionDate,
            currentBalance: savingsWallet.balance,
          );
        }

        // Apply allocation to envelopes
        await envelopeService.apply5030Allocation(
          needsDeltas: allocation.needsDeltas,
          wantsDeltas: allocation.wantsDeltas,
          savingsPortion: savingsAmount,
        );
      } else {
        // No savings split — full amount goes to selected wallet
        await walletService.addTransaction(
          walletId: wallet.id,
          type: WalletTransactionType.income,
          amount: amount,
          description: note,
          date: transactionDate,
          currentBalance: wallet.balance,
        );
      }

      // Log activity
      await ActivityLogService.log(
        type: ActivityType.incomeDeposited,
        description:
            'Recorded income "₱${amount.toStringAsFixed(2)}" to ${wallet.name}',
        metadata: {
          'amount': amount,
          'walletId': wallet.id,
          'walletName': wallet.name,
          'savingsEnabled': _enableSavings,
        },
      );

      // Close modal on success
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: e.toString().replaceAll('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  /// Shows a bottom sheet dialog asking the user to select a savings wallet
  /// for the 20% portion.
  Future<WalletModel?> _showSavingsWalletSelector() async {
    final wallets = ref.read(walletsStreamProvider).value ?? [];
    if (wallets.isEmpty) return null;

    return showModalBottomSheet<WalletModel>(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (context) {
        final savingsAmount = _parsedAmount * 0.20;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.all(20.w),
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
                    text: 'Select Savings Wallet',
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 8.h),
                Center(
                  child: WidgetText(
                    text:
                        '₱${savingsAmount.toStringAsFixed(2)} (20%) will be deposited to:',
                    fontSize: 13.sp,
                    textColor: Colors.grey.shade600,
                  ),
                ),
                SizedBox(height: 16.h),
                ...wallets.map((wallet) => ListTile(
                      leading: Icon(
                        _walletIcon(wallet.type),
                        color: AppColors.primary,
                      ),
                      title: WidgetText(
                        text: wallet.name,
                        fontSize: 14.sp,
                      ),
                      subtitle: WidgetText(
                        text: '₱${wallet.balance.toStringAsFixed(2)}',
                        fontSize: 12.sp,
                        textColor: Colors.grey,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      onTap: () => Navigator.of(context).pop(wallet),
                    )),
                SizedBox(height: 8.h),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final walletsAsync = ref.watch(walletsStreamProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? Colors.grey.shade600 : AppColors.grey;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20.w,
          right: 20.w,
          top: 20.w,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20.w,
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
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
                    text: 'Record Income',
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 20.h),

                // Amount field
                WidgetText(
                  text: 'Amount',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                ),
                SizedBox(height: 8.h),
                TextFormField(
                  controller: _amountController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                        RegExp(r'^\d+\.?\d{0,2}')),
                  ],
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
                    errorText: _amountError,
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: borderColor),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: const BorderSide(
                          color: AppColors.primary, width: 1.5),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    errorBorder: OutlineInputBorder(
                      borderSide: const BorderSide(color: Colors.red),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    focusedErrorBorder: OutlineInputBorder(
                      borderSide:
                          const BorderSide(color: Colors.red, width: 1.5),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  onChanged: (_) {
                    setState(() {
                      _previewAmount = _parsedAmount;
                      if (_amountError != null) _amountError = null;
                    });
                  },
                ),
                SizedBox(height: 12.h),

                // Allocation Preview Widget (updates as user types)
                if (_previewAmount > 0) ...[
                  SizedBox(height: 12.h),
                  // Savings toggle
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      WidgetText(
                        text: 'Auto-allocate 50/30/20',
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w500,
                      ),
                      Switch(
                        value: _enableSavings,
                        onChanged: (val) => setState(() => _enableSavings = val),
                        activeThumbColor: AppColors.primary,
                      ),
                    ],
                  ),
                  if (_enableSavings)
                    AllocationPreviewWidget(incomeAmount: _previewAmount),
                  SizedBox(height: 16.h),
                ],

                // Account dropdown
                WidgetText(
                  text: 'Account',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                ),
                SizedBox(height: 8.h),
                walletsAsync.when(
                  data: (wallets) => _buildWalletDropdown(wallets, borderColor),
                  loading: () => _buildLoadingDropdown(borderColor),
                  error: (_, __) => _buildErrorDropdown(borderColor),
                ),
                if (_walletError != null) ...[
                  SizedBox(height: 4.h),
                  WidgetText(
                    text: _walletError!,
                    fontSize: 12.sp,
                    textColor: Colors.red,
                  ),
                ],
                SizedBox(height: 16.h),

                // Note field
                WidgetText(
                  text: 'Note (optional)',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                ),
                SizedBox(height: 8.h),
                TextFormField(
                  controller: _noteController,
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
                          color: AppColors.primary, width: 1.5),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                ),
                SizedBox(height: 16.h),

                // Date and Time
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
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(12.r),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 12.w, vertical: 14.h),
                          decoration: BoxDecoration(
                            border: Border.all(color: borderColor),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Row(
                            children: [
                              Icon(Ionicons.calendar_outline,
                                  size: 18.sp, color: borderColor),
                              SizedBox(width: 8.w),
                              WidgetText(
                                text:
                                    '${_selectedDate.month}/${_selectedDate.day}/${_selectedDate.year}',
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
                        onTap: _pickTime,
                        borderRadius: BorderRadius.circular(12.r),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 12.w, vertical: 14.h),
                          decoration: BoxDecoration(
                            border: Border.all(color: borderColor),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Row(
                            children: [
                              Icon(Ionicons.time_outline,
                                  size: 18.sp, color: borderColor),
                              SizedBox(width: 8.w),
                              WidgetText(
                                text: _selectedTime.format(context),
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

                // Submit button
                SizedBox(
                  width: double.infinity,
                  height: 50.h,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      disabledBackgroundColor:
                          AppColors.primary.withValues(alpha: 0.5),
                    ),
                    child: _isSubmitting
                        ? SizedBox(
                            width: 20.w,
                            height: 20.w,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : WidgetText(
                            text: 'Save Income',
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                            textColor: Colors.white,
                          ),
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

  Widget _buildWalletDropdown(List<WalletModel> wallets, Color borderColor) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w),
      decoration: BoxDecoration(
        border: Border.all(
            color: _walletError != null ? Colors.red : borderColor),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<WalletModel>(
          value: _selectedWallet,
          isExpanded: true,
          hint: WidgetText(
            text: 'Select account',
            fontSize: 14.sp,
            textColor: borderColor,
          ),
          items: wallets.map((wallet) {
            return DropdownMenuItem<WalletModel>(
              value: wallet,
              child: Row(
                children: [
                  Icon(
                    _walletIcon(wallet.type),
                    size: 18.sp,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: WidgetText(
                      text: wallet.name,
                      fontSize: 14.sp,
                    ),
                  ),
                  WidgetText(
                    text: '₱${wallet.balance.toStringAsFixed(2)}',
                    fontSize: 12.sp,
                    textColor: Colors.grey,
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: (wallet) {
            setState(() {
              _selectedWallet = wallet;
              _walletError = null;
            });
          },
        ),
      ),
    );
  }

  Widget _buildLoadingDropdown(Color borderColor) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 14.h),
      decoration: BoxDecoration(
        border: Border.all(color: borderColor),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 16.w,
            height: 16.w,
            child: const CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: 8.w),
          WidgetText(
            text: 'Loading...',
            fontSize: 14.sp,
            textColor: Colors.grey,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorDropdown(Color borderColor) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 14.h),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.red),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        children: [
          Icon(Ionicons.alert_circle_outline, size: 18.sp, color: Colors.red),
          SizedBox(width: 8.w),
          WidgetText(
            text: 'Failed to load. Please try again.',
            fontSize: 14.sp,
            textColor: Colors.red,
          ),
        ],
      ),
    );
  }

  IconData _walletIcon(WalletType type) {
    switch (type) {
      case WalletType.cash:
        return Ionicons.cash_outline;
      case WalletType.gcash:
      case WalletType.maya:
      case WalletType.bpi:
        return Ionicons.phone_portrait_outline;
      case WalletType.unionbank:
        return Ionicons.business_outline;
      case WalletType.security_bank:
        return Ionicons.shield_outline;
      case WalletType.other:
        return Ionicons.wallet_outline;
    }
  }
}
