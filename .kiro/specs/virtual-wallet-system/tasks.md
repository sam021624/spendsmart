# Implementation Tasks — Virtual Wallet System

## Task Overview

Tasks are ordered to respect dependencies: data layer first, then services, then state/providers, then UI, then integration.

---

- [x] 1. Extend WalletModel with AccountClassification and expanded WalletType
  - Add `AccountClassification` enum (`debit`, `credit`) to `lib/models/wallet_model.dart`
  - Expand `WalletType` enum to include `cash`, `unionbank`, `security_bank`, `other` (keeping existing `gcash`, `maya`, `bpi`)
  - Add `accountClassification` field to `WalletModel` with `fromMap` fallback to `debit` for backward compatibility
  - Add `isDebit`, `isCredit` convenience getters
  - Add `netWorthContribution` getter: returns `balance` for debit, `-balance` for credit
  - Update `toMap()` to serialize `accountClassification` and the expanded `type`
  - **Requirements:** 11.1, 11.4, 11.5

- [x] 2. Extend WalletService with transfer support and updated createWallet signature
  - Update `createWallet` to accept `AccountClassification accountClassification` parameter and persist it to Firestore
  - Add static `validateTransfer` method: rejects same wallet IDs, zero/negative amount, negative fee, `amount + fee > fromBalance`
  - Add `transferBetweenWallets` method using `FirebaseFirestore.runTransaction` to atomically: read latest from-wallet balance, verify funds, deduct `amount + fee` from from-wallet, add `amount` to to-wallet, write `expense` transaction under from-wallet, write `income` transaction under to-wallet
  - **Requirements:** 8.2, 8.3, 8.4, 8.5, 8.6, 8.7, 8.8, 10.1–10.7, 11.5

- [x] 3. Extend EnvelopeService with income deposit and 50/30/20 allocation
  - Add `depositIncome({required double amount})` method that increments `monthlyIncome` on the user document
  - Add pure static `compute5030Allocation` function: takes `incomeAmount`, `needsEnvelopes`, `wantsEnvelopes`; returns `{needsDeltas: Map<String,double>, wantsDeltas: Map<String,double>, savingsPortion: double}`; distributes proportionally by `budgetAmount`; returns empty maps for empty envelope lists
  - Add `apply5030Allocation` method that applies the computed deltas to envelope `remainingAmount` fields in a Firestore batch write; increments `monthlyIncome` and `totalSavings` on the user document
  - **Requirements:** 6.5, 7.2, 7.3, 7.4, 7.5, 7.8, 7.9

- [x] 4. Extend ActivityLogService with wallet activity types
  - Add `walletCreated`, `walletDeleted`, `walletTransfer` to the `ActivityType` enum (or equivalent string constants used by the existing activity log)
  - Ensure `expenseLogged` and `incomeDeposited` types already exist (verify, add if missing)
  - **Requirements:** 12.1, 12.2, 12.3, 12.4, 12.5

- [x] 5. Add Riverpod providers for wallet feature
  - Add `walletServiceProvider` scoped to the current user (same null-safe pattern as `envelopeServiceProvider`)
  - Add `walletsStreamProvider` (`StreamProvider.autoDispose`) that streams `List<WalletModel>` from `WalletService.watchWallets()`
  - Add `walletTransactionsProvider` (`StreamProvider.autoDispose.family<List<WalletTransactionModel>, String>`) for per-wallet transaction streams
  - Add `WalletState` class with fields: `wallets` (`AsyncValue<List<WalletModel>>`), `finverseBalance` (`AsyncValue<double?>`), `activeTab` (`WalletTabFilter`), `isRefreshing` (`bool`)
  - Add `WalletTabFilter` enum (`all`, `assets`, `liabilities`)
  - Add `WalletNotifier` (`NotifierProvider.autoDispose`) with: `filteredWallets` derived getter, `netWorth` derived getter, `refresh()`, `setTab()`, `createWallet()`, `updateWalletName()`, `deleteWallet()` actions; subscribes to wallet stream via `ref.listen`; fetches Finverse balance on init and refresh
  - **Requirements:** 1.3–1.6, 2.1–2.5, 3.1–3.6

