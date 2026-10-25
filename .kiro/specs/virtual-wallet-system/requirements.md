# Requirements Document

## Introduction

This document defines the requirements for the **Virtual Wallet System** feature in SpendSmart — an AI-powered envelope budgeting app for Filipino users (PHP ₱). The feature introduces named wallet accounts (e.g., Cash, GCash, Maya, BPI Savings) that represent where money physically lives. Wallets integrate with the existing envelope budgeting system so that every expense deduction and income deposit is tied to a specific wallet. The feature also adds wallet-to-wallet transfers, a net worth summary screen, automatic 50/30/20 income allocation, and inclusion of the Finverse-linked bank balance in the total net worth calculation.

The existing `WalletService` data layer (create, update, delete, watch wallets; add and watch transactions) is already implemented and will be extended. The `WalletScreen` is currently a stub and will be fully built. The existing `WalletModel` supports `gcash`, `maya`, and `bpi` types; this feature expands the type set and adds account classification (Debit / Credit).

---

## Glossary

- **Wallet**: A named virtual account representing a real-world money store (e.g., Cash, GCash, Maya, BPI Savings). Each wallet has a balance, a type, and an account classification.
- **Wallet_Screen**: The full-page UI accessible from Profile that displays the Net Worth card and all wallet account cards.
- **Net_Worth**: The computed value equal to the sum of all Debit wallet balances minus the sum of all Credit wallet used-credit amounts, plus the Finverse-linked bank balance when a bank account is linked.
- **Debit_Account**: A wallet classification where the displayed value is the available balance (positive).
- **Credit_Account**: A wallet classification where the displayed value is the used credit amount (shown as a negative liability).
- **Transaction_Selector**: The bottom sheet that appears when the user taps the center FAB, presenting three action options: Transfer, Income, Expense.
- **Expense_Modal**: The modal form for logging an expense. Fields: Amount, Wallet (account to deduct from), Category (envelope), Note, Date and Time.
- **Income_Modal**: The modal form for recording income. Fields: Amount, Wallet (account the money lands in), Note, Date and Time.
- **Transfer_Modal**: The modal form for moving money between wallets. Fields: From Account, To Account, Amount, Transfer Fee, Note, Date and Time.
- **50/30/20_Rule**: An income allocation strategy that splits income as 50% to Needs envelopes, 30% to Wants envelopes, and 20% to Savings.
- **Finverse_Wallet**: A read-only wallet entry synthesized from the user's linked Finverse bank account. Its balance is fetched via the `getBankData` Cloud Function.
- **WalletService**: The existing Dart service class that handles Firestore CRUD for wallets and wallet transactions.
- **EnvelopeService**: The existing Dart service class that handles Firestore CRUD for envelopes and envelope transactions.
- **Unallocated_Balance**: The computed value `monthlyIncome - totalEnvelopeBudgets - totalGoalAmounts - vaultBalance`.

---

## Requirements

### Requirement 1: Wallet Account Management

**User Story:** As a SpendSmart user, I want to create and manage named wallet accounts, so that I can track where my money physically lives across different accounts.

#### Acceptance Criteria

