# Implementation Plan: Notifications & Smart Alerts

## Overview

This plan implements three intelligent notification capabilities: threshold alerts (80%/100%), recurring expense scheduling, and AI spending predictions. Tasks are ordered backend-first (Cloud Functions), then Flutter models, then UI — each step builds on the previous.

## Tasks

- [x] 1. Implement threshold alert logic in Cloud Functions
  - [x] 1.1 Create `checkThresholdCrossing` utility function in `functions/src/notifications.ts`
    - Extract threshold detection into a pure function with the `ThresholdCheckResult` interface
    - Implement 80% threshold crossing detection: before remaining/budget > 0.2 AND after remaining/budget <= 0.2
    - Implement 100% threshold crossing detection: before remaining > 0 AND after remaining <= 0
    - Guard against division by zero when budgetAmount is 0
    - _Requirements: 1.1, 1.2, 2.1, 2.2_

  - [x] 1.2 Write property tests for threshold crossing detection (Property 1 & 2)
    - **Property 1: Threshold crossing detection**
    - **Property 2: No duplicate alerts when threshold already crossed**
    - Use `fast-check` to generate random budgetAmount/remainingAmount pairs for before/after states
    - Verify 80% threshold fires only when crossing occurs, not when already past
    - Verify 100% threshold fires only when remaining transitions to <= 0
    - **Validates: Requirements 1.1, 1.2, 1.3, 2.1, 2.2, 2.3**

  - [x] 1.3 Refactor `onEnvelopeUpdated` to use `checkThresholdCrossing` and create typed notifications
    - Replace existing hardcoded 10% logic with the new threshold check function
    - Read user notification settings (`pushEnabled`, `overspendingAlerts`) from `users/{uid}/settings/notifications`
    - Create `Notification_Document` with `type: 'threshold_alert'`, `envelopeId`, `thresholdLevel` (80 or 100)
    - Send FCM only if pushEnabled AND overspendingAlerts are true; always create the document
    - Use message format: "You've used {percentage}% of your {envelope_name} budget" for 80%, "You've used up your entire {envelope_name} budget" for 100%
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 2.1, 2.2, 2.3, 2.4_

- [x] 2. Implement recurring expense scheduler Cloud Function
  - [x] 2.1 Create `functions/src/recurring_expenses.ts` with `calculateNextExecutionDate` utility
    - Implement pure function: daily (+1 day), weekly (+7 days), bi-weekly (+14 days), monthly (+1 month clamped to month end)
    - Export the function for testing
    - _Requirements: 4.4, 5.2_

  - [x] 2.2 Write property tests for `calculateNextExecutionDate` (Property 4)
    - **Property 4: Next execution date calculation**
    - Use `fast-check` to generate random dates and frequencies
    - Verify daily adds exactly 1 day, weekly adds 7, bi-weekly adds 14
    - Verify monthly handles month-end clamping (e.g., Jan 31 → Feb 28)
    - **Validates: Requirements 4.4, 5.2**

  - [x] 2.3 Implement `recurringExpenseScheduler` scheduled function in `functions/src/recurring_expenses.ts`
    - Schedule: daily at 00:30 Asia/Manila (after envelope reset at 00:00)
    - Query all users, then each user's `recurringExpenses` where `nextExecutionDate <= today` AND `isPaused != true`
    - For each due expense: check wallet balance (skip if debit wallet with insufficient funds)
    - Use Firestore transaction to atomically: deduct wallet balance, deduct envelope remainingAmount, create transaction record with `isAutoExecuted: true` and `recurringExpenseId`
    - Update `nextExecutionDate` using `calculateNextExecutionDate`
    - Create notification document with `type: 'recurring_confirmation'` and send FCM
    - On insufficient balance: create notification with `type: 'recurring_failure'` and send FCM
    - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 5.4_

  - [x] 2.4 Write property tests for paused expense skipping and exact deduction (Properties 5 & 8)
    - **Property 5: Paused expenses are never executed**
    - **Property 8: Execution deducts exact amounts**
    - Use `fast-check` to generate random paused expenses, verify they are never executed
    - Generate random amounts/balances, verify wallet becomes B-A and envelope becomes R-A
    - **Validates: Requirements 4.1, 4.2, 5.4**

  - [x] 2.5 Export `recurringExpenseScheduler` from `functions/src/index.ts`
    - Add `export * from "./recurring_expenses";` to `functions/src/index.ts`
    - _Requirements: 4.1_

