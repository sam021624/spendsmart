# Requirements Document

## Introduction

This feature adds intelligent notifications and automation to SpendSmart. It covers three capabilities: (1) push notifications when users approach or exceed their envelope spending limits, (2) recurring expenses that auto-deduct from wallets and envelopes on a schedule, and (3) AI-powered spending predictions that warn users about likely overspending based on their spending velocity relative to the envelope reset period.

## Glossary

- **Alert_Service**: The Cloud Function responsible for evaluating envelope thresholds after each expense and dispatching push notifications via FCM.
- **Recurring_Expense_Scheduler**: The Cloud Function that executes pending recurring expenses on their scheduled dates by deducting from the associated wallet and envelope.
- **Prediction_Service**: The Cloud Function that analyzes spending velocity and generates overspend predictions using the OpenAI API via OpenRouter.
- **Envelope**: A spending limit container with a category, budget amount, remaining amount, and reset period (daily, weekly, bi-weekly, monthly).
- **Wallet**: A money source (Gcash, Cash, BPI, etc.) with a balance that decreases when expenses are logged.
- **Spending_Velocity**: The rate of spending calculated as (amount spent so far) divided by (number of days elapsed in the current reset period).
- **Threshold**: A percentage of envelope budget usage that triggers an alert (80% or 100%).
- **Recurring_Expense**: An expense marked to repeat on a fixed schedule, automatically deducting from a specified wallet and envelope.
- **Reset_Period**: The cycle on which an envelope's remaining amount resets to its budget amount (daily, weekly, bi-weekly, monthly).
- **Notification_Document**: A Firestore document in the user's `notifications` subcollection that stores alert history for display in the notifications screen.

## Requirements

### Requirement 1: Spending Limit Threshold Alert at 80%

**User Story:** As a user, I want to receive a push notification when I reach 80% of my envelope budget, so that I can slow down spending before running out.

#### Acceptance Criteria

1. WHEN an expense is logged that causes an envelope's usage to reach or exceed 80% of its budget amount, THE Alert_Service SHALL send a push notification to the user's device via FCM with the message format: "You've used {percentage}% of your {envelope_name} budget"
2. WHEN an expense is logged that causes an envelope's usage to reach or exceed 80% of its budget amount, THE Alert_Service SHALL create a Notification_Document in the user's notifications subcollection containing the alert title, body, envelope ID, threshold level, and timestamp
3. WHILE an envelope's usage is already at or above 80% before the expense is logged, THE Alert_Service SHALL NOT send a duplicate 80% threshold notification for that envelope within the same reset period
4. IF the user has disabled push notifications in their notification settings, THEN THE Alert_Service SHALL still create the Notification_Document but skip sending the FCM push notification

### Requirement 2: Spending Limit Threshold Alert at 100%

**User Story:** As a user, I want to receive a push notification when I fully exhaust my envelope budget, so that I know I have no remaining budget in that category.

#### Acceptance Criteria

1. WHEN an expense is logged that causes an envelope's remaining amount to reach zero or become negative, THE Alert_Service SHALL send a push notification to the user's device via FCM with the message format: "You've used up your entire {envelope_name} budget"
2. WHEN an expense is logged that causes an envelope's remaining amount to reach zero or become negative, THE Alert_Service SHALL create a Notification_Document in the user's notifications subcollection containing the alert title, body, envelope ID, threshold level (100%), and timestamp
3. WHILE an envelope's remaining amount is already at zero or negative before the expense is logged, THE Alert_Service SHALL NOT send a duplicate 100% threshold notification for that envelope within the same reset period
4. IF the user has disabled push notifications in their notification settings, THEN THE Alert_Service SHALL still create the Notification_Document but skip sending the FCM push notification

### Requirement 3: Recurring Expense Creation

**User Story:** As a user, I want to mark an expense as recurring with a specific schedule, so that I do not have to manually log it every period.

#### Acceptance Criteria

1. THE SpendSmart app SHALL allow the user to create a recurring expense by specifying: a name, an amount, a wallet, an envelope, a frequency (daily, weekly, bi-weekly, monthly), and a start date
2. WHEN a recurring expense is created, THE SpendSmart app SHALL store a recurring expense document in the user's `recurringExpenses` subcollection containing all specified fields and a `nextExecutionDate` field set to the start date
3. THE SpendSmart app SHALL validate that the specified amount is greater than zero and that both a wallet and an envelope are selected before saving the recurring expense
4. THE SpendSmart app SHALL display all active recurring expenses in a dedicated management screen showing name, amount, frequency, next execution date, associated wallet, and associated envelope

### Requirement 4: Recurring Expense Execution

