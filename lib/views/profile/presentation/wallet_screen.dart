import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_profile_avatar.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/wallet_model.dart';
import 'package:spendsmart/models/linked_bank_model.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/providers/wallet_provider.dart';
import 'package:spendsmart/services/bank_simulator_service.dart';
import 'package:spendsmart/services/linked_bank_transaction_service.dart';
import 'package:spendsmart/views/bank_linking/unionbank_dashboard_screen.dart';
import 'package:spendsmart/views/bank_linking/widgets/bank_login_webview.dart';
import 'package:spendsmart/views/bank_linking/widgets/bank_logo.dart';
import 'package:spendsmart/views/bank_linking/linked_bank_detail_screen.dart';
import 'package:spendsmart/views/profile/presentation/wallet_detail_screen.dart';
import 'package:spendsmart/views/profile/presentation/profile_screen.dart';
import 'package:spendsmart/views/profile/widgets/net_worth_card.dart';
import 'package:spendsmart/views/profile/widgets/wallet_account_card.dart';

class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({
    super.key,
    this.balanceVisibilityTutorialKey,
    this.profileTutorialKey,
    this.addAccountTutorialKey,
  });

  final GlobalKey? balanceVisibilityTutorialKey;
  final GlobalKey? profileTutorialKey;
  final GlobalKey? addAccountTutorialKey;

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  bool _areBalancesVisible = true;

  String _homeAmount(double amount) =>
      formatPrivatePeso(amount, isVisible: _areBalancesVisible);

  // ---------------------------------------------------------------------------
  // Pull-to-refresh
  // ---------------------------------------------------------------------------

  Future<void> _handleRefresh() async {
    final notifier = ref.read(walletNotifierProvider.notifier);
    await notifier.refresh();
  }

  // ---------------------------------------------------------------------------
  // Add Account bottom sheet
  // ---------------------------------------------------------------------------

  void _showAddAccountSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (context) => const _AddAccountForm(),
    );
  }

  // ---------------------------------------------------------------------------
  // Bank provider choice bottom sheet
  // ---------------------------------------------------------------------------

  void _showBankProviderChoice() {
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WidgetText(
                text: 'Link Bank or E-Wallet',
                fontSize: 18.sp,
                fontWeight: FontWeight.w600,
              ),
              SizedBox(height: 8.h),
              WidgetText(
                text: 'Select the bank or e-wallet you want to link.',
                fontSize: 13.sp,
                textColor: Colors.grey,
              ),
              SizedBox(height: 20.h),
              // GCash
              ListTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8.r),
                  child: Image.asset(
                    'assets/icons/gcash.png',
                    width: 28.sp,
                    height: 28.sp,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Icon(
                      Ionicons.wallet_outline,
                      size: 28.sp,
                      color: const Color(0xFF007DFE),
                    ),
                  ),
                ),
                title: const WidgetText(
                  text: 'GCash',
                  fontWeight: FontWeight.w600,
                ),
                subtitle: const WidgetText(
                  text: 'Connect your GCash account',
                  fontSize: 12,
                  textColor: Colors.grey,
                ),
                trailing: const Icon(Ionicons.chevron_forward),
                onTap: () {
                  Navigator.pop(ctx);
                  _linkBank('gcash');
                },
              ),
              Divider(height: 1.h),
              // BPI
              ListTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8.r),
                  child: Image.asset(
                    'assets/icons/bpi.png',
                    width: 28.sp,
                    height: 28.sp,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Icon(
                      Ionicons.business_outline,
                      size: 28.sp,
                      color: const Color(0xFFCC0000),
                    ),
                  ),
                ),
                title: const WidgetText(
                  text: 'BPI',
                  fontWeight: FontWeight.w600,
                ),
                subtitle: const WidgetText(
                  text: 'Connect your BPI account',
                  fontSize: 12,
                  textColor: Colors.grey,
                ),
                trailing: const Icon(Ionicons.chevron_forward),
                onTap: () {
                  Navigator.pop(ctx);
                  _linkBank('bpi');
                },
              ),
              Divider(height: 1.h),
              // UnionBank
              ListTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8.r),
                  child: Image.asset(
                    'assets/icons/unionbank.png',
                    width: 28.sp,
                    height: 28.sp,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Icon(
                      Ionicons.business_outline,
                      size: 28.sp,
                      color: const Color(0xFF0D47A1),
                    ),
                  ),
                ),
                title: const WidgetText(
                  text: 'UnionBank',
                  fontWeight: FontWeight.w600,
                ),
                subtitle: const WidgetText(
                  text: 'Connect your UnionBank account',
                  fontSize: 12,
                  textColor: Colors.grey,
                ),
                trailing: const Icon(Ionicons.chevron_forward),
                onTap: () {
                  Navigator.pop(ctx);
                  _linkBank('unionbank');
                },
              ),
              SizedBox(height: 12.h),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Link bank directly via WebView
  // ---------------------------------------------------------------------------

  Future<void> _linkBank(String bankId) async {
    final service = ref.read(bankSimulatorServiceProvider);
    final loginUrl = service.getLoginUrl(bankId);

    if (!mounted) return;

    // Open WebView directly for bank login
    final callbackCode = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (context) =>
            BankLoginWebView(loginUrl: loginUrl, referenceId: 'sim-$bankId'),
      ),
    );

    if (callbackCode == null || callbackCode.isEmpty) return;

    try {
      final linkedBank = await service.exchangeCodeAndLink(
        callbackCode,
        bankId,
      );

      try {
        final transactions = await service.fetchTransactions(bankId, limit: 50);
        await ref
            .read(linkedBankTransactionServiceProvider)
            .syncTransactions(bankId: bankId, transactions: transactions);
      } catch (e) {
        debugPrint('[BankSim] initial transaction import error: $e');
      }

      if (mounted) {
        final maskedAcct = linkedBank.accountNumber.length > 4
            ? '••••${linkedBank.accountNumber.substring(linkedBank.accountNumber.length - 4)}'
            : linkedBank.accountNumber;
        WidgetSnackbar.showSuccess(
          context: context,
          message: '${linkedBank.bankName} linked! Account: $maskedAcct',
        );
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: 'Linking failed: $e',
        );
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Edit name bottom sheet
  // ---------------------------------------------------------------------------

  void _showEditNameSheet(WalletModel wallet) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (context) => _EditNameForm(wallet: wallet),
    );
  }

  // ---------------------------------------------------------------------------
  // Delete confirmation dialog
  // ---------------------------------------------------------------------------

  void _showDeleteConfirmation(WalletModel wallet) {
    final allWallets = ref.read(walletsStreamProvider).value ?? [];
    final otherWallets = allWallets.where((w) => w.id != wallet.id).toList();
    final hasBalance = wallet.balance > 0;

    // If wallet has balance and there are other wallets, show transfer option
    if (hasBalance && otherWallets.isNotEmpty) {
      _showDeleteWithTransferModal(wallet, otherWallets);
    } else {
      _showSimpleDeleteDialog(wallet);
    }
  }

  void _showSimpleDeleteDialog(WalletModel wallet) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const WidgetText(
          text: 'Delete Wallet',
          fontWeight: FontWeight.bold,
        ),
        content: WidgetText(
          text:
              'Are you sure you want to delete "${wallet.name}"? This will remove all transactions associated with this wallet.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: WidgetText(text: 'Cancel', fontSize: 12.sp),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _performDelete(wallet);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: WidgetText(
              text: 'Delete',
              textColor: Colors.white,
              fontSize: 12.sp,
            ),
          ),
        ],
      ),
    );
  }

  void _showDeleteWithTransferModal(
    WalletModel wallet,
    List<WalletModel> otherWallets,
  ) {
    WalletModel? selectedWallet;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) => Padding(
            padding: EdgeInsets.only(
              left: 20.w,
              right: 20.w,
              top: 20.h,
              bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WidgetText(
                  text: 'Delete "${wallet.name}"',
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                ),
                SizedBox(height: 8.h),
                WidgetText(
                  text:
                      'This wallet has a balance of ${_homeAmount(wallet.balance)}. Would you like to transfer it to another wallet before deleting?',
                  fontSize: 13.sp,
                  textColor: Colors.grey,
                ),
                SizedBox(height: 16.h),

                // Transfer destination
                WidgetText(
                  text: 'Transfer balance to:',
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                ),
                SizedBox(height: 8.h),
                Wrap(
                  spacing: 8.w,
                  runSpacing: 8.h,
                  children: otherWallets.map((w) {
                    final isSelected = selectedWallet?.id == w.id;
                    return GestureDetector(
                      onTap: () => setModalState(() => selectedWallet = w),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12.w,
                          vertical: 8.h,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary.withValues(alpha: 0.15)
                              : Theme.of(
                                  this.context,
                                ).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12.r),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : Colors.transparent,
                            width: 1.5,
                          ),
                        ),
                        child: Row(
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
                              text: w.name,
                              fontSize: 12.sp,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              textColor: isSelected ? AppColors.primary : null,
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                SizedBox(height: 20.h),

                // Transfer & Delete button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: selectedWallet == null
                        ? null
                        : () async {
                            Navigator.pop(context);
                            await _transferAndDelete(wallet, selectedWallet!);
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: EdgeInsets.symmetric(vertical: 14.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                    child: WidgetText(
                      text: 'Transfer & Delete',
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      textColor: Colors.white,
                    ),
                  ),
                ),
                SizedBox(height: 8.h),

                // Delete without transferring
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () async {
                      Navigator.pop(context);
                      await _performDelete(wallet);
                    },
                    child: WidgetText(
                      text: 'Delete without transferring',
                      fontSize: 13.sp,
                      textColor: Colors.red,
                    ),
                  ),
                ),
                SizedBox(height: 8.h),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _transferAndDelete(
    WalletModel source,
    WalletModel destination,
  ) async {
    try {
      final walletService = ref.read(walletServiceProvider);
      if (walletService == null) return;

      // Transfer balance to destination wallet
      await walletService.transferBetweenWallets(
        fromWalletId: source.id,
        toWalletId: destination.id,
        amount: source.balance,
        fee: 0,
        description: '${source.name} Transfer',
        date: DateTime.now(),
        fromCurrentBalance: source.balance,
      );

      // Delete the wallet
      await ref.read(walletNotifierProvider.notifier).deleteWallet(source.id);

      if (mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message:
              '${_homeAmount(source.balance)} transferred to ${destination.name}. "${source.name}" deleted.',
        );
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(context: context, message: 'Failed: $e');
      }
    }
  }

  Future<void> _performDelete(WalletModel wallet) async {
    try {
      await ref.read(walletNotifierProvider.notifier).deleteWallet(wallet.id);
      if (mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message: '"${wallet.name}" deleted.',
        );
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: 'Failed to delete wallet.',
        );
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final walletState = ref.watch(walletNotifierProvider);
    final notifier = ref.read(walletNotifierProvider.notifier);
    final filteredWallets = notifier.filteredWallets;
    final userData = ref.watch(userDataProvider).value;
    final isBankLinked = userData?.isBankLinked ?? false;
    final username = userData?.username.trim() ?? '';
    final profileName = username.isNotEmpty ? username : userData?.email ?? '';

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/icons/spendsmart_logo_nobg.png',
              width: 28.w,
              height: 28.w,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) =>
                  const Icon(Ionicons.wallet_outline, color: AppColors.primary),
            ),
            SizedBox(width: 8.w),
            const WidgetText(text: 'SpendSmart', fontWeight: FontWeight.bold),
          ],
        ),
        actions: [
          IconButton(
            key: widget.balanceVisibilityTutorialKey,
            tooltip: _areBalancesVisible ? 'Hide balances' : 'Show balances',
            onPressed: () =>
                setState(() => _areBalancesVisible = !_areBalancesVisible),
            icon: Icon(
              _areBalancesVisible
                  ? Ionicons.eye_outline
                  : Ionicons.eye_off_outline,
              color: AppColors.primary,
            ),
          ),
          IconButton(
            key: widget.profileTutorialKey,
            tooltip: 'Profile',
            onPressed: () => context.navigateTo(const ProfileScreen()),
            icon: WidgetProfileAvatar(
              name: profileName,
              imageUrl: userData?.profilePicture,
              radius: 19.r,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: widget.addAccountTutorialKey,
        onPressed: _showAddAccountSheet,
        icon: const Icon(Ionicons.add),
        label: const Text('Add account'),
      ),
      body: RefreshIndicator(
        onRefresh: _handleRefresh,
        child: walletState.wallets.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) =>
              Center(child: WidgetText(text: 'Error loading wallets: $e')),
          data: (allWallets) {
            // Empty state
            if (allWallets.isEmpty && !isBankLinked) {
              return _buildEmptyState();
            }

            return _buildContent(
              filteredWallets: filteredWallets,
              allWallets: allWallets,
              isBankLinked: isBankLinked,
              userData: userData,
              walletState: walletState,
            );
          },
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Empty state
  // ---------------------------------------------------------------------------

  Widget _buildEmptyState() {
    return ListView(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      children: [
        SizedBox(height: 80.h),
        Icon(Ionicons.wallet_outline, size: 80.sp, color: Colors.grey.shade400),
        SizedBox(height: 16.h),
        Center(
          child: WidgetText(
            text: 'No wallets yet',
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: 8.h),
        Center(
          child: WidgetText(
            text:
                'Add your first account to start tracking\nwhere your money lives.',
            fontSize: 13.sp,
            textColor: Colors.grey,
            textAlign: TextAlign.center,
          ),
        ),
        SizedBox(height: 24.h),
        Center(
          child: ElevatedButton.icon(
            onPressed: _showAddAccountSheet,
            icon: const Icon(Ionicons.add),
            label: const WidgetText(
              text: 'Add your first account',
              textColor: Colors.white,
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12.r),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Main content
  // ---------------------------------------------------------------------------

  Widget _buildContent({
    required List<WalletModel> filteredWallets,
    required List<WalletModel> allWallets,
    required bool isBankLinked,
    required dynamic userData,
    required WalletState walletState,
  }) {
    final linkedBanks = ref.watch(linkedBanksStreamProvider).value ?? [];
    // Compute total balance sum for the "Accounts" section label
    final totalBalance =
        filteredWallets.fold<double>(0.0, (sum, w) => sum + w.balance) +
        linkedBanks.fold<double>(0.0, (sum, b) => sum + (b.lastBalance ?? 0.0));

    return ListView(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      children: [
        // Account count badge
        WidgetText(
          text:
              '${allWallets.length + linkedBanks.length} ACCOUNT${(allWallets.length + linkedBanks.length) == 1 ? '' : 'S'}',
          fontSize: 11.sp,
          fontWeight: FontWeight.w600,
          textColor: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        SizedBox(height: 12.h),

        // Net Worth Card
        NetWorthCard(isBalanceVisible: _areBalancesVisible),
        SizedBox(height: 20.h),

        // Accounts section label with total balance
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            WidgetText(
              text: 'Accounts',
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
            ),
            WidgetText(
              text: _homeAmount(totalBalance),
              fontSize: 14.sp,
              fontWeight: FontWeight.w500,
              textColor: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ],
        ),
        SizedBox(height: 12.h),

        // Grid layout of wallet cards + linked bank cards
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10.w,
            mainAxisSpacing: 10.h,
            childAspectRatio: 0.85,
          ),
          itemCount: filteredWallets.length + linkedBanks.length,
          itemBuilder: (context, index) {
            // Wallet cards first
            if (index < filteredWallets.length) {
              final wallet = filteredWallets[index];
              return WalletAccountCard(
                wallet: wallet,
                isBalanceVisible: _areBalancesVisible,
                onTap: () =>
                    context.navigateTo(WalletDetailScreen(wallet: wallet)),
                onEditTap: () => _showEditNameSheet(wallet),
                onLongPress: () => _showDeleteConfirmation(wallet),
              );
            }

            // Linked simulator bank cards
            final bankIndex = index - filteredWallets.length;
            final bank = linkedBanks[bankIndex];
            return _buildLinkedBankCard(bank);
          },
        ),
        SizedBox(height: 16.h),

        // Link Bank or E-Wallet tile
        _buildLinkBankTile(isBankLinked, userData),
        SizedBox(height: 80.h),
      ],
    );
  }

  /// Returns a human-readable label for the linked bank account.
  String _linkedBankLabel(dynamic userData) {
    if (userData?.isUnionBankLinked == true) {
      final acct = userData?.ubpAccountNumber as String?;
      if (acct != null && acct.isNotEmpty) {
        return 'UnionBank ••••$acct';
      }
      return 'UnionBank';
    }
    return 'Linked';
  }

  Widget _buildLinkBankTile(bool isBankLinked, dynamic userData) {
    return InkWell(
      onTap: () {
        if (isBankLinked) {
          context.navigateTo(const UnionBankDashboardScreen());
        } else {
          _showBankProviderChoice();
        }
      },
      borderRadius: BorderRadius.circular(12.r),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(
            color: isBankLinked
                ? Colors.green.withValues(alpha: 0.3)
                : Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isBankLinked ? Ionicons.checkmark_circle : Ionicons.link_outline,
              size: 24.sp,
              color: isBankLinked ? Colors.green : Colors.grey,
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WidgetText(
                    text: isBankLinked
                        ? 'Bank or E-Wallet Linked'
                        : 'Link Bank or E-Wallet',
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                    textColor: isBankLinked ? Colors.green : null,
                  ),
                  WidgetText(
                    text: isBankLinked
                        ? 'Account: ${_linkedBankLabel(userData)}'
                        : 'Connect a bank or e-wallet for auto-sync',
                    fontSize: 11.sp,
                    textColor: Colors.grey,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 20.sp, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  Widget _buildLinkedBankCard(LinkedBankModel bank) {
    // Mask account number: show last 4 digits only
    final maskedAccount = bank.accountNumber.length > 4
        ? '••••${bank.accountNumber.substring(bank.accountNumber.length - 4)}'
        : bank.accountNumber;

    return GestureDetector(
      onTap: () => context.navigateTo(LinkedBankDetailScreen(bank: bank)),
      onLongPress: () {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: WidgetText(
              text: 'Unlink ${bank.bankName}?',
              fontWeight: FontWeight.bold,
            ),
            content: const WidgetText(
              text: 'This will remove the linked bank account.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () async {
                  Navigator.pop(ctx);
                  await ref
                      .read(bankSimulatorServiceProvider)
                      .unlinkBank(bank.bankId);
                  if (mounted) {
                    WidgetSnackbar.showSuccess(
                      context: context,
                      message: '${bank.bankName} unlinked.',
                    );
                  }
                },
                child: const WidgetText(
                  text: 'Unlink',
                  textColor: Colors.white,
                ),
              ),
            ],
          ),
        );
      },
      child: Container(
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1B2F),
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Bank icon
            BankLogo(bankId: bank.bankId, size: 24.sp),
            SizedBox(height: 10.h),
            // Bank name
            WidgetText(
              text: bank.bankName,
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              textColor: Colors.white,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
            SizedBox(height: 4.h),
            WidgetText(
              text: maskedAccount,
              fontSize: 11.sp,
              textColor: Colors.white70,
            ),
            // Reserve this row on every card so the balance remains aligned.
            SizedBox(
              height: 14.h,
              child: !bank.includeInBudget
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
            SizedBox(height: 8.h),
            // Balance
            WidgetText(
              text: 'BALANCE',
              fontSize: 10.sp,
              fontWeight: FontWeight.w500,
              textColor: Colors.white60,
            ),
            SizedBox(height: 2.h),
            WidgetText(
              text: bank.lastBalance != null
                  ? _homeAmount(bank.lastBalance!)
                  : '---',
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

// =============================================================================
// Add Account Form (bottom sheet)
// =============================================================================

class _AddAccountForm extends ConsumerStatefulWidget {
  const _AddAccountForm();

  @override
  ConsumerState<_AddAccountForm> createState() => _AddAccountFormState();
}

class _AddAccountFormState extends ConsumerState<_AddAccountForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _interestRateController = TextEditingController();
  final _balanceController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _interestRateController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      // Parse optional interest rate
      double? interestRate;
      final rateText = _interestRateController.text.trim();
      if (rateText.isNotEmpty) {
        interestRate = double.tryParse(rateText);
      }

      // Parse optional initial balance
      double? initialBalance;
      final balanceText = _balanceController.text.trim();
      if (balanceText.isNotEmpty) {
        initialBalance = CurrencyInputFormatter.parse(balanceText);
        if (initialBalance == 0.0) initialBalance = null;
      }

      final name = _nameController.text.trim();
      final type = name.toLowerCase() == WalletType.cash.label.toLowerCase()
          ? WalletType.cash
          : WalletType.other;

      await ref
          .read(walletNotifierProvider.notifier)
          .createWallet(
            type: type,
            accountClassification: AccountClassification.debit,
            name: name,
            interestRate: interestRate,
            initialBalance: initialBalance,
          );
      if (mounted) {
        Navigator.pop(context);
        WidgetSnackbar.showSuccess(
          context: context,
          message: 'Wallet created successfully.',
        );
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: e is ArgumentError ? e.message : 'Failed to create wallet.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final keyboardInset = mediaQuery.viewInsets.bottom;
    // Keyboard open: sit right above it. Closed: clear the home indicator.
    final bottomInset = keyboardInset > 0
        ? keyboardInset
        : mediaQuery.viewPadding.bottom;

    return Padding(
      padding: EdgeInsets.only(
        left: 20.w,
        right: 20.w,
        top: 20.h,
        bottom: bottomInset + 16.h,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Fields scroll; the submit button below stays pinned above the keyboard
            Flexible(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title
                    Center(
                      child: WidgetText(
                        text: 'Add Account',
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 20.h),

                    // Account Name
                    TextFormField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: 'Account Name',
                        hintText: 'e.g. GCash, BPI Savings, Cash',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      maxLength: 50,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Account name is required.';
                        }
                        if (value.length > 50) {
                          return 'Name must be 50 characters or fewer.';
                        }
                        return null;
                      },
                    ),
                    SizedBox(height: 12.h),

                    // Interest Rate (optional)
                    TextFormField(
                      controller: _interestRateController,
                      decoration: InputDecoration(
                        labelText: 'Interest Rate (% per year)',
                        hintText: 'e.g. 2.5',
                        suffixText: '%',
                        helperText: 'Optional',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) return null;
                        final parsed = double.tryParse(value.trim());
                        if (parsed == null) {
                          return 'Enter a valid number.';
                        }
                        if (parsed < 0 || parsed > 100) {
                          return 'Must be between 0 and 100.';
                        }
                        return null;
                      },
                    ),
                    SizedBox(height: 12.h),

                    // Starting Balance (optional)
                    TextFormField(
                      controller: _balanceController,
                      decoration: InputDecoration(
                        labelText: 'Starting Balance',
                        hintText: 'e.g. 1,000',
                        prefixText: '₱ ',
                        helperText: 'Optional — will be recorded as income',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [CurrencyInputFormatter()],
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) return null;
                        final parsed = CurrencyInputFormatter.parse(value);
                        if (parsed <= 0 && value.trim().isNotEmpty) {
                          return 'Enter a valid number.';
                        }
                        if (parsed < 0) {
                          return 'Balance cannot be negative.';
                        }
                        return null;
                      },
                    ),
                    SizedBox(height: 16.h),

                    // Currency (fixed to PHP)
                    Row(
                      children: [
                        WidgetText(
                          text: 'Currency',
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w500,
                        ),
                        SizedBox(width: 12.w),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 12.w,
                            vertical: 8.h,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: WidgetText(
                            text: 'PHP (₱)',
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 16.h),

            // Submit button (pinned, always visible)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
                child: _isSubmitting
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: const CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : WidgetText(
                        text: 'Create Wallet',
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        textColor: Colors.white,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// Edit Name Form (bottom sheet)
// =============================================================================

class _EditNameForm extends ConsumerStatefulWidget {
  const _EditNameForm({required this.wallet});

  final WalletModel wallet;

  @override
  ConsumerState<_EditNameForm> createState() => _EditNameFormState();
}

class _EditNameFormState extends ConsumerState<_EditNameForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _interestRateController;
  late bool _includeInBudget;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.wallet.name);
    _interestRateController = TextEditingController(
      text: widget.wallet.interestRate != null
          ? widget.wallet.interestRate!.toString()
          : '',
    );
    _includeInBudget = widget.wallet.includeInBudget;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _interestRateController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      final notifier = ref.read(walletNotifierProvider.notifier);
      await notifier.updateWalletName(
        walletId: widget.wallet.id,
        name: _nameController.text.trim(),
      );
      // Update budget inclusion if changed
      if (_includeInBudget != widget.wallet.includeInBudget) {
        await notifier.updateWalletBudgetInclusion(
          walletId: widget.wallet.id,
          includeInBudget: _includeInBudget,
        );
      }
      // Update interest rate if changed
      final rateText = _interestRateController.text.trim();
      final newRate = rateText.isNotEmpty ? double.tryParse(rateText) : null;
      if (newRate != widget.wallet.interestRate) {
        await notifier.updateWalletInterestRate(
          walletId: widget.wallet.id,
          interestRate: newRate,
        );
      }
      if (mounted) {
        Navigator.pop(context);
        WidgetSnackbar.showSuccess(
          context: context,
          message: 'Wallet updated.',
        );
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: e is ArgumentError ? e.message : 'Failed to update wallet.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20.w,
        right: 20.w,
        top: 20.h,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: WidgetText(
                text: 'Edit Wallet',
                fontSize: 18.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 20.h),
            TextFormField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: 'Wallet Name',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
              maxLength: 50,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Wallet name is required.';
                }
                if (value.length > 50) {
                  return 'Name must be 50 characters or fewer.';
                }
                return null;
              },
            ),
            SizedBox(height: 12.h),

            // Include in Ready To Assign toggle (only shown for debit wallets)
            if (widget.wallet.isDebit) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: WidgetText(
                  text: 'Include in Ready To Assign',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                ),
                subtitle: WidgetText(
                  text: _includeInBudget
                      ? 'This wallet contributes to your budgetable balance.'
                      : 'This wallet is excluded from your budget.',
                  fontSize: 11.sp,
                  textColor: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                value: _includeInBudget,
                onChanged: (value) {
                  setState(() => _includeInBudget = value);
                },
              ),
              SizedBox(height: 12.h),
            ],

            // Interest Rate (optional)
            TextFormField(
              controller: _interestRateController,
              decoration: InputDecoration(
                labelText: 'Interest Rate (% per year)',
                hintText: 'e.g. 2.5',
                suffixText: '%',
                helperText: 'Optional',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) return null;
                final parsed = double.tryParse(value.trim());
                if (parsed == null) {
                  return 'Enter a valid number.';
                }
                if (parsed < 0 || parsed > 100) {
                  return 'Must be between 0 and 100.';
                }
                return null;
              },
            ),
            SizedBox(height: 16.h),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
                child: _isSubmitting
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: const CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : WidgetText(
                        text: 'Save',
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        textColor: Colors.white,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
