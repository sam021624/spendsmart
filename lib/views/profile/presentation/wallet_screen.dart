import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/wallet_model.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/providers/wallet_provider.dart';
import 'package:spendsmart/views/profile/presentation/wallet_detail_screen.dart';
import 'package:spendsmart/views/profile/widgets/finverse_wallet_card.dart';
import 'package:spendsmart/views/profile/widgets/net_worth_card.dart';
import 'package:spendsmart/views/profile/widgets/wallet_account_card.dart';

class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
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
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (context) => const _AddAccountForm(),
    );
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
              try {
                await ref
                    .read(walletNotifierProvider.notifier)
                    .deleteWallet(wallet.id);
                if (mounted) {
                  WidgetSnackbar.showSuccess(
                    context: this.context,
                    message: '"${wallet.name}" deleted.',
                  );
                }
              } catch (e) {
                if (mounted) {
                  WidgetSnackbar.showError(
                    context: this.context,
                    message: 'Failed to delete wallet.',
                  );
                }
              }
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

    return Scaffold(
      appBar: AppBar(
        title: WidgetText(
          text: 'Wallet',
          fontSize: 20.sp,
          fontWeight: FontWeight.bold,
        ),
        actions: [
          TextButton.icon(
            onPressed: _showAddAccountSheet,
            icon: Icon(Ionicons.add, size: 16.sp),
            label: WidgetText(
              text: 'Add account',
              fontSize: 12.sp,
              textColor: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddAccountSheet,
        child: const Icon(Ionicons.add),
      ),
      body: RefreshIndicator(
        onRefresh: _handleRefresh,
        child: walletState.wallets.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: WidgetText(text: 'Error loading wallets: $e'),
          ),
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
        Icon(
          Ionicons.wallet_outline,
          size: 80.sp,
          color: Colors.grey.shade400,
        ),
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
            text: 'Add your first account to start tracking\nwhere your money lives.',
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
    // Compute total balance sum for the "Accounts" section label
    final totalBalance =
        filteredWallets.fold<double>(0.0, (sum, w) => sum + w.balance);

    return ListView(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      children: [
        // Account count badge
        WidgetText(
          text: '${allWallets.length} ACCOUNT${allWallets.length == 1 ? '' : 'S'}',
          fontSize: 11.sp,
          fontWeight: FontWeight.w600,
          textColor: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        SizedBox(height: 12.h),

        // Net Worth Card
        const NetWorthCard(),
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
              text: formatPeso(totalBalance),
              fontSize: 14.sp,
              fontWeight: FontWeight.w500,
              textColor: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ],
        ),
        SizedBox(height: 12.h),

        // Horizontally scrollable wallet cards
        SizedBox(
          height: 190.h,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: filteredWallets.length + (isBankLinked ? 1 : 0),
            separatorBuilder: (_, __) => SizedBox(width: 12.w),
            itemBuilder: (context, index) {
              // Finverse card appended at the end
              if (index == filteredWallets.length && isBankLinked) {
                return FinverseWalletCard(
                  bankName: userData?.finverseBankName ?? 'Bank',
                  accountNumber: userData?.finverseAccountNumber ?? '****',
                  finverseBalance: walletState.finverseBalance,
                  lastSyncedAt: userData?.finverseLastSyncedAt,
                );
              }

              final wallet = filteredWallets[index];
              return WalletAccountCard(
                wallet: wallet,
                onTap: () => context.navigateTo(
                  WalletDetailScreen(wallet: wallet),
                ),
                onEditTap: () => _showEditNameSheet(wallet),
                onLongPress: () => _showDeleteConfirmation(wallet),
              );
            },
          ),
        ),
      ],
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
  AccountClassification _selectedClassification = AccountClassification.debit;
  WalletType _selectedType = WalletType.cash;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      await ref.read(walletNotifierProvider.notifier).createWallet(
            type: _selectedType,
            accountClassification: _selectedClassification,
            name: _nameController.text.trim(),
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
                hintText: 'e.g. My GCash',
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

            // Account Type (Debit / Credit)
            WidgetText(
              text: 'Account Type',
              fontSize: 13.sp,
              fontWeight: FontWeight.w500,
            ),
            SizedBox(height: 8.h),
            SegmentedButton<AccountClassification>(
              segments: const [
                ButtonSegment(
                  value: AccountClassification.debit,
                  label: Text('Debit'),
                  icon: Icon(Ionicons.card_outline),
                ),
                ButtonSegment(
                  value: AccountClassification.credit,
                  label: Text('Credit'),
                  icon: Icon(Ionicons.card_outline),
                ),
              ],
              selected: {_selectedClassification},
              onSelectionChanged: (selection) {
                setState(() => _selectedClassification = selection.first);
              },
            ),
            SizedBox(height: 16.h),

            // Wallet Type
            WidgetText(
              text: 'Wallet Type',
              fontSize: 13.sp,
              fontWeight: FontWeight.w500,
            ),
            SizedBox(height: 8.h),
            DropdownButtonFormField<WalletType>(
              initialValue: _selectedType,
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
              items: WalletType.values.map((type) {
                return DropdownMenuItem(
                  value: type,
                  child: Text(type.label),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _selectedType = value);
                }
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
                  padding:
                      EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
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
            SizedBox(height: 24.h),

            // Submit button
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
                        width: 20.w,
                        height: 20.h,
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
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.wallet.name);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      await ref.read(walletNotifierProvider.notifier).updateWalletName(
            walletId: widget.wallet.id,
            name: _nameController.text.trim(),
          );
      if (mounted) {
        Navigator.pop(context);
        WidgetSnackbar.showSuccess(
          context: context,
          message: 'Wallet name updated.',
        );
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message:
              e is ArgumentError ? e.message : 'Failed to update wallet name.',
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
                text: 'Edit Wallet Name',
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
            SizedBox(height: 20.h),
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
                        width: 20.w,
                        height: 20.h,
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
