# Design Document: Notifications & Smart Alerts

## Overview

This design adds three intelligent notification capabilities to SpendSmart:

1. **Threshold Alerts** — Real-time push notifications when envelope spending crosses 80% or 100% of budget, triggered by a Firestore `onDocumentUpdated` Cloud Function on the envelope document.
2. **Recurring Expense Scheduler** — A daily scheduled Cloud Function that auto-executes recurring expenses (deducting from wallet and envelope) and advances the next execution date.
3. **AI Spending Predictions** — A daily scheduled Cloud Function that calculates spending velocity per envelope, projects overspend, and calls OpenAI via OpenRouter for a natural-language insight notification.

All three produce `Notification_Document` entries in the user's `notifications` subcollection and optionally send FCM push notifications based on user settings.

## Architecture

```mermaid
graph TD
    subgraph "Cloud Functions (TypeScript)"
        A[onEnvelopeUpdated<br/>Firestore Trigger] -->|threshold crossed| B[Create Notification + FCM]
        C[recurringExpenseScheduler<br/>Daily 00:30 Asia/Manila] -->|for each due expense| D[Deduct Wallet & Envelope<br/>Create Transaction<br/>Advance nextExecutionDate]
        D --> B
        E[spendingPrediction<br/>Daily 08:00 Asia/Manila] -->|velocity > budget| F[Call OpenRouter API]
        F --> B
    end

    subgraph "Firestore"
        G[users/{uid}/envelopes/{id}]
        H[users/{uid}/recurringExpenses/{id}]
        I[users/{uid}/notifications/{id}]
        J[users/{uid}/wallets/{id}]
        K[users/{uid}/transactions/{id}]
        L[users/{uid}/settings/notifications]
    end

    subgraph "Flutter App"
        M[NotificationsScreen<br/>Enhanced with types]
        N[RecurringExpensesScreen<br/>New CRUD screen]
        O[NotificationService<br/>Existing FCM handler]
    end

    A -.->|reads| G
    A -.->|reads| L
    C -.->|reads| H
    C -.->|writes| J
    C -.->|writes| G
    C -.->|writes| K
    E -.->|reads| G
    E -.->|reads| K
    B -.->|writes| I
    M -.->|reads| I
    N -.->|reads/writes| H
```

## Components and Interfaces

### Cloud Functions

#### 1. `onEnvelopeUpdated` (Enhanced — `functions/src/notifications.ts`)

The existing `onEnvelopeUpdated` function will be refactored to support configurable thresholds (80% and 100%) with deduplication logic.

```typescript
// Trigger: onDocumentUpdated("users/{userId}/envelopes/{envelopeId}")
// Logic:
//   1. Calculate usage percentage before and after
//   2. Check if 80% threshold was newly crossed (before < 80%, after >= 80%)
//   3. Check if 100% threshold was newly crossed (before remaining > 0, after remaining <= 0)
//   4. For each newly crossed threshold:
//      a. Check user notification settings
//      b. Create Notification_Document with type, envelopeId, threshold
//      c. If pushEnabled && overspendingAlerts: send FCM

interface ThresholdCheckResult {
  thresholdCrossed: boolean;
  level: 80 | 100;
  percentage: number;
  envelopeName: string;
}

function checkThresholdCrossing(
  before: { budgetAmount: number; remainingAmount: number },
  after: { budgetAmount: number; remainingAmount: number; name: string }
): ThresholdCheckResult[];
```

**Design Decision:** Rather than tracking "already notified" state in a separate collection, we use the before/after comparison in the trigger itself. If `before` was already past the threshold, we don't fire again. This is stateless deduplication — the envelope reset (which restores `remainingAmount`) naturally resets the threshold crossing detection.

#### 2. `recurringExpenseScheduler` (New — `functions/src/recurring_expenses.ts`)

