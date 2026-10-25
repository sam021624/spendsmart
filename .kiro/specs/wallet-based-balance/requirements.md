# Requirements Document

## Introduction

This document defines the requirements for transitioning the SpendSmart envelope budgeting system from a `monthlyIncome`-driven balance model to a **wallet-derived balance model**. Currently, the "Total Available" and "Unallocated Balance" values are computed from the `monthlyIncome` field on the user document. This feature changes the source of truth so that these values are derived from the sum of all debit wallet balances, making the budgeting system reflect actual money held across wallet accounts.

The existing virtual wallet system (wallets, balances, WalletNotifier, walletsStreamProvider) is already implemented. This feature modifies the `unallocatedBalanceProvider`, the envelope creation validation logic, and the envelope screen's "Total Available" display to use wallet-derived values instead of `monthlyIncome`.

---

## Glossary

- **Balance_Provider**: The Riverpod provider (`unallocatedBalanceProvider`) that computes the unallocated balance available for budgeting.
- **Total_Available**: The aggregate balance displayed on the Envelope Screen, representing the total funds the user has available across all debit wallets.
- **Unallocated_Balance**: The computed value representing funds not yet assigned to envelopes, goals, or the savings vault. New formula: `Total_Wallet_Balance - totalEnvelopeBudgets - totalGoalAmounts - vaultBalance`.
- **Total_Wallet_Balance**: The sum of all Debit_Account wallet balances for the current user.
- **Debit_Account**: A wallet with `accountClassification == debit`, representing an asset account with a positive balance.
- **Envelope_Screen**: The main budgeting screen that displays the Total Available card, unallocated balance, and envelope list.
- **Envelope_Creation_Modal**: The bottom sheet form used to create a new envelope with a name, budget amount, and category.
- **WalletsStreamProvider**: The existing Riverpod stream provider that emits the current user's list of wallet accounts in real time.
- **EnvelopeService**: The existing Dart service class that handles Firestore CRUD for envelopes and envelope transactions.
- **GoalsStreamProvider**: The existing Riverpod stream provider that emits the current user's savings goals.
- **Vault_Balance**: The `totalSavings` field on the user document representing loose savings not tied to a specific goal.

---

## Requirements

### Requirement 1: Wallet-Derived Total Available Balance

**User Story:** As a SpendSmart user, I want the "Total Available" balance on the Envelope Screen to reflect the sum of all my debit wallet balances, so that my budgeting is grounded in actual money I hold.

#### Acceptance Criteria

1. THE Envelope_Screen SHALL display the Total_Available value as the sum of the `balance` field of all wallets where `accountClassification` equals `debit` for the current user, formatted as Philippine Peso with two decimal places (e.g., ₱1,234.56).
2. THE Envelope_Screen SHALL compute Total_Available by summing only wallets where `accountClassification` equals `debit`, excluding Credit_Account wallets.
3. WHEN a debit wallet balance changes in Firestore, THE Envelope_Screen SHALL update the displayed Total_Available value within the next stream emission cycle without requiring a manual refresh.
4. WHEN a new debit wallet is created, THE Envelope_Screen SHALL include the new wallet's balance in the Total_Available calculation.
5. WHEN a debit wallet is deleted, THE Envelope_Screen SHALL exclude the deleted wallet's balance from the Total_Available calculation.
6. IF the user has no debit wallets, THEN THE Envelope_Screen SHALL display Total_Available as ₱0.00.
7. IF the WalletsStreamProvider emits an error or wallet data is unavailable, THEN THE Envelope_Screen SHALL display Total_Available as ₱0.00 and SHALL display an error indicator to the user.

---

### Requirement 2: Wallet-Derived Unallocated Balance

**User Story:** As a SpendSmart user, I want the unallocated balance to be derived from my wallet balances minus my budgeted amounts, so that I know exactly how much of my actual money is still available to assign.

#### Acceptance Criteria

1. THE Balance_Provider SHALL compute Unallocated_Balance as: `Total_Wallet_Balance - totalEnvelopeBudgets - totalGoalAmounts - vaultBalance`.
2. THE Balance_Provider SHALL compute Total_Wallet_Balance by summing the `balance` field of all Debit_Account wallets from the WalletsStreamProvider.
3. THE Balance_Provider SHALL compute `totalEnvelopeBudgets` by summing the `budgetAmount` field of all envelopes for the current user.
4. THE Balance_Provider SHALL compute `totalGoalAmounts` by summing the `currentAmount` field of all goals for the current user.
5. THE Balance_Provider SHALL read `vaultBalance` from the `totalSavings` field on the user document.
6. WHEN the computed Unallocated_Balance is negative, THE Balance_Provider SHALL return the negative value without clamping to zero, to allow the UI to display an over-budget indicator.
7. WHEN any input to the Unallocated_Balance formula changes (wallet balances, envelope budgets, goal amounts, or vault balance), THE Balance_Provider SHALL reactively recompute and emit the updated value within the same stream cycle without requiring a manual refresh.
8. THE Balance_Provider SHALL NOT use the `monthlyIncome` field from the user document in the Unallocated_Balance calculation.
9. IF the user document, wallets stream, envelopes stream, or goals stream is unavailable or still loading, THEN THE Balance_Provider SHALL emit 0.0 as the Unallocated_Balance until all data sources have resolved.
10. IF the user has no envelopes, no goals, and a vault balance of zero, THEN THE Balance_Provider SHALL return the Total_Wallet_Balance as the Unallocated_Balance.

