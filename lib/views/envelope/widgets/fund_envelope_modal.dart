import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/models/wallet_model.dart';
import 'package:spendsmart/providers/wallet_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';

/// Shows a modal to fund an existing envelope from a wallet.
void showFundEnvelopeModal(
  BuildContext context,
  WidgetRef ref,
  EnvelopeModel envelope,
) {
  final amountController = TextEditingController();
  WalletModel? selectedWallet;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          final walletsAsync = ref.watch(walletsStreamProvider);
          final amount = CurrencyInputFormatter.parse(amountController.text);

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
                    text: "Fund ${envelope.name}",
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                  ),
                  SizedBox(height: 4.h),
                  WidgetText(
                    text: "Current budget: ${formatPeso(envelope.budgetAmount)}",
                    fontSize: 12.sp,
                    textColor: Colors.grey,
                  ),
                  SizedBox(height: 16.h),

                  // Amount field
                  WidgetTextField(
                    controller: amountController,
                    hintText: 'Amount to allocate (e.g. 5000)',
                    prefixText: "₱ ",
                    inputFormatters: [CurrencyInputFormatter()],
                    keyboardType: TextInputType.number,
                    iconData: Ionicons.cash_outline,
                    onChanged: (_) => setModalState(() {}),
                    maxValue: 999999999,
                  ),
                  SizedBox(height: 16.h),

                  // Wallet selection
                  const WidgetText(
                    text: "From wallet",
                    fontWeight: FontWeight.bold,
                  ),
                  SizedBox(height: 8.h),
                  walletsAsync.when(
                    data: (wallets) {
                      final debitWallets =
                          wallets.where((w) => w.isDebit).toList();
                      if (debitWallets.isEmpty) {
                        return WidgetText(
                          text: 'No wallets available.',
                          fontSize: 12.sp,
                          textColor: Colors.grey,
                        );
                      }
                      return Wrap(
                        spacing: 8.w,
                        runSpacing: 8.h,
                        children: debitWallets.map((wallet) {
                          final isSelected = selectedWallet?.id == wallet.id;
                          return GestureDetector(
                            onTap: () =>
                                setModalState(() => selectedWallet = wallet),
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 12.w, vertical: 8.h),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.primary
                                        .withValues(alpha: 0.15)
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
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Ionicons.wallet_outline,
                                        size: 16.sp,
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
                                  SizedBox(height: 2.h),
                                  WidgetText(
                                    text: formatPeso(wallet.balance),
                                    fontSize: 10.sp,
                                    textColor: Colors.grey,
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

                  // Fund button
                  WidgetButton(
                    text: "Allocate Funds",
                    onPressed: (amount <= 0 || selectedWallet == null)
                        ? null
                        : () async {
                            if (amount > selectedWallet!.balance) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content:
                                      Text('Insufficient wallet balance.'),
                                ),
                              );
                              return;
                            }

                            final service =
                                ref.read(envelopeServiceProvider);
                            if (service == null) return;

                            await service.fundEnvelopeFromWallet(
                              envelopeId: envelope.id,
                              walletId: selectedWallet!.id,
                              amount: amount,
                            );

                            if (context.mounted) Navigator.pop(context);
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
