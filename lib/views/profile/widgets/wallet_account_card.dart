import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/wallet_model.dart';

/// Returns the card background color for a given [WalletType].
Color walletTypeColor(WalletType type) {
  switch (type) {
    case WalletType.cash:
      return const Color(0xFF4CAF50);
    case WalletType.gcash:
      return const Color(0xFF007DFF);
    case WalletType.maya:
      return const Color(0xFF00B4D8);
    case WalletType.bpi:
      return const Color(0xFFD32F2F);
    case WalletType.unionbank:
      return const Color(0xFF1565C0);
    case WalletType.security_bank:
      return const Color(0xFFE65100);
    case WalletType.other:
      return const Color(0xFF757575);
  }
}

/// Returns the icon widget for a given [WalletType].
/// Some types use asset images; others use Ionicons.
Widget walletTypeIcon(WalletType type, {double size = 24}) {
  switch (type) {
    case WalletType.cash:
      return Icon(Ionicons.cash_outline, color: Colors.white, size: size);
    case WalletType.gcash:
      return Image.asset('assets/icons/gcash.png', width: size, height: size);
    case WalletType.maya:
      return Image.asset('assets/icons/maya.png', width: size, height: size);
    case WalletType.bpi:
      return Image.asset('assets/icons/bpi.png', width: size, height: size);
    case WalletType.unionbank:
      return Icon(Ionicons.business_outline, color: Colors.white, size: size);
    case WalletType.security_bank:
      return Icon(Ionicons.shield_outline, color: Colors.white, size: size);
    case WalletType.other:
      return Icon(Ionicons.wallet_outline, color: Colors.white, size: size);
  }
}

/// A colored card displaying a single wallet account.
///
/// Shows wallet name, type label (Debit/Credit), currency (PHP),
/// and balance labeled "BALANCE" for debit or "USED CREDIT" for credit.
///
/// - Tap the edit icon to open the edit form.
/// - Long-press to trigger delete confirmation.
class WalletAccountCard extends StatelessWidget {
  const WalletAccountCard({
    super.key,
    required this.wallet,
    this.onEditTap,
    this.onLongPress,
    this.onTap,
  });

  final WalletModel wallet;
  final VoidCallback? onEditTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cardColor = walletTypeColor(wallet.type);
    final balanceLabel = wallet.isDebit ? 'BALANCE' : 'USED CREDIT';
    final displayBalance =
        wallet.isCredit ? -wallet.balance : wallet.balance;

    return GestureDetector(
      onLongPress: onLongPress,
      onTap: onTap,
      child: Container(
        width: 200.w,
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Top row: icon + edit button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                walletTypeIcon(wallet.type, size: 28.sp),
                GestureDetector(
                  onTap: onEditTap,
                  child: Icon(
                    Ionicons.create_outline,
                    color: Colors.white70,
                    size: 20.sp,
                  ),
                ),
              ],
            ),
            SizedBox(height: 12.h),

            // Wallet name
            WidgetText(
              text: wallet.name,
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              textColor: Colors.white,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
            SizedBox(height: 4.h),

            // Account type label + currency
            WidgetText(
              text: '${wallet.accountClassification.label} • PHP',
              fontSize: 11.sp,
              textColor: Colors.white70,
            ),
            SizedBox(height: 12.h),

            // Balance label
            WidgetText(
              text: balanceLabel,
              fontSize: 10.sp,
              fontWeight: FontWeight.w500,
              textColor: Colors.white60,
            ),
            SizedBox(height: 2.h),

            // Balance value
            WidgetText(
              text: formatPeso(displayBalance),
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
              textColor: Colors.white,
            ),
          ],
        ),
      ),
    );
  }
}
