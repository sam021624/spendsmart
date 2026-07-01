import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/models/wallet_model.dart';
import 'package:spendsmart/models/wallet_transaction_model.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/services/activity_log_service.dart';
import 'package:spendsmart/services/bank_linking_service.dart';
import 'package:spendsmart/services/unionbank_service.dart';
import 'package:spendsmart/services/wallet_service.dart';

// ---------------------------------------------------------------------------
// WalletService provider — scoped to the current user (null-safe pattern)
// ---------------------------------------------------------------------------

final walletServiceProvider = Provider<WalletService?>((ref) {
  final authState = ref.watch(authStateProvider);
  final user = authState.value;
  if (user == null) return null;
  return WalletService(user.uid);
});

// ---------------------------------------------------------------------------
// Stream providers
// ---------------------------------------------------------------------------

/// Streams all wallets for the current user.
/// Used by modals to populate account dropdowns.
final walletsStreamProvider =
    StreamProvider.autoDispose<List<WalletModel>>((ref) {
  final service = ref.watch(walletServiceProvider);
  if (service == null) return Stream.value([]);
  return service.watchWallets();
});

/// Streams transactions for a specific wallet (family provider keyed by walletId).
final walletTransactionsProvider = StreamProvider.autoDispose
    .family<List<WalletTransactionModel>, String>((ref, walletId) {
  final service = ref.watch(walletServiceProvider);
  if (service == null) return Stream.value([]);
  return service.watchTransactions(walletId);
});

// ---------------------------------------------------------------------------
// WalletTabFilter enum
// ---------------------------------------------------------------------------

enum WalletTabFilter { all, assets, liabilities }

// ---------------------------------------------------------------------------
// WalletState
// ---------------------------------------------------------------------------

class WalletState {
  final AsyncValue<List<WalletModel>> wallets;
  final AsyncValue<double?> finverseBalance;
  final AsyncValue<double?> unionBankBalance;
  final WalletTabFilter activeTab;
  final bool isRefreshing;

  const WalletState({
    this.wallets = const AsyncValue.loading(),
    this.finverseBalance = const AsyncValue.data(null),
    this.unionBankBalance = const AsyncValue.data(null),
    this.activeTab = WalletTabFilter.all,
    this.isRefreshing = false,
  });

  WalletState copyWith({
    AsyncValue<List<WalletModel>>? wallets,
    AsyncValue<double?>? finverseBalance,
    AsyncValue<double?>? unionBankBalance,
    WalletTabFilter? activeTab,
    bool? isRefreshing,
  }) =>
      WalletState(
        wallets: wallets ?? this.wallets,
        finverseBalance: finverseBalance ?? this.finverseBalance,
        unionBankBalance: unionBankBalance ?? this.unionBankBalance,
        activeTab: activeTab ?? this.activeTab,
        isRefreshing: isRefreshing ?? this.isRefreshing,
      );
}

// ---------------------------------------------------------------------------
// WalletNotifier
// ---------------------------------------------------------------------------

class WalletNotifier extends Notifier<WalletState> {
  @override
  WalletState build() {
    // Subscribe to the wallet stream via ref.listen
    ref.listen<AsyncValue<List<WalletModel>>>(walletsStreamProvider,
        (previous, next) {
      state = state.copyWith(wallets: next);
    });

    // Seed initial wallet state from the current stream value
    final walletsAsync = ref.read(walletsStreamProvider);
    final initialState = WalletState(wallets: walletsAsync);

    // Fetch Finverse balance on init
    _fetchFinverseBalance();

    // Fetch UnionBank balance on init
    _fetchUnionBankBalance();

    return initialState;
  }

  // ---------------------------------------------------------------------------
  // Derived getters
  // ---------------------------------------------------------------------------

  /// Returns wallets filtered by the active tab.
  List<WalletModel> get filteredWallets {
    final walletList = state.wallets.value ?? [];
    switch (state.activeTab) {
      case WalletTabFilter.all:
        return walletList;
      case WalletTabFilter.assets:
        return walletList
            .where((w) => w.accountClassification == AccountClassification.debit)
            .toList();
      case WalletTabFilter.liabilities:
        return walletList
            .where(
                (w) => w.accountClassification == AccountClassification.credit)
            .toList();
    }
  }

  /// Computes net worth:
  /// Σ(debitWallet.balance) - Σ(creditWallet.balance) + finverseBalance? + unionBankBalance?
  double get netWorth {
    final walletList = state.wallets.value ?? [];
    double total = 0.0;
    for (final wallet in walletList) {
      total += wallet.netWorthContribution;
    }

    // Include Finverse balance when available
    final finBalance = state.finverseBalance.value;
    if (finBalance != null) {
      total += finBalance;
    }

    // Include UnionBank balance when available
    final ubpBalance = state.unionBankBalance.value;
    if (ubpBalance != null) {
      total += ubpBalance;
    }

    return total;
  }

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  /// Refreshes wallet data and re-fetches Finverse & UnionBank balances.
  Future<void> refresh() async {
    state = state.copyWith(isRefreshing: true);
    await _fetchFinverseBalance();
    await _fetchUnionBankBalance();
    state = state.copyWith(isRefreshing: false);
  }

