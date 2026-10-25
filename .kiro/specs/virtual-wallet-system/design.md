# Design Document — Virtual Wallet System

## Overview

The Virtual Wallet System transforms the existing stub `WalletScreen` into a fully functional multi-account wallet manager for SpendSmart. Users can track where their money physically lives across Philippine digital wallets and bank accounts (Cash, GCash, Maya, BPI, UnionBank, Security Bank, and a generic "Other" type), view a computed net worth summary, log income and expenses tied to specific wallets, and transfer funds between accounts.

The feature integrates with three existing systems:
- **Envelope budgeting** — expenses deduct from both a wallet balance and an envelope's `remainingAmount`; income triggers the 50/30/20 allocation rule across Needs/Wants envelopes
- **Finverse bank linking** — the linked bank balance appears as a read-only wallet card and is included in the net worth calculation
- **Activity log** — all wallet operations are recorded in `users/{uid}/activityLog`

The center FAB on `NavigationScreen` is replaced with a `TransactionSelectorSheet` that routes the user to the correct modal (Expense, Income, or Transfer).

### Key Design Decisions

**Why a `WalletNotifier` (NotifierProvider) instead of a plain StreamProvider?**
The wallet screen needs to coordinate async state across multiple sources: the Firestore wallet stream, the Finverse Cloud Function call, and the active tab filter. A `NotifierProvider.autoDispose` gives a single place to hold that state and expose derived values (filtered wallet list, net worth) without scattering logic across the widget tree.

**Why keep the 50/30/20 logic in a pure Dart function?**
The allocation math is a pure transformation of (income amount, envelopes list) → (per-envelope deltas). Keeping it pure makes it trivially testable with property-based tests and decouples it from Firestore writes, which are handled separately by `EnvelopeService`.

**Why extend `WalletModel` rather than create a new model?**
The existing `WalletModel` already has the right shape. Adding `accountClassification` and expanding `WalletType` is a non-breaking extension — existing Firestore documents without the new field fall back to `debit` via `orElse`.

---

## Architecture

The feature follows the same pattern used throughout SpendSmart:

```
WalletScreen / WalletDetailScreen / Modals
  └─ ConsumerWidget / ConsumerStatefulWidget
       └─ watches walletNotifierProvider (NotifierProvider.autoDispose)
            └─ WalletNotifier
                 ├─ WalletService (Firestore CRUD + atomic balance updates)
                 ├─ BankLinkingService (getBankData Cloud Function)
                 └─ EnvelopeService (income allocation, expense deduction)
```

```
NavigationScreen
  └─ Center FAB → TransactionSelectorSheet (bottom sheet)
       ├─ Expense → ExpenseModal
       ├─ Income  → IncomeModal
       └─ Transfer → TransferModal
```

### Mermaid — Component Interaction

```mermaid
flowchart TD
    FAB[Center FAB] --> TSS[TransactionSelectorSheet]
    TSS --> EM[ExpenseModal]
    TSS --> IM[IncomeModal]
    TSS --> TM[TransferModal]

    EM --> WS[WalletService.addTransaction expense]
    EM --> ES[EnvelopeService.addTransaction]

    IM --> WS2[WalletService.addTransaction income]
    IM --> ES2[EnvelopeService.depositIncome + allocate5030]

    TM --> WS3[WalletService.transferBetweenWallets]

    WS --> FS[(Firestore wallets)]
    ES --> FS2[(Firestore envelopes + transactions)]
    WS3 --> FS

    WalletScreen --> WN[WalletNotifier]
    WN --> WS4[WalletService.watchWallets stream]
    WN --> BLS[BankLinkingService.getBankData]
    WN --> FS
```

---

## Components and Interfaces

### 1. WalletModel (extended)

Extends the existing model with `accountClassification` and expands `WalletType`.

```dart
enum WalletType { cash, gcash, maya, bpi, unionbank, security_bank, other }

enum AccountClassification { debit, credit }

class WalletModel {
  final String id;
  final WalletType type;
  final AccountClassification accountClassification; // NEW
  final String name;
  final double balance;
  final DateTime createdAt;
}
```