- [x] 6. Build WalletAccountCard and FinverseWalletCard widgets
  - Create `lib/views/profile/widgets/wallet_account_card.dart`: colored card showing wallet name, type label (Debit/Credit), currency (PHP), balance labeled "BALANCE" for debit or "USED CREDIT" for credit; edit icon tap opens edit form; long-press triggers delete confirmation; card color and icon driven by wallet type mapping from design doc
  - Create `lib/views/profile/widgets/finverse_wallet_card.dart`: read-only card showing `finverseBankName`, `finverseAccountNumber`, fetched balance, last synced timestamp from `finverseLastSyncedAt`; shows warning icon when `finverseBalance` is `AsyncError`; no edit/delete affordances
  - **Requirements:** 1.11, 1.12, 1.13, 1.14, 1.16, 1.18, 3.2, 3.3, 3.6

- [x] 7. Build NetWorthCard widget
  - Create `lib/views/profile/widgets/net_worth_card.dart`: displays computed net worth formatted as `₱X,XXX.XX`; three toggle tabs (All / Assets / Liabilities) that call `WalletNotifier.setTab()`; "Assets minus liabilities" subtitle
  - **Requirements:** 1.2, 1.3, 2.5

- [x] 8. Build WalletScreen
  - Replace the stub `lib/views/profile/presentation/wallet_screen.dart` with a full `ConsumerStatefulWidget`
  - Header row: "Wallet" title + "+ Add account" button
  - Account count badge (e.g., "4 ACCOUNTS")
  - `NetWorthCard` below header
  - "Accounts" section label with total balance sum
  - Horizontally scrollable row of `WalletAccountCard` widgets (filtered by active tab from `WalletNotifier.filteredWallets`); `FinverseWalletCard` appended when `isBankLinked == true`
  - Empty state when no wallets exist
  - Floating "+" FAB that opens the Add Account bottom sheet form
  - Add Account form: Account Name field, Account Type selector (Debit/Credit), Wallet Type selector (Cash/GCash/Maya/BPI/UnionBank/Security Bank/Other), Currency fixed to PHP; validates name 1–50 chars; calls `WalletNotifier.createWallet()`
  - Edit name form (opened from card edit icon): pre-populated name field; calls `WalletNotifier.updateWalletName()`
  - Delete confirmation dialog (opened from card long-press): calls `WalletNotifier.deleteWallet()`
  - Pull-to-refresh calls `WalletNotifier.refresh()`
  - Tapping a wallet card navigates to `WalletDetailScreen`
  - **Requirements:** 1.1–1.18, 2.1–2.5, 3.1–3.6

- [x] 9. Build WalletDetailScreen
  - Create `lib/views/profile/presentation/wallet_detail_screen.dart`
  - Displays wallet name and current balance at the top
  - Scrollable list of wallet transactions from `walletTransactionsProvider(walletId)`, ordered by date descending
  - Each transaction row shows: type icon, description, date, and amount formatted as `+₱X.XX` for income, `-₱X.XX` for expense, `₱0.00` for zero
  - Reactively updates when new transactions arrive via the stream
  - **Requirements:** 9.1–9.7

- [x] 10. Build TransactionSelectorSheet
  - Create `lib/views/home/widgets/transaction_selector_sheet.dart`
  - Bottom sheet with three tappable rows: Transfer (transfer icon, "Move money between debit accounts"), Income (down-arrow icon, "Record new money coming in"), Expense (up-arrow icon, "Log spending from a wallet or card")
  - Tapping Transfer closes the sheet and opens `TransferModal`
  - Tapping Income closes the sheet and opens `IncomeModal`
  - Tapping Expense closes the sheet and opens `ExpenseModal`
  - Dismissing without selection returns to previous state with no changes
  - **Requirements:** 4.1–4.5

- [x] 11. Replace center FAB with TransactionSelectorSheet
  - Update `lib/views/home/navigation_screen.dart` (or wherever the center FAB is defined)
  - Change the center FAB `onPressed` to show `TransactionSelectorSheet` as a modal bottom sheet instead of the existing expense-only modal
  - **Requirements:** 4.1