1. THE Wallet_Screen SHALL display a "Wallet" header and a "+ Add account" button at the top of the screen.
2. THE Wallet_Screen SHALL display a Net Worth card showing the computed Net_Worth value in PHP ₱.
3. THE Net_Worth card SHALL provide three toggle tabs — All, Assets, and Liabilities — that filter the account cards displayed below the card.
4. WHEN the "All" tab is active, THE Wallet_Screen SHALL display all wallet account cards in a horizontally scrollable row.
5. WHEN the "Assets" tab is active, THE Wallet_Screen SHALL display only Debit_Account cards in the horizontally scrollable row.
6. WHEN the "Liabilities" tab is active, THE Wallet_Screen SHALL display only Credit_Account cards in the horizontally scrollable row.
7. THE Wallet_Screen SHALL display a floating "+" button that opens the Add Account form when tapped.
8. WHEN a user taps "+ Add account" or the floating "+" button, THE Wallet_Screen SHALL present a form with fields: Account Name, Account Type (Debit / Credit), Wallet Type (Cash, GCash, Maya, BPI, UnionBank, Security Bank, Other), and Currency (fixed to PHP).
9. WHEN the user submits the Add Account form with a non-empty Account Name of at most 50 characters, THE WalletService SHALL create a new wallet document in Firestore with an initial balance of ₱0.00.
10. IF the user submits the Add Account form with an empty Account Name or an Account Name exceeding 50 characters, THEN THE Wallet_Screen SHALL display a validation error and SHALL NOT create the wallet.
11. WHEN a wallet account card is displayed, THE Wallet_Screen SHALL show the wallet name, account type label (Debit / Credit), currency (PHP), and balance value on the card.
12. WHEN a Debit_Account card is displayed, THE Wallet_Screen SHALL show the raw balance value labeled "BALANCE", including negative values if the account is overdrawn.
13. WHEN a Credit_Account card is displayed, THE Wallet_Screen SHALL show the used credit amount as a negative value labeled "USED CREDIT".
14. WHEN a user taps the edit icon on a wallet account card, THE Wallet_Screen SHALL present an edit form pre-populated with the wallet's current name and allow the user to update the name.
15. WHEN the user submits the edit form with a valid name, THE WalletService SHALL update the wallet name in Firestore.
16. WHEN a user long-presses a wallet account card, THE Wallet_Screen SHALL present a delete confirmation dialog.
17. WHEN the user confirms deletion, THE WalletService SHALL delete the wallet and all its transaction sub-documents from Firestore.
18. THE Wallet_Screen SHALL assign a distinct background color to each wallet account card based on the wallet type.

---

### Requirement 2: Net Worth Calculation

**User Story:** As a SpendSmart user, I want to see my total net worth across all accounts, so that I can understand my overall financial position at a glance.

#### Acceptance Criteria

1. THE Wallet_Screen SHALL compute Net_Worth as: (sum of all Debit_Account balances) minus (sum of all Credit_Account used-credit amounts).
2. WHEN the user has a linked Finverse bank account, THE Wallet_Screen SHALL include the Finverse-linked bank balance in the Net_Worth calculation.
3. WHEN the user has no linked Finverse bank account, THE Wallet_Screen SHALL compute Net_Worth using only the manually managed wallet balances. WHEN the user has a linked Finverse bank account, THE Wallet_Screen SHALL compute Net_Worth using both the manually managed wallet balances and the Finverse-linked bank balance.
4. WHEN wallet balances change in Firestore, THE Wallet_Screen SHALL reactively update the displayed Net_Worth value without requiring a manual refresh. IF the reactive Firestore stream fails due to a network or connection error, THEN THE Wallet_Screen SHALL display the last known Net_Worth value and SHALL provide a manual pull-to-refresh option to re-establish the stream.
5. THE Wallet_Screen SHALL display the Net_Worth value formatted as PHP ₱ with two decimal places.

---

### Requirement 3: Finverse Bank Account as a Wallet Entry

**User Story:** As a SpendSmart user who has linked a Philippine bank account via Finverse, I want my bank balance to appear as a wallet account, so that my net worth reflects my real total assets.

#### Acceptance Criteria

1. WHEN the user has a linked Finverse bank account (`isBankLinked == true`), THE Wallet_Screen SHALL display a Finverse_Wallet card alongside the manually managed wallet cards.
2. THE Finverse_Wallet card SHALL display the bank name (from `finverseBankName`), the masked account number (from `finverseAccountNumber`), and the balance fetched via the `getBankData` Cloud Function.
3. THE Finverse_Wallet card SHALL be read-only — the user SHALL NOT be able to edit the name, adjust the balance manually, or delete the card from the Wallet_Screen.
4. WHEN the user pulls to refresh on the Wallet_Screen, THE Wallet_Screen SHALL re-invoke the `getBankData` Cloud Function to fetch the latest Finverse balance.
5. IF the `getBankData` Cloud Function call fails, THEN THE Wallet_Screen SHALL display the last successfully fetched balance and SHALL show an error indicator on the Finverse_Wallet card. WHEN the `getBankData` Cloud Function call succeeds, THE Wallet_Screen SHALL NOT display any error indicator on the Finverse_Wallet card.
6. THE Finverse_Wallet card SHALL display the last synced timestamp sourced from `finverseLastSyncedAt` on the user document.