---

### Requirement 3: Envelope Creation Budget Validation

**User Story:** As a SpendSmart user, I want envelope creation to validate against my wallet-derived unallocated balance, so that I cannot over-budget beyond the actual money in my wallets.

#### Acceptance Criteria

1. WHEN the user opens the Envelope_Creation_Modal, THE Envelope_Creation_Modal SHALL display the current Unallocated_Balance formatted as a peso value (₱) as the available amount for budgeting.
2. WHEN the user enters a budget amount that exceeds the current Unallocated_Balance, THE Envelope_Creation_Modal SHALL display a validation error indicating the amount exceeds available funds and SHALL disable the save button.
3. WHEN the Unallocated_Balance is zero or negative, THE Envelope_Creation_Modal SHALL display a message indicating no unallocated funds are available and SHALL disable the save button.
4. WHEN the user enters a budget amount greater than zero and less than or equal to the current Unallocated_Balance, THE Envelope_Creation_Modal SHALL enable the save button and allow the envelope to be saved.
5. THE Envelope_Creation_Modal SHALL use the wallet-derived Unallocated_Balance from the Balance_Provider for all budget validation checks.
6. THE Envelope_Creation_Modal SHALL accept budget amounts in the range of 0.00 to 999,999,999.00 inclusive, where a budget of 0.00 creates an unallocated envelope that bypasses the Unallocated_Balance validation.
7. WHEN the Unallocated_Balance changes while the Envelope_Creation_Modal is open, THE Envelope_Creation_Modal SHALL reactively re-validate the entered budget amount against the updated Unallocated_Balance.

---

### Requirement 4: Removal of monthlyIncome Dependency for Balance Calculation

**User Story:** As a SpendSmart user, I want the system to stop using the monthlyIncome field for balance calculations, so that my budgeting reflects real wallet balances rather than a manually entered income figure.

#### Acceptance Criteria

1. THE Balance_Provider SHALL NOT use the `monthlyIncome` field on the user document as an input when computing Total_Available or Unallocated_Balance.
2. THE Envelope_Screen SHALL NOT use the `monthlyIncome` field as an input when displaying the Total_Available or Unallocated_Balance values.
3. WHEN income is deposited via the Income_Modal, THE EnvelopeService SHALL NOT increment the `monthlyIncome` field on the user document.
4. WHEN income is deposited via the Envelope_Screen deposit modal, THE Envelope_Screen SHALL add funds to the selected wallet balance and SHALL NOT update the `monthlyIncome` field on the user document.
5. WHEN the 50/30/20 allocation is applied via the EnvelopeService `apply5030Allocation` method, THE EnvelopeService SHALL NOT increment the `monthlyIncome` field on the user document.
6. IF the user has existing data with a non-zero `monthlyIncome` value, THEN THE Balance_Provider SHALL ignore the `monthlyIncome` field and compute balances exclusively from wallet data.
7. THE system SHALL retain the `monthlyIncome` field on the user document without deleting or zeroing it, to preserve data for non-balance features such as the Insights_Screen.

---

### Requirement 5: Envelope Budget Adjustment Validation

**User Story:** As a SpendSmart user, I want budget adjustments on existing envelopes to also validate against the wallet-derived unallocated balance, so that I cannot increase a budget beyond my actual available funds.

#### Acceptance Criteria

1. WHEN the user increases an envelope's budget amount via the "Add" mode, THE Envelope_Screen SHALL validate that the increase amount does not exceed the current Unallocated_Balance.
2. WHEN the user attempts to increase an envelope's budget by an amount exceeding the Unallocated_Balance, THE Envelope_Screen SHALL display a validation error and SHALL disable the confirm button.
3. WHEN the user decreases an envelope's budget amount via the "Deduct" mode, THE Envelope_Screen SHALL validate that the deduction does not exceed the envelope's current `remainingAmount`, without additional validation against the Unallocated_Balance.
4. THE Envelope_Screen SHALL use the wallet-derived Unallocated_Balance from the Balance_Provider for all budget adjustment validation checks.
5. WHEN the user transfers budget between envelopes via the "Transfer" mode, THE Envelope_Screen SHALL validate that the transfer amount does not exceed the source envelope's `remainingAmount`, without validation against the Unallocated_Balance.