`WalletModel.fromMap` falls back to `AccountClassification.debit` when the field is absent (backward compatibility with existing Firestore documents).

### 2. WalletService (extended)

New and modified methods on the existing `WalletService`:

```dart
// Modified: accepts accountClassification
Future<void> createWallet({
  required WalletType type,
  required AccountClassification accountClassification,
  required String name,
});

// NEW: atomic transfer between two wallets
Future<void> transferBetweenWallets({
  required String fromWalletId,
  required String toWalletId,
  required double amount,
  required double fee,
  required String description,
  required DateTime date,
  required double fromCurrentBalance,
});

// NEW: static validation for transfer inputs
static void validateTransfer({
  required double amount,
  required double fee,
  required double fromBalance,
  required String fromWalletId,
  required String toWalletId,
});
```

`transferBetweenWallets` uses `FirebaseFirestore.runTransaction` to atomically:
1. Read the latest `fromWallet` balance
2. Verify `amount + fee ≤ latestBalance` (authoritative check)
3. Deduct `amount + fee` from `fromWallet.balance`
4. Add `amount` to `toWallet.balance`
5. Write an `expense` transaction record under `fromWallet/transactions`
6. Write an `income` transaction record under `toWallet/transactions`

### 3. EnvelopeService (extended)

New methods for income allocation:

```dart
// NEW: adds amount to user's monthlyIncome field
Future<void> depositIncome({required double amount});

// NEW: pure function — computes per-envelope deltas for 50/30/20 rule
// Returns a map of envelopeId → amountToAdd
static Map<String, double> compute5030Allocation({
  required double incomeAmount,
  required List<EnvelopeModel> needsEnvelopes,
  required List<EnvelopeModel> wantsEnvelopes,
});

// NEW: applies the computed deltas to Firestore in a batch write
Future<void> apply5030Allocation({
  required Map<String, double> needsDeltas,
  required Map<String, double> wantsDeltas,
});
```

`compute5030Allocation` is a **pure static function** with no Firestore dependency. It:
- Computes `needsPortion = (incomeAmount * 0.50).roundToDecimalPlaces(2)`
- Computes `wantsPortion = (incomeAmount * 0.30).roundToDecimalPlaces(2)`
- Distributes each portion proportionally across envelopes by `budgetAmount`
- If a category has no envelopes, returns an empty map for that category (the caller adds the portion to unallocated balance)

### 4. ActivityLogService (extended)

New `ActivityType` values:

```dart
enum ActivityType {
  // ... existing values ...
  walletCreated,
  walletDeleted,
  walletTransfer,
  // expenseLogged and incomeDeposited already exist
}
```

### 5. WalletNotifier

A `NotifierProvider.autoDispose` that manages the wallet screen's state:

```dart
class WalletState {
  final AsyncValue<List<WalletModel>> wallets;
  final AsyncValue<double?> finverseBalance;
  final WalletTabFilter activeTab; // all | assets | liabilities
  final bool isRefreshing;
}

enum WalletTabFilter { all, assets, liabilities }

class WalletNotifier extends AutoDisposeNotifier<WalletState> {
  // Derived: filtered wallet list based on activeTab
  List<WalletModel> get filteredWallets;

  // Derived: net worth computation
  double get netWorth;

  // Actions
  Future<void> refresh();
  void setTab(WalletTabFilter tab);
  Future<void> createWallet({...});
  Future<void> updateWalletName({...});
  Future<void> deleteWallet(String walletId);
}
```

The notifier subscribes to `WalletService.watchWallets()` via `ref.listen` and fetches the Finverse balance on init and on explicit refresh.

### 6. Wallet Providers

