# Implementation Plan

## Overview

Implementation of user account management features including profile editing, onboarding flow (subscription info + wallet setup), and related providers/models for the SpendSmart Flutter app.

## Tasks

- [x] 1. Create Subscription Plan Model
  - Requirements: Requirement 6 (AC 3, 4)
  - Description: Create a `SubscriptionPlanModel` to represent plan data fetched from Firestore CMS or hardcoded defaults.
  - Files to create: `lib/models/subscription_plan_model.dart`
  - Acceptance Criteria:
    - Model has fields: `id`, `name`, `price`, `billingPeriod`, `benefits` (List<String>), `savingsLabel` (optional)
    - Factory constructor `fromMap(Map<String, dynamic>, String id)`
    - Hardcoded static list `SubscriptionPlanModel.defaults` with Monthly and Annual plans

- [x] 2. Add Profile Update Method to ProfileService
  - Requirements: Requirement 2 (AC 1, 2, 3, 4, 5)
  - Description: Add a `updateProfile` method to the existing `ProfileService` that validates and persists profile field changes.
  - Files to modify: `lib/services/profile_service.dart`
  - Acceptance Criteria:
    - `updateProfile({required String uid, String? username, String? phoneNumber})` method added
    - Validates username is 2–30 characters (trimmed) if provided
    - Validates phone number matches `^(09\d{9}|\+63\d{10})$` or is empty if provided
    - Throws `ArgumentError` with field-specific messages on validation failure
    - Calls `FirebaseFirestore.instance.collection('users').doc(uid).update(...)` with only changed fields
    - Throws on Firestore network errors (not caught internally)

- [x] 3. Create Profile Edit Provider
  - Requirements: Requirement 2 (AC 1, 2, 3, 4, 5)
  - Description: Create a Riverpod StateNotifier to manage the profile edit form state including field values, validation errors, and submission state.
  - Files to create: `lib/providers/profile_edit_provider.dart`
  - Acceptance Criteria:
    - `ProfileEditState` class with: `username`, `phoneNumber`, `usernameError`, `phoneError`, `isLoading`, `isSuccess`
    - `ProfileEditNotifier` extends `StateNotifier<ProfileEditState>`
    - `setUsername(String)` and `setPhoneNumber(String)` methods clear field errors on edit
    - `submit(String uid)` method calls `ProfileService.updateProfile`, sets loading/success/error states
    - Provider is `StateNotifierProvider.autoDispose`

- [x] 4. Create Edit Profile Screen
  - Requirements: Requirement 1 (AC 1), Requirement 2 (AC 1, 2, 3, 4, 5)
  - Description: Build a dedicated screen for viewing and editing profile fields (username, phone number) with validation feedback.
  - Files to create: `lib/views/profile/presentation/edit_profile_screen.dart`
  - Acceptance Criteria:
    - Screen pre-fills form fields with current user data from `userDataProvider`
    - TextFormField for username with error text from provider state
    - TextFormField for phone number with error text from provider state
    - Save button triggers `ProfileEditNotifier.submit()`
    - Shows `WidgetSnackbar.showSuccess` on successful save
    - Shows `WidgetSnackbar.showError` on failure
    - Navigates back to Profile Screen on success
    - Loading indicator on Save button while submitting

- [x] 5. Add Edit Navigation to Profile Screen
  - Requirements: Requirement 1 (AC 1, 2, 3), Requirement 2
  - Description: Add an edit button/icon to the existing `ProfileScreen` header that navigates to the new `EditProfileScreen`.
  - Files to modify: `lib/views/profile/presentation/profile_screen.dart`
  - Acceptance Criteria:
    - Edit icon (pencil) added near the username in the header section
    - Tapping navigates to `EditProfileScreen`
    - Profile data refreshes automatically on return (already handled by `userDataProvider` stream)

- [x] 6. Create Onboarding Step Provider
  - Requirements: Requirement 7 (AC 1, 2, 3), Requirement 5 (AC 1, 2, 3)
  - Description: Create a Riverpod provider to manage the onboarding step flow (current step, total steps, navigation, and completion).
  - Files to create: `lib/providers/onboarding_step_provider.dart`
  - Acceptance Criteria:
    - `OnboardingStepState` with: `currentStep` (int, starts at 0), `totalSteps` (int = 2), `isCompleting` (bool)
    - `OnboardingStepNotifier` with methods: `nextStep()`, `previousStep()`, `completeOnboarding(String uid, Map<WalletType, double> wallets)`
    - `completeOnboarding` creates wallets in Firestore batch, updates user doc with `onboardingCompleted: true`
    - On success, state signals navigation to Dashboard
    - On failure, sets error flag and allows retry
    - Provider is `StateNotifierProvider.autoDispose`

