# SpendSmart — App Features Documentation

> **Purpose:** This document is a comprehensive reference of all existing features in SpendSmart. Use it as the foundation for planning improvements, new features, and spec work.

---

## Table of Contents

1. [App Overview](#1-app-overview)
2. [Tech Stack](#2-tech-stack)
3. [Authentication & Onboarding](#3-authentication--onboarding)
4. [Subscription & Access Model](#4-subscription--access-model)
5. [Core Feature: Envelope Budgeting](#5-core-feature-envelope-budgeting)
6. [Core Feature: Bill Management](#6-core-feature-bill-management)
7. [Core Feature: Savings Goals](#7-core-feature-savings-goals)
8. [Core Feature: AI Expense Logger (Chatbot)](#8-core-feature-ai-expense-logger-chatbot)
9. [Core Feature: AI Insights & Analytics](#9-core-feature-ai-insights--analytics)
10. [Profile & Settings](#10-profile--settings)
11. [Notifications](#11-notifications)
12. [Activity Log](#12-activity-log)
13. [Navigation Structure](#13-navigation-structure)
14. [Cloud Functions (Backend)](#14-cloud-functions-backend)
15. [Database Structure (Firestore)](#15-database-structure-firestore)
16. [Data Models](#16-data-models)
17. [Known Gaps & Potential Improvements](#17-known-gaps--potential-improvements)

---

## 1. App Overview

**SpendSmart** is an AI-powered personal budgeting app for Filipino users (currency: PHP ₱). It uses the **envelope budgeting method** — allocating income into named spending categories — combined with AI to help users log expenses via natural language, receive smart financial suggestions, and track savings goals.

**Core value proposition:** Make budgeting effortless through AI-assisted expense logging and proactive financial coaching.

---

## 2. Tech Stack

### Frontend
| Layer | Technology |
|---|---|
| Framework | Flutter 3.9.2 |
| State Management | Riverpod 3.2.1 |
| UI Components | Material Design 3 |
| Charts | FL Chart |
| Auth | Firebase Auth + Google Sign-In |
| Storage | Firebase Storage |
| Realtime DB | Cloud Firestore |
| Push Notifications | Firebase Cloud Messaging (FCM) |
| Local Notifications | flutter_local_notifications |
| Biometrics | local_auth |
| Secure Storage | flutter_secure_storage |
| In-App Web | webview_flutter |
| Image Picker | image_picker |

### Backend (Firebase Cloud Functions — TypeScript)
| Service | Purpose |
|---|---|
| OpenRouter API (GPT-4o-mini) | AI expense parsing, smart suggestions, budget tips |
| PayMongo | Payment processing (Card, GCash, PayMaya) |
| Brevo (Sendinblue) | OTP email delivery |
| Firebase Admin SDK | Firestore, FCM, Auth management |

---

## 3. Authentication & Onboarding

### Onboarding
- Carousel of 3 screens introducing the app (SVG illustrations)
- Leads to Sign Up or Sign In

### Sign Up
- Fields: email, password, username, phone number
- Creates Firebase Auth account
- Creates Firestore user document with:
  - 30-day trial expiry
  - `accountType: standard`
  - `monthlyIncome: 0`
- Optional: Google OAuth sign-in (auto-creates user if new)
- Terms & Agreements acceptance

### Sign In
- Email/password login
- Google Sign-In
- Forgot Password → sends reset email via Firebase Auth

### Session Management
- Auth state monitored via `authStateProvider` (Riverpod StreamProvider)
- Persistent login across app restarts
- Logout clears Firebase Auth state and Google Sign-In session

### Biometric Authentication
- Fingerprint / Face ID via `local_auth`
- Available as an option in Security Settings

### OTP Verification
- 6-digit OTP sent via Brevo email API
- 10-minute expiry
- Stored and verified via Cloud Functions

---

## 4. Subscription & Access Model

### Trial Period
- All new users get a **30-day free trial**
- Full access to all features during trial
- Banner shown when ≤ 7 days remain (tappable → upgrade flow)
- Trial expired gate blocks app access when trial ends (unless premium)

### Premium Plans
| Plan | Price |
|---|---|
| Monthly | ₱99/month |
| Annual | ₱999/year |

### Payment Flow
1. User taps "Go Premium" or upgrade banner
2. Selects monthly or annual plan
3. Redirected to PayMongo checkout (in-app WebView)
4. Completes payment via Card, GCash, or PayMaya
5. PayMongo webhook confirms payment → Cloud Function upgrades user
6. `accountType` set to `premium`, `subscriptionExpiry` updated

### Access Control
- `hasAccess = isPremium || isTrialActive`
- Trial expired + not premium → `TrialExpiredGate` screen blocks navigation
- Subscription expiry checked client-side via `UserModel.isPremium`
- Payment history stored in `paymentTransactions` subcollection

---

## 5. Core Feature: Envelope Budgeting

### Overview
The envelope method divides income into named spending categories. Each envelope has a budget and tracks remaining balance.

### Envelope Screen (Home)
- Displays all envelopes grouped by category: **Needs**, **Wants**, **Other**
- Shows total available balance and unallocated funds
- Color-coded progress bars:
  - Blue: < 70% spent
  - Yellow: 70–89% spent
  - Orange: 90–99% spent
  - Red: 100%+ (over budget)
- AI budget tip card (refreshes every 5 new transactions)
- Pull-to-refresh

### Creating an Envelope
- Name + budget amount
- Category: Needs, Wants, or AI (auto-detected)
- AI category detection uses keyword matching (e.g., "rent" → Needs, "netflix" → Wants)
- Validates against unallocated balance (cannot exceed available funds)
- Toggle: mark as a Bill envelope

### Envelope Detail Screen
- Lists all transactions within the envelope
- Shows remaining vs. budget

### Logging an Expense (Manual)
- FAB on home screen opens expense entry
- Enter product name + amount
- Select target envelope
- Deducts from envelope's remaining balance
- Creates transaction record + activity log entry

### Budget Adjustment
- Long-press envelope → adjust budget modal
- Validates against available unallocated funds

### Income Management
- Deposit income: adds to total available balance
- Withdraw to savings: moves funds to savings vault
- Pay frequency: Monthly, Semi-Monthly (15th & 30th), Weekly

### Envelope Types
- `spending`: Regular expense envelope
- `bill`: Bill-linked envelope (has due date, isPaid flag)

---

## 6. Core Feature: Bill Management

### Bills Screen
- Accessible from envelope detail or bills icon
- Lists all bills with due dates and payment status
- Shows paid vs. unpaid status

### Adding a Bill
- Name, amount, due date
- Linked to a specific envelope

### Paying a Bill
- Tap "Pay Now" → enter actual amount paid
- Amount deducted from linked envelope's remaining balance
- Bill marked as `isPaid: true`
- Transaction record created

### Automated Reminders
- Cloud Function (`dailyBillReminder`) runs daily at 9 AM
- Sends FCM push notification for bills due tomorrow
- Respects user's `billReminders` notification preference

---

## 7. Core Feature: Savings Goals

### Goals Screen
- Savings Vault summary card (total vault balance + unallocated funds)
- List of all savings goals with progress bars
- Create goal button

### Creating a Goal
- Title, target amount, deadline
- Icon and color selection

### Goal Progress
- Visual progress bar (current / target)
- "Goal Reached!" badge when target met
- Deadline display

### Allocating Funds to Goals
- Move funds from vault balance to a specific goal
- Move funds from unallocated income directly to a goal
- Validates against available balance

### Savings Vault
- Global savings pool separate from envelope budgets
- Funds can be moved from envelopes → vault (withdraw to savings)
- Vault balance distributed across goals

---

## 8. Core Feature: AI Expense Logger (Chatbot)

### Chatbot Screen
- Accessible via floating action button (bottom-right)
- Persistent chat history stored in Firestore (`chatHistory` subcollection)
- Typing indicator while AI processes

### Natural Language Expense Logging
- User types expense in plain language: *"I spent ₱150 on Jollibee"*
- Cloud Function (`parseExpenseChat`) sends message to OpenRouter (GPT-4o-mini)
- AI receives context: user's envelopes, recent transactions, income, goals
- AI returns one of four action types:
  - `log`: Expense matched to existing envelope → deducted automatically
  - `no_match`: No matching envelope → AI suggests creating one
  - `create_envelope`: User explicitly asked to create an envelope
  - `chat`: General financial conversation (no action taken)

### AI Context Provided
- All spending envelopes (name, budget, remaining)
- Last 10 transactions
- Monthly income, total savings
- Goals total, unallocated balance

### Token Usage Tracking
- Every AI call logs token usage to `aiUsage` subcollection
- Aggregated `aiTokensUsed` counter on user document

---

## 9. Core Feature: AI Insights & Analytics

### Insights Screen
- Pull-to-refresh triggers new AI tip + new suggestions fetch

### AI Coach Card
- Personalized budget tip fetched via `getBudgetTip` Cloud Function
- Refreshes automatically every 5 new transactions
- Fallback message on error

### Spending Breakdown Chart
- Toggle between **Pie Chart** and **Bar Chart**
- Visualizes spending per envelope
- Built with FL Chart

### Smart Suggestions
- Fetched via `getSmartSuggestions` Cloud Function
- AI analyzes: envelopes, bills, goals, income, savings
- Returns 1–3 actionable suggestions, e.g.:
  - "Pay your ₱2,500 electricity bill due in 3 days"
  - "Move ₱500 from Dining to your Emergency Fund goal"
  - "Transfer remaining ₱1,200 from Entertainment to vault"
- Rules enforced: AI never suggests increasing "Wants" envelopes

---

## 10. Profile & Settings

### Profile Screen
- Display: username, email, account type (Standard / Premium), member since date
- Profile picture: upload from camera or gallery → stored in Firebase Storage
- Premium badge and subscription expiry date
- Links to all settings sub-screens

### Settings Sub-Screens

#### Notifications Settings
- Toggle: Push notifications enabled
- Toggle: Bill reminders
- Toggle: Overspending alerts

#### Security Settings
- Change password
- Enable/disable biometric authentication (Face ID / Fingerprint)

#### Appearance Settings
- Dark mode / Light mode toggle
- Persisted via `themeProvider`

#### Activity Log
- Chronological list of all financial actions
- Types: envelope created, expense logged, goal created, bill paid, income deposited, etc.

#### Payment History
- List of all subscription payment transactions
- Shows: plan, amount, status (pending/paid/failed), date

#### Support Settings
- Contact/help options

#### Reset Progress
- Clears all envelopes, transactions, goals, bills
- Resets financial data (keeps account)

### Logout
- Signs out of Firebase Auth and Google
- Redirects to Onboarding Screen

---

## 11. Notifications

### Push Notifications (FCM)
- FCM token stored on user document
- Sent via Cloud Functions

### Notification Types
| Type | Trigger |
|---|---|
| Bill Reminder | Daily at 9 AM for bills due tomorrow |
| Overspending Alert | Envelope drops below 10% remaining |
| Announcement | Admin creates announcement in CMS |

### Announcement Targeting
- Admin can target: All users, Premium only, Standard only
- Stored in `cms/main_content/announcements`

### Notifications Screen
- In-app notification inbox
- Stored in `users/{uid}/notifications`

### Local Notifications
- `flutter_local_notifications` for foreground notification display

---

## 12. Activity Log

- Every significant financial action is logged automatically
- Stored in `users/{uid}/activityLog`
- Fields: type, description, metadata, timestamp
- Viewable in Profile → Activity Log screen

---

## 13. Navigation Structure

```
App Launch
  └─ Auth Check (authStateProvider)
       ├─ Not Authenticated → Onboarding Screen
       │     ├─ Sign Up Screen
       │     │     └─ Envelope Template Screen (post-signup setup)
       │     └─ Sign In Screen
       │           └─ Forgot Password Screen
       │
       └─ Authenticated → Trial Check
             ├─ Trial Expired + Not Premium → Trial Expired Gate
             └─ Has Access → Navigation Screen (Bottom Tab Bar)
                   ├─ [0] Envelopes Screen (default)
                   │     ├─ Envelope Detail Screen
                   │     └─ Bills Screen
                   ├─ [1] Goals Screen
                   ├─ [2] Insights Screen
                   └─ [3] Profile Screen
                         ├─ Notifications Settings
                         ├─ Security Settings
                         ├─ Appearance Settings
                         ├─ Activity Log Screen
                         ├─ Payment History Screen
                         └─ Support Settings

Floating Buttons (always visible in Navigation Screen):
  ├─ Center FAB → Log Expense (manual)
  └─ Bottom-right FAB → AI Chatbot Screen

Top Bar:
  └─ Bell icon → Notifications Screen
```

---

## 14. Cloud Functions (Backend)

### AI Functions (`functions/src/ai.ts`)

#### `parseExpenseChat`
- **Trigger:** HTTPS Callable
- **Auth:** Required
- **Input:** `{ message: string }`
- **Process:** Sends message + user financial context to OpenRouter (GPT-4o-mini)
- **Output:** `{ action, envelopeId, envelopeName, amount, productName, message }`
- **Side effects:** Logs token usage to `aiUsage`

#### `getSmartSuggestions`
- **Trigger:** HTTPS Callable
- **Auth:** Required
- **Process:** Analyzes envelopes, bills, goals → generates 1–3 suggestions
- **Output:** Array of suggestion objects with type and metadata

### Budget Tip Function (`functions/src/budget_tip.ts`)

#### `getBudgetTip`
- **Trigger:** HTTPS Callable
- **Auth:** Required
- **Process:** Fetches user data → generates personalized tip via OpenRouter
- **Output:** `{ tip: string }`

### Payment Functions (`functions/src/checkout.ts`)

#### `createCheckout`
- **Trigger:** HTTPS Callable
- **Auth:** Required
- **Input:** `{ plan: "monthly" | "annual" }`
- **Process:** Creates PayMongo checkout session
- **Output:** `{ checkoutUrl: string, txId: string }`

#### `paymongoWebhook`
- **Trigger:** HTTPS Request (POST)
- **Process:** Validates PayMongo event → upgrades user to premium → records payment transaction

### OTP Functions (`functions/src/otp.ts`)

#### `sendOtp`
- **Trigger:** HTTPS Callable
- **Input:** `{ email: string }`
- **Process:** Generates 6-digit OTP → stores in Firestore → sends via Brevo email

#### `verifyOtp`
- **Trigger:** HTTPS Callable
- **Input:** `{ email: string, code: string }`
- **Process:** Validates OTP, marks as verified, prevents reuse

### Notification Functions (`functions/src/notifications.ts`)

#### `onAnnouncementCreated`
- **Trigger:** Firestore onCreate (`cms/main_content/announcements/{id}`)
- **Process:** Sends FCM to targeted users, stores notification in each user's collection

#### `dailyBillReminder`
- **Trigger:** Scheduled (daily 9 AM)
- **Process:** Queries bills due tomorrow → sends FCM to users with `billReminders: true`

#### `onEnvelopeUpdated`
- **Trigger:** Firestore onUpdate (`users/{uid}/envelopes/{id}`)
- **Process:** Checks if remaining < 10% of budget → sends overspending alert if enabled

---

## 15. Database Structure (Firestore)

```
users/
  {uid}/
    username, email, phoneNumber
    monthlyIncome, totalSavings, incomePerPeriod
    accountType ("standard" | "premium")
    trialExpiry, subscriptionExpiry
    payFrequency ("monthly" | "semiMonthly" | "weekly")
    profilePicture (Storage URL)
    fcmToken, createdAt
    aiTokensUsed

    envelopes/{envelopeId}
      name, budgetAmount, remainingAmount
      type ("spending" | "bill")
      category ("Needs" | "Wants" | "Other")
      dueDate (optional), isPaid (optional)

    transactions/{txId}
      envelopeId, amount, productName, timestamp

    bills/{billId}
      envelopeId, name, amount, paidAmount
      dueDate, isPaid, createdAt

    goals/{goalId}
      title, currentAmount, targetAmount
      deadline, iconCode, colorValue, createdAt

    paymentTransactions/{txId}
      plan, planName, amount, currency, status
      paymongoPaymentId, createdAt, paidAt, subscriptionExpiry

    chatHistory/{msgId}
      text, isUser, timestamp

    notifications/{notifId}
      title, body, createdAt, isRead

    activityLog/{logId}
      type, description, metadata, timestamp

    aiUsage/{usageId}
      function, promptTokens, completionTokens, totalTokens, timestamp

    settings/notifications
      pushEnabled, billReminders, overspendingAlerts

otps/{email}
  code, expiresAt, verified, createdAt

cms/main_content/announcements/{id}
  title, body, targetAudience, createdAt
```

---

## 16. Data Models

### UserModel
| Field | Type | Notes |
|---|---|---|
| uid | String | Firebase Auth UID |
| username | String | |
| email | String | |
| phoneNumber | String | |
| monthlyIncome | double | |
| totalSavings | double | Vault balance |
| incomePerPeriod | double | Based on payFrequency |
| profilePicture | String? | Firebase Storage URL |
| accountType | AccountType | standard / premium |
| trialExpiry | DateTime? | |
| subscriptionExpiry | DateTime? | |
| payFrequency | PayFrequency | monthly / semiMonthly / weekly |
| createdAt | DateTime? | |

Computed properties: `isPremium`, `isTrialActive`, `isTrialExpired`, `hasAccess`, `trialDaysLeft`

### EnvelopeModel
| Field | Type | Notes |
|---|---|---|
| id | String | |
| name | String | |
| budgetAmount | double | |
| remainingAmount | double | |
| type | String | "spending" or "bill" |
| category | String | "Needs", "Wants", "Other" |
| dueDate | DateTime? | For bill envelopes |
| isPaid | bool? | For bill envelopes |

### GoalModel
| Field | Type |
|---|---|
| id | String |
| title | String |
| currentAmount | double |
| targetAmount | double |
| deadline | DateTime |
| iconCode | int |
| colorValue | int |

### TransactionModel
| Field | Type |
|---|---|
| id | String |
| envelopeId | String |
| productName | String |
| amount | double |
| timestamp | DateTime |

### BillModel
| Field | Type |
|---|---|
| id | String |
| envelopeId | String |
| name | String |
| amount | double |
| paidAmount | double |
| dueDate | DateTime |
| isPaid | bool |

### PaymentTransactionModel
| Field | Type |
|---|---|
| txId | String |
| plan | String |
| planName | String |
| amount | int (centavos) |
| currency | String |
| status | String (pending/paid/failed) |
| paymongoPaymentId | String? |
| createdAt | DateTime |
| paidAt | DateTime? |
| subscriptionExpiry | DateTime? |

---

## 17. Known Gaps & Potential Improvements

This section captures areas that appear incomplete, missing, or worth improving based on the current codebase. Use this as a starting point for spec planning.

### Authentication
- [ ] OTP verification flow exists in Cloud Functions but it's unclear if it's wired into the sign-up UI
- [ ] No email verification step after sign-up
- [ ] Google Sign-In uses `GoogleSignIn.instance` (newer API) — compatibility with older devices may need testing

### Envelope Budgeting
- [ ] No way to archive or hide envelopes without deleting them
- [ ] No recurring expense support (auto-deduct on schedule)
- [ ] No envelope transfer UI (move budget between envelopes)
- [ ] Category is either AI-detected or manually selected — no way to change category after creation
- [ ] No bulk expense import (CSV, bank statement)

### Bill Management
- [ ] Bills are tied to envelopes but there's no standalone bills overview across all envelopes
- [ ] No recurring bill auto-reset (bills don't reset monthly automatically)
- [ ] No partial payment tracking beyond `paidAmount`

### Savings Goals
- [ ] No way to withdraw from a goal back to vault
- [ ] No goal categories or tags
- [ ] No interest/growth simulation

### AI Features
- [ ] AI token usage is tracked but there's no user-facing usage limit or quota display
- [ ] No rate limiting on AI calls (could be abused)
- [ ] Chat history grows indefinitely — no pagination or cleanup
- [ ] Smart suggestions are fetched on demand only — no proactive push suggestions
- [ ] AI category detection in `EnvelopeService` uses simple keyword matching, not the LLM

### Insights & Analytics
- [ ] No date range filtering on charts
- [ ] No monthly comparison (this month vs. last month)
- [ ] No export of spending data (PDF/CSV)
- [ ] No net worth or cash flow summary

### Subscription & Payments
- [ ] No in-app subscription cancellation flow
- [ ] No grace period handling after subscription expires
- [ ] Subscription expiry is only checked client-side — server-side enforcement is noted as future work in `ai.ts`
- [ ] No promo codes or referral system

### Notifications
- [ ] No in-app notification read/unread state management beyond `isRead` field
- [ ] No notification center badge count
- [ ] Overspending alert threshold is hardcoded at 10% — not user-configurable

### Profile & Settings
- [ ] No username change after sign-up
- [ ] No phone number update
- [ ] No income update flow (monthlyIncome is set at 0 on signup — unclear where user sets it)
- [ ] Reset Progress is destructive with no undo — consider soft delete or export before reset

### General / UX
- [ ] App update check uses `upgrader` package but no changelog display
- [ ] No offline mode / local caching for envelopes and transactions
- [ ] No multi-currency support
- [ ] No shared budgets / household budgeting
- [ ] No widget support (home screen balance widget)
- [ ] Dark mode is available but no system-default option (auto follow OS theme)