---

### Requirement 4: Transaction Type Selector

**User Story:** As a SpendSmart user, I want a single entry point for all financial transactions, so that I can quickly choose whether to log an expense, record income, or transfer between wallets.

#### Acceptance Criteria

1. WHEN the user taps the center FAB on the Navigation Screen, THE Transaction_Selector SHALL appear as a bottom sheet presenting three options: Transfer, Income, and Expense.
2. WHEN the user selects "Expense" from the Transaction_Selector, THE Expense_Modal SHALL open.
3. WHEN the user selects "Income" from the Transaction_Selector, THE Income_Modal SHALL open.
4. WHEN the user selects "Transfer" from the Transaction_Selector, THE Transfer_Modal SHALL open.
5. WHEN the user dismisses the Transaction_Selector without selecting an option, THE Navigation Screen SHALL return to its previous state with no changes.

---

### Requirement 5: Expense Logging with Wallet Deduction

**User Story:** As a SpendSmart user, I want to select which wallet account an expense is deducted from, so that my wallet balances accurately reflect where money was spent.

#### Acceptance Criteria

1. THE Expense_Modal SHALL contain the following fields: Amount (PHP ₱), Account (wallet selector), Category (envelope selector), Note (optional text), and Date and Time.
2. WHEN the Expense_Modal is opened, THE Expense_Modal SHALL populate the Account dropdown with all available wallet accounts.
3. WHEN the user submits the Expense_Modal with a valid amount, selected wallet, and selected envelope, THE WalletService SHALL atomically deduct the expense amount from the selected wallet's balance AND THE EnvelopeService SHALL deduct the expense amount from the selected envelope's `remainingAmount`.
4. WHEN the user submits the Expense_Modal with a valid amount, selected wallet, and selected envelope, THE EnvelopeService SHALL create a transaction record in the `users/{uid}/transactions` collection.
5. WHEN the user submits the Expense_Modal with a valid amount, selected wallet, and selected envelope, THE WalletService SHALL create a wallet transaction record of type `expense` in the `users/{uid}/wallets/{walletId}/transactions` collection.
6. IF the expense amount exceeds the selected Debit_Account wallet's current balance, THEN THE Expense_Modal SHALL display a validation error and SHALL NOT submit the transaction.
7. IF the user submits the Expense_Modal without selecting a wallet account, THEN THE Expense_Modal SHALL display a validation error and SHALL NOT submit the transaction.
8. IF the user submits the Expense_Modal without selecting an envelope category, THEN THE Expense_Modal SHALL display a validation error and SHALL NOT submit the transaction.
9. IF the user submits the Expense_Modal with an amount of ₱0.00 or less, THEN THE Expense_Modal SHALL display a validation error and SHALL NOT submit the transaction.
10. WHEN an expense is successfully logged, THE Expense_Modal SHALL close and THE Navigation Screen SHALL return to its previous state.

---

### Requirement 6: Income Recording with Wallet Selection

**User Story:** As a SpendSmart user, I want to record income and specify which wallet account it lands in, so that my wallet balances reflect money received.

#### Acceptance Criteria

1. THE Income_Modal SHALL contain the following fields: Amount (PHP ₱), Account (wallet selector), Note (optional text), and Date and Time.
2. WHEN the Income_Modal is opened, THE Income_Modal SHALL populate the Account dropdown with all available wallet accounts.
3. WHEN the user submits the Income_Modal with a valid amount and selected wallet, THE WalletService SHALL atomically add the income amount to the selected wallet's balance.
4. WHEN the user submits the Income_Modal with a valid amount and selected wallet, THE WalletService SHALL create a wallet transaction record of type `income` in the `users/{uid}/wallets/{walletId}/transactions` collection.
5. WHEN the user submits the Income_Modal with a valid amount and selected wallet, THE EnvelopeService SHALL add the income amount to the user's `monthlyIncome` field on the user document.
6. IF the user submits the Income_Modal without selecting a wallet account, THEN THE Income_Modal SHALL display a validation error and SHALL NOT submit the transaction.
7. IF the user submits the Income_Modal with an amount of ₱0.00 or less, THEN THE Income_Modal SHALL display a validation error and SHALL NOT submit the transaction.
8. WHEN income is successfully recorded, THE Income_Modal SHALL close and THE Navigation Screen SHALL return to its previous state.