```typescript
// Trigger: onSchedule, daily at 00:30 Asia/Manila
// Logic:
//   1. Query all users
//   2. For each user, query recurringExpenses where nextExecutionDate <= today AND isPaused != true
//   3. For each due expense:
//      a. Read wallet balance
//      b. If wallet.type === 'debit' && balance < amount: skip, notify failure
//      c. Deduct from wallet balance (atomic transaction)
//      d. Deduct from envelope remainingAmount
//      e. Create transaction record with isAutoExecuted: true
//      f. Calculate and update nextExecutionDate
//      g. Create notification + send FCM

function calculateNextExecutionDate(
  currentDate: Date,
  frequency: 'daily' | 'weekly' | 'bi-weekly' | 'monthly'
): Date;
```

**Design Decision:** The scheduler runs at 00:30 (not midnight) to avoid collision with the existing `resetEnvelopes` function that runs at 00:00. This ensures envelopes are reset before recurring expenses are deducted for the new period.

#### 3. `spendingPrediction` (New — `functions/src/spending_prediction.ts`)

```typescript
// Trigger: onSchedule, daily at 08:00 Asia/Manila
// Logic:
//   1. Query all users
//   2. For each user, get all active envelopes (budgetAmount > 0)
//   3. For each envelope:
//      a. Determine reset period start date
//      b. Count days elapsed since period start
//      c. If daysElapsed < 2: skip
//      d. Query transactions in current period for this envelope
//      e. Calculate velocity = totalSpent / daysElapsed
//      f. Project total = velocity * totalDaysInPeriod
//      g. If projected > budgetAmount:
//         - Calculate overspendAmount = projected - budgetAmount
//         - Call OpenRouter for natural-language insight
//         - Create notification + send FCM

function calculateSpendingVelocity(
  totalSpent: number,
  daysElapsed: number
): number;

function projectTotalSpending(
  velocity: number,
  totalDaysInPeriod: number
): number;

function getPeriodStartDate(
  resetPeriod: string,
  now: Date
): Date;

function getTotalDaysInPeriod(
  resetPeriod: string,
  periodStartDate: Date
): number;
```

**Design Decision:** The prediction runs at 08:00 so users receive the insight in the morning when they can act on it. We require at least 2 days of data to avoid noisy predictions from a single large purchase.

### Flutter Models

#### `RecurringExpenseModel`

```dart
class RecurringExpenseModel {
  final String id;
  final String name;
  final double amount;
  final String walletId;
  final String walletName;
  final String envelopeId;
  final String envelopeName;
  final String frequency; // 'daily', 'weekly', 'bi-weekly', 'monthly'
  final DateTime startDate;
  final DateTime nextExecutionDate;
  final bool isPaused;
  final DateTime createdAt;
}
```

#### `NotificationModel` (Enhanced)

```dart
enum NotificationType {
  announcement,
  thresholdAlert,
  recurringExpenseConfirmation,
  recurringExpenseFailure,
  aiPrediction,
  billReminder,
}

class NotificationModel {
  final String id;
  final String title;
  final String body;
  final NotificationType type;
  final DateTime createdAt;
  final bool isRead;
  final String? envelopeId;    // for threshold alerts and predictions
  final int? thresholdLevel;   // 80 or 100
  final double? projectedOverspend; // for AI predictions
}
```

### Flutter UI

#### `RecurringExpensesScreen`

A new screen accessible from the envelope/budget section. Uses Riverpod `StreamProvider` to listen to the `recurringExpenses` subcollection.

- **List view**: Shows all recurring expenses with name, amount, frequency, next date, wallet/envelope names, and pause status
- **Add FAB**: Opens a bottom sheet form with fields for name, amount, wallet picker, envelope picker, frequency dropdown, and start date picker
- **Swipe actions**: Edit (opens pre-filled form) and Delete (with confirmation dialog)
- **Pause toggle**: Tap to pause/resume with visual indicator (greyed out + "Paused" badge)

## Data Models

### Firestore Collections

#### `users/{uid}/recurringExpenses/{expenseId}`

