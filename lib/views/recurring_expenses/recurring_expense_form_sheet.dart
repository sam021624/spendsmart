import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/helper/date_formatter.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/models/recurring_expense_model.dart';
import 'package:spendsmart/models/wallet_model.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/providers/recurring_expense_provider.dart';
import 'package:spendsmart/providers/wallet_provider.dart';

/// Shows the recurring expense add/edit form as a modal bottom sheet.
///
/// Pass an existing [expense] to pre-fill the form for editing.
/// When [expense] is null, the form creates a new recurring expense.
void showRecurringExpenseFormSheet(
  BuildContext context, {
  RecurringExpenseModel? expense,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
    ),
    builder: (context) => RecurringExpenseFormSheet(expense: expense),
  );
}

class RecurringExpenseFormSheet extends ConsumerStatefulWidget {
  const RecurringExpenseFormSheet({super.key, this.expense});

  /// If non-null, the form is in edit mode and fields are pre-filled.
  final RecurringExpenseModel? expense;

  @override
  ConsumerState<RecurringExpenseFormSheet> createState() =>
      _RecurringExpenseFormSheetState();
}

class _RecurringExpenseFormSheetState
    extends ConsumerState<RecurringExpenseFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _amountController;

  String? _selectedWalletId;
  String? _selectedWalletName;
  String? _selectedEnvelopeId;
  String? _selectedEnvelopeName;
  String _selectedFrequency = 'monthly';
  late DateTime _selectedStartDate;

  bool get _isEditing => widget.expense != null;

  static const _frequencies = [
    ('daily', 'Daily'),
    ('weekly', 'Weekly'),
    ('bi-weekly', 'Bi-Weekly'),
    ('monthly', 'Monthly'),
  ];

  @override
  void initState() {
    super.initState();
    final expense = widget.expense;
    _nameController = TextEditingController(text: expense?.name ?? '');
    _amountController = TextEditingController(
      text: expense != null ? expense.amount.toStringAsFixed(0) : '',
    );
    _selectedWalletId = expense?.walletId;
    _selectedWalletName = expense?.walletName;
    _selectedEnvelopeId = expense?.envelopeId;
    _selectedEnvelopeName = expense?.envelopeName;
    _selectedFrequency = expense?.frequency ?? 'monthly';
    _selectedStartDate = expense?.startDate ?? DateTime.now();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final walletsAsync = ref.watch(walletsStreamProvider);
    final envelopesAsync = ref.watch(envelopesStreamProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: EdgeInsets.only(
        left: 20.w,
        right: 20.w,
        top: 20.h,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title
              WidgetText(
                text: _isEditing
                    ? 'Edit Recurring Expense'
                    : 'Add Recurring Expense',
                fontSize: 18.sp,
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 16.h),

              // Name field
              WidgetTextField(
                controller: _nameController,
                hintText: 'Expense Name',
                iconData: Ionicons.text_outline,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Name is required';
                  }
                  return null;
                },
              ),
              SizedBox(height: 12.h),

              // Amount field
              WidgetTextField(
                controller: _amountController,
                hintText: 'Amount',
                prefixText: '₱ ',
                inputFormatters: [CurrencyInputFormatter()],
                keyboardType: TextInputType.number,
                iconData: Ionicons.cash_outline,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Amount is required';
                  }
                  final amount = CurrencyInputFormatter.parse(value);
                  if (amount <= 0) {
                    return 'Amount must be greater than 0';
                  }
                  return null;
                },
                maxValue: 999999999,
              ),
              SizedBox(height: 12.h),

              // Wallet picker
              walletsAsync.when(
                data: (wallets) {
                  final budgetWallets = wallets
                      .where((w) => w.includeInBudget)
                      .toList();
                  return _buildDropdown<WalletModel>(
                    label: 'Select Wallet',
                    icon: Ionicons.wallet_outline,
                    items: budgetWallets,
                    selectedId: _selectedWalletId,
                    getId: (w) => w.id,
                    getLabel: (w) => w.name,
                    onChanged: (wallet) {
                      setState(() {
                        _selectedWalletId = wallet?.id;
                        _selectedWalletName = wallet?.name;
                      });
                    },
                    isDark: isDark,
                  );
                },
                loading: () => const LinearProgressIndicator(),
                error: (_, __) => WidgetText(
                  text: 'Failed to load wallets',
                  textColor: Colors.red,
                ),
              ),
              SizedBox(height: 12.h),

              // Envelope picker
              envelopesAsync.when(
                data: (envelopes) {
                  final filtered = envelopes
                      .where((e) => e.type != 'bill')
                      .toList();
                  return _buildDropdown<EnvelopeModel>(
                    label: 'Select Envelope',
                    icon: Ionicons.mail_outline,
                    items: filtered,
                    selectedId: _selectedEnvelopeId,
                    getId: (e) => e.id,
                    getLabel: (e) => e.name,
                    onChanged: (envelope) {
                      setState(() {
                        _selectedEnvelopeId = envelope?.id;
                        _selectedEnvelopeName = envelope?.name;
                      });
                    },
                    isDark: isDark,
                  );
                },
                loading: () => const LinearProgressIndicator(),
                error: (_, __) => WidgetText(
                  text: 'Failed to load envelopes',
                  textColor: Colors.red,
                ),
              ),
              SizedBox(height: 12.h),

              // Frequency dropdown
              _buildFrequencyDropdown(isDark),
              SizedBox(height: 12.h),

              // Start date picker
              _buildDatePicker(isDark),
              SizedBox(height: 24.h),

              // Submit button
              WidgetButton(
                text: _isEditing ? 'Update Expense' : 'Add Expense',
                onPressed: _isFormValid() ? _onSubmit : null,
              ),
              SizedBox(height: 8.h),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds a generic dropdown field styled consistently with the project.
  Widget _buildDropdown<T>({
    required String label,
    required IconData icon,
    required List<T> items,
    required String? selectedId,
    required String Function(T) getId,
    required String Function(T) getLabel,
    required void Function(T?) onChanged,
    required bool isDark,
  }) {
    final borderColor = isDark ? Colors.grey.shade600 : Colors.grey.shade300;

    return DropdownButtonFormField<String>(
      initialValue: selectedId,
      decoration: InputDecoration(
        hintText: label,
        prefixIcon: Icon(icon),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: borderColor),
          borderRadius: BorderRadius.circular(12.r),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: Color(0xFF00A859), width: 1.5),
          borderRadius: BorderRadius.circular(12.r),
        ),
        errorBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: Colors.red),
          borderRadius: BorderRadius.circular(12.r),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: Colors.red, width: 1.5),
          borderRadius: BorderRadius.circular(12.r),
        ),
      ),
      items: items.map((item) {
        return DropdownMenuItem<String>(
          value: getId(item),
          child: Text(getLabel(item)),
        );
      }).toList(),
      onChanged: (id) {
        if (id == null) {
          onChanged(null);
        } else {
          final selected = items.firstWhere((item) => getId(item) == id);
          onChanged(selected);
        }
      },
      validator: (value) {
        if (value == null || value.isEmpty) {
          return '$label is required';
        }
        return null;
      },
    );
  }

  /// Builds the frequency dropdown.
  Widget _buildFrequencyDropdown(bool isDark) {
    final borderColor = isDark ? Colors.grey.shade600 : Colors.grey.shade300;

    return DropdownButtonFormField<String>(
      initialValue: _selectedFrequency,
      decoration: InputDecoration(
        hintText: 'Frequency',
        prefixIcon: const Icon(Ionicons.repeat_outline),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: borderColor),
          borderRadius: BorderRadius.circular(12.r),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: Color(0xFF00A859), width: 1.5),
          borderRadius: BorderRadius.circular(12.r),
        ),
        errorBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: Colors.red),
          borderRadius: BorderRadius.circular(12.r),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: Colors.red, width: 1.5),
          borderRadius: BorderRadius.circular(12.r),
        ),
      ),
      items: _frequencies.map((entry) {
        return DropdownMenuItem<String>(
          value: entry.$1,
          child: Text(entry.$2),
        );
      }).toList(),
      onChanged: (value) {
        if (value != null) {
          setState(() => _selectedFrequency = value);
        }
      },
    );
  }

  /// Builds the start date picker row.
  Widget _buildDatePicker(bool isDark) {
    final borderColor = isDark ? Colors.grey.shade600 : Colors.grey.shade300;

    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: _selectedStartDate,
          firstDate: DateTime(2020),
          lastDate: DateTime(2030),
        );
        if (picked != null) {
          setState(() => _selectedStartDate = picked);
        }
      },
      child: Container(
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          border: Border.all(color: borderColor),
          borderRadius: BorderRadius.circular(12.r),
        ),
        child: Row(
          children: [
            const Icon(Ionicons.calendar_outline, color: Color(0xFF00A859)),
            SizedBox(width: 12.w),
            WidgetText(text: 'Start: ${formatDate(_selectedStartDate)}'),
          ],
        ),
      ),
    );
  }

  /// Returns true if the form has valid data for submission.
  bool _isFormValid() {
    final amount = CurrencyInputFormatter.parse(_amountController.text);
    return _nameController.text.trim().isNotEmpty &&
        amount > 0 &&
        _selectedWalletId != null &&
        _selectedEnvelopeId != null;
  }

  /// Handles form submission — creates or updates the recurring expense.
  Future<void> _onSubmit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final service = ref.read(recurringExpenseServiceProvider);
    if (service == null) return;

    final name = _nameController.text.trim();
    final amount = CurrencyInputFormatter.parse(_amountController.text);

    if (_isEditing) {
      // Update existing expense
      final data = <String, dynamic>{
        'name': name,
        'amount': amount,
        'walletId': _selectedWalletId,
        'walletName': _selectedWalletName,
        'envelopeId': _selectedEnvelopeId,
        'envelopeName': _selectedEnvelopeName,
        'frequency': _selectedFrequency,
        'startDate': Timestamp.fromDate(_selectedStartDate),
      };
      await service.update(widget.expense!.id, data);
    } else {
      // Create new expense
      final expense = RecurringExpenseModel(
        id: '', // Firestore will generate the ID
        name: name,
        amount: amount,
        walletId: _selectedWalletId!,
        walletName: _selectedWalletName!,
        envelopeId: _selectedEnvelopeId!,
        envelopeName: _selectedEnvelopeName!,
        frequency: _selectedFrequency,
        startDate: _selectedStartDate,
        nextExecutionDate: _selectedStartDate,
        createdAt: DateTime.now(),
      );
      await service.create(expense);
    }

    if (mounted) Navigator.pop(context);
  }
}
