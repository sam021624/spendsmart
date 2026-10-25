# Requirements Document

## Introduction

This feature restructures the main bottom navigation of the SpendSmart app. The current 4-tab layout (Envelopes, Goals, Insights, Profile) is replaced with a new 4-tab layout (Home, Wallet, Plan, History). Profile access moves to a header icon on the Home screen. The center-docked FAB is removed and replaced with a circular "+" button embedded directly in the bottom navigation row as the 5th item. This "+" button opens a transaction/action menu that includes a "Chat" option. The separate small purple chat FAB is removed. The balance summary card is removed from the Home/Envelope screen.

## Glossary

- **Bottom_Bar**: A custom `BottomAppBar` containing a `Row` with 4 navigation items and a circular "+" button as the primary bottom navigation component
- **Home_Tab**: The first tab in the bottom bar, displaying the EnvelopeScreen
- **Wallet_Tab**: The second tab in the bottom bar, displaying the WalletScreen
- **Plan_Tab**: The third tab in the bottom bar, displaying the GoalsScreen
- **History_Tab**: The fourth tab in the bottom bar, displaying the InsightsScreen
- **Add_Button**: A circular "+" button embedded as the last item in the bottom bar row that opens the transaction/action menu
- **Action_Menu**: The bottom sheet presented when the Add_Button is tapped, containing action options (Chat, Transfer, Income, Expense)
- **Profile_Icon**: An icon button in the upper-right area of the Home screen header that navigates to the ProfileScreen
- **Balance_Card**: The existing dark card on the Envelope screen showing "Total Available" and "Unallocated Balance" values
- **Chat_FAB**: The existing small purple FloatingActionButton that navigates to the ChatbotScreen

## Requirements

### Requirement 1: Tab Structure Replacement

**User Story:** As a user, I want a reorganized navigation bar so that I can access Home, Wallet, Plan, and History screens directly from the bottom tabs.

#### Acceptance Criteria

1. THE Bottom_Bar SHALL display exactly four navigation tabs labeled "Home", "Wallet", "Plan", and "History" in that order from left to right, followed by the Add_Button.
2. WHEN the user taps the Home_Tab, THE Bottom_Bar SHALL display the EnvelopeScreen as the active content.
3. WHEN the user taps the Wallet_Tab, THE Bottom_Bar SHALL display the WalletScreen as the active content.
4. WHEN the user taps the Plan_Tab, THE Bottom_Bar SHALL display the GoalsScreen as the active content.
5. WHEN the user taps the History_Tab, THE Bottom_Bar SHALL display the InsightsScreen as the active content.
6. THE Bottom_Bar SHALL highlight the currently selected tab with the app's primary color.

### Requirement 2: Custom Bottom Bar with Inline Add Button

**User Story:** As a developer, I want the navigation to use a custom `BottomAppBar` with a `Row` containing 4 nav items and a circular "+" button at the end, so that the add-transaction button is embedded in the nav bar row rather than floating above it.

#### Acceptance Criteria

1. THE Bottom_Bar SHALL be implemented using a `BottomAppBar` or `Container` with a `Row` layout containing 4 navigation items and a circular "+" button.
2. THE Bottom_Bar SHALL replace the existing `BottomAppBar` with center-docked FAB and `CircularNotchedRectangle` implementation.
3. THE Bottom_Bar SHALL not include a center notch or docked FAB cutout.
4. THE Add_Button SHALL be the last item in the row, appearing after the History tab.
5. THE implementation SHALL NOT use `FloatingActionButton` or `floatingActionButtonLocation` — the button is embedded in the nav bar row.

### Requirement 3: Profile Access via Header Icon

**User Story:** As a user, I want to access my profile from a header icon on the Home screen so that profile is still reachable without occupying a navigation tab.

#### Acceptance Criteria

1. THE Home_Tab SHALL display a Profile_Icon in the upper-right area of the app bar.
2. WHEN the user taps the Profile_Icon, THE Home_Tab SHALL navigate to the ProfileScreen.
3. THE Bottom_Bar SHALL not include a Profile tab.

### Requirement 4: Balance Card Removal

**User Story:** As a user, I want the balance summary removed from the Home screen so that balance information is consolidated in the Wallet feature.

#### Acceptance Criteria

1. THE Home_Tab SHALL not display the Balance_Card containing "Total Available" and "Unallocated Balance" values.
2. THE Home_Tab SHALL retain all other envelope list content, AI tip, and add-envelope CTA below the app bar.

### Requirement 5: Inline Add Button Behavior

**User Story:** As a user, I want the "+" button in the nav bar to open the transaction/action menu so that I can quickly add transactions without a floating button obscuring content.

#### Acceptance Criteria

1. THE Add_Button SHALL be positioned as the last (rightmost) item in the bottom navigation row.
2. THE Add_Button SHALL NOT float above the navigation bar.
3. WHEN the user taps the Add_Button, THE Action_Menu SHALL be displayed.

### Requirement 6: Action Menu with Chat Option

**User Story:** As a user, I want a "Chat" option in the action menu so that I can quickly access the AI chatbot from the "+" button menu.

#### Acceptance Criteria

1. WHEN the user taps the Add_Button, THE Action_Menu SHALL display four options: "Chat", "Transfer", "Income", and "Expense" in that order.
2. WHEN the user selects "Chat" from the Action_Menu, THE Action_Menu SHALL navigate to the existing ChatbotScreen.
3. WHEN the user selects "Transfer" from the Action_Menu, THE Action_Menu SHALL present the Transfer modal.
4. WHEN the user selects "Income" from the Action_Menu, THE Action_Menu SHALL present the Income modal.
5. WHEN the user selects "Expense" from the Action_Menu, THE Action_Menu SHALL present the Expense modal.

### Requirement 7: Chat FAB Removal

**User Story:** As a user, I want the separate small purple chat button removed so that chat access is consolidated into the action menu.

#### Acceptance Criteria

1. THE NavigationScreen SHALL not display the Chat_FAB (small purple FloatingActionButton).
2. THE NavigationScreen SHALL provide chat access exclusively through the "Chat" option in the Action_Menu.