```dart
// Scoped to current user (null-safe, same pattern as envelopeServiceProvider)
final walletServiceProvider = Provider<WalletService?>((ref) { ... });

// Main screen state
final walletNotifierProvider =
    NotifierProvider.autoDispose<WalletNotifier, WalletState>(...);

// Per-wallet transaction stream (family)
final walletTransactionsProvider =
    StreamProvider.autoDispose.family<List<WalletTransactionModel>, String>(
  (ref, walletId) { ... },
);

// All wallets stream (used by modals to populate account dropdowns)
final walletsStreamProvider =
    StreamProvider.autoDispose<List<WalletModel>>((ref) { ... });
```

### 7. UI Components

| Component | File | Description |
|---|---|---|
| `WalletScreen` | `views/profile/presentation/wallet_screen.dart` | Main wallet list screen |
| `WalletDetailScreen` | `views/profile/presentation/wallet_detail_screen.dart` | Per-wallet transaction history |
| `TransactionSelectorSheet` | `views/home/widgets/transaction_selector_sheet.dart` | Bottom sheet with Transfer/Income/Expense options |
| `ExpenseModal` | `views/home/widgets/expense_modal.dart` | Log expense with wallet + envelope selection |
| `IncomeModal` | `views/home/widgets/income_modal.dart` | Record income with 50/30/20 preview |
| `TransferModal` | `views/home/widgets/transfer_modal.dart` | Wallet-to-wallet transfer |
| `WalletAccountCard` | `views/profile/widgets/wallet_account_card.dart` | Colored card for a single wallet |
| `FinverseWalletCard` | `views/profile/widgets/finverse_wallet_card.dart` | Read-only Finverse bank card |
| `NetWorthCard` | `views/profile/widgets/net_worth_card.dart` | Net worth summary with tab filter |
| `AllocationPreviewWidget` | `views/home/widgets/allocation_preview_widget.dart` | 50/30/20 breakdown shown in IncomeModal |

---

## Data Models

### Updated WalletModel

```dart
class WalletModel {
  final String id;
  final WalletType type;                          // expanded enum
  final AccountClassification accountClassification; // NEW field
  final String name;
  final double balance;
  final DateTime createdAt;

  // Convenience getters
  bool get isDebit => accountClassification == AccountClassification.debit;
  bool get isCredit => accountClassification == AccountClassification.credit;

  // Display value for net worth calculation:
  // Debit → positive balance; Credit → negative (used credit)
  double get netWorthContribution =>
      isDebit ? balance : -balance;
}
```

### Firestore Schema Changes

```
users/{uid}/wallets/{walletId}
  type                String   ("cash" | "gcash" | "maya" | "bpi" | "unionbank" | "security_bank" | "other")
  accountClassification String  ("debit" | "credit")   ← NEW
  name                String
  balance             Number
  createdAt           Timestamp

  transactions/{txId}
    type              String   ("income" | "expense")
    amount            Number
    description       String
    date              Timestamp
    createdAt         Timestamp
```

### Net Worth Formula

```
netWorth = Σ(debitWallet.balance) - Σ(creditWallet.balance) + finverseBalance?
```

Where `finverseBalance` is included only when `user.isBankLinked == true`.

### 50/30/20 Allocation Formula

```
needsPortion  = round(income × 0.50, 2)
wantsPortion  = round(income × 0.30, 2)
savingsPortion = round(income × 0.20, 2)

For each Needs envelope i with budget Bᵢ:
  delta_i = round(needsPortion × (Bᵢ / Σ Bⱼ), 2)

For each Wants envelope i with budget Bᵢ:
  delta_i = round(wantsPortion × (Bᵢ / Σ Bⱼ), 2)

If no Needs envelopes: needsPortion → unallocated balance
If no Wants envelopes: wantsPortion → unallocated balance
```

### Wallet Type Color and Icon Mapping