**User Story:** As a user, I want my recurring expenses to auto-deduct from my wallet and envelope on schedule, so that my budget tracking stays accurate without manual effort.

#### Acceptance Criteria

1. WHEN the current date matches a recurring expense's `nextExecutionDate`, THE Recurring_Expense_Scheduler SHALL deduct the recurring expense amount from the associated wallet's balance
2. WHEN the current date matches a recurring expense's `nextExecutionDate`, THE Recurring_Expense_Scheduler SHALL deduct the recurring expense amount from the associated envelope's remaining amount
3. WHEN a recurring expense is successfully executed, THE Recurring_Expense_Scheduler SHALL create a transaction record in the user's transactions subcollection with the recurring expense details and a flag indicating it was auto-executed
4. WHEN a recurring expense is successfully executed, THE Recurring_Expense_Scheduler SHALL update the `nextExecutionDate` to the next occurrence based on the frequency (daily: +1 day, weekly: +7 days, bi-weekly: +14 days, monthly: +1 month)
5. IF the associated wallet has insufficient balance (wallet is a debit type and balance is less than the recurring expense amount), THEN THE Recurring_Expense_Scheduler SHALL skip the execution, create a Notification_Document informing the user of the failed execution with the reason, and send a push notification
6. WHEN a recurring expense is executed, THE Recurring_Expense_Scheduler SHALL send a push notification to the user confirming the auto-deduction with the format: "Auto-deducted ₱{amount} for {name} from {wallet_name}"

### Requirement 5: Recurring Expense Management

**User Story:** As a user, I want to edit, pause, or delete my recurring expenses, so that I can adjust them when my subscriptions or bills change.

#### Acceptance Criteria

1. THE SpendSmart app SHALL allow the user to edit a recurring expense's amount, wallet, envelope, and frequency
2. WHEN a recurring expense's frequency is changed, THE SpendSmart app SHALL recalculate the `nextExecutionDate` based on the new frequency starting from the current date
3. THE SpendSmart app SHALL allow the user to pause a recurring expense, which sets an `isPaused` flag to true
4. WHILE a recurring expense has `isPaused` set to true, THE Recurring_Expense_Scheduler SHALL skip execution of that recurring expense
5. THE SpendSmart app SHALL allow the user to delete a recurring expense, which removes the document from the `recurringExpenses` subcollection
6. THE SpendSmart app SHALL display the paused status visually on the recurring expense management screen

### Requirement 6: AI Spending Prediction

**User Story:** As a user, I want to receive AI-powered predictions about potential overspending, so that I can proactively adjust my habits before exceeding my budget.

#### Acceptance Criteria

1. THE Prediction_Service SHALL calculate the Spending_Velocity for each active envelope by dividing the amount spent so far by the number of days elapsed in the current reset period
2. THE Prediction_Service SHALL project the total spending for the reset period by multiplying the Spending_Velocity by the total number of days in the reset period
3. WHEN the projected spending for an envelope exceeds the envelope's budget amount, THE Prediction_Service SHALL generate a prediction notification with the format: "Based on your pattern, you'll likely overspend on {envelope_name} by ₱{overspend_amount} this {period}"
4. THE Prediction_Service SHALL call the OpenAI API via OpenRouter to generate a natural-language spending insight that includes the prediction and a brief actionable suggestion
5. WHEN a prediction is generated, THE Prediction_Service SHALL create a Notification_Document in the user's notifications subcollection with the prediction text, envelope ID, projected overspend amount, and timestamp
6. WHEN a prediction is generated, THE Prediction_Service SHALL send a push notification to the user via FCM containing the prediction summary
7. THE Prediction_Service SHALL run on a scheduled basis (once daily) and evaluate all active envelopes for each user that have at least 2 days of spending data in the current reset period
8. WHILE an envelope has fewer than 2 days of spending data in the current reset period, THE Prediction_Service SHALL skip prediction for that envelope to avoid unreliable projections

### Requirement 7: Notification Display and History

**User Story:** As a user, I want to view all my alerts and predictions in one place, so that I can review my spending warnings and take action.

#### Acceptance Criteria

1. THE SpendSmart app SHALL display all Notification_Documents in the existing notifications screen, ordered by timestamp descending (newest first)
2. THE SpendSmart app SHALL visually distinguish between notification types: spending limit alerts, recurring expense confirmations, failed execution warnings, and AI predictions
3. WHEN a user taps on a spending limit alert notification, THE SpendSmart app SHALL navigate to the associated envelope's detail view
4. WHEN a user taps on a prediction notification, THE SpendSmart app SHALL navigate to the associated envelope's detail view
5. THE SpendSmart app SHALL mark notifications as read when the user opens the notifications screen
