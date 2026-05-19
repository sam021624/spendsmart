import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/providers/wallet_provider.dart';

/// A card that displays the user's computed net worth and provides
/// three toggle tabs (All / Assets / Liabilities) to filter wallet cards.
class NetWorthCard extends ConsumerWidget {
  const NetWorthCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final walletState = ref.watch(walletNotifierProvider);
    final notifier = ref.read(walletNotifierProvider.notifier);
    final netWorth = notifier.netWorth;
    final activeTab = walletState.activeTab;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Subtitle
          WidgetText(
            text: 'Assets minus liabilities',
            fontSize: 12.sp,
            textColor: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          SizedBox(height: 4.h),

          // Net worth value
          WidgetText(
            text: formatPeso(netWorth),
            fontSize: 28.sp,
            fontWeight: FontWeight.bold,
          ),
          SizedBox(height: 16.h),

          // Tab toggle row
          _TabToggleRow(
            activeTab: activeTab,
            onTabSelected: (tab) => notifier.setTab(tab),
          ),
        ],
      ),
    );
  }
}

/// A row of three toggle tabs: All, Assets, Liabilities.
class _TabToggleRow extends StatelessWidget {
  const _TabToggleRow({
    required this.activeTab,
    required this.onTabSelected,
  });

  final WalletTabFilter activeTab;
  final ValueChanged<WalletTabFilter> onTabSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8.r),
      ),
      padding: EdgeInsets.all(4.w),
      child: Row(
        children: WalletTabFilter.values.map((tab) {
          final isActive = tab == activeTab;
          return Expanded(
            child: GestureDetector(
              onTap: () => onTabSelected(tab),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: EdgeInsets.symmetric(vertical: 8.h),
                decoration: BoxDecoration(
                  color: isActive
                      ? Theme.of(context).colorScheme.primary
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(6.r),
                ),
                alignment: Alignment.center,
                child: WidgetText(
                  text: _tabLabel(tab),
                  fontSize: 12.sp,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
                  textColor: isActive
                      ? Theme.of(context).colorScheme.onPrimary
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  String _tabLabel(WalletTabFilter tab) {
    switch (tab) {
      case WalletTabFilter.all:
        return 'All';
      case WalletTabFilter.assets:
        return 'Assets';
      case WalletTabFilter.liabilities:
        return 'Liabilities';
    }
  }
}