- [x] 3. Implement AI spending prediction Cloud Function
  - [x] 3.1 Create `functions/src/spending_prediction.ts` with velocity calculation utilities
    - Implement `calculateSpendingVelocity(totalSpent, daysElapsed)`: returns totalSpent / daysElapsed
    - Implement `projectTotalSpending(velocity, totalDaysInPeriod)`: returns velocity * totalDaysInPeriod
    - Implement `getPeriodStartDate(resetPeriod, now)`: calculates start of current period based on reset type
    - Implement `getTotalDaysInPeriod(resetPeriod, periodStartDate)`: returns total days in the period
    - Export all functions for testing
    - _Requirements: 6.1, 6.2_

  - [x] 3.2 Write property tests for velocity and projection calculations (Properties 6 & 7)
    - **Property 6: Spending velocity and projection calculation**
    - **Property 7: Minimum data requirement for predictions**
    - Use `fast-check` to generate random totalSpent, daysElapsed (>= 2), totalDaysInPeriod
    - Verify projection equals (totalSpent / daysElapsed) * totalDaysInPeriod
    - Verify envelopes with daysElapsed < 2 are always skipped
    - **Validates: Requirements 6.1, 6.2, 6.3, 6.7, 6.8**

  - [x] 3.3 Implement `spendingPrediction` scheduled function in `functions/src/spending_prediction.ts`
    - Schedule: daily at 08:00 Asia/Manila
    - Query all users, get active envelopes (budgetAmount > 0)
    - For each envelope: determine period start, calculate days elapsed, skip if < 2
    - Query transactions in current period for the envelope, sum amounts
    - Calculate velocity and project total spending
    - If projected > budgetAmount: calculate overspend amount
    - Call OpenRouter API (model: `openai/gpt-4o-mini`, 30s timeout) for natural-language insight with actionable suggestion
    - On API failure: fallback to template-based message with calculated numbers
    - Create notification with `type: 'ai_prediction'`, `envelopeId`, `projectedOverspend`
    - Send FCM push notification with prediction summary
    - _Requirements: 6.1, 6.2, 6.3, 6.4, 6.5, 6.6, 6.7, 6.8_

  - [x] 3.4 Export `spendingPrediction` from `functions/src/index.ts`
    - Add `export * from "./spending_prediction";` to `functions/src/index.ts`
    - _Requirements: 6.7_

- [x] 4. Checkpoint - Verify Cloud Functions compile and tests pass
  - Ensure all tests pass, ask the user if questions arise.

- [x] 5. Create Flutter models
  - [x] 5.1 Create `RecurringExpenseModel` in `lib/models/recurring_expense_model.dart`
    - Define fields: id, name, amount, walletId, walletName, envelopeId, envelopeName, frequency, startDate, nextExecutionDate, isPaused, createdAt
    - Implement `toMap()` and `fromMap()` factory constructor
    - Handle Firestore Timestamp conversion for date fields
    - _Requirements: 3.1, 3.2_

  - [x] 5.2 Write property tests for recurring expense validation (Property 3)
    - **Property 3: Recurring expense validation**
    - Use Dart `test` package with custom generators to validate: amount > 0, walletId non-empty, envelopeId non-empty, frequency valid, name non-empty
    - Verify invalid inputs are rejected and valid inputs produce nextExecutionDate == startDate
    - **Validates: Requirements 3.2, 3.3**

  - [x] 5.3 Create enhanced `NotificationModel` in `lib/models/notification_model.dart`
    - Define `NotificationType` enum: announcement, thresholdAlert, recurringExpenseConfirmation, recurringExpenseFailure, aiPrediction, billReminder
    - Define fields: id, title, body, type, createdAt, isRead, envelopeId (nullable), thresholdLevel (nullable), projectedOverspend (nullable)
    - Implement `toMap()` and `fromMap()` with backward compatibility (missing `type` defaults to `announcement`)
    - Add helper getter `icon` that returns appropriate IconData based on type
    - _Requirements: 7.1, 7.2_