| WalletType | Card Color | Icon |
|---|---|---|
| `cash` | `Color(0xFF4CAF50)` (green) | `Ionicons.cash_outline` |
| `gcash` | `Color(0xFF007DFF)` (GCash blue) | `assets/icons/gcash.png` |
| `maya` | `Color(0xFF00B4D8)` (Maya teal) | `assets/icons/maya.png` |
| `bpi` | `Color(0xFFD32F2F)` (BPI red) | `assets/icons/bpi.png` |
| `unionbank` | `Color(0xFF1565C0)` (UnionBank navy) | `Ionicons.business_outline` |
| `security_bank` | `Color(0xFFE65100)` (Security Bank orange) | `Ionicons.shield_outline` |
| `other` | `Color(0xFF757575)` (neutral grey) | `Ionicons.wallet_outline` |

---

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system — essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Wallet name validation

*For any* string used as a wallet name, `WalletService.createWallet` SHALL accept names of 1–50 characters and reject empty strings and strings exceeding 50 characters by throwing an `ArgumentError`.

**Validates: Requirements 1.9, 1.10**

---

### Property 2: Wallet card renders all required fields

*For any* `WalletModel` instance, the rendered `WalletAccountCard` widget SHALL display the wallet's name, account classification label (Debit / Credit), currency label (PHP), and balance value.

**Validates: Requirements 1.11, 1.12, 1.13**

---

### Property 3: Wallet type color mapping is exhaustive and distinct

*For any* `WalletType` enum value, the color mapping function SHALL return a non-null `Color`, and no two distinct `WalletType` values SHALL map to the same `Color`.

**Validates: Requirements 1.18, 11.2, 11.3**

---

### Property 4: Net worth formula correctness

*For any* list of `WalletModel` instances with arbitrary balances and account classifications, the computed net worth SHALL equal the sum of all debit wallet balances minus the sum of all credit wallet balances. When a Finverse balance is provided, it SHALL be added to this sum.

**Validates: Requirements 2.1, 2.2, 2.3**

---

### Property 5: Net worth currency formatting

*For any* `double` value representing a net worth amount, the formatted display string SHALL match the pattern `₱X,XXX.XX` with exactly two decimal places and a leading `₱` symbol.

**Validates: Requirements 2.5**

---

### Property 6: Finverse wallet card renders all required fields

*For any* `UserModel` with `isBankLinked == true`, the rendered `FinverseWalletCard` SHALL display the `finverseBankName`, the `finverseAccountNumber`, and the fetched balance.

**Validates: Requirements 3.2**

---

### Property 7: Wallet tab filtering

*For any* list of wallets with mixed `AccountClassification` values, filtering by `WalletTabFilter.assets` SHALL return only wallets where `accountClassification == debit`, and filtering by `WalletTabFilter.liabilities` SHALL return only wallets where `accountClassification == credit`. Filtering by `WalletTabFilter.all` SHALL return all wallets unchanged.

**Validates: Requirements 1.4, 1.5, 1.6**

---

### Property 8: Expense deduction correctness

*For any* valid expense amount `a` (where `0.01 ≤ a ≤ walletBalance`) and a wallet with balance `b`, after a successful expense transaction the wallet balance SHALL equal `b - a` and the selected envelope's `remainingAmount` SHALL decrease by `a`.

**Validates: Requirements 5.3, 5.5**

---

### Property 9: Expense validation rejects overdraft

*For any* expense amount `a` that exceeds the wallet's current balance `b` (i.e., `a > b`), `WalletService.validateAddTransaction` SHALL throw an `ArgumentError`.

**Validates: Requirements 5.6, 10.2**

---

### Property 10: Income balance update correctness

*For any* valid income amount `a` and a wallet with balance `b`, after a successful income transaction the wallet balance SHALL equal `b + a`.

**Validates: Requirements 6.3**

---

### Property 11: 50/30/20 proportional distribution

*For any* income amount `I` and any non-empty list of Needs envelopes with budgets `B₁…Bₙ`, `compute5030Allocation` SHALL distribute exactly `round(I × 0.50, 2)` across the Needs envelopes such that each envelope `i` receives `round(needsPortion × (Bᵢ / ΣBⱼ), 2)`, and the same proportional rule SHALL apply to the 30% Wants portion. The savings portion SHALL equal `round(I × 0.20, 2)`.

