# Requirements Document

## Introduction

This document defines the requirements for Module 01 — User & Account Management in the SpendSmart Flutter application. The module covers profile management for registered users, a wallet-based onboarding flow for new users, and the display of trial/subscription information during onboarding. This spec is structured to accommodate future PBIs within this module.

## Glossary

- **Profile_Screen**: The screen where a registered user views and edits personal profile information (username, phone number, profile picture).
- **Profile_Service**: The backend service responsible for validating and persisting profile field updates to Firestore.
- **Onboarding_Flow**: The sequential set of screens presented to a new user after registration and email verification, guiding initial app setup.
- **Wallet_Setup_Screen**: The onboarding screen where a new user selects wallet templates and enters starting balances to initialize their financial accounts.
- **Wallet_Template**: A predefined wallet type option (Cash, GCash, Maya, BPI, UnionBank, Security Bank) presented during onboarding for quick wallet creation.
- **Subscription_Info_Screen**: The onboarding screen that displays trial duration, trial start conditions, premium benefits, and available subscription plan details.
- **Trial_Period**: The time-limited free access window (30 days) that begins after a user verifies their email address.
- **Dashboard**: The main navigation screen shown after the onboarding flow completes.
- **Editable_Profile_Fields**: The subset of user profile fields that a registered user is allowed to modify: username, phone number, and profile picture.

## Requirements

### Requirement 1: View Profile Information

**User Story:** As a registered user, I want to view my profile information so that I can review my current account details.

#### Acceptance Criteria

1. WHEN the user navigates to the Profile_Screen, THE Profile_Screen SHALL display the username, email address, phone number, profile picture, and account type of the authenticated user.
2. WHILE profile data is loading from Firestore, THE Profile_Screen SHALL display a loading indicator.
3. IF the profile data fails to load, THEN THE Profile_Screen SHALL display an error message with a retry option.

---

### Requirement 2: Update Profile Fields

**User Story:** As a registered user, I want to update my profile information so that my account details stay accurate.

#### Acceptance Criteria

1. WHEN the user submits changes to Editable_Profile_Fields, THE Profile_Service SHALL validate that the username is between 2 and 30 characters and the phone number matches a valid format.
2. IF validation fails for any submitted field, THEN THE Profile_Service SHALL reject the update and THE Profile_Screen SHALL display field-specific error messages identifying each invalid field.
3. WHEN the Profile_Service successfully saves validated changes, THE Profile_Screen SHALL display a success confirmation message.
4. IF the Profile_Service fails to persist changes due to a network or server error, THEN THE Profile_Screen SHALL display an error message indicating the update failed.
5. WHEN profile changes are saved successfully, THE Profile_Screen SHALL reflect the updated values without requiring a manual refresh.

---

### Requirement 3: Update Profile Picture

**User Story:** As a registered user, I want to change my profile picture so that my account has a personalized avatar.

#### Acceptance Criteria

1. WHEN the user initiates a profile picture change, THE Profile_Screen SHALL present options to take a photo with the camera or select an image from the device gallery.
2. WHILE the selected image is uploading, THE Profile_Screen SHALL display an upload progress indicator on the avatar area.
3. WHEN the image upload completes successfully, THE Profile_Screen SHALL display the new profile picture and show a success message.
4. IF the image upload fails, THEN THE Profile_Screen SHALL display an error message and retain the previous profile picture.

---

### Requirement 4: Wallet Setup During Onboarding

**User Story:** As a new user, I want to set up my wallets during onboarding so that I can begin tracking my finances across different accounts immediately.

#### Acceptance Criteria

1. WHEN a new user reaches the Wallet_Setup_Screen, THE Onboarding_Flow SHALL display Wallet_Template options including Cash, GCash, Maya, BPI, UnionBank, and Security Bank.
2. WHEN the user selects a Wallet_Template, THE Wallet_Setup_Screen SHALL prompt the user to enter a starting balance for that wallet.
3. WHEN the user deselects a previously selected Wallet_Template, THE Wallet_Setup_Screen SHALL remove that wallet and its entered balance from the onboarding configuration.
4. THE Wallet_Setup_Screen SHALL allow the user to select multiple Wallet_Template options simultaneously.
5. THE Wallet_Setup_Screen SHALL allow the user to proceed to the next onboarding step even if no wallets are selected.
6. WHEN the user enters a starting balance, THE Wallet_Setup_Screen SHALL validate that the balance is a non-negative number not exceeding 9,999,999.99.
7. IF the user enters an invalid balance value, THEN THE Wallet_Setup_Screen SHALL display a field-level error and prevent proceeding until corrected.

---

### Requirement 5: Onboarding Completion and Navigation

**User Story:** As a new user, I want to reach the main dashboard after completing onboarding so that I can start using the app.

#### Acceptance Criteria

1. WHEN the user completes the final onboarding step, THE Onboarding_Flow SHALL navigate the user to the Dashboard.
2. WHEN navigating to the Dashboard, THE Onboarding_Flow SHALL persist all onboarding data (selected wallets with balances, user preferences) to Firestore before completing navigation.
3. IF persisting onboarding data fails, THEN THE Onboarding_Flow SHALL display an error message and allow the user to retry saving.

---

### Requirement 6: Display Trial and Subscription Information During Onboarding

**User Story:** As a new user, I want to see trial and subscription information during onboarding so that I understand my access period, available plan options, and the benefits of upgrading.

#### Acceptance Criteria

1. WHEN a new user reaches the Subscription_Info_Screen, THE Onboarding_Flow SHALL display the duration of the Trial_Period in days.
2. THE Subscription_Info_Screen SHALL explain that the Trial_Period begins after the user completes email verification.
3. THE Subscription_Info_Screen SHALL display a list of premium features and benefits available with a subscription including AI budgeting assistant, bank linking, and unlimited envelopes.
4. THE Subscription_Info_Screen SHALL display available subscription plan names and pricing using plain, non-technical language.
5. THE Subscription_Info_Screen SHALL present information in short sentences with a maximum reading level appropriate for general audiences.
6. THE Subscription_Info_Screen SHALL display two action options: a "Subscribe Now" button that initiates the subscription checkout flow and a "Skip for Now" button that allows the user to proceed without subscribing.
7. WHEN the user taps "Subscribe Now", THE Onboarding_Flow SHALL navigate the user to the checkout flow for the selected plan.
8. WHEN the user taps "Skip for Now", THE Onboarding_Flow SHALL allow the user to proceed to the next onboarding step without subscribing.

---

### Requirement 7: Onboarding Step Sequencing

**User Story:** As a new user, I want onboarding steps presented in a logical order so that I understand the setup flow without confusion.

#### Acceptance Criteria

1. THE Onboarding_Flow SHALL present the Subscription_Info_Screen before the Wallet_Setup_Screen.
2. THE Onboarding_Flow SHALL present the Wallet_Setup_Screen as the final step before navigating to the Dashboard.
3. WHILE the user is on any onboarding step, THE Onboarding_Flow SHALL display a progress indicator showing the current step relative to the total number of steps.