- [x] 6. Implement recurring expenses Flutter UI and state management
  - [x] 6.1 Create `RecurringExpenseProvider` in `lib/providers/recurring_expense_provider.dart`
    - Create Riverpod `StreamProvider` that listens to `users/{uid}/recurringExpenses` subcollection
    - Add methods for CRUD operations: create, update, delete, togglePause
    - Validate input before saving (amount > 0, wallet and envelope selected)
    - On frequency change, recalculate `nextExecutionDate` from current date
    - _Requirements: 3.1, 3.2, 3.3, 5.1, 5.2, 5.3, 5.5_

  - [x] 6.2 Create `RecurringExpensesScreen` in `lib/views/recurring_expenses/recurring_expenses_screen.dart`
    - List view showing all recurring expenses with name, amount (₱), frequency, next execution date, wallet/envelope names
    - Visual pause indicator (greyed out card + "Paused" badge) for paused expenses
    - FAB to open add form as bottom sheet
    - Swipe-to-edit and swipe-to-delete with confirmation dialog
    - Pause/resume toggle button on each item
    - _Requirements: 3.4, 5.3, 5.5, 5.6_

  - [x] 6.3 Create recurring expense add/edit form as bottom sheet widget
    - Fields: name (text), amount (number), wallet picker (dropdown from user wallets), envelope picker (dropdown from user envelopes), frequency dropdown (daily/weekly/bi-weekly/monthly), start date picker
    - Validation: amount > 0, wallet selected, envelope selected, name non-empty
    - Pre-fill fields when editing an existing recurring expense
    - _Requirements: 3.1, 3.3, 5.1_

- [x] 7. Enhance notifications screen with type-based display and navigation
  - [x] 7.1 Refactor `NotificationsScreen` to use `NotificationModel` and type-based icons
    - Parse Firestore documents into `NotificationModel` instances
    - Display different icons per notification type: megaphone (announcement), warning (threshold), repeat (recurring confirmation), alert-circle (recurring failure), bulb (AI prediction), calendar (bill reminder)
    - Maintain existing mark-as-read and mark-all-read functionality
    - _Requirements: 7.1, 7.2, 7.5_

  - [x] 7.2 Add tap navigation from notifications to envelope detail
    - When user taps a threshold alert or AI prediction notification, navigate to the associated envelope's detail view using `envelopeId`
    - Only navigate if `envelopeId` is non-null
    - Mark notification as read on tap
    - _Requirements: 7.3, 7.4_

- [x] 8. Wire recurring expenses screen into app navigation
  - [x] 8.1 Add navigation entry point to `RecurringExpensesScreen`
    - Add a menu item or button in the envelope/budget section that navigates to the recurring expenses screen
    - Ensure the screen is accessible from the main budget management flow
    - _Requirements: 3.4_

- [x] 9. Final checkpoint - Ensure all tests pass and features are integrated
  - Ensure all tests pass, ask the user if questions arise.

## Notes

- Tasks marked with `*` are optional and can be skipped for faster MVP
- Each task references specific requirements for traceability
- Checkpoints ensure incremental validation
- Property tests validate universal correctness properties from the design document
- Unit tests validate specific examples and edge cases
- Cloud Functions use TypeScript; Flutter app uses Dart
- The `onEnvelopeUpdated` refactor replaces the existing 10% threshold with proper 80%/100% detection
- The recurring expense scheduler runs at 00:30 to avoid collision with envelope reset at 00:00
- OpenRouter API integration follows the same pattern as `functions/src/budget_tip.ts`

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1", "2.1", "3.1"] },
    { "id": 1, "tasks": ["1.2", "1.3", "2.2", "2.3", "3.2", "3.3"] },
    { "id": 2, "tasks": ["2.4", "2.5", "3.4"] },
    { "id": 3, "tasks": ["5.1", "5.3"] },
    { "id": 4, "tasks": ["5.2", "6.1", "7.1"] },
    { "id": 5, "tasks": ["6.2", "6.3", "7.2"] },
    { "id": 6, "tasks": ["8.1"] }
  ]
}
```
