# SpendSmart Bank Simulator — Development Guide

## Overview

A mock banking API that simulates UnionBank, GCash, and BPI for SpendSmart's bank linking feature. Provides OAuth login, balance checking, transaction history, and fund transfers.

---

## Architecture

```
Flutter App (SpendSmart)
    ↓ opens WebView
React Login Page (Firebase Hosting)
    ↓ redirects with ?code=xxx
Flutter App catches code
    ↓ calls Cloud Function
Cloud Functions (API)
    ↓ reads/writes
Firestore (Database)
```

---

## Firestore Collections

### `users/{userId}`
Simulated bank users (separate from SpendSmart users).

```json
{
  "email": "juan@test.com",
  "passwordHash": "hashed-password",
  "name": "Juan Dela Cruz",
  "createdAt": "<timestamp>"
}
```

### `accounts/{accountId}`
Bank accounts linked to simulated users.

```json
{
  "userId": "user-id-123",
  "bankId": "unionbank",
  "accountNumber": "1234567890",
  "accountName": "Juan Dela Cruz",
  "balance": 50000.00,
  "currency": "PHP",
  "createdAt": "<timestamp>"
}
```

### `accounts/{accountId}/transactions/{txId}`
Transaction history for each account.

```json
{
  "type": "credit",
  "amount": 25000.00,
  "description": "Salary - June 2026",
  "referenceId": "SAL-2026-06",
  "counterparty": "Employer Corp",
  "date": "<timestamp>",
  "balance": 50000.00
}
```

### `auth_codes/{code}`
Short-lived authorization codes (OAuth flow).

```json
{
  "userId": "user-id-123",
  "accountId": "acct-001",
  "bankId": "unionbank",
  "redirectUri": "https://spendsmart-5b05d.web.app/bank-callback",
  "createdAt": "<timestamp>",
  "expiresAt": "<timestamp>",
  "used": false
}
```

### `access_tokens/{token}`
Active access tokens.

```json
{
  "userId": "user-id-123",
  "accountId": "acct-001",
  "bankId": "unionbank",
  "createdAt": "<timestamp>",
  "expiresAt": "<timestamp>"
}
```

---

## API Endpoints (Cloud Functions)

All endpoints use `onRequest` (standard HTTP) for REST compatibility.

Base URL: `https://asia-southeast1-spendsmart-bank-simulator.cloudfunctions.net`

---

### 1. `POST /api/auth/login`

Validates user credentials and returns an authorization code.

**Request:**
```json
{
  "email": "juan@test.com",
  "password": "password123",
  "bankId": "unionbank",
  "redirectUri": "https://spendsmart-5b05d.web.app/bank-callback"
}
```

**Response (200):**
```json
{
  "code": "abc123-auth-code",
  "redirectUri": "https://spendsmart-5b05d.web.app/bank-callback?code=abc123-auth-code"
}
```

**Errors:** 401 (invalid credentials), 400 (missing fields)

---

### 2. `POST /api/auth/token`

Exchanges an authorization code for an access token.

**Request:**
```json
{
  "code": "abc123-auth-code",
  "bankId": "unionbank"
}
```

**Response (200):**
```json
{
  "accessToken": "tok_xxxxxxxxxxxx",
  "accountId": "acct-001",
  "accountNumber": "1234567890",
  "bankName": "UnionBank",
  "expiresIn": 31536000
}
```

**Errors:** 400 (invalid/expired code)

---

### 3. `GET /api/accounts/balance`

Returns the account balance.

**Headers:** `Authorization: Bearer tok_xxxxxxxxxxxx`

**Response (200):**
```json
{
  "accountId": "acct-001",
  "accountNumber": "1234567890",
  "accountName": "Juan Dela Cruz",
  "balance": 50000.00,
  "currency": "PHP",
  "bankId": "unionbank"
}
```

**Errors:** 401 (invalid/expired token)

---

### 4. `GET /api/accounts/transactions?limit=20&offset=0`

Returns transaction history for the account.

**Headers:** `Authorization: Bearer tok_xxxxxxxxxxxx`

**Query params:**
- `limit` (optional, default 20, max 100)
- `offset` (optional, default 0)

**Response (200):**
```json
{
  "transactions": [
    {
      "id": "tx-001",
      "type": "debit",
      "amount": 1500.00,
      "description": "Grocery Store",
      "date": "2026-07-20T10:30:00Z",
      "balance": 48500.00,
      "referenceId": "REF-001"
    }
  ],
  "total": 45,
  "limit": 20,
  "offset": 0
}
```