**Validates: Requirements 7.2, 7.3, 7.9**

---

### Property 12: Transfer balance invariant

*For any* valid transfer of amount `a` with fee `f` from a wallet with balance `b_from` to a wallet with balance `b_to` (where `a + f ≤ b_from`), after a successful transfer the from-wallet balance SHALL equal `b_from - a - f` and the to-wallet balance SHALL equal `b_to + a`.

**Validates: Requirements 8.2**

---

### Property 13: Transfer validation rejects insufficient funds

*For any* transfer where `amount + fee > fromWallet.balance`, `WalletService.validateTransfer` SHALL throw an `ArgumentError`.

**Validates: Requirements 8.5**

---

### Property 14: Transaction amount formatting

*For any* `WalletTransactionModel` with `type == income` and `amount > 0`, the formatted display string SHALL start with `+₱`. *For any* transaction with `type == expense` and `amount > 0`, the formatted display string SHALL start with `-₱`. *For any* transaction with `amount == 0`, the formatted string SHALL start with `₱` without a sign prefix.

**Validates: Requirements 9.4, 9.5, 9.6**

---

### Property 15: WalletModel serialization round-trip

*For any* `WalletModel` instance (including the new `accountClassification` field), serializing to a `Map<String, dynamic>` via `toMap()` and deserializing via `WalletModel.fromMap()` SHALL produce a model equal to the original.

**Validates: Requirements 11.4, 11.5**

---

### Property 16: Transaction amount and description validation

*For any* amount outside `[0.01, 9,999,999.99]`, `WalletService.validateAddTransaction` SHALL throw an `ArgumentError`. *For any* description that is empty or exceeds 200 characters, `validateAddTransaction` SHALL throw an `ArgumentError`. *For any* date strictly after today's date, `validateAddTransaction` SHALL throw an `ArgumentError`.

**Validates: Requirements 10.1, 10.5, 10.6**

---

## Error Handling

### WalletService Errors

All validation failures throw `ArgumentError` with a descriptive message (existing pattern). Callers (modals and notifier) catch these and surface them as inline form validation messages using `WidgetSnackbar.showError` or field-level error text.

### Finverse Balance Fetch Failure

When `getBankData` throws a `FirebaseFunctionsException`:
- `WalletNotifier` sets `finverseBalance` to `AsyncError`
- `FinverseWalletCard` displays the last known balance (if any) with a warning icon and "Could not refresh balance" subtitle
- Net worth is computed using the last known Finverse balance; if no prior balance exists, the Finverse contribution is treated as `0`

### Firestore Transaction Failures

`WalletService.addTransaction` and `transferBetweenWallets` use `FirebaseFirestore.runTransaction`. On failure (network error, contention), the exception propagates to the modal, which shows a snackbar error and keeps the modal open so the user can retry.

### Concurrent Balance Modification

The authoritative balance check inside `runTransaction` guards against stale reads. If the balance has changed between the pre-flight check and the transaction commit, the transaction aborts and throws, which the modal surfaces as "Transaction failed — please try again."

### Empty Wallet List

`WalletScreen` shows an empty state illustration with a "Add your first account" CTA when the wallet stream returns an empty list.

### No Envelopes for 50/30/20

When `compute5030Allocation` receives an empty Needs or Wants list, it returns an empty map for that category. The `IncomeModal` displays a note: "No [Needs/Wants] envelopes — this portion will remain unallocated."

---

## Testing Strategy

### Unit Tests

Unit tests cover specific examples, edge cases, and error conditions:

- `WalletModel.fromMap` / `toMap` round-trip with all wallet types and both account classifications
- `WalletModel.netWorthContribution` returns positive for debit, negative for credit
- `WalletService.validateAddTransaction` — boundary values (₱0.00, ₱0.01, ₱9,999,999.99, ₱10,000,000.00), empty description, 200-char description, 201-char description, today's date, tomorrow's date
- `WalletService.validateTransfer` — same wallet IDs, zero amount, amount + fee exactly equals balance (accepted), amount + fee exceeds balance by ₱0.01 (rejected)
- `EnvelopeService.compute5030Allocation` — single Needs envelope, multiple Needs envelopes, empty Needs list, empty Wants list, income of ₱0.01
- Net worth formula with all-debit wallets, all-credit wallets, mixed wallets, with and without Finverse balance
- Transaction amount formatting — income, expense, zero amount