| Field | Type | Description |
|-------|------|-------------|
| id | string | Document ID |
| name | string | Expense name (e.g., "Netflix", "Gym") |
| amount | number | Amount to deduct |
| walletId | string | Reference to wallet |
| walletName | string | Denormalized wallet name for display |
| envelopeId | string | Reference to envelope |
| envelopeName | string | Denormalized envelope name for display |
| frequency | string | 'daily' \| 'weekly' \| 'bi-weekly' \| 'monthly' |
| startDate | timestamp | When the recurring expense begins |
| nextExecutionDate | timestamp | Next scheduled execution |
| isPaused | boolean | Whether execution is paused |
| createdAt | timestamp | Document creation time |

#### `users/{uid}/notifications/{notifId}` (Enhanced)

| Field | Type | Description |
|-------|------|-------------|
| id | string | Document ID |
| title | string | Notification title |
| body | string | Notification body text |
| type | string | 'announcement' \| 'threshold_alert' \| 'recurring_confirmation' \| 'recurring_failure' \| 'ai_prediction' \| 'bill_reminder' |
| createdAt | timestamp | When notification was created |
| isRead | boolean | Read status |
| envelopeId | string? | Associated envelope (for alerts/predictions) |
| thresholdLevel | number? | 80 or 100 (for threshold alerts) |
| projectedOverspend | number? | Projected overspend amount (for predictions) |

**Backward Compatibility:** Existing notifications (announcements, bill reminders) that lack a `type` field will default to `'announcement'` in the Flutter model's `fromMap` factory.

#### `users/{uid}/transactions/{txId}` (Enhanced)

Existing transaction documents gain an optional field:

| Field | Type | Description |
|-------|------|-------------|
| isAutoExecuted | boolean? | `true` if created by recurring expense scheduler |
| recurringExpenseId | string? | Reference to the source recurring expense |

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system — essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Threshold crossing detection

*For any* envelope with budgetAmount > 0, and any before/after state pair where `before.remainingAmount / before.budgetAmount > 0.2` and `after.remainingAmount / after.budgetAmount <= 0.2`, the threshold check function SHALL return a result indicating the 80% usage threshold was crossed. Similarly, for any before/after pair where `before.remainingAmount > 0` and `after.remainingAmount <= 0`, it SHALL return a result indicating the 100% threshold was crossed.

**Validates: Requirements 1.1, 1.2, 2.1, 2.2**

### Property 2: No duplicate alerts when threshold already crossed

*For any* envelope where the before state already has usage >= 80% (i.e., `before.remainingAmount / before.budgetAmount <= 0.2`), the threshold check function SHALL NOT indicate an 80% crossing regardless of the after state. Similarly, for any envelope where `before.remainingAmount <= 0`, it SHALL NOT indicate a 100% crossing.

**Validates: Requirements 1.3, 2.3**

### Property 3: Recurring expense validation

*For any* recurring expense input, if the amount is <= 0 OR walletId is empty OR envelopeId is empty, the validation function SHALL reject the input. Conversely, for any input where amount > 0 AND walletId is non-empty AND envelopeId is non-empty AND frequency is valid AND name is non-empty, validation SHALL accept it and the resulting document SHALL have `nextExecutionDate` equal to `startDate`.

**Validates: Requirements 3.2, 3.3**

### Property 4: Next execution date calculation

*For any* valid date and frequency, `calculateNextExecutionDate(date, 'daily')` SHALL return date + 1 day, `calculateNextExecutionDate(date, 'weekly')` SHALL return date + 7 days, `calculateNextExecutionDate(date, 'bi-weekly')` SHALL return date + 14 days, and `calculateNextExecutionDate(date, 'monthly')` SHALL return the same day-of-month in the next month (clamped to month end for months with fewer days).

**Validates: Requirements 4.4, 5.2**

### Property 5: Paused expenses are never executed