---

### 5. `POST /api/transfers/quote`

Calculates the server-owned transfer fee before user confirmation. It does not move funds and does not require an idempotency key.

**Headers:** `Authorization: Bearer tok_xxxxxxxxxxxx`

**Request:**
```json
{
  "amount": 1000.00,
  "recipientBank": "gcash"
}
```

**Response (200):**
```json
{
  "principal": 1000.00,
  "fee": 10.00,
  "totalDebit": 1010.00,
  "availableBalance": 50000.00,
  "hasSufficientFunds": true
}
```

**Fee policy:**

| Source bank | Destination bank | Fee |
|------|------|------:|
| UnionBank | GCash | ₱10.00 |
| BPI | GCash | ₱10.00 |
| UnionBank | BPI | ₱0.00 |
| BPI | UnionBank | ₱0.00 |

Every other route is rejected. The client must not provide a `fee` value.

---

### 6. `POST /api/transfers`

Executes an idempotent linked-bank transfer. The source is debited by `principal + fee`; the seeded recipient account receives the principal only.

**Headers:**
```text
Authorization: Bearer tok_xxxxxxxxxxxx
Idempotency-Key: 5f51a54e-86fd-46b6-af5e-81b1f953b9aa
```

`Idempotency-Key` is required and must be a UUID. Repeating an identical request with the same key returns the original result without another debit. Reusing that key for different request data returns `409`.

**Request:**
```json
{
  "amount": 1000.00,
  "description": "Transfer to GCash",
  "recipientName": "Cash Wallet",
  "recipientAccountNumber": "09483934186",
  "recipientBank": "gcash"
}
```

**Response (200):**
```json
{
  "success": true,
  "transactionId": "tx-new-001",
  "referenceId": "TRF-2026-07-001",
  "principal": 1000.00,
  "fee": 10.00,
  "totalDebit": 1010.00,
  "newBalance": 48990.00,
  "recipientAccountId": "acct-gcash-001",
  "recipientNewBalance": 26000.00
}
```

The sender ledger stores `amount: totalDebit` plus separate `principal`, `fee`, and `totalDebit` fields. The recipient ledger is a `credit` for the principal only.

**Errors:** `400` (invalid input, unsupported route, insufficient funds including fee), `401` (unauthorized), `404` (account not found), `409` (idempotency key reuse with different data).

---

### 7. `POST /api/withdrawals/quote`

Returns a withdrawal preview before confirmation. Withdrawal fee is currently ₱0.00.

**Headers:** `Authorization: Bearer tok_xxxxxxxxxxxx`

**Request:**
```json
{
  "amount": 1000.00,
  "description": "Cash withdrawal"
}
```

**Response (200):**
```json
{
  "principal": 1000.00,
  "fee": 0.00,
  "totalDebit": 1000.00,
  "availableBalance": 50000.00,
  "hasSufficientFunds": true
}
```

---

### 8. `POST /api/withdrawals`

Executes an idempotent debit from the simulator bank account. It does **not** credit a SpendSmart wallet or envelope.

**Headers:**
```text
Authorization: Bearer tok_xxxxxxxxxxxx
Idempotency-Key: 322857f5-dc7c-43ad-a1b2-9d605d2fb11b
```

**Request:**
```json
{
  "amount": 1000.00,
  "description": "Cash withdrawal"
}
```

**Response (200):**
```json
{
  "success": true,
  "transactionId": "tx-withdrawal-001",
  "referenceId": "WDL-2026-07-001",
  "principal": 1000.00,
  "fee": 0.00,
  "totalDebit": 1000.00,
  "newBalance": 49000.00
}
```

The separate SpendSmart Cloud Function must credit its owned Cash wallet only after this response is confirmed, using the same operation UUID to avoid duplicate credits.

For the complete API reference and Flutter/SpendSmart integration examples, see [API_DOCUMENTATION.md](API_DOCUMENTATION.md).

---

## React Login Page

### Route: `/login`

**Query params:**
- `bank` — which bank theme to show (`unionbank`, `gcash`, `bpi`)
- `redirect_uri` — where to redirect after login

### Behavior:
1. Render themed login form based on `bank` param
2. On submit → call `POST /api/auth/login`
3. On success → `window.location.href = response.redirectUri`

