import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/providers/envelop_provider.dart';

/// Shows the envelope transfer modal as a bottom sheet.
///
/// The [fromEnvelope] is the source envelope (long-pressed by the user).
/// The modal shows a list of other envelopes to pick as destination,
/// then an amount field to transfer.
void showEnvelopeTransferModal(
  BuildContext context,
  WidgetRef ref,
  EnvelopeModel fromEnvelope,
) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
    ),
    builder: (context) => _EnvelopeTransferSheet(fromEnvelope: fromEnvelope),
  );
}

class _EnvelopeTransferSheet extends ConsumerStatefulWidget {
  final EnvelopeModel fromEnvelope;

  const _EnvelopeTransferSheet({required this.fromEnvelope});

  @override
  ConsumerState<_EnvelopeTransferSheet> createState() =>
      _EnvelopeTransferSheetState();
}

class _EnvelopeTransferSheetState
    extends ConsumerState<_EnvelopeTransferSheet> {
  EnvelopeModel? _selectedEnvelope;
  final _amountController = TextEditingController();
  bool _isSubmitting = false;
  String? _amountError;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  double get _parsedAmount {
    final text = _amountController.text.replaceAll(',', '');
    return double.tryParse(text) ?? 0.0;
  }

  bool _validate() {
    bool isValid = true;

    if (_selectedEnvelope == null) {
      WidgetSnackbar.showError(
        context: context,
        message: 'Please select a destination envelope',
      );
      isValid = false;
    }

    if (_parsedAmount <= 0) {
      setState(() => _amountError = 'Amount must be greater than ₱0.00');
      isValid = false;
    } else if (_parsedAmount > widget.fromEnvelope.remainingAmount) {
      setState(() => _amountError =
          'Amount exceeds available (₱${widget.fromEnvelope.remainingAmount.toStringAsFixed(2)})');
      isValid = false;
    } else {
      setState(() => _amountError = null);
    }

    return isValid;
  }

  Future<void> _submit() async {
    if (!_validate()) return;

    setState(() => _isSubmitting = true);

    try {
      final envelopeService = ref.read(envelopeServiceProvider);

      if (envelopeService == null) {
        throw Exception('Services not available. Please try again.');
      }

      await envelopeService.transferBetweenEnvelopes(
        from: widget.fromEnvelope,
        to: _selectedEnvelope!,
        amount: _parsedAmount,
      );

      if (mounted) {
        Navigator.of(context).pop();
        WidgetSnackbar.showSuccess(
          context: context,
          message:
              'Transferred ${formatPeso(_parsedAmount)} to ${_selectedEnvelope!.name}',
        );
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

  @override
  Widget build(BuildContext context) {
    final envelopesAsync = ref.watch(envelopesStreamProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? Colors.grey.shade600 : AppColors.grey;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20.w,
          right: 20.w,
          top: 16.w,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20.w,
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
              Center(
                child: WidgetText(
                  text: 'Transfer to Envelope',
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 8.h),
              // Source info
              Center(
                child: WidgetText(
                  text:
                      'From: ${widget.fromEnvelope.name} (${formatPeso(widget.fromEnvelope.remainingAmount)} available)',
                  fontSize: 13.sp,
                  textColor: Colors.grey,
                ),
              ),
              SizedBox(height: 20.h),

              // Envelope list
              WidgetText(
                text: 'Select destination',
                fontSize: 14.sp,
                fontWeight: FontWeight.w500,
              ),
              SizedBox(height: 8.h),
              envelopesAsync.when(
                data: (envelopes) {
                  // Filter out the source envelope
                  final otherEnvelopes = envelopes
                      .where((e) => e.id != widget.fromEnvelope.id)
                      .toList();

                  if (otherEnvelopes.isEmpty) {
                    return Padding(
                      padding: EdgeInsets.symmetric(vertical: 20.h),
                      child: Center(
                        child: WidgetText(
                          text: 'No other envelopes available',
                          fontSize: 14.sp,
                          textColor: Colors.grey,
                        ),
                      ),
                    );
                  }

                  return Container(
                    constraints: BoxConstraints(maxHeight: 200.h),
                    decoration: BoxDecoration(
                      border: Border.all(color: borderColor),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      itemCount: otherEnvelopes.length,
                      separatorBuilder: (_, __) =>
                          Divider(height: 1, color: borderColor),
                      itemBuilder: (context, index) {
                        final envelope = otherEnvelopes[index];
                        final isSelected =
                            _selectedEnvelope?.id == envelope.id;

                        return ListTile(
                          dense: true,
                          selected: isSelected,
                          selectedTileColor:
                              AppColors.primary.withValues(alpha: 0.08),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.vertical(
                              top: index == 0
                                  ? Radius.circular(12.r)
                                  : Radius.zero,
                              bottom: index == otherEnvelopes.length - 1
                                  ? Radius.circular(12.r)
                                  : Radius.zero,
                            ),
                          ),
                          leading: Icon(
                            envelope.type == 'bill'
                                ? Ionicons.receipt_outline
                                : Ionicons.wallet_outline,
                            size: 20.sp,
                            color: isSelected
                                ? AppColors.primary
                                : Colors.grey,
                          ),
                          title: WidgetText(
                            text: envelope.name,
                            fontSize: 14.sp,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                          trailing: WidgetText(
                            text: formatPeso(envelope.remainingAmount),
                            fontSize: 12.sp,
                            textColor: Colors.grey,
                          ),
                          onTap: () {
                            setState(() => _selectedEnvelope = envelope);
                          },
                        );
                      },
                    ),
                  );
                },
                loading: () => Padding(
                  padding: EdgeInsets.symmetric(vertical: 20.h),
                  child: const Center(
                      child: CircularProgressIndicator(strokeWidth: 2)),
                ),
                error: (_, __) => Padding(
                  padding: EdgeInsets.symmetric(vertical: 20.h),
                  child: Center(
                    child: WidgetText(
                      text: 'Failed to load envelopes',
                      fontSize: 14.sp,
                      textColor: Colors.red,
                    ),
                  ),
                ),
              ),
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
              SizedBox(height: 4.h),
              WidgetText(
                text:
                    'Available: ${formatPeso(widget.fromEnvelope.remainingAmount)}',
                fontSize: 12.sp,
                textColor: Colors.grey.shade600,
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
    );
  }
}
