# SpendSmart — Full App Documentation

> **Version:** 1.0.0+7 | **Platform:** iOS & Android | **Framework:** Flutter 3.9.2

---

## Table of Contents

1. [App Overview](#1-app-overview)
2. [Tech Stack](#2-tech-stack)
3. [Project Structure](#3-project-structure)
4. [Architecture & State Management](#4-architecture--state-management)
5. [Authentication & Onboarding](#5-authentication--onboarding)
6. [Subscription & Access Model](#6-subscription--access-model)
7. [Core Feature: Envelope Budgeting](#7-core-feature-envelope-budgeting)
8. [Core Feature: Bill Management](#8-core-feature-bill-management)
9. [Core Feature: Savings Goals](#9-core-feature-savings-goals)
10. [Core Feature: AI Expense Logger (Chatbot)](#10-core-feature-ai-expense-logger-chatbot)
11. [Core Feature: AI Insights & Analytics](#11-core-feature-ai-insights--analytics)
12. [Bank Linking (Finverse)](#12-bank-linking-finverse)
13. [Wallets](#13-wallets)
14. [Profile & Settings](#14-profile--settings)
15. [Notifications](#15-notifications)
16. [Navigation Structure](#16-navigation-structure)
17. [Data Models](#17-data-models)
18. [Services](#18-services)
19. [Riverpod Providers](#19-riverpod-providers)
20. [Cloud Functions (Backend)](#20-cloud-functions-backend)
21. [Database Structure (Firestore)](#21-database-structure-firestore)
22. [External Integrations](#22-external-integrations)
23. [Known Gaps & Potential Improvements](#23-known-gaps--potential-improvements)

---

## 1. App Overview

**SpendSmart** is an AI-powered personal budgeting app built for Filipino users (currency: PHP ₱). It uses the **envelope budgeting method** — dividing income into named spending categories — combined with AI to help users log expenses via natural language, receive smart financial suggestions, and track savings goals.

**Core value proposition:** Make budgeting effortless through AI-assisted expense logging and proactive financial coaching.

**Target audience:** Filipino individuals who want to take control of their personal finances without the friction of manual bookkeeping.

**Key differentiators:**
- Natural language expense logging via AI chatbot
- Proactive AI budget tips and smart suggestions
- Philippine bank account linking via Finverse open banking
- Philippine payment gateway (PayMongo) for subscriptions
- CMS-driven onboarding and content (no app release needed for copy changes)

---

## 2. Tech Stack

### Frontend

| Layer | Technology | Version |
|---|---|---|
| Framework | Flutter | 3.9.2 |
| State Management | Riverpod | 3.2.1 |
| UI System | Material Design 3 | — |
| Responsive Sizing | flutter_screenutil | 5.9.3 (design: 360×619) |
| Charts | FL Chart | 1.1.1 |
| Icons | Ionicons | 0.2.2 |
| SVG Rendering | flutter_svg | 2.2.3 |
| In-App WebView | webview_flutter | 4.13.1 |
| Biometrics | local_auth | 2.3.0 |
| Secure Storage | flutter_secure_storage | 9.2.4 |
| Image Picker | image_picker | 1.2.1 |
| Notifications | flutter_local_notifications | 18.0.1 |
| Shimmer Loading | shimmer | 3.0.0 |
| Toast Alerts | toastification | 3.0.3 |
| In-App Updates | upgrader | 11.4.0 |
| Font | Poppins Regular | — |

### Firebase Services

| Service | Purpose |
|---|---|
| Firebase Auth | Email/password + Google OAuth authentication |
| Cloud Firestore | Primary real-time database |
| Firebase Storage | Profile picture uploads |
| Firebase Cloud Messaging | Push notifications |
| Cloud Functions (TypeScript) | All AI, payment, OTP, bank linking, and notification logic |

### Backend / External APIs (via Cloud Functions)

| Service | Purpose |
|---|---|
| OpenRouter (GPT-4o-mini) | AI expense parsing, budget tips, smart suggestions |
| PayMongo | Philippine payment gateway (Card, GCash, PayMaya) |
| Brevo (Sendinblue) | Transactional email for OTP delivery |
| Finverse | Philippine open banking — bank account linking |

---

## 3. Project Structure

```
spendsmart/
├── lib/
│   ├── main.dart                        # Entry point, Firebase init, auth routing
│   ├── firebase_options.dart            # Firebase platform config
│   ├── app/
│   │   └── themes/app_theme.dart        # Material 3 light + dark themes
│   ├── common/
│   │   ├── constants/                   # AppColors, AppSizes, IconRoutes
│   │   ├── helper/                      # CurrencyFormatter, DateFormatter, Validators, NavigationExtension
│   │   └── widgets/                     # Shared UI: WidgetButton, WidgetText, WidgetTextField, WidgetSnackbar
│   ├── models/                          # Pure Dart data classes (Firestore ↔ Dart)
│   ├── providers/                       # Riverpod providers
│   ├── services/                        # Business logic + Firebase calls
│   └── views/
│       ├── auth/                        # sign_in, sign_up, forgot_password
│       ├── bank_linking/                # Finverse bank link + dashboard
│       ├── bills/                       # Bills screen
│       ├── chatbot/                     # AI chatbot screen
│       ├── checkout/                    # PayMongo WebView
│       ├── envelope/                    # Envelope list, detail, modals
│       ├── goal/                        # Goals screen + modals
│       ├── home/                        # NavigationScreen, TrialExpiredGate
│       ├── insights/                    # AI Insights screen + controller
│       ├── notifications/               # In-app notification inbox
│       ├── onboarding/                  # Carousel onboarding
│       └── profile/                     # Profile + all settings sub-screens
├── functions/                           # Firebase Cloud Functions (TypeScript)
├── assets/
│   ├── fonts/                           # Poppins-Regular.ttf
│   ├── icons/                           # App logo, bank icons (GCash, Maya, BPI)
│   └── onboarding/                      # SVG illustrations
├── android/                             # Android native project
├── ios/                                 # iOS native project
├── .env                                 # Environment variables (Google client ID, etc.)
├── firestore.rules                      # Firestore security rules
├── firebase.json                        # Firebase project config
└── pubspec.yaml                         # Flutter dependencies
```

---

## 4. Architecture & State Management

### Pattern

SpendSmart uses a **feature-first folder structure**. There is no strict repository layer — services communicate directly with Firestore and Cloud Functions. Views consume Riverpod providers and streams.

```
View (ConsumerWidget/ConsumerStatefulWidget)
  └─ watches Riverpod Provider / StreamProvider
       └─ Service (Firestore / Cloud Functions)
            └─ Firebase SDK
```

### State Management

**Primary: Riverpod 3.2.1** is used throughout the app for all state.

**Secondary: BLoC/Cubit** — `OnboardingCubit` is used only in the onboarding carousel. This is a minor inconsistency; everything else uses Riverpod.

### Key Patterns

- `StreamProvider` — real-time Firestore streams (envelopes, goals, transactions, user data)
- `Provider` — synchronous derived state (unallocated balance, services scoped to current user)
- `StateNotifierProvider` — complex stateful logic (AI tip auto-refresh, insights suggestions)
- `NotifierProvider.autoDispose` — screen-scoped state that cleans up on dispose
- `FutureProvider.family` — CMS content fetched once per key

### Responsive Design

All sizing uses `flutter_screenutil` with a base design size of **360×619**. Sizes are expressed as `.w`, `.h`, `.r`, `.sp` extensions.

---

## 5. Authentication & Onboarding

### Onboarding

- 3-slide carousel with SVG illustrations
- Slides are **CMS-driven** from Firestore `cms/main_content/` — content can be updated without an app release
- Leads to Sign Up or Sign In

### Sign Up Flow

1. Enter email, password, username, phone number
2. Accept Terms & Agreements
3. OTP email verification (6-digit code via Brevo, 10-minute expiry)
4. Optional biometric setup (Face ID / Fingerprint)
5. Pick starter envelope categories from CMS-driven templates
6. Set pay frequency (Monthly / Semi-Monthly / Weekly) and income per period
7. Redirected to main app

On signup, a Firestore user document is created with:
- `accountType: standard`
- `trialExpiry`: 30 days from now
- `monthlyIncome: 0`

### Sign In

- Email/password login
- Google OAuth (`GoogleSignIn.instance.authenticate()` — v7.x API)
- Forgot Password → Firebase Auth password reset email

### Biometric Authentication

- Fingerprint / Face ID via `local_auth`
- Credentials stored in `flutter_secure_storage`
- Enabled/disabled from Security Settings

### Session Management

- Auth state monitored via `authStateProvider` (Riverpod `StreamProvider<User?>`)
- Persistent login across app restarts
- Logout clears Firebase Auth state and Google Sign-In session

### OTP Verification

- Cloud Function `sendOtp` generates a 6-digit code, stores it in `otps/{email}`, and sends via Brevo
- Cloud Function `verifyOtp` validates the code, marks it as verified, and prevents reuse
- 10-minute expiry enforced server-side

---

## 6. Subscription & Access Model

### Trial Period

- All new users receive a **30-day free trial** with full feature access
- A banner is shown when ≤ 7 days remain (tappable → upgrade flow)
- When the trial expires and the user is not premium, `TrialExpiredGate` blocks navigation

### Premium Plans

| Plan | Price |
|---|---|
| Monthly | ₱99 / month |
| Annual | ₱999 / year |

### Payment Flow

1. User taps "Go Premium" or the trial banner
2. Selects monthly or annual plan
3. Cloud Function `createCheckout` creates a PayMongo session
4. User completes payment in an in-app WebView (Card, GCash, or PayMaya)
5. PayMongo webhook hits Cloud Function `paymongoWebhook`
6. User's `accountType` is set to `premium` and `subscriptionExpiry` is updated
7. Payment recorded in `paymentTransactions` subcollection

### Access Control

```dart
bool get hasAccess => isPremium || isTrialActive;
```

- `isPremium` — `accountType == premium` AND `subscriptionExpiry` is in the future
- `isTrialActive` — not premium AND `trialExpiry` is in the future
- `TrialExpiredGate` is shown when `user.isTrialExpired == true`

### Account Deletion

- User can schedule account deletion from Profile settings
- Sets `scheduledDeletionDate` 30 days in the future (soft delete)
- Re-authentication required before scheduling
- User can cancel deletion within the 30-day window
- A warning banner is shown in Profile with days remaining
- A Cloud Function handles the actual permanent deletion on the scheduled date

---

## 7. Core Feature: Envelope Budgeting

### Overview

The envelope method divides a user's income into named spending categories (envelopes). Each envelope has a budget and tracks its remaining balance. The sum of all envelope budgets, goal amounts, and vault savings cannot exceed the user's monthly income.

### Unallocated Balance Formula

```
Unallocated = monthlyIncome - totalEnvelopeBudgets - totalGoalAmounts - vaultBalance
```

This is a pure computed `Provider` — not stored in Firestore. It is recalculated reactively whenever any of its inputs change.

### Envelope Screen (Home Tab)

- Displays all envelopes grouped by category: **Needs**, **Wants**, **Other**
- Shows total available balance and unallocated funds at the top
- Color-coded progress bars based on spending percentage:
  - 🔵 Blue — < 70% spent
  - 🟡 Yellow — 70–89% spent
  - 🟠 Orange — 90–99% spent
  - 🔴 Red — 100%+ (over budget)
- AI budget tip card (auto-refreshes every 5 new transactions)
- Pull-to-refresh

### Creating an Envelope

- Fields: name, budget amount, category, optional bill flag
- Category options: **Needs**, **Wants**, or **AI** (auto-detected)
- AI category detection uses keyword matching in `EnvelopeService._decideCategoryWithAI()`:
  - Keywords like "rent", "food", "electricity", "medicine" → **Needs**
  - Everything else → **Wants**
- Budget amount validated against unallocated balance (cannot exceed available funds)

### Envelope Types

| Type | Description |
|---|---|
| `spending` | Regular expense envelope |
| `bill` | Bill-linked envelope with due date and `isPaid` flag |

### Logging an Expense (Manual)

- Center FAB on the main screen opens a bottom sheet modal
- Enter product name + amount, select target envelope
- Deducts from the envelope's `remainingAmount`
- Creates a transaction record in Firestore
- Logs an activity entry

### Budget Adjustment

- Long-press an envelope → adjust budget modal
- Validates the new amount against available unallocated funds

### Envelope-to-Envelope Transfer

- `EnvelopeService.transferBetweenEnvelopes()` uses a Firestore transaction to atomically update both envelopes
- Logged to the activity log

### Income Management

- Deposit income: adds to `monthlyIncome` on the user document
- Withdraw to savings: moves funds from unallocated balance to the savings vault
- Pay frequency: Monthly, Semi-Monthly (15th & 30th), Weekly

### Envelope Detail Screen

- Lists all transactions within the envelope
- Shows remaining vs. budget with a progress indicator

---

## 8. Core Feature: Bill Management

### Bills Screen

- Lists all bill-type envelopes with due dates and payment status
- Shows paid vs. unpaid status with visual indicators

### Adding a Bill

- Name, amount, due date
- Linked to a specific envelope (creates a `bill`-type envelope)

### Paying a Bill

1. Tap "Pay Now" → enter actual amount paid
2. Amount deducted from the linked envelope's `remainingAmount`
3. Bill marked as `isPaid: true` with `paidAmount` recorded
4. Transaction record created in Firestore

### Deleting a Bill

- Optional: restore the bill's budget back to the envelope's remaining balance before deletion

### Automated Reminders

- Cloud Function `dailyBillReminder` runs daily at 9 AM
- Queries all bills due tomorrow across all users
- Sends FCM push notification to users with `billReminders: true` in their notification settings

---

## 9. Core Feature: Savings Goals

### Goals Screen

- Savings Vault summary card at the top (total vault balance + unallocated funds)
- List of all savings goals with progress bars
- Create goal button

### Creating a Goal

- Fields: title, target amount, deadline, icon (emoji code), color

### Goal Progress

- Visual progress bar showing `currentAmount / targetAmount`
- "Goal Reached!" badge when target is met
- Deadline displayed on each goal card

### Allocating Funds

- Move funds from **unallocated income** directly to a goal
- Move funds from the **savings vault** to a specific goal
- Both operations use Firestore transactions to ensure atomicity
- Validates against available balance before writing

### Savings Vault

- Global savings pool stored as `totalSavings` on the user document
- Separate from envelope budgets
- Funds flow: envelope remaining → vault (withdraw to savings), or unallocated → vault
- Vault balance is distributed across individual goals

---

## 10. Core Feature: AI Expense Logger (Chatbot)

### Overview

The chatbot allows users to log expenses using plain language. It is a **Premium feature** accessible via the bottom-right floating action button (deep purple).

### Chat Interface

- Persistent chat history stored in Firestore `chatHistory` subcollection
- History loaded on screen open, ordered by timestamp
- Animated typing indicator (3 bouncing dots) while AI processes
- 50-character input limit per message
- Messages saved to Firestore after every send/receive

### How It Works

1. User types a message (e.g., *"I spent ₱150 on Jollibee"*)
2. Cloud Function `parseExpenseChat` is called with the message
3. The function sends the message + user financial context to OpenRouter (GPT-4o-mini)
4. The AI returns a structured response with one of four action types:

| Action Type | Behavior |
|---|---|
| `log` | Expense matched to an existing envelope → deducted automatically |
| `no_match` | No matching envelope found → AI suggests creating one, user confirms |
| `create_envelope` | User explicitly asked to create an envelope → prompts for budget |
| `chat` | General financial conversation → no financial action taken |

### AI Context Provided to the Model

- All spending envelopes (name, budget, remaining balance)
- Last 10 transactions
- Monthly income, total savings
- Goals total, unallocated balance

### Unallocated Envelope Handling

If the matched envelope has no budget set (`budgetAmount <= 0`), the chatbot prompts the user to set a budget before logging the expense.

### Token Usage Tracking

Every AI call logs token usage (prompt, completion, total) to the `aiUsage` subcollection on the user document. An aggregated `aiTokensUsed` counter is maintained on the user document.

---

## 11. Core Feature: AI Insights & Analytics

### Insights Screen

- Pull-to-refresh triggers a new AI tip fetch and new smart suggestions
- Three main sections: AI Coach Card, Spending Charts, Smart Suggestions

### AI Coach Card

- Personalized budget tip fetched via `getBudgetTip` Cloud Function
- Powered by `AiTipNotifier` (StateNotifier) which auto-refreshes every 5 new transactions
- Fallback message shown on error or rate limit

### Spending Breakdown Charts

- Toggle between **Pie Chart** and **Bar Chart**
- Visualizes spending per envelope (amount spent vs. budget)
- Built with FL Chart
- A second chart shows budget allocation across envelopes

### Smart Suggestions

Fetched via `getSmartSuggestions` Cloud Function. The AI analyzes envelopes, bills, goals, income, and savings to return 1–3 actionable suggestions.

**Example suggestions:**
- "Pay your ₱2,500 electricity bill due in 3 days"
- "Move ₱500 from Dining to your Emergency Fund goal"
- "Transfer remaining ₱1,200 from Entertainment to vault"

**Suggestion action types and their handlers in `InsightsController`:**

| Action Type | Handler | Description |
|---|---|---|
| `pay_bill` | `markBillPaid()` | Marks a bill as paid |
| `reallocate` | `reallocateToEnvelope()` | Moves unallocated funds to an envelope |
| `move_to_vault` | `moveToVault()` | Moves unallocated funds to savings vault |
| `remaining_to_vault` | `moveRemainingToVault()` | Moves an envelope's remaining balance to vault |
| `savings_to_envelope` | `savingsToEnvelope()` | Moves vault savings to an envelope |

**Rules enforced:** The AI never suggests increasing "Wants" envelopes.

**Rate limiting:** Handled gracefully — shows a "Free AI limit reached" message when rate-limited.

---

## 12. Bank Linking (Finverse)

### Overview

SpendSmart integrates with **Finverse**, a Philippine open banking API, to allow users to link their bank accounts for automatic balance and transaction sync.

### Supported Banks

| Bank | Institution ID |
|---|---|
| BDO Unibank | `bdoph` |
| BPI | `bpi` |
| Metrobank | `metrobank-web` |
| UnionBank | `unionbank-ph` |
| RCBC | `rcbc` |
| Security Bank | `security-bank` |
| GCash | `gcash` |
| Maya | `maya` |
| Landbank | `landbank` |
| Testbank (Sandbox) | `testbank` |
| Browse All Banks | `null` (shows Finverse picker) |

### Linking Flow

1. User navigates to Profile → "Link Bank Account"
2. `BankLinkingScreen` shows the list of supported banks
3. User selects a bank → Cloud Function `initiateBankLinking` is called
4. Returns a Finverse Link UI URL and a reference ID
5. `BankLoginWebView` opens the URL in a WebView
6. User authenticates with their bank credentials on the Finverse-hosted page
7. Finverse redirects to a callback URL containing an authorization code
8. `BankLoginWebView` intercepts the redirect and extracts the code
9. Cloud Function `completeBankLinking` exchanges the code for a login identity token
10. Token, account number, and bank name are stored on the user's Firestore document
11. User is redirected to `BankDashboardScreen`

### Bank Dashboard

- Displays linked bank name and masked account number
- Shows available balance (fetched via `getBankData` Cloud Function)
- Lists recent transactions with debit/credit indicators, category, and date
- Pull-to-refresh to sync latest data
- Last synced timestamp displayed
- Option to unlink the account (with confirmation dialog)

### Data Stored on User Document

| Field | Description |
|---|---|
| `finverseLoginIdentityToken` | OAuth token for Finverse API calls |
| `finverseLoginIdentityId` | Finverse identity ID |
| `finverseAccountNumber` | Masked account number for display |
| `finverseBankName` | Bank name for display |
| `finverseLinkedAt` | Timestamp when account was linked |
| `finverseLastSyncedAt` | Timestamp of last data sync |

### Unlinking

- User taps the menu → "Unlink Account" in `BankDashboardScreen`
- Confirmation dialog shown
- Cloud Function `unlinkBankAccount` removes the Finverse tokens from Firestore
- User is returned to the Profile screen

---

## 13. Wallets

### Overview

The Wallets feature allows users to manually track balances across Philippine digital wallets and bank accounts (GCash, Maya, BPI).

> **Status:** The data layer is fully implemented. The `WalletScreen` UI is currently a stub (`return Scaffold()`) and has not been built yet.

### Supported Wallet Types

| Type | Label | Icon |
|---|---|---|
| `gcash` | GCash | `assets/icons/gcash.png` |
| `maya` | Maya | `assets/icons/maya.png` |
| `bpi` | BPI | `assets/icons/bpi.png` |

### WalletService Capabilities

- **Create wallet** — name (max 50 chars), type, initial balance of ₱0.00
- **Update wallet name** — non-empty, max 100 chars
- **Update wallet balance** — direct set (not delta), range ₱0.00–₱9,999,999.99, max 2 decimal places
- **Delete wallet** — batch deletes all transaction sub-documents then the wallet document
- **Watch wallets** — real-time stream ordered by creation date
- **Add transaction** — atomic Firestore transaction that updates wallet balance and logs the transaction
- **Watch transactions** — real-time stream ordered by date descending

### Transaction Validation Rules

| Rule | Constraint |
|---|---|
| Amount | ₱0.01 – ₱9,999,999.99 |
| Description | Non-empty, max 200 characters |
| Date | Cannot be in the future |
| Expense | Amount cannot exceed current wallet balance |

Validation is implemented as a static method `WalletService.validateAddTransaction()` for testability without a Firestore connection.

---

## 14. Profile & Settings

### Profile Screen

- Displays username, email, and account type (Standard / Premium)
- Premium badge with subscription expiry date
- Profile picture: tap to upload from camera or gallery → stored in Firebase Storage
- Account deletion warning banner (if scheduled)
- Links to all settings sub-screens

### Settings Sub-Screens

#### Notifications Settings
- Toggle: Push notifications enabled
- Toggle: Bill reminders
- Toggle: Overspending alerts

#### Security Settings
- Change password (Firebase Auth)
- Enable / disable biometric authentication (Face ID / Fingerprint)

#### Appearance Settings
- Dark mode / Light mode toggle
- Persisted via `SharedPreferences` through `themeProvider`

#### Activity Log
- Chronological list of all financial actions
- Types: envelope created/deleted, expense logged, goal created, bill paid, income deposited, budget adjusted, etc.
- Stored in `users/{uid}/activityLog`

#### Payment History
- List of all subscription payment transactions
- Shows: plan name, amount, status (pending / paid / failed), date

#### Support Settings
- Help and contact options

#### Wallets
- Navigates to `WalletScreen` (currently a stub)

#### Bank Account
- Shows "Link Bank Account" if not linked → navigates to `BankLinkingScreen`
- Shows "Bank Account Linked" with account number if linked → navigates to `BankDashboardScreen`

#### Go Premium / Premium Active
- Shows current subscription status and expiry
- If not premium: opens PayMongo checkout flow
- If trial active: shows days remaining with upgrade prompt

#### Reset Progress
- Clears all envelopes, transactions, goals, and bills
- Resets `monthlyIncome` and `totalSavings` to 0
- Keeps the account (does not delete the user)

#### Delete Account
- Schedules permanent account deletion 30 days in the future
- Re-authentication required
- Can be cancelled within the 30-day window
- Tapping the banner or tile when deletion is scheduled shows a cancellation option

#### Logout
- Confirmation dialog
- Signs out of Firebase Auth and Google Sign-In
- Redirects to Onboarding Screen

---

## 15. Notifications

### Push Notifications (FCM)

- FCM token is saved to the user's Firestore document on auth state change
- Token refresh is handled automatically by `NotificationService`
- Foreground notifications displayed via `flutter_local_notifications`

### Notification Types

| Type | Trigger | Cloud Function |
|---|---|---|
| Bill Reminder | Daily at 9 AM for bills due tomorrow | `dailyBillReminder` (scheduled) |
| Overspending Alert | Envelope remaining drops below 10% of budget | `onEnvelopeUpdated` (Firestore onUpdate) |
| Announcement | Admin creates an announcement in CMS | `onAnnouncementCreated` (Firestore onCreate) |

### Announcement Targeting

Admins can target announcements to:
- All users
- Premium users only
- Standard users only

Stored in `cms/main_content/announcements/{id}`.

### In-App Notification Inbox

- Accessible via the bell icon in the top bar of the Envelope screen
- Notifications stored in `users/{uid}/notifications`
- Each notification has: title, body, `isRead` flag, timestamp

### User Notification Preferences

Stored in `users/{uid}/settings/notifications`:
- `pushEnabled` — master toggle
- `billReminders` — bill due reminders
- `overspendingAlerts` — envelope overspending alerts

---

## 16. Navigation Structure

```
App Launch
  └─ authStateProvider
       ├─ null (not logged in)
       │    └─ OnboardingScreen
       │         ├─ SignUpScreen
       │         │    └─ OtpScreen
       │         │         └─ BiometricSetupScreen (optional)
       │         │              └─ EnvelopeTemplateScreen
       │         │                   └─ MonthlyIncomeScreen
       │         │                        └─ NavigationScreen
       │         └─ SignInScreen
       │              ├─ ForgotPasswordScreen
       │              └─ NavigationScreen
       │
       └─ User (logged in)
            └─ userDataProvider check
                 ├─ isTrialExpired → TrialExpiredGate
                 └─ hasAccess → NavigationScreen (IndexedStack, 4 tabs)
                      ├─ [0] EnvelopeScreen (default)
                      │    ├─ EnvelopeDetailScreen
                      │    └─ BillsScreen
                      ├─ [1] GoalsScreen
                      ├─ [2] InsightsScreen
                      └─ [3] ProfileScreen
                           ├─ NotificationsSettingsScreen
                           ├─ SecuritySettingsScreen
                           ├─ AppearanceSettingsScreen
                           ├─ SupportSettingsScreen
                           ├─ ActivityLogScreen
                           ├─ PaymentHistoryScreen
                           ├─ WalletScreen (stub)
                           ├─ BankLinkingScreen
                           │    └─ BankLoginWebView (WebView)
                           │         └─ BankDashboardScreen
                           └─ CheckoutScreen (PayMongo WebView)

Always-visible FABs (NavigationScreen):
  ├─ Center FAB (primary color, notched) → Log Expense bottom sheet modal
  └─ Bottom-right small FAB (deep purple) → ChatbotScreen

Top bar (EnvelopeScreen):
  └─ Bell icon → NotificationsScreen

Trial banner (shown when ≤7 days remain):
  └─ Tappable → CheckoutScreen (upgrade flow)
```

### Navigation Helpers

A custom `NavigationExtension` on `BuildContext` wraps Flutter's Navigator:

```dart
context.navigateTo(screen)      // Navigator.push
context.pushAndClear(screen)    // Navigator.pushAndRemoveUntil (used on logout)
```

---

## 17. Data Models

### UserModel

| Field | Type | Notes |
|---|---|---|
| `uid` | `String` | Firebase Auth UID |
| `username` | `String` | |
| `email` | `String` | |
| `phoneNumber` | `String` | |
| `monthlyIncome` | `double` | Total monthly income |
| `totalSavings` | `double` | Savings vault balance |
| `incomePerPeriod` | `double` | Income per pay period |
| `profilePicture` | `String?` | Firebase Storage URL |
| `accountType` | `AccountType` | `standard` or `premium` |
| `trialExpiry` | `DateTime?` | |
| `subscriptionExpiry` | `DateTime?` | |
| `scheduledDeletionDate` | `DateTime?` | Set when deletion is scheduled |
| `payFrequency` | `PayFrequency` | `monthly`, `semiMonthly`, `weekly` |
| `finverseLoginIdentityToken` | `String?` | Finverse OAuth token |
| `finverseLoginIdentityId` | `String?` | |
| `finverseAccountNumber` | `String?` | Masked account number |
| `finverseBankName` | `String?` | |
| `finverseLinkedAt` | `DateTime?` | |
| `finverseLastSyncedAt` | `DateTime?` | |

**Computed properties:**

| Property | Logic |
|---|---|
| `isPremium` | `accountType == premium && subscriptionExpiry > now` |
| `isTrialActive` | `not premium && trialExpiry > now` |
| `isTrialExpired` | `not premium && trialExpiry <= now` |
| `hasAccess` | `isPremium || isTrialActive` |
| `isBankLinked` | `finverseLoginIdentityToken != null && not empty` |
| `isDeletionScheduled` | `scheduledDeletionDate != null && > now` |
| `deletionDaysLeft` | Days until `scheduledDeletionDate` |
| `trialDaysLeft` | Days until `trialExpiry` |

### EnvelopeModel

| Field | Type | Notes |
|---|---|---|
| `id` | `String` | Firestore document ID |
| `name` | `String` | |
| `budgetAmount` | `double` | Total allocated budget |
| `remainingAmount` | `double` | Budget minus expenses |
| `type` | `String` | `spending` or `bill` |
| `category` | `String` | `Needs`, `Wants`, or `Other` |
| `dueDate` | `DateTime?` | Bill envelopes only |
| `isPaid` | `bool?` | Bill envelopes only |

### GoalModel

| Field | Type |
|---|---|
| `id` | `String` |
| `title` | `String` |
| `currentAmount` | `double` |
| `targetAmount` | `double` |
| `deadline` | `String` (ISO date) |
| `iconCode` | `int` (Flutter IconData code) |
| `colorValue` | `int` (Color value) |

### TransactionModel

| Field | Type | Notes |
|---|---|---|
| `id` | `String` | |
| `envelopeId` | `String` | |
| `productName` | `String` | |
| `amount` | `double` | |
| `timestamp` | `DateTime` | Maps from Firestore `timestamp` field |

### BillModel

| Field | Type |
|---|---|
| `id` | `String` |
| `envelopeId` | `String` |
| `name` | `String` |
| `amount` | `double` |
| `paidAmount` | `double` |
| `dueDate` | `DateTime` |
| `isPaid` | `bool` |

### WalletModel

| Field | Type | Notes |
|---|---|---|
| `id` | `String` | |
| `type` | `WalletType` | `gcash`, `maya`, `bpi` |
| `name` | `String` | Max 100 chars |
| `balance` | `double` | ₱0.00 – ₱9,999,999.99 |
| `createdAt` | `DateTime` | |

### WalletTransactionModel

| Field | Type | Notes |
|---|---|---|
| `id` | `String` | |
| `type` | `WalletTransactionType` | `income` or `expense` |
| `amount` | `double` | ₱0.01 – ₱9,999,999.99 |
| `description` | `String` | Max 200 chars |
| `date` | `DateTime` | Cannot be in the future |
| `createdAt` | `DateTime` | |

### PaymentTransactionModel

| Field | Type | Notes |
|---|---|---|
| `txId` | `String` | |
| `plan` | `String` | `monthly` or `annual` |
| `planName` | `String` | Display name |
| `amount` | `int` | In centavos (e.g., 9900 = ₱99) |
| `currency` | `String` | `PHP` |
| `status` | `String` | `pending`, `paid`, `failed` |
| `paymongoPaymentId` | `String?` | |
| `createdAt` | `DateTime` | |
| `paidAt` | `DateTime?` | |
| `subscriptionExpiry` | `DateTime?` | |

---

## 18. Services

| Service | File | Responsibilities |
|---|---|---|
| `AuthService` | `services/auth_service.dart` | signUp, login, signInWithGoogle, signOut, sendPasswordReset |
| `EnvelopeService` | `services/envelope_service.dart` | CRUD envelopes, addTransaction, transferBetweenEnvelopes, markBillAsPaid, AI category detection |
| `BillService` | `services/bill_service.dart` | addBill, deleteBill (with optional balance restore), payBill (Firestore transaction), updateBill |
| `GoalService` | `services/goal_service.dart` | CRUD goals, allocateToGoal, allocateFromUnallocated, updateGlobalSavings |
| `AIService` | `services/ai_service.dart` | getBudgetTip (Cloud Function), `AiTipNotifier` auto-refresh logic |
| `BankLinkingService` | `services/bank_linking_service.dart` | initiateBankLinking, completeBankLinking, getBankData, unlinkBankAccount |
| `WalletService` | `services/wallet_service.dart` | Full wallet + transaction CRUD with atomic balance updates and input validation |
| `NotificationService` | `services/notification_service.dart` | FCM init, permission request, foreground display, token save/refresh |
| `ProfileService` | `services/profile_service.dart` | scheduleAccountDeletion, cancelAccountDeletion, executeAccountDeletion, resetUserProgress |
| `BiometricService` | `services/biometric_service.dart` | isAvailable, isEnabled, authenticate, enable (secure storage), disable |
| `ActivityLogService` | `services/activity_log_service.dart` | Static `log()` method — writes to `users/{uid}/activityLog` |
| `ImageService` | `services/image_service.dart` | pickImage (camera/gallery), uploadAndSyncProfilePicture (Firebase Storage) |

### Activity Log Event Types

```dart
enum ActivityType {
  envelopeCreated,
  envelopeDeleted,
  expenseLogged,
  goalCreated,
  billPaid,
  incomeDeposited,
  budgetAdjusted,
  // ...
}
```

---

## 19. Riverpod Providers

### Auth & User

| Provider | Type | Purpose |
|---|---|---|
| `authStateProvider` | `StreamProvider<User?>` | Firebase auth state stream |
| `userDataProvider` | `StreamProvider<UserModel?>` | Real-time Firestore user document |
| `authServiceProvider` | `Provider<AuthService>` | Auth service instance |

### Envelopes & Transactions

| Provider | Type | Purpose |
|---|---|---|
| `envelopeServiceProvider` | `Provider<EnvelopeService?>` | Null-safe service scoped to current user |
| `envelopesStreamProvider` | `StreamProvider<List<EnvelopeModel>>` | Real-time envelope list |
| `transactionsStreamProvider` | `StreamProvider.family<List<TransactionModel>, String>` | Transactions per envelope ID |
| `allTransactionsStreamProvider` | `StreamProvider<List<TransactionModel>>` | Last 20 transactions (used for AI tip trigger) |

### Bills

| Provider | Type | Purpose |
|---|---|---|
| `billServiceProvider` | `Provider<BillService?>` | Null-safe bill service |
| `billsStreamProvider` | `StreamProvider.family<List<BillModel>, String>` | Bills per envelope ID |
| `allBillsStreamProvider` | `StreamProvider<List<BillModel>>` | All bills (used in insights) |

### Goals & Savings

| Provider | Type | Purpose |
|---|---|---|
| `goalServiceProvider` | `Provider<GoalService?>` | Null-safe goal service |
| `goalsStreamProvider` | `StreamProvider<List<GoalModel>>` | Real-time goals list |
| `vaultBalanceProvider` | `StreamProvider<double>` | Real-time vault balance |
| `unallocatedBalanceProvider` | `Provider<double>` | Computed: income − envelopes − goals − vault |

### AI

| Provider | Type | Purpose |
|---|---|---|
| `aiServiceProvider` | `Provider<AIService>` | AI service instance |
| `aiTipProvider` | `StateNotifierProvider<AiTipNotifier, AsyncValue<String>>` | AI tip with auto-refresh every 5 transactions |
| `lastAiResponseProvider` | `StateProvider<String>` | Last AI tip text |
| `transactionCountSinceLastAiProvider` | `StateProvider<int>` | Transaction count at last AI fetch |
| `insightsControllerProvider` | `NotifierProvider.autoDispose<InsightsController, InsightsSuggestionsState>` | Smart suggestions + action handlers |

### UI & Theme

| Provider | Type | Purpose |
|---|---|---|
| `themeProvider` | `NotifierProvider<ThemeNotifier, ThemeMode>` | Dark/light mode, persisted to SharedPreferences |
| `onboardingIndexProvider` | `StateProvider<int>` | Carousel page index |

### CMS Content

| Provider | Type | Purpose |
|---|---|---|
| `onboardingSlidesProvider` | `StreamProvider<List<OnboardingModel>>` | CMS-driven onboarding slides |
| `authContentProvider` | `FutureProvider.family<Map, String>` | CMS-driven auth page copy |
| `envelopeTemplatesProvider` | `FutureProvider<List<EnvelopeTemplateModel>>` | CMS-driven envelope starter templates |

---

## 20. Cloud Functions (Backend)

All Cloud Functions are written in TypeScript and located in `functions/src/`.

### AI Functions (`ai.ts`)

#### `parseExpenseChat`
- **Trigger:** HTTPS Callable
- **Auth:** Required (Premium only)
- **Input:** `{ message: string }`
- **Process:** Sends message + user financial context to OpenRouter (GPT-4o-mini)
- **Output:** `{ type, envelopeId, envelopeName, amount, productName, reply, unallocated }`
- **Side effects:** Logs token usage to `aiUsage` subcollection

#### `getSmartSuggestions`
- **Trigger:** HTTPS Callable
- **Auth:** Required
- **Process:** Analyzes envelopes, bills, goals → generates 1–3 suggestions
- **Output:** `{ suggestions: Array, rateLimited: bool }`

### Budget Tip (`budget_tip.ts`)

#### `getBudgetTip`
- **Trigger:** HTTPS Callable
- **Auth:** Required
- **Process:** Fetches user data → generates personalized tip via OpenRouter
- **Output:** `{ tip: string }`

### Payment Functions (`checkout.ts`)

#### `createCheckout`
- **Trigger:** HTTPS Callable
- **Auth:** Required
- **Input:** `{ plan: "monthly" | "annual" }`
- **Process:** Creates a PayMongo checkout session
- **Output:** `{ checkoutUrl: string, txId: string }`

#### `paymongoWebhook`
- **Trigger:** HTTPS Request (POST)
- **Auth:** PayMongo webhook signature validation
- **Process:** Validates event → upgrades user to premium → records payment transaction

### OTP Functions (`otp.ts`)

#### `sendOtp`
- **Trigger:** HTTPS Callable
- **Input:** `{ email: string }`
- **Process:** Generates 6-digit OTP → stores in `otps/{email}` → sends via Brevo email API

#### `verifyOtp`
- **Trigger:** HTTPS Callable
- **Input:** `{ email: string, code: string }`
- **Process:** Validates OTP, marks as verified, prevents reuse, enforces 10-minute expiry

### Notification Functions (`notifications.ts`)

#### `onAnnouncementCreated`
- **Trigger:** Firestore onCreate (`cms/main_content/announcements/{id}`)
- **Process:** Fans out FCM notifications to targeted users, stores notification in each user's `notifications` subcollection

#### `dailyBillReminder`
- **Trigger:** Scheduled (daily at 9 AM)
- **Process:** Queries all bills due tomorrow → sends FCM to users with `billReminders: true`

#### `onEnvelopeUpdated`
- **Trigger:** Firestore onUpdate (`users/{uid}/envelopes/{id}`)
- **Process:** Checks if `remainingAmount < 10% of budgetAmount` → sends overspending FCM alert if `overspendingAlerts: true`

### Bank Linking Functions

#### `initiateBankLinking`
- **Trigger:** HTTPS Callable
- **Input:** `{ institutionId?: string }`
- **Output:** `{ loginUrl: string, referenceId: string }`

#### `completeBankLinking`
- **Trigger:** HTTPS Callable
- **Input:** `{ code: string }`
- **Process:** Exchanges Finverse callback code for identity token → stores on user document
- **Output:** `{ success: bool, bankName: string, accountNumber: string }`

#### `getBankData`
- **Trigger:** HTTPS Callable
- **Process:** Fetches balance + transactions from Finverse using stored identity token
- **Output:** `{ balance: number, currency: string, transactions: Array }`

#### `unlinkBankAccount`
- **Trigger:** HTTPS Callable
- **Process:** Removes all Finverse fields from user document
- **Output:** `{ success: bool }`

---

## 21. Database Structure (Firestore)

```
users/
  {uid}/
    # Identity
    username          String
    email             String
    phoneNumber       String
    profilePicture    String?       (Firebase Storage URL)
    createdAt         Timestamp
    fcmToken          String

    # Financials
    monthlyIncome     Number
    totalSavings      Number        (vault balance)
    incomePerPeriod   Number
    payFrequency      String        ("monthly" | "semiMonthly" | "weekly")

    # Subscription
    accountType       String        ("standard" | "premium")
    trialExpiry       Timestamp?
    subscriptionExpiry Timestamp?
    scheduledDeletionDate Timestamp?

    # AI
    aiTokensUsed      Number

    # Finverse (Bank Linking)
    finverseLoginIdentityToken  String?
    finverseLoginIdentityId     String?
    finverseAccountNumber       String?
    finverseBankName            String?
    finverseLinkedAt            Timestamp?
    finverseLastSyncedAt        Timestamp?

    envelopes/{envelopeId}
      id              String
      name            String
      budgetAmount    Number
      remainingAmount Number
      type            String        ("spending" | "bill")
      category        String        ("Needs" | "Wants" | "Other")
      dueDate         String?       (ISO date, bill envelopes only)
      isPaid          Boolean?      (bill envelopes only)
      createdAt       Timestamp

    transactions/{txId}
      id              String
      envelopeId      String
      productName     String
      amount          Number
      timestamp       Timestamp

    bills/{billId}
      id              String
      envelopeId      String
      name            String
      amount          Number
      paidAmount      Number
      dueDate         Timestamp | String
      isPaid          Boolean
      createdAt       Timestamp

    goals/{goalId}
      id              String
      title           String
      currentAmount   Number
      targetAmount    Number
      deadline        String        (ISO date)
      iconCode        Number        (Flutter IconData codePoint)
      colorValue      Number        (Flutter Color value)
      createdAt       Timestamp

    wallets/{walletId}
      type            String        ("gcash" | "maya" | "bpi")
      name            String
      balance         Number
      createdAt       Timestamp

      transactions/{txId}
        type          String        ("income" | "expense")
        amount        Number
        description   String
        date          Timestamp
        createdAt     Timestamp

    paymentTransactions/{txId}
      plan            String        ("monthly" | "annual")
      planName        String
      amount          Number        (centavos)
      currency        String        ("PHP")
      status          String        ("pending" | "paid" | "failed")
      paymongoPaymentId String?
      createdAt       Timestamp
      paidAt          Timestamp?
      subscriptionExpiry Timestamp?

    chatHistory/{msgId}
      text            String
      isUser          Boolean
      timestamp       Timestamp

    notifications/{notifId}
      title           String
      body            String
      isRead          Boolean
      createdAt       Timestamp

    activityLog/{logId}
      type            String        (ActivityType enum value)
      description     String
      metadata        Map
      timestamp       Timestamp

    aiUsage/{usageId}
      function        String
      promptTokens    Number
      completionTokens Number
      totalTokens     Number
      timestamp       Timestamp

    settings/notifications
      pushEnabled     Boolean
      billReminders   Boolean
      overspendingAlerts Boolean

otps/{email}
  code                String
  expiresAt           Timestamp
  verified            Boolean
  createdAt           Timestamp

cms/main_content/
  onboardingSlides/{id}
    imageUrl          String
    title             String
    description       String
    order             Number

  envelopeTemplates/{id}
    name              String
    emoji             String
    category          String
    order             Number

  announcements/{id}
    title             String
    body              String
    targetAudience    String        ("all" | "premium" | "standard")
    createdAt         Timestamp
```

---

## 22. External Integrations

### Finverse (Open Banking)

Finverse provides read-only access to Philippine bank accounts. SpendSmart uses it to sync balances and transactions automatically.

- **Auth flow:** OAuth-style (initiate → WebView → callback code → token exchange)
- **Data access:** Read-only (balance + transactions)
- **Docs:** See `FINVERSE_INTEGRATION.md`, `FINVERSE_SETUP_STEPS.md`, `FINVERSE_TESTING_GUIDE.md`, `FINVERSE_VISUAL_GUIDE.md`, `QUICK_START_FINVERSE.md`, `TROUBLESHOOTING_FINVERSE.md`

### PayMongo

Philippine payment gateway used for premium subscription purchases.

- **Supported methods:** Credit/debit card, GCash, PayMaya
- **Flow:** Server-side checkout session → in-app WebView → webhook confirmation
- **Currency:** PHP

### OpenRouter (GPT-4o-mini)

Used for all AI features. Accessed exclusively via Cloud Functions (never directly from the client).

- **Expense parsing** — understands natural language expense descriptions
- **Budget tips** — personalized coaching based on user's financial data
- **Smart suggestions** — actionable recommendations with inline action buttons

### Google Sign-In

- Uses `google_sign_in: ^7.2.0` with the newer `GoogleSignIn.instance` API
- `serverClientId` loaded from `.env` via `flutter_dotenv`
- Creates a new Firestore user document on first Google sign-in

### Brevo (Sendinblue)

Transactional email service used to deliver OTP codes during sign-up verification.

---

## 23. Known Gaps & Potential Improvements

### Authentication
- OTP verification exists in Cloud Functions but it's unclear if it's fully wired into the sign-up UI
- No email verification step after sign-up (separate from OTP)
- Google Sign-In uses the newer v7.x API — compatibility with older Android devices may need testing

### Envelope Budgeting
- No way to archive or hide envelopes without deleting them
- No recurring expense support (auto-deduct on a schedule)
- No envelope transfer UI (the service method exists but there's no screen for it)
- Category cannot be changed after envelope creation
- No bulk expense import (CSV, bank statement)

### Bill Management
- No standalone bills overview across all envelopes (bills are per-envelope)
- Bills don't auto-reset monthly — must be manually re-created each cycle
- No partial payment tracking beyond a single `paidAmount` field

### Savings Goals
- No way to withdraw from a goal back to the vault
- No goal categories or tags
- No interest or growth simulation

### AI Features
- AI token usage is tracked but there's no user-facing quota display or limit
- No rate limiting on AI calls from the client side
- Chat history grows indefinitely — no pagination or cleanup
- Smart suggestions are fetched on demand only — no proactive push suggestions
- AI category detection in `EnvelopeService` uses simple keyword matching, not the LLM

### Insights & Analytics
- No date range filtering on charts
- No monthly comparison (this month vs. last month)
- No export of spending data (PDF / CSV)
- No net worth or cash flow summary

### Subscription & Payments
- No in-app subscription cancellation flow
- No grace period handling after subscription expires
- Subscription expiry is only checked client-side — server-side enforcement is noted as future work
- No promo codes or referral system

### Wallets
- `WalletScreen` UI is a stub — the service and models are complete but the screen hasn't been built

### Notifications
- No notification badge count on the bell icon
- Overspending alert threshold is hardcoded at 10% — not user-configurable
- No read/unread management beyond the `isRead` field (no "mark all as read")

### Profile & Settings
- No username change after sign-up
- No phone number update flow
- Monthly income is set to 0 on signup — the flow for setting it is in `MonthlyIncomeScreen` post-signup, but there's no way to update it later from the profile
- Reset Progress is destructive with no undo or data export before reset

### General / UX
- No offline mode or local caching for envelopes and transactions
- No multi-currency support
- No shared budgets or household budgeting
- No home screen widget (balance widget)
- Dark mode is available but there's no "follow system" option (auto OS theme)
- App update check uses `upgrader` but no changelog is displayed to the user
