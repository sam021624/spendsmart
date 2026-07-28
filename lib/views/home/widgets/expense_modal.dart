import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/models/wallet_model.dart';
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

  String? _amountValidationError(double amount) {
    if (amount <= 0) {
      return 'Amount must be greater than ₱0.00';
    }
    if (amount > 9999999.99) {
      return 'Amount cannot exceed ₱9,999,999.99';
    }
    if (_selectedWallet != null && amount > _selectedWallet!.balance) {
      return 'Amount exceeds available account balance '
          '(₱${_selectedWallet!.balance.toStringAsFixed(2)})';
    }
    if (_selectedEnvelope != null &&
        amount > _selectedEnvelope!.remainingAmount) {
      return 'Amount exceeds ${_selectedEnvelope!.name} available balance '
          '(₱${_selectedEnvelope!.remainingAmount.toStringAsFixed(2)})';
    }
    return null;
  }

  void _validateAmount() {
    setState(() => _amountError = _amountValidationError(_parsedAmount));
  }

  bool _validate() {
    final amountError = _amountValidationError(_parsedAmount);
    final walletError = _selectedWallet == null
        ? 'Please select an account'
        : null;
    final envelopeError = _selectedEnvelope == null
        ? 'Please select a category'
        : null;

    setState(() {
      _amountError = amountError;
      _walletError = walletError;
      _envelopeError = envelopeError;
    });

    return amountError == null && walletError == null && envelopeError == null;
  }

  Future<void> _submit() async {
    if (!_validate()) return;

    setState(() => _isSubmitting = true);

    try {
      final envelopeService = ref.read(envelopeServiceProvider);
      if (envelopeService == null) {
        throw Exception('Service not available. Please try again.');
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

      await envelopeService.recordExpense(
        envelopeId: envelope.id,
        amount: amount,
        productName: note,
        walletId: wallet.id,
        walletName: wallet.name,
        date: transactionDate,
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
                  onChanged: (_) => _validateAmount(),
                ),
                SizedBox(height: 16.h),

                // Account selection as chips
                WidgetText(
                  text: 'Account',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                ),
                SizedBox(height: 8.h),
                walletsAsync.when(
                  data: (wallets) {
                    // Only show wallets included in Ready to Assign
                    final budgetWallets = wallets
                        .where((w) => w.isDebit && w.includeInBudget)
                        .toList();
                    return _buildWalletChips(budgetWallets);
                  },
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

                // Category (envelope) selection as chips
                WidgetText(
                  text: 'Category',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                ),
                SizedBox(height: 8.h),
                envelopesAsync.when(
                  data: (envelopes) => _buildEnvelopeChips(envelopes),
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

  Widget _buildWalletChips(List<WalletModel> wallets) {
    if (wallets.isEmpty) {
      return WidgetText(
        text:
            'No accounts included in budget. Enable "Include in Ready to Assign" on a wallet.',
        fontSize: 12.sp,
        textColor: Colors.grey,
      );
    }
    return Wrap(
      spacing: 8.w,
      runSpacing: 8.h,
      children: wallets.map((wallet) {
        final isSelected = _selectedWallet?.id == wallet.id;
        return GestureDetector(
          onTap: () {
            setState(() {
              _selectedWallet = wallet;
              _walletError = null;
              _amountError = _amountValidationError(_parsedAmount);
            });
          },
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.primary.withValues(alpha: 0.15)
                  : Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(
                color: isSelected ? AppColors.primary : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _walletIcon(wallet.type),
                  size: 18.sp,
                  color: isSelected ? AppColors.primary : Colors.grey,
                ),
                SizedBox(width: 6.w),
                WidgetText(
                  text: wallet.name,
                  fontSize: 12.sp,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  textColor: isSelected ? AppColors.primary : null,
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildEnvelopeChips(List<EnvelopeModel> envelopes) {
    final spendingEnvelopes = envelopes
        .where((envelope) => envelope.type != 'bill')
        .toList();

    if (spendingEnvelopes.isEmpty) {
      return WidgetText(
        text: 'No spending envelopes available. Create one in the Budget tab.',
        fontSize: 12.sp,
        textColor: Colors.grey,
      );
    }
    return Wrap(
      spacing: 8.w,
      runSpacing: 8.h,
      children: spendingEnvelopes.map((envelope) {
        final isSelected = _selectedEnvelope?.id == envelope.id;
        final catIcon = _envelopeIcon(envelope.category);
        final catColor = _envelopeColor(envelope.category);
        return GestureDetector(
          onTap: () {
            setState(() {
              _selectedEnvelope = envelope;
              _envelopeError = null;
              _amountError = _amountValidationError(_parsedAmount);
            });
          },
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: isSelected
                  ? catColor.withValues(alpha: 0.15)
                  : Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(
                color: isSelected ? catColor : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(catIcon, size: 18.sp, color: catColor),
                SizedBox(width: 6.w),
                WidgetText(
                  text: envelope.name,
                  fontSize: 12.sp,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  textColor: isSelected ? catColor : null,
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  IconData _envelopeIcon(String category) {
    switch (category) {
      case 'Food':
        return Ionicons.restaurant_outline;
      case 'Transport':
        return Ionicons.bus_outline;
      case 'Phone':
        return Ionicons.phone_portrait_outline;
      case 'Bills':
        return Ionicons.receipt_outline;
      case 'Shopping':
        return Ionicons.bag_outline;
      case 'Fun':
        return Ionicons.game_controller_outline;
      case 'Health':
        return Ionicons.heart_outline;
      case 'Fees':
        return Ionicons.briefcase_outline;
      default:
        return Ionicons.grid_outline;
    }
  }

  Color _envelopeColor(String category) {
    switch (category) {
      case 'Food':
        return Colors.orange;
      case 'Transport':
        return Colors.blue;
      case 'Phone':
        return Colors.indigo;
      case 'Bills':
        return Colors.teal;
      case 'Shopping':
        return Colors.pink;
      case 'Fun':
        return Colors.purple;
      case 'Health':
        return Colors.red;
      case 'Fees':
        return Colors.brown;
      default:
        return Colors.grey;
    }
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