- [x] 12. Build ExpenseModal
  - Create `lib/views/home/widgets/expense_modal.dart`
  - Fields: Amount (PHP ₱, numeric), Account (dropdown from `walletsStreamProvider`), Category (envelope dropdown from existing envelopes stream), Note (optional, max 200 chars), Date and Time (defaults to now)
  - Validation: amount > 0, wallet selected, envelope selected; for debit wallets amount must not exceed balance; shows inline error messages
  - On submit: calls `WalletService.addTransaction` (expense) + `EnvelopeService.addTransaction` atomically; logs `expenseLogged` activity entry; closes modal on success; shows snackbar error and keeps modal open on failure
  - **Requirements:** 5.1–5.10, 12.2

- [x] 13. Build AllocationPreviewWidget
  - Create `lib/views/home/widgets/allocation_preview_widget.dart`
  - Displays three rows: "50% Needs — ₱X.XX", "30% Wants — ₱X.XX", "20% Savings — ₱X.XX"
  - Accepts `incomeAmount` and recomputes preview reactively as the user types
  - Shows "No Needs envelopes — will remain unallocated" note when applicable
  - Shows "No Wants envelopes — will remain unallocated" note when applicable
  - **Requirements:** 7.1, 7.4, 7.5

- [x] 14. Build IncomeModal
  - Create `lib/views/home/widgets/income_modal.dart`
  - Fields: Amount (PHP ₱, numeric), Account (dropdown from `walletsStreamProvider`), Note (optional, max 200 chars), Date and Time (defaults to now)
  - Shows `AllocationPreviewWidget` below the amount field, updating as user types
  - Validation: amount > 0, wallet selected; shows inline error messages
  - On "Save income" tap: shows savings wallet selector prompt (dropdown of all wallets) for the 20% portion; on confirmation calls `WalletService.addTransaction` (income on selected wallet), `WalletService.addTransaction` (income on savings wallet for 20%), `EnvelopeService.apply5030Allocation`, `EnvelopeService.depositIncome`; logs `incomeDeposited` activity entry; closes modal on success
  - **Requirements:** 6.1–6.8, 7.1–7.9, 12.3

- [x] 15. Build TransferModal
  - Create `lib/views/home/widgets/transfer_modal.dart`
  - Fields: From Account (dropdown from `walletsStreamProvider`), To Account (dropdown from `walletsStreamProvider`), Amount (PHP ₱, numeric), Transfer Fee (PHP ₱, optional, defaults to 0.00), Note (optional, max 200 chars), Date and Time (defaults to now); shows "Available: ₱X.XX" hint below Amount field
  - Validation: from and to wallets selected, from ≠ to, amount > 0, amount + fee ≤ from-wallet balance; shows inline error messages
  - On submit: calls `WalletService.transferBetweenWallets`; logs `walletTransfer` activity entry; closes modal on success; shows snackbar error and keeps modal open on failure
  - **Requirements:** 8.1–8.9, 12.4

- [x] 16. Wire activity log entries for wallet operations
  - In `WalletNotifier.createWallet()`: call `ActivityLogService.log(type: walletCreated, ...)`
  - In `WalletNotifier.deleteWallet()`: call `ActivityLogService.log(type: walletDeleted, ...)`
  - In `TransferModal` submit handler: call `ActivityLogService.log(type: walletTransfer, ...)`
  - In `ExpenseModal` submit handler: call `ActivityLogService.log(type: expenseLogged, ...)`
  - In `IncomeModal` submit handler: call `ActivityLogService.log(type: incomeDeposited, ...)`
  - **Requirements:** 12.1–12.5

- [x] 17. Write property-based and unit tests
  - Add `fast_check` (or equivalent PBT library) to `pubspec.yaml` dev dependencies if not already present
  - Write property tests P1–P16 as defined in design.md, each tagged with `// Feature: virtual-wallet-system, Property N:`
  - Write unit tests for `WalletModel.fromMap`/`toMap` round-trip, `netWorthContribution`, `validateAddTransaction` boundary values, `validateTransfer` edge cases, `compute5030Allocation` with single/multiple/empty envelope lists
  - Write widget tests for `WalletScreen` (empty state, populated, tab switching), `TransactionSelectorSheet` (all three options route correctly), `ExpenseModal` (validation errors), `IncomeModal` (50/30/20 preview, savings wallet prompt), `TransferModal` (same-wallet error, insufficient funds), `FinverseWalletCard` (error state, success state)
  - **Requirements:** all (via properties 1–16)