---

### Requirement 7: 50/30/20 Income Allocation Rule

**User Story:** As a SpendSmart user, I want the app to automatically apply the 50/30/20 rule when I record income, so that my envelope budgets are updated according to a proven savings strategy.

#### Acceptance Criteria

1. WHEN the user submits the Income_Modal with a valid amount, THE Income_Modal SHALL display a 50/30/20 allocation preview showing: 50% allocated to Needs envelopes, 30% allocated to Wants envelopes, and 20% designated as Savings.
2. WHEN the user confirms the income submission, THE EnvelopeService SHALL distribute 50% of the income amount proportionally across all envelopes in the "Needs" category, increasing each envelope's `remainingAmount` by its proportional share.
3. WHEN the user confirms the income submission, THE EnvelopeService SHALL distribute 30% of the income amount proportionally across all envelopes in the "Wants" category, increasing each envelope's `remainingAmount` by its proportional share.
4. WHEN the user confirms the income submission and the user has no Needs envelopes, THE EnvelopeService SHALL add the 50% Needs portion to the user's Unallocated_Balance.
5. WHEN the user confirms the income submission and the user has no Wants envelopes, THE EnvelopeService SHALL add the 30% Wants portion to the user's Unallocated_Balance.
6. WHEN the user confirms the income submission, THE Income_Modal SHALL prompt the user to select a wallet account for the 20% Savings portion.
7. WHEN the user selects a savings wallet and confirms, THE WalletService SHALL add the 20% savings amount to the selected wallet's balance.
8. WHEN the user confirms the income submission, THE EnvelopeService SHALL add the 20% savings amount to the user's `totalSavings` field on the user document.
9. THE 50/30/20 allocation SHALL be computed using the gross income amount entered in the Income_Modal, rounded to two decimal places per portion.

---

### Requirement 8: Wallet-to-Wallet Transfer

**User Story:** As a SpendSmart user, I want to transfer money between my wallet accounts, so that I can move funds between accounts (e.g., from BPI to GCash) and keep balances accurate.

#### Acceptance Criteria

1. THE Transfer_Modal SHALL contain the following fields: From Account (wallet selector), To Account (wallet selector), Amount (PHP ₱), Transfer Fee (PHP ₱, optional, defaults to ₱0.00), Note (optional text), and Date and Time.
2. WHEN the user submits the Transfer_Modal with valid inputs, THE WalletService SHALL atomically deduct the transfer amount plus the transfer fee from the From Account wallet balance AND add the transfer amount (excluding the fee) to the To Account wallet balance.
3. WHEN the user submits the Transfer_Modal with valid inputs, THE WalletService SHALL create a wallet transaction record of type `expense` in the From Account's transactions sub-collection.
4. WHEN the user submits the Transfer_Modal with valid inputs, THE WalletService SHALL create a wallet transaction record of type `income` in the To Account's transactions sub-collection.
5. IF the transfer amount plus the transfer fee exceeds the From Account's current balance, THEN THE Transfer_Modal SHALL display a validation error and SHALL NOT submit the transfer.
6. IF the user selects the same wallet for both From Account and To Account, THEN THE Transfer_Modal SHALL display a validation error and SHALL NOT submit the transfer.
7. IF the user submits the Transfer_Modal with a transfer amount of ₱0.00 or less, THEN THE Transfer_Modal SHALL display a validation error and SHALL NOT submit the transfer.
8. IF the user submits the Transfer_Modal without selecting a From Account or To Account, THEN THE Transfer_Modal SHALL display a validation error and SHALL NOT submit the transfer.
9. WHEN a transfer is successfully completed, THE Transfer_Modal SHALL close and THE Navigation Screen SHALL return to its previous state.

---

### Requirement 9: Wallet Transaction History