  /// Sets the active tab filter.
  void setTab(WalletTabFilter tab) {
    state = state.copyWith(activeTab: tab);
  }

  /// Creates a new wallet via WalletService.
  Future<void> createWallet({
    required WalletType type,
    required AccountClassification accountClassification,
    required String name,
    double? interestRate,
    double? initialBalance,
  }) async {
    final service = ref.read(walletServiceProvider);
    if (service == null) return;
    await service.createWallet(
      type: type,
      accountClassification: accountClassification,
      name: name,
      interestRate: interestRate,
      initialBalance: initialBalance,
    );

    // Log walletCreated activity
    await ActivityLogService.log(
      type: ActivityType.walletCreated,
      description: 'Created wallet "$name" (${type.name})',
      metadata: {
        'walletName': name,
        'walletType': type.name,
        'accountClassification': accountClassification.name,
        if (interestRate != null) 'interestRate': interestRate,
        if (initialBalance != null) 'initialBalance': initialBalance,
      },
    );
  }

  /// Updates the display name of an existing wallet.
  Future<void> updateWalletName({
    required String walletId,
    required String name,
  }) async {
    final service = ref.read(walletServiceProvider);
    if (service == null) return;
    await service.updateWalletName(walletId: walletId, name: name);
  }

  /// Updates whether a wallet is included in the Ready To Assign calculation.
  Future<void> updateWalletBudgetInclusion({
    required String walletId,
    required bool includeInBudget,
  }) async {
    final service = ref.read(walletServiceProvider);
    if (service == null) return;
    await service.updateWalletBudgetInclusion(
      walletId: walletId,
      includeInBudget: includeInBudget,
    );
  }

  /// Updates or removes the interest rate of a wallet.
  Future<void> updateWalletInterestRate({
    required String walletId,
    required double? interestRate,
  }) async {
    final service = ref.read(walletServiceProvider);
    if (service == null) return;
    await service.updateWalletInterestRate(
      walletId: walletId,
      interestRate: interestRate,
    );
  }

  /// Deletes a wallet and all its transactions.
  Future<void> deleteWallet(String walletId) async {
    final service = ref.read(walletServiceProvider);
    if (service == null) return;

    // Look up wallet name before deletion for the activity log
    final walletList = state.wallets.value ?? [];
    final wallet = walletList.where((w) => w.id == walletId).firstOrNull;
    final walletName = wallet?.name ?? 'Unknown';

    await service.deleteWallet(walletId);

    // Log walletDeleted activity
    await ActivityLogService.log(
      type: ActivityType.walletDeleted,
      description: 'Deleted wallet "$walletName"',
      metadata: {
        'walletId': walletId,
        'walletName': walletName,
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  /// Fetches the Finverse bank balance if the user has a linked bank account.
  Future<void> _fetchFinverseBalance() async {
    final userData = ref.read(userDataProvider).value;
    if (userData == null || !userData.isFinverseLinked) {
      state = state.copyWith(finverseBalance: const AsyncValue.data(null));
      return;
    }

    state = state.copyWith(finverseBalance: const AsyncValue.loading());
    try {
      final bankService = ref.read(bankLinkingServiceProvider);
      final data = await bankService.getBankData();
      final balance = (data['balance'] as num?)?.toDouble();
      state = state.copyWith(finverseBalance: AsyncValue.data(balance));
    } catch (e, st) {
      state = state.copyWith(finverseBalance: AsyncValue.error(e, st));
    }
  }

  /// Fetches the UnionBank balance if the user has a linked UBP account.
  Future<void> _fetchUnionBankBalance() async {
    final userData = ref.read(userDataProvider).value;
    if (userData == null || !userData.isUnionBankLinked) {
      state = state.copyWith(unionBankBalance: const AsyncValue.data(null));
      return;
    }

    state = state.copyWith(unionBankBalance: const AsyncValue.loading());
    try {
      final ubpService = ref.read(unionBankServiceProvider);
      final data = await ubpService.getBankData();
      final balance = (data['balance'] as num?)?.toDouble();
      state = state.copyWith(unionBankBalance: AsyncValue.data(balance));
    } catch (e, st) {
      state = state.copyWith(unionBankBalance: AsyncValue.error(e, st));
    }
  }
}

// ---------------------------------------------------------------------------
// WalletNotifier provider
// ---------------------------------------------------------------------------

final walletNotifierProvider =
    NotifierProvider.autoDispose<WalletNotifier, WalletState>(
  WalletNotifier.new,
);
