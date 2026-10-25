# Design Document: Wallet-Based Balance

## Overview

This feature replaces the `monthlyIncome`-driven balance calculation with a wallet-derived model. Currently, the `unallocatedBalanceProvider` computes available funds as `monthlyIncome - envelopes - goals - vault`. After this change, the source of truth becomes the sum of all debit wallet balances, making the budgeting system reflect actual money held across wallet accounts.

The change is primarily a provider-level refactor. The existing `walletsStreamProvider` already streams wallet data in real time. The `unallocatedBalanceProvider` will be rewritten to watch wallet balances instead of `user.monthlyIncome`. Downstream consumers (envelope screen, budget modal, envelope creation modal) already depend on `unallocatedBalanceProvider` and will automatically pick up the new calculation without code changes, aside from the "Total Available" display which needs a new dedicated provider.

### Key Design Decisions

1. **New `totalAvailableProvider`**: A separate provider that sums debit wallet balances, used by the envelope screen's balance card. This keeps concerns separated from the unallocated calculation.
2. **Allow negative unallocated balance**: Unlike the current implementation which clamps to 0, the new provider returns negative values so the UI can show an over-budget indicator.
3. **Retain `monthlyIncome` field**: The field stays in Firestore for backward compatibility and non-balance features (Insights screen), but is no longer read by balance providers.
4. **Deposit flow changes**: The deposit modal on the envelope screen will add funds to a wallet instead of incrementing `monthlyIncome`. The income modal already deposits to wallets but also calls `depositIncome()` — that call will be removed.

---

## Architecture

```mermaid
graph TD
    subgraph "Data Sources (Firestore Streams)"
        WS[walletsStreamProvider]
        ES[envelopesStreamProvider]
        GS[goalsStreamProvider]
        UD[userDataProvider]
    end

    subgraph "Computed Providers"
        TAP[totalAvailableProvider]
        UBP[unallocatedBalanceProvider]
    end

    subgraph "UI Consumers"
        EC[Envelope Screen - Balance Card]
        ECM[Envelope Creation Modal]
        BM[Budget Adjustment Modal]
    end

    WS -->|debit wallets only| TAP
    WS -->|debit wallets only| UBP
    ES -->|sum budgetAmount| UBP
    GS -->|sum currentAmount| UBP
    UD -->|totalSavings| UBP

    TAP --> EC
    UBP --> EC
    UBP --> ECM
    UBP --> BM
```

The architecture follows the existing Riverpod reactive pattern. Providers watch upstream streams and recompute automatically when any input changes.

---

## Components and Interfaces

### 1. `totalAvailableProvider` (NEW)

**File:** `lib/providers/balance_provider.dart`

```dart
final totalAvailableProvider = Provider<double>((ref) {
  final wallets = ref.watch(walletsStreamProvider).value ?? [];
  final debitWallets = wallets.where((w) => w.isDebit);
  return debitWallets.fold(0.0, (sum, w) => sum + w.balance);
});
```

- Watches `walletsStreamProvider`
- Filters to debit wallets only (`accountClassification == debit`)
- Returns sum of `balance` fields
- Returns 0.0 when wallets are loading or unavailable

### 2. `unallocatedBalanceProvider` (MODIFIED)

**File:** `lib/providers/balance_provider.dart`

```dart
final unallocatedBalanceProvider = Provider<double>((ref) {
  final wallets = ref.watch(walletsStreamProvider).value ?? [];
  final envelopes = ref.watch(envelopesStreamProvider).value ?? [];
  final goals = ref.watch(goalsStreamProvider).value ?? [];
  final user = ref.watch(userDataProvider).value;

  final totalWalletBalance = wallets
      .where((w) => w.isDebit)
      .fold(0.0, (sum, w) => sum + w.balance);

  final totalEnvelopes = envelopes.fold(0.0, (sum, e) => sum + e.budgetAmount);
  final totalGoals = goals.fold(0.0, (sum, g) => sum + g.currentAmount);
  final vault = user?.totalSavings ?? 0.0;

  return totalWalletBalance - totalEnvelopes - totalGoals - vault;
});
```

**Changes from current:**
- Removes `user.monthlyIncome` dependency
- Adds `walletsStreamProvider` dependency
- Removes clamping to 0 (allows negative values)
- No longer requires user to be non-null for wallet calculation

### 3. Envelope Screen Updates