**User Story:** As a SpendSmart user, I want to view the transaction history for each wallet account, so that I can audit how my wallet balance changed over time.

#### Acceptance Criteria

1. WHEN the user taps a wallet account card on the Wallet_Screen, THE Wallet_Screen SHALL navigate to a Wallet Detail screen for that wallet.
2. THE Wallet Detail screen SHALL display the wallet name, current balance, and a chronological list of wallet transactions ordered by date descending.
3. WHEN a wallet transaction is displayed, THE Wallet Detail screen SHALL show the transaction type (income / expense), amount formatted according to the rules in AC4 and AC5, description, and date.
4. WHEN an income transaction with an amount greater than ₱0.00 is displayed, THE Wallet Detail screen SHALL render the amount in a positive format (e.g., +₱500.00).
5. WHEN an expense transaction with an amount greater than ₱0.00 is displayed, THE Wallet Detail screen SHALL render the amount in a negative format (e.g., -₱200.00).
6. WHEN a transaction with an amount of ₱0.00 is displayed, THE Wallet Detail screen SHALL render the amount without a sign prefix (e.g., ₱0.00).
7. THE Wallet Detail screen SHALL reactively update the transaction list when new transactions are added to Firestore without requiring a manual refresh.

---

### Requirement 10: Wallet Balance Validation

**User Story:** As a SpendSmart user, I want the app to prevent invalid wallet operations, so that my wallet balances remain accurate and consistent.

#### Acceptance Criteria

1. THE WalletService SHALL reject any transaction where the amount is less than ₱0.01 or greater than ₱9,999,999.99.
2. THE WalletService SHALL reject any expense transaction where the amount exceeds the wallet's current balance as read inside a Firestore atomic transaction.
3. THE WalletService SHALL reject any wallet balance update that would result in a balance below ₱0.00.
4. THE WalletService SHALL reject any wallet balance update that would result in a balance above ₱9,999,999.99.
5. THE WalletService SHALL reject any transaction description that is empty or exceeds 200 characters.
6. THE WalletService SHALL reject any transaction dated in the future (date-only comparison against the device's current date).
7. WHEN the WalletService rejects a transaction due to a validation failure, THE WalletService SHALL throw an `ArgumentError` with a descriptive message identifying the violated constraint.

---

### Requirement 11: Wallet Type Expansion

**User Story:** As a SpendSmart user, I want to create wallets for a wider range of account types beyond GCash, Maya, and BPI, so that I can track all my Philippine financial accounts in one place.

#### Acceptance Criteria

1. THE WalletService SHALL support the following wallet types: `cash`, `gcash`, `maya`, `bpi`, `unionbank`, `security_bank`, and `other`.
2. WHEN a wallet of type `cash` is created, THE Wallet_Screen SHALL display a cash icon and a card color that is visually distinct from the neutral color used for `other` wallet types.
3. WHEN a wallet of type `other` is created, THE Wallet_Screen SHALL display a generic wallet icon and a neutral card color.
4. THE WalletModel SHALL store the account classification (`debit` or `credit`) as a separate field from the wallet type.
5. WHEN a wallet is created, THE WalletService SHALL persist the account classification (`debit` or `credit`) to Firestore alongside the wallet type and name.

---

### Requirement 12: Activity Log Integration

**User Story:** As a SpendSmart user, I want all wallet operations to appear in my activity log, so that I have a complete audit trail of my financial actions.

#### Acceptance Criteria

1. WHEN a new wallet account is created, THE ActivityLogService SHALL log an entry of type `walletCreated` with the wallet name and type.
2. WHEN an expense is logged via the Expense_Modal, THE ActivityLogService SHALL log an entry of type `expenseLogged` with the amount, wallet name, and envelope name.
3. WHEN income is recorded via the Income_Modal, THE ActivityLogService SHALL log an entry of type `incomeDeposited` with the amount and wallet name.
4. WHEN a wallet-to-wallet transfer is completed, THE ActivityLogService SHALL log an entry of type `walletTransfer` with the from wallet name, to wallet name, amount, and transfer fee.
5. WHEN a wallet account is deleted, THE ActivityLogService SHALL log an entry of type `walletDeleted` with the wallet name.
