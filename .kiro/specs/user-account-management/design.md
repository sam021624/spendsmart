# Design Document

## Overview

This design covers the implementation of profile management, wallet-based onboarding, and trial/subscription information display for the SpendSmart Flutter app. The architecture follows the existing Riverpod + Service pattern used throughout the codebase, leveraging Firestore as the persistence layer and Firebase Auth for identity.

## Architecture

### State Management

The feature uses Flutter Riverpod (already in the project) with the following provider structure:

- **profileEditProvider** — A StateNotifier managing edit form state (validation, submission, loading)
- **onboardingStepProvider** — A StateNotifier managing onboarding step navigation and progress
- **walletSetupProvider** — A StateNotifier managing selected wallet templates and their balances during onboarding
- **subscriptionInfoProvider** — A FutureProvider fetching plan details from Firestore CMS

### Data Flow

```
┌──────────────────────┐     ┌──────────────────────┐     ┌────────────────┐
│   Presentation       │────▶│   Providers/Notifiers │────▶│   Services     │
│   (Screens/Widgets)  │◀────│   (State Management)  │◀────│   (Firestore)  │
└──────────────────────┘     └──────────────────────┘     └────────────────┘
```

### File Structure

```
lib/
├── models/
│   └── subscription_plan_model.dart       # NEW: Plan name, price, benefits
├── providers/
│   ├── profile_edit_provider.dart         # NEW: Profile edit form state
│   ├── onboarding_step_provider.dart      # NEW: Step navigation state
│   └── wallet_setup_provider.dart         # NEW: Onboarding wallet selection state
├── services/
│   └── profile_service.dart              # MODIFIED: Add updateProfile method
├── views/
│   ├── profile/
│   │   └── presentation/
│   │       └── edit_profile_screen.dart  # NEW: Dedicated edit screen
│   └── onboarding/
│       ├── subscription_info_screen.dart # NEW: Trial + benefits + CTAs
│       └── wallet_setup_screen.dart      # NEW: Wallet template selection
```

## Component Designs

### 1. Profile Edit Screen

**Purpose:** Dedicated screen for editing profile fields (username, phone number).

**Behavior:**
- Navigated to from `ProfileScreen` via an edit button
- Displays current values pre-filled in form fields
- Validates on submission:
  - Username: 2–30 characters, non-empty
  - Phone: valid PH mobile format (11 digits starting with 09) or international format
- Shows field-level errors beneath invalid fields
- Displays success toast via `WidgetSnackbar.showSuccess` on save
- Displays error toast via `WidgetSnackbar.showError` on failure
- Updates profile picture change retains existing flow in `ProfileScreen`

**State:** `ProfileEditNotifier` holds form fields, validation errors, and loading state.

### 2. Profile Service Update

**Purpose:** Add a `updateProfile` method to the existing `ProfileService`.

**Behavior:**
- Accepts a map of field names to new values
- Validates each field before writing to Firestore
- Writes only changed fields via `update()` (not `set()`) to avoid overwriting unrelated fields
- Throws typed exceptions on validation failure vs network failure

**Validation Rules:**
| Field | Rule |
|-------|------|
| username | 2–30 chars, trimmed, non-empty |
| phoneNumber | Matches regex `^(09\d{9}|\+63\d{10})$` or empty |

### 3. Subscription Info Screen

**Purpose:** Onboarding screen showing trial details, premium benefits, and subscription options.

**Layout:**
1. Header: "Your Free Trial" with trial duration (30 days)
2. Subtext: "Your trial begins after verifying your email"
3. Benefits list (icon + short description per benefit):
   - AI Budgeting Assistant
   - Automatic Bank Linking
   - Unlimited Envelopes
   - Smart Spending Insights
4. Plan cards: Monthly (PHP 99/mo) and Annual (PHP 999/yr, save 16%)
5. Two CTAs at bottom:
   - Primary: "Subscribe Now" → navigates to `CheckoutScreen`
   - Secondary: "Skip for Now" → advances to next onboarding step

**Data Source:** Plan data fetched from `cms/main_content/subscription_plans` collection, falling back to hardcoded defaults if fetch fails.

### 4. Wallet Setup Screen

**Purpose:** Onboarding screen for selecting wallet templates and entering starting balances.

**Layout:**
1. Header: "Set Up Your Wallets"
2. Subtext: "Select the accounts you use and enter your current balance"
3. Wallet template grid/list (each item is selectable):
   - Cash, GCash, Maya, BPI, UnionBank, Security Bank
   - Each shows the wallet icon/logo and name
   - Tapping toggles selection state
4. For each selected wallet: inline balance input field appears
5. Progress indicator at top
6. "Continue" button at bottom (always enabled — selection is optional)

**Behavior:**
- Selected templates stored in `WalletSetupNotifier` state
- Balance validation: non-negative, max 9,999,999.99, numeric only
- On "Continue": persists wallets to Firestore via `WalletService.createWallet` + `WalletService.updateWalletBalance` for each selected wallet with a balance > 0
- If no wallets selected, proceeds without creating any

**State:** `WalletSetupNotifier` holds a `Map<WalletType, double?>` of selected wallets to balances.

### 5. Onboarding Step Provider

**Purpose:** Manages the sequential onboarding flow and tracks current step.

**Steps (in order):**
1. Subscription Info Screen
2. Wallet Setup Screen
3. → Navigate to Dashboard

**State:** `OnboardingStepState` with `currentStep` (int), `totalSteps` (int = 2), and `isCompleting` (bool for final save loading state).

**Completion Logic:**
- On final step completion, batches all Firestore writes:
  - Create selected wallets with balances
  - Mark onboarding as completed (e.g., flag on user document)
- On success: navigate to `NavigationScreen` (Dashboard)
- On failure: show error, allow retry

### 6. Progress Indicator

A linear or step-based progress indicator shown at the top of each onboarding screen. Reads `currentStep` and `totalSteps` from `OnboardingStepProvider`.

## Persistence Strategy

All onboarding data is persisted in a single batch write at completion:

```
Firestore writes on onboarding completion:
├── users/{uid} → update { onboardingCompleted: true }
└── users/{uid}/wallets/{walletId} → set { type, name, balance, ... }  × N selected wallets
```

This approach avoids partial state if the user abandons onboarding mid-way.

## Error Handling

| Scenario | Behavior |
|----------|----------|
| Profile load fails | Show error state with retry button |
| Profile update validation fails | Show inline field errors, no network call |
| Profile update network fails | Show error toast, retain form state |
| Image upload fails | Show error toast, keep previous picture |
| Onboarding wallet balance invalid | Show field error, disable "Continue" only if field has focus and is invalid |
| Onboarding final save fails | Show error dialog with "Retry" button |
| Subscription plan fetch fails | Show hardcoded plan data as fallback |

## Accessibility Considerations

- All form fields have semantic labels
- Error messages are announced to screen readers via `Semantics` widgets
- Touch targets meet 48×48dp minimum
- Color contrast ratios meet WCAG AA for text on all plan cards
- Progress indicator conveys step info via `semanticsLabel`