- [x] 7. Create Wallet Setup Provider
  - Requirements: Requirement 4 (AC 1, 2, 3, 4, 5, 6, 7)
  - Description: Create a Riverpod provider for managing wallet template selection and balance entry during onboarding.
  - Files to create: `lib/providers/wallet_setup_provider.dart`
  - Acceptance Criteria:
    - `WalletSetupState` with: `selectedWallets` (Map<WalletType, double?>), `balanceErrors` (Map<WalletType, String?>)
    - `WalletSetupNotifier` with methods:
      - `toggleWallet(WalletType)` — adds/removes from selection
      - `setBalance(WalletType, String)` — parses and validates balance input
      - `validateAll()` — returns true if all selected wallets with entered values are valid
    - Balance validation: non-negative, max 9,999,999.99, parseable as double
    - Provider is `StateNotifierProvider.autoDispose`

- [x] 8. Create Subscription Info Screen
  - Requirements: Requirement 6 (AC 1, 2, 3, 4, 5, 6, 7, 8)
  - Description: Build the onboarding screen that displays trial info, premium benefits, plan options, and Subscribe/Skip CTAs.
  - Files to create: `lib/views/onboarding/subscription_info_screen.dart`
  - Acceptance Criteria:
    - Displays "30-day free trial" prominently
    - Shows text: "Your trial begins after verifying your email"
    - Lists premium benefits with icons (AI assistant, bank linking, unlimited envelopes, smart insights)
    - Displays plan cards from `SubscriptionPlanModel.defaults` (Monthly PHP 99, Annual PHP 999)
    - "Subscribe Now" button: shows plan selection modal (reuses `handleGoPremium` pattern) then navigates to `CheckoutScreen`
    - "Skip for Now" button: calls `OnboardingStepNotifier.nextStep()`
    - Uses `ScreenUtil` for responsive sizing consistent with the app
    - Progress indicator at top reads from `OnboardingStepProvider`

- [x] 9. Create Wallet Setup Screen
  - Requirements: Requirement 4 (AC 1, 2, 3, 4, 5, 6, 7)
  - Description: Build the onboarding screen for selecting wallet templates and entering starting balances.
  - Files to create: `lib/views/onboarding/wallet_setup_screen.dart`
  - Acceptance Criteria:
    - Displays grid/list of wallet templates: Cash, GCash, Maya, BPI, UnionBank, Security Bank
    - Each template shows wallet icon (from `WalletType.iconAsset` or material icon) and label
    - Tapping a template toggles selection (highlighted state)
    - When selected, an inline balance input field appears for that wallet
    - Balance field shows error text from `WalletSetupProvider` state
    - "Continue" button always visible; disabled only if a displayed balance field has an active validation error
    - On Continue: calls `OnboardingStepNotifier.completeOnboarding()` with selected wallets and balances
    - Progress indicator at top reads from `OnboardingStepProvider`
    - If no wallets selected, Continue proceeds directly to completion

- [x] 10. Integrate Onboarding Flow into Auth Flow
  - Requirements: Requirement 5 (AC 1, 2, 3), Requirement 7 (AC 1, 2)
  - Description: Wire the new onboarding screens into the existing auth/sign-up flow so new users see Subscription Info → Wallet Setup → Dashboard.
  - Files to modify: `lib/views/auth/sign_up/presentation/envelope_template_screen.dart`, `lib/main.dart` or auth flow navigation logic
  - Acceptance Criteria:
    - After successful sign-up (email or Google), new users are routed to `SubscriptionInfoScreen`
    - Returning users (already completed onboarding) go directly to `NavigationScreen`
    - The old envelope template screen is no longer shown to new users
    - `onboardingCompleted` flag on user document determines routing
    - Completion of wallet setup navigates to `NavigationScreen` and clears navigation stack

- [x] 11. Add Onboarding Completed Flag to User Model
  - Requirements: Requirement 5 (AC 1, 2)
  - Description: Add an `onboardingCompleted` field to `UserModel` to track whether a user has finished the onboarding flow.
  - Files to modify: `lib/models/user_model.dart`
  - Acceptance Criteria:
    - Add `final bool onboardingCompleted` field (defaults to `false`)
    - Include in `toMap()`, `fromMap()`, and `copyWith()`
    - Existing users without the field in Firestore default to `true` (they already completed old onboarding)

## Task Dependency Graph

```
1 (Subscription Plan Model)
2 (Profile Service Update)
3 (Profile Edit Provider) -> 2
4 (Edit Profile Screen) -> 3
5 (Edit Navigation to Profile Screen) -> 4
6 (Onboarding Step Provider)
7 (Wallet Setup Provider)
8 (Subscription Info Screen) -> 1, 6
9 (Wallet Setup Screen) -> 6, 7
10 (Integrate Onboarding Flow) -> 8, 9, 11
11 (Onboarding Completed Flag to User Model)
```

## Notes

- Tasks 1, 2, 6, 7, and 11 have no dependencies and can be executed in parallel.
- Task 10 is the final integration task and depends on the completion of screens and the user model update.
- The profile editing flow (Tasks 2-5) is independent from the onboarding flow (Tasks 6-10).