### Theming:
| Bank | Primary Color | Logo |
|------|--------------|------|
| unionbank | #0D47A1 (dark blue) | UnionBank logo |
| gcash | #007DFE (blue) | GCash logo |
| bpi | #CC0000 (red) | BPI logo |

---

## Seed Data (for testing)

Create these in Firestore manually or via a seed script:

**User:**
```
users/test-user-1
  email: "test@unionbank.com"
  passwordHash: (bcrypt hash of "password123")
  name: "Juan Dela Cruz"
```

**Account:**
```
accounts/acct-001
  userId: "test-user-1"
  bankId: "unionbank"
  accountNumber: "1234567890"
  accountName: "Juan Dela Cruz"
  balance: 50000
  currency: "PHP"
```

**Sample transactions:**
```
accounts/acct-001/transactions/tx-001
  type: "credit"
  amount: 25000
  description: "Salary Deposit"
  date: 2026-07-01
  balance: 50000

accounts/acct-001/transactions/tx-002
  type: "debit"
  amount: 500
  description: "Grab Food"
  date: 2026-07-02
  balance: 49500
```

---

## Development Commands

```bash
# Start React dev server
cd hosting
npm run dev

# Deploy everything
firebase deploy

# Deploy only functions
firebase deploy --only functions

# Deploy only hosting
cd hosting && npm run build && cd ..
firebase deploy --only hosting

# View function logs
firebase functions:log
```

---

## Integration with SpendSmart

Once deployed, update your SpendSmart cloud function (`functions/src/unionbank.ts`) to point to this simulator instead of the real UnionBank API:

```typescript
// Replace this:
const UBP_BASE_URL = "https://api-uat.unionbankph.com/partners/sb";

// With this:
const UBP_BASE_URL = "https://asia-southeast1-spendsmart-bank-simulator.cloudfunctions.net/api";
```

And update the OAuth login URL in `initiateUnionBankLinking` to point to your hosted React login page.

---

## Security Notes

- Hash passwords with bcrypt (never store plaintext)
- Auth codes expire after 5 minutes
- Access tokens expire after 1 hour
- Validate all inputs (amounts, account numbers)
- CORS: allow only your SpendSmart domains


---

## Linked-Bank Transfers and Cash Withdrawals

### Simulator responsibilities

The simulator calculates transfer fees, validates sufficient funds, performs the bank-account debit/recipient credit, and stores durable idempotent results. It does **not** write to SpendSmart wallets or envelopes.

### Fee policy

| Source bank | Destination bank | Fee |
|------|------|------:|
| UnionBank | GCash | ₱10.00 |
| BPI | GCash | ₱10.00 |
| UnionBank | BPI | ₱0.00 |
| BPI | UnionBank | ₱0.00 |

Every other transfer route is rejected. The source account is debited by `principal + fee`; the recipient receives the principal only.

### `idempotency_keys/{uuid}`

Completed transfers and withdrawals are stored using the UUID supplied in the `Idempotency-Key` HTTP header.

```json
{
  "operationType": "transfer",
  "sourceAccountId": "acct-001",
  "sourceBankId": "unionbank",
  "request": { "amount": 1000, "recipientBank": "gcash" },
  "response": { "transactionId": "tx-001", "fee": 10, "totalDebit": 1010 },
  "status": "completed",
  "createdAt": "<timestamp>",
  "completedAt": "<timestamp>"
}
```

Replaying the same request with the same key returns this saved result without another debit. Reusing a key with different data is rejected.

### New endpoints

| Endpoint | Purpose |
|---|---|
| `POST /api/transfers/quote` | Returns the server-calculated transfer fee and total debit; no funds move. |
| `POST /api/transfers` | Executes an idempotent transfer; requires `Idempotency-Key`. |
| `POST /api/withdrawals/quote` | Returns a withdrawal fee quote (currently ₱0.00). |
| `POST /api/withdrawals` | Executes an idempotent external-bank debit; requires `Idempotency-Key`. |

### SpendSmart boundary

After a successful simulator withdrawal, the separate SpendSmart Cloud Function—not this simulator—must use its own Firestore transaction to credit the owned Cash wallet and create an income ledger record. It must save the operation UUID, simulator transaction ID, fee, and total debit before marking the operation complete. This prevents a retry from crediting Cash twice when a network timeout occurs after the bank debit.

See `API_DOCUMENTATION.md` for request and response payloads.
