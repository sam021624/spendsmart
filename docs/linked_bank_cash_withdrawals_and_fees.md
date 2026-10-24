# Linked Bank Cash Withdrawals and Transfer Fees

## Decision

Implement both operations server-side. The Flutter app should display the fee and request confirmation, but it must not decide the fee or directly credit a Cash wallet after an external bank debit.

A withdrawal should credit a **Cash wallet/account**, not an envelope. Wallets represent actual money. After the Cash wallet is credited, the user may allocate it to any envelope through the existing budgeting flow; crediting an envelope directly would mix account balances with allocations and can double-count funds.

## Current integration state

The simulator contract now defines quote, idempotent transfer, and withdrawal endpoints. The Flutter client is **not yet integrated** with those additions: `BankSimulatorService.transferToLinkedBank` still calls `/transfers` without a quote or `Idempotency-Key`, and there is not yet a Cash-withdrawal coordinator.

The simulator API implementation is outside this repository. Its high-level summary is in [`BANK_SIMULATOR_GUIDE.md`](../BANK_SIMULATOR_GUIDE.md); the detailed API contract supplied for this feature is the source of truth for the endpoints below.

## Responsibility split

| Component | Responsibility |
| --- | --- |
| Bank simulator API | Authenticate simulator account, calculate fee, debit the source account, credit linked-bank recipients, and return an idempotent result. |
| SpendSmart Cloud Function | Authenticate the SpendSmart user, verify linked-bank/wallet ownership, call the simulator, and update SpendSmart Firestore records. |
| Flutter app | Collect amount/destination, display the server-calculated fee and total, ask for biometric/password confirmation, then call the SpendSmart function. |

Do **not** let the separate simulator API write SpendSmart wallet documents directly.

## Fee policy

Store the fee rules in the simulator API, not in a Flutter constant and not in a client-supplied `fee` value.

| Source bank | Destination bank | Fee |
| --- | --- | ---: |
| UnionBank | GCash | ₱10.00 |
| BPI | GCash | ₱10.00 |
| UnionBank | BPI | ₱0.00 |
| BPI | UnionBank | ₱0.00 |

Define or reject every other route explicitly. The server must debit `amount + fee`; the recipient receives only `amount`. The transfer UI should show a read-only fee preview rather than allowing the user to edit it.

## Confirmed simulator API

The supplied simulator contract already provides these endpoints:

- `POST /transfers/quote` — returns the server-calculated fee, total debit, and sufficient-funds status before confirmation.
- `POST /transfers` — executes a transfer with a required UUID `Idempotency-Key` header.
- `POST /withdrawals/quote` — returns the current withdrawal quote (currently ₱0.00 fee).
- `POST /withdrawals` — executes the external-bank debit with a required UUID `Idempotency-Key` header.

Flutter must first request a quote, display the returned fee as read-only, then execute the reviewed principal with a newly generated operation UUID.

### Transfer execution contract

```http
POST /api/transfers
Authorization: Bearer <simulator-token>
Idempotency-Key: <uuid>
```

```json
{
  "amount": 1000.00,
  "description": "Transfer to GCash",
  "recipientName": "Cash Wallet",
  "recipientAccountNumber": "<destination-account>",
  "recipientBank": "gcash"
}
```

The simulator calculates the fee and returns it; do not accept a client-provided fee as authoritative.

```json
{
  "success": true,
  "transactionId": "tx-123",
  "referenceId": "TRF-2026-07-001",
  "principal": 1000.00,
  "fee": 10.00,
  "totalDebit": 1010.00,
  "newBalance": 48990.00
}
```

```http
POST /api/withdrawals
Authorization: Bearer <simulator-token>
Idempotency-Key: <uuid>
```

```json
{
  "amount": 1000.00,
  "description": "Cash withdrawal"
}
```

Return the same financial fields. A withdrawal normally has `fee: 0.00` unless an ATM-fee policy is added later.

## SpendSmart withdrawal flow

1. Flutter lets the user select a linked source bank and the Cash wallet, then shows `Amount`, `Fee`, and `Total debit`.
2. Flutter sends an authenticated request with an operation UUID to a new SpendSmart callable/HTTPS function, for example `withdrawLinkedBankToCash`.
3. The function verifies Firebase user ownership of both linked bank and Cash wallet, records `users/{uid}/linkedBankOperations/{operationId}` as `pending`, and calls the idempotent simulator withdrawal.
4. After the simulator confirms the debit, the function uses an Admin SDK Firestore transaction to increment the Cash wallet by `amount` and write a Cash-wallet **income** ledger entry. Store `operationId`, simulator `transactionId`, `fee`, and `totalDebit` on the operation/ledger records.
5. Mark the operation `completed`. A retry with the same UUID returns the prior result and must not credit Cash twice.

The simulator debit and Firestore write cannot be one database transaction. Idempotency plus the operation document is the required recovery mechanism for a timeout between them.

## Required UI and validation

- Display a non-editable `Transfer fee` and `Total to be debited` after a destination is chosen.
- Validate `amount > 0` and `amount + fee <= available balance` in the UI, then repeat validation on the server.
- Require the existing biometric/password confirmation immediately before submitting.
- Record the fee separately from the principal; do not add the fee to the Cash wallet or recipient credit.
- Refresh linked-bank and Cash-wallet balances only from the confirmed server response.

## Suggested implementation locations

- Simulator API project: verify the documented quote, transfer, withdrawal, and idempotency behavior is deployed exactly as specified.
- SpendSmart Functions: add an authenticated callable/HTTPS withdrawal coordinator and export it from `functions/src/index.ts`.
- Flutter: add quote/result types plus transfer and withdrawal client methods to `lib/services/bank_simulator_service.dart`; add fee/total UI and a Cash-wallet withdrawal flow in `linked_bank_detail_screen.dart`; use `WalletService`-compatible Cash-wallet ledger semantics.

The Flutter client must be updated before calling the new execution endpoints because `/transfers` now requires `Idempotency-Key`. Do not deploy a new function or change live rules until the implementation is reviewed and tested.
