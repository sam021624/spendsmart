# Implementation Plan: Wallet-Based Balance

## Overview

This plan converts the SpendSmart envelope budgeting system from a `monthlyIncome`-driven balance model to a wallet-derived balance model. The core changes are: rewriting `unallocatedBalanceProvider`, adding a new `totalAvailableProvider`, updating the envelope screen balance card, and removing `monthlyIncome` increments from the income and allocation flows.

## Tasks

- [x] 1. Rewrite balance providers
  - [x] 1.1 Rewrite `unallocatedBalanceProvider` and add `totalAvailableProvider` in `lib/providers/balance_provider.dart`
    - Replace `user.monthlyIncome` with sum of debit wallet balances from `walletsStreamProvider`
    - Add `totalAvailableProvider` that sums only debit wallet balances and returns 0.0 when empty
    - Remove clamping to 0 — allow negative values for over-budget indicator
    - Watch `walletsStreamProvider`, `envelopesStreamProvider`, `goalsStreamProvider`, and `userDataProvider` (for `totalSavings` only)
    - Return 0.0 when streams are loading or unavailable
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 2.7, 2.8, 2.9, 2.10_

  - [ ]* 1.2 Write property test: Total Available sums only debit wallet balances
    - **Property 1: Total Available sums only debit wallet balances**
    - Generate lists of wallets with mixed `accountClassification` (debit/credit) and verify the provider returns only the sum of debit wallet balances
    - **Validates: Requirements 1.1, 1.2, 1.4, 1.5, 1.6**

  - [ ]* 1.3 Write property test: Unallocated Balance formula correctness
    - **Property 2: Unallocated Balance formula correctness**
    - Generate arbitrary debit wallet balances, envelope budgetAmounts, goal currentAmounts, and vault balance; verify result equals `Σ(debitWallet.balance) - Σ(envelope.budgetAmount) - Σ(goal.currentAmount) - totalSavings`
    - **Validates: Requirements 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 2.10**

  - [ ]* 1.4 Write property test: monthlyIncome independence
    - **Property 3: monthlyIncome independence**
    - Generate two user documents differing only in `monthlyIncome` and verify both produce identical `totalAvailable` and `unallocatedBalance` values
    - **Validates: Requirements 2.8, 4.1, 4.6**

- [x] 2. Update Envelope Screen balance card
  - [x] 2.1 Update `_buildTotalBalanceCard` in `lib/views/envelope/presentation/envelope_screen.dart` to use `totalAvailableProvider`
    - Replace `totalBalance` (sum of `remainingAmount`) with `ref.watch(totalAvailableProvider)` for the "Total Available" display
    - Keep `unallocatedBalanceProvider` for the "Unallocated" line
    - Show error indicator when `walletsStreamProvider` is in error state
    - _Requirements: 1.1, 1.2, 1.3, 1.7_

  - [x] 2.2 Rewrite `_showDepositModal` in `lib/views/envelope/presentation/envelope_screen.dart` to deposit to a wallet
    - Replace the "New Income" path that updates `monthlyIncome` with a wallet transaction via `walletService.addTransaction`
    - Add a wallet selector dropdown (reuse pattern from income modal)
    - Keep the "From Savings" path unchanged (it modifies `totalSavings`)
    - _Requirements: 4.2, 4.4_

- [x] 3. Checkpoint - Ensure providers and UI compile correctly
  - Ensure all tests pass, ask the user if questions arise.

- [x] 4. Remove monthlyIncome increments from service layer
  - [x] 4.1 Remove `monthlyIncome` increment from `apply5030Allocation` in `lib/services/envelope_service.dart`
    - Remove the `'monthlyIncome': FieldValue.increment(...)` line from the batch write
    - Keep `totalSavings` increment intact
    - Remove the `totalAllocated` variable that computed the monthlyIncome increment amount
    - _Requirements: 4.5_

  - [x] 4.2 Remove `depositIncome` call from income modal in `lib/views/home/widgets/income_modal.dart`
    - Remove step 4 (`await envelopeService.depositIncome(amount: amount)`) from the `_submit` method
    - The wallet transaction in steps 1-2 already handles adding funds to wallet balances
    - Mark `depositIncome` method as `@Deprecated` in `envelope_service.dart`
    - _Requirements: 4.3_

  - [ ]* 4.3 Write unit tests for EnvelopeService changes
    - Verify `apply5030Allocation` batch write does not include `monthlyIncome` update
    - Verify income modal no longer calls `depositIncome`
    - Verify `monthlyIncome` field is retained on the user document (not deleted or zeroed)
    - _Requirements: 4.3, 4.5, 4.7_

- [x] 5. Validate budget operations against wallet-derived balance
  - [ ]* 5.1 Write property test: Envelope budget validation correctness
    - **Property 4: Envelope budget validation correctness**
    - Generate arbitrary budget amounts `a` and unallocated balances `u`; verify validation passes iff `a > 0 AND a <= u` (or `a == 0` for unallocated envelopes)
    - **Validates: Requirements 3.2, 3.3, 3.4, 3.6, 5.1, 5.2**

  - [ ]* 5.2 Write property test: Deduct and Transfer validation against remainingAmount
    - **Property 5: Deduct and Transfer validation against remainingAmount**
    - Generate arbitrary deduction/transfer amounts `a` and envelope `remainingAmount` `r`; verify validation passes iff `a > 0 AND a <= r`, independent of unallocated balance
    - **Validates: Requirements 5.3, 5.5**

- [x] 6. Final checkpoint - Ensure all tests pass
  - Ensure all tests pass, ask the user if questions arise.

## Notes

- Tasks marked with `*` are optional and can be skipped for faster MVP
- Each task references specific requirements for traceability
- Checkpoints ensure incremental validation
- Property tests validate universal correctness properties from the design document
- The budget modal (`lib/views/envelope/widgets/budget_modal.dart`) already uses `unallocatedBalanceProvider` and requires no code changes — the provider rewrite propagates automatically
- The envelope creation modal validation logic already exists in `envelope_screen.dart` and will work correctly with the new provider values
- The `depositIncome` method should be marked `@Deprecated` rather than deleted, to avoid breaking any other callers

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1"] },
    { "id": 1, "tasks": ["1.2", "1.3", "1.4", "2.1", "4.1", "4.2"] },
    { "id": 2, "tasks": ["2.2", "4.3", "5.1", "5.2"] }
  ]
}
```