*For any* recurring expense with `isPaused === true`, regardless of whether `nextExecutionDate` matches the current date, the scheduler SHALL skip execution and not modify the wallet balance, envelope remaining amount, or nextExecutionDate.

**Validates: Requirements 5.4**

### Property 6: Spending velocity and projection calculation

*For any* envelope with `totalSpent >= 0` and `daysElapsed >= 2` and `totalDaysInPeriod > 0`, the projected spending SHALL equal `(totalSpent / daysElapsed) * totalDaysInPeriod`. A prediction notification SHALL be generated if and only if this projection exceeds the envelope's `budgetAmount`.

**Validates: Requirements 6.1, 6.2, 6.3**

### Property 7: Minimum data requirement for predictions

*For any* envelope where the number of days elapsed in the current reset period is less than 2, the Prediction_Service SHALL skip that envelope and produce no prediction, regardless of spending amount or velocity.

**Validates: Requirements 6.7, 6.8**

### Property 8: Execution deducts exact amounts

*For any* recurring expense with amount `A`, when executed against a wallet with balance `B` (where B >= A or wallet is credit type) and an envelope with remainingAmount `R`, the resulting wallet balance SHALL be `B - A` and the resulting envelope remainingAmount SHALL be `R - A`.

**Validates: Requirements 4.1, 4.2**

## Error Handling

| Scenario | Handling |
|----------|----------|
| Wallet not found during recurring execution | Skip execution, log error, create failure notification |
| Envelope not found during recurring execution | Skip execution, log error, create failure notification |
| Insufficient wallet balance (debit wallet) | Skip execution, create failure notification with reason, send FCM |
| OpenRouter API failure | Log error, skip AI insight, still create basic prediction notification with calculated numbers only |
| OpenRouter API timeout | 30-second timeout, fallback to template-based message |
| FCM token invalid/expired | Log warning, still create Notification_Document, do not retry FCM |
| Envelope budgetAmount is 0 | Skip threshold check (division by zero guard) |
| Recurring expense references deleted wallet/envelope | Skip execution, create failure notification suggesting user update the recurring expense |
| Firestore batch write failure | Retry up to 3 times (built into Cloud Functions scheduler retry config) |

## Testing Strategy

### Unit Tests (TypeScript — Cloud Functions)

- `checkThresholdCrossing`: Test specific before/after combinations for 80% and 100% thresholds
- `calculateNextExecutionDate`: Test each frequency with edge cases (month boundaries, leap years)
- `calculateSpendingVelocity`: Test with various spent/elapsed combinations
- `projectTotalSpending`: Test projection arithmetic
- `getPeriodStartDate`: Test for each reset period type

### Property-Based Tests (TypeScript — using `fast-check`)

Each correctness property above will be implemented as a property-based test with minimum 100 iterations:

- **Property 1**: Generate random `{budgetAmount, remainingAmount}` pairs for before/after states, verify threshold detection
- **Property 2**: Generate random states where before is already past threshold, verify no alert
- **Property 3**: Generate random recurring expense inputs, verify validation and nextExecutionDate
- **Property 4**: Generate random dates and frequencies, verify date arithmetic
- **Property 5**: Generate random paused expenses, verify they are skipped
- **Property 6**: Generate random spending data, verify velocity/projection math
- **Property 7**: Generate random envelopes with 0-1 days elapsed, verify they are skipped
- **Property 8**: Generate random amounts/balances, verify exact deduction

**PBT Library:** `fast-check` (already compatible with the Node.js 24 / TypeScript 5.7 environment)

**Tag format:** `Feature: notifications-smart-alerts, Property {N}: {title}`

### Integration Tests

- End-to-end envelope update → notification creation (Firebase emulator)
- Recurring expense execution with real Firestore transactions
- OpenRouter API call with mocked responses

### Flutter Widget Tests

- `RecurringExpensesScreen` renders list correctly
- Add/edit form validation
- Notification type icon differentiation in `NotificationsScreen`
- Navigation from notification tap to envelope detail