**File:** `lib/views/envelope/presentation/envelope_screen.dart`

- `_buildTotalBalanceCard`: Replace `totalBalance` (sum of `remainingAmount`) with `ref.watch(totalAvailableProvider)` for the "Total Available" display
- Keep `unallocatedBalanceProvider` usage for the "Unallocated" line
- Deposit modal: Instead of updating `monthlyIncome`, add a wallet transaction to the selected wallet

### 4. Income Modal Updates

**File:** `lib/views/home/widgets/income_modal.dart`

- Remove the call to `envelopeService.depositIncome(amount: amount)` which increments `monthlyIncome`
- The wallet transaction already handles adding funds to the wallet balance

### 5. EnvelopeService Updates

**File:** `lib/services/envelope_service.dart`

- `apply5030Allocation`: Remove the `monthlyIncome` increment from the batch write
- `depositIncome`: Mark as deprecated or remove (no longer needed for balance calculation)

### 6. Budget Modal (NO CHANGES)

**File:** `lib/views/envelope/widgets/budget_modal.dart`

- Already uses `ref.watch(unallocatedBalanceProvider)` for validation
- No code changes needed — the provider change propagates automatically

---

## Data Models

### WalletModel (existing, no changes)

| Field | Type | Description |
|-------|------|-------------|
| `id` | `String` | Firestore document ID |
| `type` | `WalletType` | cash, gcash, maya, bpi, unionbank, security_bank, other |
| `accountClassification` | `AccountClassification` | `debit` or `credit` |
| `name` | `String` | Display name (max 50 chars) |
| `balance` | `double` | Current balance in PHP |
| `createdAt` | `DateTime` | Creation timestamp |

### User Document Fields (relevant subset)

| Field | Type | Change |
|-------|------|--------|
| `monthlyIncome` | `double` | **No longer read** by balance providers. Retained for Insights. |
| `totalSavings` | `double` | Still used as vault balance in unallocated calculation |

### Computed Values

| Value | Formula |
|-------|---------|
| `totalAvailable` | `Σ(wallet.balance) where wallet.isDebit` |
| `unallocatedBalance` | `totalAvailable - Σ(envelope.budgetAmount) - Σ(goal.currentAmount) - user.totalSavings` |

---

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system — essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Total Available sums only debit wallet balances

*For any* list of wallets with mixed `accountClassification` values (debit and credit) and arbitrary non-negative balances, the `totalAvailableProvider` SHALL return a value equal to the sum of `balance` fields of only those wallets where `accountClassification == debit`, and SHALL return 0.0 when the list is empty or contains no debit wallets.

**Validates: Requirements 1.1, 1.2, 1.4, 1.5, 1.6**

### Property 2: Unallocated Balance formula correctness

*For any* list of debit wallets with arbitrary balances, any list of envelopes with arbitrary `budgetAmount` values, any list of goals with arbitrary `currentAmount` values, and any non-negative vault balance (`totalSavings`), the `unallocatedBalanceProvider` SHALL return a value exactly equal to `Σ(debitWallet.balance) - Σ(envelope.budgetAmount) - Σ(goal.currentAmount) - totalSavings`, including negative results when deductions exceed wallet balances.

**Validates: Requirements 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 2.10**

### Property 3: monthlyIncome independence

*For any* set of valid inputs (wallets, envelopes, goals, vault balance), the computed `unallocatedBalance` and `totalAvailable` values SHALL be identical regardless of the value of `monthlyIncome` on the user document. That is, for any two user documents differing only in `monthlyIncome`, the balance providers SHALL produce the same output.

**Validates: Requirements 2.8, 4.1, 4.6**

### Property 4: Envelope budget validation correctness

*For any* budget amount `a` and unallocated balance `u`, the envelope creation/add-mode validation SHALL pass if and only if `a > 0 AND a <= u` (or `a == 0` for unallocated envelopes). When `u <= 0`, validation SHALL reject all positive amounts. When `a > u > 0`, validation SHALL reject the amount.

**Validates: Requirements 3.2, 3.3, 3.4, 3.6, 5.1, 5.2**

### Property 5: Deduct and Transfer validation against remainingAmount

*For any* deduction or transfer amount `a` and envelope `remainingAmount` `r`, the deduct/transfer validation SHALL pass if and only if `a > 0 AND a <= r`, independent of the current unallocated balance. The unallocated balance SHALL NOT be consulted for deduct or transfer operations.

