import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/wallet_model.dart';
import 'package:spendsmart/providers/wallet_provider.dart';
import 'package:spendsmart/services/activity_log_service.dart';

/// Shows the TransferModal as a modal bottom sheet.
Future<void> showTransferModal(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
    ),
    builder: (context) => const TransferModal(),
  );
}

class TransferModal extends ConsumerStatefulWidget {
  const TransferModal({super.key});

  @override
  ConsumerState<TransferModal> createState() => _TransferModalState();
}

class _TransferModalState extends ConsumerState<TransferModal> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _feeController = TextEditingController();
  final _noteController = TextEditingController();

  WalletModel? _fromWallet;
  WalletModel? _toWallet;
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();

  bool _isSubmitting = false;

  // Inline error messages
  String? _amountError;
  String? _feeError;
  String? _fromWalletError;
  String? _toWalletError;

  @override
  void dispose() {
    _amountController.dispose();
    _feeController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  double get _parsedAmount {
    final text = _amountController.text.replaceAll(',', '');
    return double.tryParse(text) ?? 0.0;
  }

  double get _parsedFee {
    final text = _feeController.text.replaceAll(',', '');
    return double.tryParse(text) ?? 0.0;
  }

  bool _validate() {
    bool isValid = true;

    // From wallet validation
    if (_fromWallet == null) {
      setState(() => _fromWalletError = 'Please select a source account');
      isValid = false;
    } else {
      setState(() => _fromWalletError = null);
    }

    // To wallet validation
    if (_toWallet == null) {
      setState(() => _toWalletError = 'Please select a destination account');
      isValid = false;
    } else {
      setState(() => _toWalletError = null);
    }

    // Same wallet validation
    if (_fromWallet != null &&
        _toWallet != null &&
        _fromWallet!.id == _toWallet!.id) {
      setState(() => _toWalletError = 'From and To accounts must be different');
      isValid = false;
    }

    // Amount validation
    if (_parsedAmount <= 0) {
      setState(() => _amountError = 'Amount must be greater than ₱0.00');
      isValid = false;
    } else {
      setState(() => _amountError = null);
    }

    // Fee validation (optional, defaults to 0, but must not be negative)
    if (_parsedFee < 0) {
      setState(() => _feeError = 'Fee must not be negative');
      isValid = false;
    } else {
      setState(() => _feeError = null);
    }

    // Balance check: amount + fee ≤ from-wallet balance
    if (_fromWallet != null &&
        _parsedAmount > 0 &&
        _parsedAmount + _parsedFee > _fromWallet!.balance) {
      setState(
        () => _amountError =
            'Amount + fee exceeds available balance (${formatPeso(_fromWallet!.balance)})',
      );
      isValid = false;
    }

    return isValid;
  }

  Future<void> _submit() async {
    if (!_validate()) return;

    setState(() => _isSubmitting = true);

    try {
      final walletService = ref.read(walletServiceProvider);

      if (walletService == null) {
        throw Exception('Services not available. Please try again.');
      }

      final amount = _parsedAmount;
      final fee = _parsedFee;
      final fromWallet = _fromWallet!;
      final toWallet = _toWallet!;
      final note = _noteController.text.trim().isEmpty
          ? 'Transfer from ${fromWallet.name} to ${toWallet.name}'
          : _noteController.text.trim();

      final transactionDate = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

      // Call WalletService.transferBetweenWallets
      await walletService.transferBetweenWallets(
        fromWalletId: fromWallet.id,
        toWalletId: toWallet.id,
        amount: amount,
        fee: fee,
        description: note,
        date: transactionDate,
        fromCurrentBalance: fromWallet.balance,
      );

      // Log walletTransfer activity
      await ActivityLogService.log(
        type: ActivityType.walletTransfer,
        description:
            'Transferred ${formatPeso(amount)} from ${fromWallet.name} to ${toWallet.name}',
        metadata: {
          'amount': amount,
          'fee': fee,
          'fromWalletId': fromWallet.id,
          'fromWalletName': fromWallet.name,
          'toWalletId': toWallet.id,
          'toWalletName': toWallet.name,
        },
      );

      // Close modal on success
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      // Show snackbar error and keep modal open on failure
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
                    text: 'Transfer',
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 20.h),

                // From Account dropdown
                WidgetText(
                  text: 'From Account',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                ),
                SizedBox(height: 8.h),
                walletsAsync.when(
                  data: (wallets) =>
                      _buildFromWalletDropdown(wallets, borderColor),
                  loading: () => _buildLoadingDropdown(borderColor),
                  error: (_, __) => _buildErrorDropdown(borderColor),
                ),
                if (_fromWalletError != null) ...[
                  SizedBox(height: 4.h),
                  WidgetText(
                    text: _fromWalletError!,
                    fontSize: 12.sp,
                    textColor: Colors.red,
                  ),
                ],
                SizedBox(height: 16.h),

                // To Account dropdown
                WidgetText(
                  text: 'To Account',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                ),
                SizedBox(height: 8.h),
                walletsAsync.when(
                  data: (wallets) =>
                      _buildToWalletDropdown(wallets, borderColor),
                  loading: () => _buildLoadingDropdown(borderColor),
                  error: (_, __) => _buildErrorDropdown(borderColor),
                ),
                if (_toWalletError != null) ...[
                  SizedBox(height: 4.h),
                  WidgetText(
                    text: _toWalletError!,
                    fontSize: 12.sp,
                    textColor: Colors.red,
                  ),
                ],
                SizedBox(height: 16.h),

                // Amount field
                WidgetText(
                  text: 'Amount',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                ),
                SizedBox(height: 8.h),
                TextFormField(
                  controller: _amountController,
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
                    errorText: _amountError,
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
                    errorBorder: OutlineInputBorder(
                      borderSide: const BorderSide(color: Colors.red),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    focusedErrorBorder: OutlineInputBorder(
                      borderSide: const BorderSide(
                        color: Colors.red,
                        width: 1.5,
                      ),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  onChanged: (_) {
                    if (_amountError != null) {
                      setState(() => _amountError = null);
                    }
                  },
                ),
                // Available balance hint below Amount field
                if (_fromWallet != null) ...[
                  SizedBox(height: 4.h),
                  WidgetText(
                    text: 'Available: ${formatPeso(_fromWallet!.balance)}',
                    fontSize: 12.sp,
                    textColor: Colors.grey.shade600,
                  ),
                ],
                SizedBox(height: 16.h),

                // Transfer Fee field
                WidgetText(
                  text: 'Transfer Fee (optional)',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                ),
                SizedBox(height: 8.h),
                TextFormField(
                  controller: _feeController,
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
                    errorText: _feeError,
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
                    errorBorder: OutlineInputBorder(
                      borderSide: const BorderSide(color: Colors.red),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    focusedErrorBorder: OutlineInputBorder(
                      borderSide: const BorderSide(
                        color: Colors.red,
                        width: 1.5,
                      ),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  onChanged: (_) {
                    if (_feeError != null) {
                      setState(() => _feeError = null);
                    }
                  },
                ),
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
                        color: AppColors.primary,
                        width: 1.5,
                      ),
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
                      disabledBackgroundColor: AppColors.primary.withValues(
                        alpha: 0.5,
                      ),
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
                            text: 'Transfer',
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

  Widget _buildFromWalletDropdown(
    List<WalletModel> wallets,
    Color borderColor,
  ) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w),
      decoration: BoxDecoration(
        border: Border.all(
          color: _fromWalletError != null ? Colors.red : borderColor,
        ),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<WalletModel>(
          value: _fromWallet,
          isExpanded: true,
          hint: WidgetText(
            text: 'Select source account',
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
                    child: WidgetText(text: wallet.name, fontSize: 14.sp),
                  ),
                  WidgetText(
                    text: formatPeso(wallet.balance),
                    fontSize: 12.sp,
                    textColor: Colors.grey,
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: (wallet) {
            setState(() {
              _fromWallet = wallet;
              _fromWalletError = null;
              // Clear amount error since balance context changed
              if (_amountError != null) _amountError = null;
            });
          },
        ),
      ),
    );
  }

  Widget _buildToWalletDropdown(List<WalletModel> wallets, Color borderColor) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w),
      decoration: BoxDecoration(
        border: Border.all(
          color: _toWalletError != null ? Colors.red : borderColor,
        ),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<WalletModel>(
          value: _toWallet,
          isExpanded: true,
          hint: WidgetText(
            text: 'Select destination account',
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
                    child: WidgetText(text: wallet.name, fontSize: 14.sp),
                  ),
                  WidgetText(
                    text: formatPeso(wallet.balance),
                    fontSize: 12.sp,
                    textColor: Colors.grey,
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: (wallet) {
            setState(() {
              _toWallet = wallet;
              _toWalletError = null;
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