### Property-Based Tests

Property-based testing is appropriate for this feature because it contains pure functions (net worth formula, 50/30/20 allocation, validation logic, formatting) whose correctness must hold across a wide input space.

**Library:** [`dart_test` + `fast_check`](https://pub.dev/packages/fast_check) (or `propcheck` for Dart). Each test runs a minimum of **100 iterations**.

Each property test is tagged with a comment in the format:
`// Feature: virtual-wallet-system, Property N: <property_text>`

**Property tests to implement:**

| Property | Generator Inputs | Assertion |
|---|---|---|
| P1: Wallet name validation | Random strings of length 0–100 | Accept 1–50, reject 0 and >50 |
| P2: Wallet card renders all fields | Random `WalletModel` instances | All fields present in widget tree |
| P3: Wallet type color mapping | All `WalletType` enum values | Non-null, all distinct |
| P4: Net worth formula | Random wallet lists with random balances and classifications | Formula holds |
| P5: Net worth formatting | Random doubles in [−9,999,999.99, 9,999,999.99] | Matches `₱X,XXX.XX` pattern |
| P6: Finverse card renders fields | Random `UserModel` with bank data | All three fields present |
| P7: Tab filtering | Random wallet lists with mixed classifications | Correct subset returned per tab |
| P8: Expense deduction | Random balance `b`, random amount `a ≤ b` | Balance = `b - a`, envelope decremented |
| P9: Expense overdraft rejection | Random balance `b`, random amount `a > b` | `ArgumentError` thrown |
| P10: Income balance update | Random balance `b`, random income `a` | Balance = `b + a` |
| P11: 50/30/20 distribution | Random income, random envelope lists | Proportional distribution correct |
| P12: Transfer balance invariant | Random balances, amounts, fees (valid) | Both balances updated correctly |
| P13: Transfer insufficient funds | Random scenarios where `a + f > b_from` | `ArgumentError` thrown |
| P14: Transaction formatting | Random amounts, random types | Correct sign prefix |
| P15: WalletModel round-trip | Random `WalletModel` instances | `fromMap(toMap(m)) == m` |
| P16: Amount/description/date validation | Random out-of-range values | `ArgumentError` thrown |

### Integration Tests

Integration tests use mocked Firestore (via `fake_cloud_firestore`) and mocked Cloud Functions:

- `WalletService.addTransaction` — income and expense paths, verifying both the wallet balance and the transaction sub-document are written atomically
- `WalletService.transferBetweenWallets` — verifying both wallet documents and both transaction sub-documents are written in a single Firestore transaction
- `WalletService.deleteWallet` — verifying the wallet document and all transaction sub-documents are deleted
- `WalletNotifier` — verifying the Finverse balance is fetched on init and on refresh, and that the net worth updates reactively when the wallet stream emits new data
- `ActivityLogService` — verifying `walletCreated`, `walletDeleted`, `walletTransfer`, `expenseLogged`, and `incomeDeposited` entries are written with correct metadata

### Widget Tests

Widget tests cover the UI layer using `flutter_test` and `mocktail` for provider mocking:

- `WalletScreen` — empty state, populated state with mixed wallet types, tab switching
- `TransactionSelectorSheet` — all three options visible, each routes to the correct modal
- `ExpenseModal` — field validation errors (no wallet, no envelope, zero amount, overdraft)
- `IncomeModal` — 50/30/20 preview shown, savings wallet selector appears after confirmation
- `TransferModal` — same-wallet validation error, insufficient funds error
- `FinverseWalletCard` — error state (shows warning icon), success state (shows balance and timestamp)