**Validates: Requirements 5.3, 5.5**

---

## Error Handling

### Provider Error States

| Scenario | Behavior |
|----------|----------|
| `walletsStreamProvider` emits error | `totalAvailableProvider` returns 0.0; `unallocatedBalanceProvider` returns 0.0 |
| `walletsStreamProvider` still loading | Both providers return 0.0 (`.value ?? []` yields empty list) |
| `envelopesStreamProvider` emits error | `unallocatedBalanceProvider` treats envelopes as empty list (0 deduction) |
| `goalsStreamProvider` emits error | `unallocatedBalanceProvider` treats goals as empty list (0 deduction) |
| `userDataProvider` is null | Vault balance defaults to 0.0 |
| All streams unavailable | Both providers return 0.0 |

### UI Error Indicators

- When `walletsStreamProvider` is in error state, the Envelope Screen balance card should show a subtle error icon alongside ₱0.00 to indicate data is unavailable rather than the user having zero funds.
- The existing `envelopesAsync.when(error:)` handler in the envelope screen already shows an error message for envelope stream failures.

### Deposit Flow Errors

- If the wallet transaction fails during deposit (e.g., Firestore write error), the modal should display a snackbar error and keep the modal open (existing pattern in `income_modal.dart`).
- If the selected wallet no longer exists at write time, the Firestore transaction will throw and the error is caught by the existing try/catch in the modal.

### Validation Edge Cases

- Budget amount of exactly 0.00: Bypasses unallocated validation (creates an "unallocated" envelope placeholder).
- Negative unallocated balance: UI shows red text for the unallocated amount; all "Add" operations are disabled since any positive amount exceeds a negative unallocated balance.
- Concurrent modification: If another device changes wallet balances while a modal is open, Riverpod's reactive rebuild will re-validate the entered amount against the new unallocated balance.

---

## Testing Strategy

### Property-Based Tests

Property-based testing is appropriate for this feature because the core logic involves pure computations (summing, filtering, formula evaluation) and validation functions with clear input/output behavior that varies meaningfully across a wide input space.

**Library:** `fast_check` (Dart property-based testing library)
**Minimum iterations:** 100 per property test

Each property test will be tagged with a comment referencing the design property:
- **Feature: wallet-based-balance, Property 1: Total Available sums only debit wallet balances**
- **Feature: wallet-based-balance, Property 2: Unallocated Balance formula correctness**
- **Feature: wallet-based-balance, Property 3: monthlyIncome independence**
- **Feature: wallet-based-balance, Property 4: Envelope budget validation correctness**
- **Feature: wallet-based-balance, Property 5: Deduct and Transfer validation against remainingAmount**

### Unit Tests (Example-Based)

| Test | Validates |
|------|-----------|
| Envelope screen displays ₱0.00 with error indicator when wallet stream errors | Req 1.7 |
| Envelope creation modal shows "No unallocated funds" when balance is 0 | Req 3.3 |
| Envelope creation modal displays current unallocated balance | Req 3.1 |
| Deposit modal creates wallet transaction instead of updating monthlyIncome | Req 4.4 |
| `apply5030Allocation` batch write does not include monthlyIncome update | Req 4.5 |
| Income modal does not call `depositIncome` | Req 4.3 |
| monthlyIncome field is retained after deposit operations | Req 4.7 |

### Integration Tests

| Test | Validates |
|------|-----------|
| Provider reactively recomputes when wallet balance stream emits new value | Req 1.3, 2.7 |
| Envelope creation modal re-validates when unallocated balance changes | Req 3.7 |
| Budget adjustment modal uses wallet-derived unallocated balance | Req 5.4 |
| Full deposit flow: income modal → wallet transaction → balance update | Req 4.3, 4.4 |

### Test Architecture

```
test/
├── unit/
│   ├── balance_provider_test.dart          # Property tests for Properties 1-3
│   ├── budget_validation_test.dart         # Property tests for Properties 4-5
│   └── envelope_service_test.dart          # Unit tests for apply5030Allocation changes
├── widget/
│   ├── envelope_screen_test.dart           # Widget tests for UI display
│   ├── envelope_creation_modal_test.dart   # Widget tests for validation UX
│   └── budget_modal_test.dart              # Widget tests for adjustment validation
└── integration/
    └── wallet_balance_flow_test.dart       # End-to-end deposit and balance flow
```

