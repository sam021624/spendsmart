import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/models/wallet_model.dart';
import 'package:spendsmart/models/wallet_transaction_model.dart';
import 'package:spendsmart/providers/wallet_provider.dart';
import 'package:spendsmart/services/activity_log_service.dart';
import 'package:spendsmart/services/envelope_service.dart';

/// Shows the ExpenseModal as a modal bottom sheet.
Future<void> showExpenseModal(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
    ),
    builder: (context) => const ExpenseModal(),
  );
}

class ExpenseModal extends ConsumerStatefulWidget {
  const ExpenseModal({super.key});

  @override
  ConsumerState<ExpenseModal> createState() => _ExpenseModalState();
}

class _ExpenseModalState extends ConsumerState<ExpenseModal> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  WalletModel? _selectedWallet;
  EnvelopeModel? _selectedEnvelope;
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();

  bool _isSubmitting = false;

  // Inline error messages
  String? _amountError;
  String? _walletError;
  String? _envelopeError;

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
    } else if (_selectedWallet!.isDebit &&
        _parsedAmount > _selectedWallet!.balance) {
      setState(() => _amountError =
          'Amount exceeds available balance (₱${_selectedWallet!.balance.toStringAsFixed(2)})');
      isValid = false;
    } else {
      setState(() => _walletError = null);
    }

    // Envelope validation
    if (_selectedEnvelope == null) {
      setState(() => _envelopeError = 'Please select a category');
      isValid = false;
    } else {
      setState(() => _envelopeError = null);
    }

    return isValid;
  }

  Future<void> _submit() async {
    if (!_validate()) return;

    setState(() => _isSubmitting = true);

    try {
      final walletService = ref.read(walletServiceProvider);
      final envelopeService = ref.read(envelopeServiceProvider);

      if (walletService == null || envelopeService == null) {
        throw Exception('Services not available. Please try again.');
      }

      final amount = _parsedAmount;
      final wallet = _selectedWallet!;
      final envelope = _selectedEnvelope!;
      final note = _noteController.text.trim().isEmpty
          ? envelope.name
          : _noteController.text.trim();

      final transactionDate = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

      // Call WalletService.addTransaction (expense)
      await walletService.addTransaction(
        walletId: wallet.id,
        type: WalletTransactionType.expense,
        amount: amount,
        description: note,
        date: transactionDate,
        currentBalance: wallet.balance,
      );

      // Call EnvelopeService.addTransaction
      await envelopeService.addTransaction(
        envelopeId: envelope.id,
        amount: amount,
        productName: note,
      );

      // Log activity (non-critical — don't let a logging failure block success)
      try {
        await ActivityLogService.log(
          type: ActivityType.expenseLogged,
          description:
              'Logged expense "₱${amount.toStringAsFixed(2)}" from ${wallet.name} (${envelope.name})',
          metadata: {
            'amount': amount,
            'walletId': wallet.id,
            'walletName': wallet.name,
            'envelopeId': envelope.id,
            'envelopeName': envelope.name,
          },
        );
      } catch (_) {
        // Activity log is best-effort; EnvelopeService.addTransaction
        // already logs this expense internally.
      }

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
    final envelopesAsync = ref.watch(envelopesStreamProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? Colors.grey.shade600 : AppColors.grey;

    // Keep _selectedWallet in sync with the latest stream data so the
    // balance shown in the UI stays current after a transaction.
    if (_selectedWallet != null) {
      final latestWallets = walletsAsync.value;
      if (latestWallets != null) {
        final updated = latestWallets
            .where((w) => w.id == _selectedWallet!.id)
            .firstOrNull;
        if (updated != null && updated.balance != _selectedWallet!.balance) {
          _selectedWallet = updated;
        }
      }
    }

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
                    text: 'Log Expense',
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
                    if (_amountError != null) {
                      setState(() => _amountError = null);
                    }
                  },
                ),
                SizedBox(height: 16.h),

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

                // Category (envelope) dropdown
                WidgetText(
                  text: 'Category',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                ),
                SizedBox(height: 8.h),
                envelopesAsync.when(
                  data: (envelopes) =>
                      _buildEnvelopeDropdown(envelopes, borderColor),
                  loading: () => _buildLoadingDropdown(borderColor),
                  error: (_, __) => _buildErrorDropdown(borderColor),
                ),
                if (_envelopeError != null) ...[
                  SizedBox(height: 4.h),
                  WidgetText(
                    text: _envelopeError!,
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
                      disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.5),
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
                            text: 'Log Expense',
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

  Widget _buildEnvelopeDropdown(
      List<EnvelopeModel> envelopes, Color borderColor) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w),
      decoration: BoxDecoration(
        border: Border.all(
            color: _envelopeError != null ? Colors.red : borderColor),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<EnvelopeModel>(
          value: _selectedEnvelope,
          isExpanded: true,
          hint: WidgetText(
            text: 'Select category',
            fontSize: 14.sp,
            textColor: borderColor,
          ),
          items: envelopes.map((envelope) {
            return DropdownMenuItem<EnvelopeModel>(
              value: envelope,
              child: Row(
                children: [
                  Icon(
                    Ionicons.pricetag_outline,
                    size: 18.sp,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: WidgetText(
                      text: envelope.name,
                      fontSize: 14.sp,
                    ),
                  ),
                  WidgetText(
                    text: '₱${envelope.remainingAmount.toStringAsFixed(2)}',
                    fontSize: 12.sp,
                    textColor: Colors.grey,
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: (envelope) {
            setState(() {
              _selectedEnvelope = envelope;
              _envelopeError = null;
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
