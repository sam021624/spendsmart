import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/wallet_model.dart';

/// Returns the card background color for a given [WalletType].
/// Uses a single unified color derived from the app's primary green.
Color walletTypeColor(WalletType type) {
  return const Color(0xFF1A3D2B); // dark shade of primary green (#00A859)
}

/// Infers a [WalletType] from the wallet name for color/icon purposes.
/// This allows cards to show distinct colors even when the stored type is `other`.
WalletType inferWalletTypeFromName(String name) {
  final lower = name.toLowerCase();
  if (lower.contains('gcash') || lower.contains('g-cash')) {
    return WalletType.gcash;
  }
  if (lower.contains('maya') || lower.contains('paymaya')) {
    return WalletType.maya;
  }
  if (lower.contains('bpi')) {
    return WalletType.bpi;
  }
  if (lower.contains('unionbank') || lower.contains('union bank')) {
    return WalletType.unionbank;
  }
  if (lower.contains('security bank') || lower.contains('securitybank')) {
    return WalletType.security_bank;
  }
  if (lower.contains('cash')) {
    return WalletType.cash;
  }
  // Fallback: use a hash-based color selection for unique appearance
  return WalletType.other;
}

/// Returns the effective wallet type for display purposes.
/// If the stored type is `other`, infers from the name.
WalletType effectiveWalletType(WalletModel wallet) {
  if (wallet.type != WalletType.other) return wallet.type;
  return inferWalletTypeFromName(wallet.name);
}

/// Returns the icon widget for a given [WalletType].
/// Image-based types (GCash, Maya, BPI) are wrapped in a rounded container.
Widget walletTypeIcon(WalletType type, {double size = 24}) {
  switch (type) {
    case WalletType.cash:
      return Icon(Ionicons.cash_outline, color: Colors.white, size: size);
    case WalletType.gcash:
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.25),
        child: Image.asset(
          'assets/icons/gcash.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Icon(
            Ionicons.phone_portrait_outline,
            color: Colors.white,
            size: size,
          ),
        ),
      );
    case WalletType.maya:
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.25),
        child: Image.asset(
          'assets/icons/maya.jpg',
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Icon(
            Ionicons.phone_portrait_outline,
            color: Colors.white,
            size: size,
          ),
        ),
      );
    case WalletType.bpi:
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.25),
        child: Image.asset(
          'assets/icons/bpi.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) =>
              Icon(Ionicons.business_outline, color: Colors.white, size: size),
        ),
      );
    case WalletType.unionbank:
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.25),
        child: Image.asset(
          'assets/icons/unionbank.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) =>
              Icon(Ionicons.business_outline, color: Colors.white, size: size),
        ),
      );
    case WalletType.security_bank:
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.25),
        child: Image.asset(
          'assets/icons/securitybank.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) =>
              Icon(Ionicons.shield_outline, color: Colors.white, size: size),
        ),
      );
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
    this.isBalanceVisible = true,
    this.onEditTap,
    this.onLongPress,
    this.onTap,
  });

  final WalletModel wallet;
  final bool isBalanceVisible;
  final VoidCallback? onEditTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final displayType = effectiveWalletType(wallet);
    final cardColor = walletTypeColor(displayType);
    final balanceLabel = wallet.isDebit ? 'BALANCE' : 'USED CREDIT';
    final displayBalance = wallet.isCredit ? -wallet.balance : wallet.balance;

    return GestureDetector(
      onLongPress: onLongPress,
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(14.w),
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
                walletTypeIcon(displayType, size: 24.sp),
                GestureDetector(
                  onTap: onEditTap,
                  child: Icon(
                    Ionicons.ellipsis_horizontal,
                    color: Colors.white70,
                    size: 18.sp,
                  ),
                ),
              ],
            ),
            SizedBox(height: 10.h),

            // Wallet name
            WidgetText(
              text: wallet.name,
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              textColor: Colors.white,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
            SizedBox(height: 2.h),

            // Account type label + currency
            WidgetText(
              text: '${wallet.accountClassification.label} • PHP',
              fontSize: 10.sp,
              textColor: Colors.white70,
            ),

            // Reserve this row on every card so the balance remains aligned.
            SizedBox(
              height: 14.h,
              child: wallet.isDebit && !wallet.includeInBudget
                  ? Align(
                      alignment: Alignment.bottomLeft,
                      child: Row(
                        children: [
                          Icon(
                            Ionicons.eye_off_outline,
                            color: Colors.white54,
                            size: 10.sp,
                          ),
                          SizedBox(width: 4.w),
                          WidgetText(
                            text: 'Excluded from budget',
                            fontSize: 9.sp,
                            textColor: Colors.white54,
                          ),
                        ],
                      ),
                    )
                  : null,
            ),

            // Interest rate indicator
            if (wallet.interestRate != null) ...[
              SizedBox(height: 4.h),
              Row(
                children: [
                  Icon(
                    Ionicons.trending_up_outline,
                    color: Colors.white54,
                    size: 10.sp,
                  ),
                  SizedBox(width: 4.w),
                  WidgetText(
                    text: '${wallet.interestRate!.toStringAsFixed(2)}% p.a.',
                    fontSize: 9.sp,
                    textColor: Colors.white54,
                  ),
                ],
              ),
            ],
            SizedBox(height: 10.h),

            // Balance label
            WidgetText(
              text: balanceLabel,
              fontSize: 9.sp,
              fontWeight: FontWeight.w500,
              textColor: Colors.white60,
            ),
            SizedBox(height: 2.h),

            // Balance value
            WidgetText(
              text: formatPrivatePeso(
                displayBalance,
                isVisible: isBalanceVisible,
              ),
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
              textColor: Colors.white,
            ),
          ],
        ),
      ),
    );
  }
}
