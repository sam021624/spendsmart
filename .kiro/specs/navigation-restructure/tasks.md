# Implementation Plan: Navigation Restructure

## Overview

Restructure the SpendSmart bottom navigation from a custom `BottomAppBar` with center-docked FAB to a custom bottom bar with a `Row` containing 4 navigation items (Home, Wallet, Plan, History) and a circular "+" button embedded as the last item in the same row. The "+" button opens the TransactionSelectorSheet (with Chat, Transfer, Income, Expense). No `FloatingActionButton` or `floatingActionButtonLocation` is used — the button lives inline in the nav bar.

## Tasks

- [x] 1. Rebuild bottom navigation bar with inline "+" button
  - [x] 1.1 Replace the existing `BottomAppBar` content and remove FAB in `lib/views/home/navigation_screen.dart`
    - Remove `floatingActionButton` property entirely from the Scaffold
    - Remove `floatingActionButtonLocation` property entirely from the Scaffold
    - Remove `CircularNotchedRectangle` shape from the BottomAppBar
    - Replace the existing `Row` content (two `Row` children with `_navItem` calls split around the center notch) with a single `Row` using `mainAxisAlignment: MainAxisAlignment.spaceAround`
    - The new Row contains 5 children: 4 nav items + 1 circular "+" button at the end
    - Update `_navItem` calls to: Home (home_outline/home, index 0), Wallet (wallet_outline/wallet, index 1), Goals (flag_outline/flag, index 2), History (time_outline/time, index 3)
    - Add a `_buildAddButton()` method that returns a `GestureDetector` wrapping a circular `Container` (42x42, `BoxShape.circle`, `AppColors.primary` background) with an `Icon(Ionicons.add)` that calls `showTransactionSelectorSheet(context)` on tap
    - _Requirements: 1.1, 1.6, 2.1, 2.2, 2.3, 2.4, 2.5, 5.1, 5.2, 5.3_

  - [x] 1.2 Update the pages list and imports in `lib/views/home/navigation_screen.dart`
    - Change `_pages` list from `[EnvelopeScreen, GoalsScreen, InsightsScreen, ProfileScreen]` to `[EnvelopeScreen, WalletScreen, GoalsScreen, InsightsScreen]`
    - Add import for `WalletScreen` from `package:spendsmart/views/profile/presentation/wallet_screen.dart`
    - Remove `ProfileScreen` from the pages list (it will be accessed via header icon)
    - Tab mapping: Home=EnvelopeScreen, Wallet=WalletScreen, Goals=GoalsScreen, History=InsightsScreen
    - _Requirements: 1.2, 1.3, 1.4, 1.5, 3.3_

  - [x] 1.3 Remove the standalone chat FAB from `lib/views/home/navigation_screen.dart`
    - Remove the `Positioned` widget containing `FloatingActionButton.small` with `heroTag: 'ai_chat'` from the `Stack`
    - Simplify the `Stack` to just the `Column` (trial banner + IndexedStack) since the positioned chat FAB is gone
    - Remove the `ChatbotScreen` import if no longer used directly in this file (it's used via TransactionSelectorSheet)
    - _Requirements: 7.1, 7.2_

- [x] 2. Add Chat option to the action menu
  - [x] 2.1 Add Chat option to `lib/views/home/widgets/transaction_selector_sheet.dart`
    - Add import for `ChatbotScreen` and `navigation_extension`
    - Insert a new `_TransactionOption` as the first item with icon `Ionicons.chatbubble_ellipses_outline`, title "Chat", subtitle "Ask the AI chatbot for help"
    - On tap: pop the sheet then navigate to `ChatbotScreen`
    - Final order: Chat, Transfer, Income, Expense
    - _Requirements: 6.1, 6.2, 6.3, 6.4, 6.5_

- [x] 3. Checkpoint - Verify navigation and add button changes
  - Ensure all tests pass, ask the user if questions arise.

- [x] 4. Modify Home screen header and remove balance card
  - [x] 4.1 Add profile icon to EnvelopeScreen app bar in `lib/views/envelope/presentation/envelope_screen.dart`
    - Add import for `ProfileScreen`
    - Add an `IconButton` with `Ionicons.person_circle_outline` to the AppBar `actions` list, before the notifications icon
    - On tap: navigate to `ProfileScreen`
    - _Requirements: 3.1, 3.2_

  - [x] 4.2 Remove balance card from EnvelopeScreen in `lib/views/envelope/presentation/envelope_screen.dart`
    - Remove the `_buildTotalBalanceCard(totalBalance, unallocated)` call from the `Column` children in the `build` method
    - Remove the `_buildTotalBalanceCard` method entirely
    - Remove the `_showDepositModal` method entirely
    - Remove unused imports that were only needed for the balance card/deposit modal (e.g., `balance_provider`, `user_model` if unused elsewhere)
    - Retain the envelope list, AI tip, and add-envelope CTA
    - _Requirements: 4.1, 4.2_

- [x] 5. Final checkpoint - Ensure all tests pass
  - Ensure all tests pass, ask the user if questions arise.

## Notes

- This feature has no property-based tests because all behaviors are deterministic and input-independent (fixed tab labels, fixed screen mappings, fixed menu options)
- The "+" button is NOT a FloatingActionButton — it is a circular Container embedded in the bottom bar Row
- The design uses the existing `context.navigateTo` extension for all navigation
- The `WalletScreen` already exists at `lib/views/profile/presentation/wallet_screen.dart`
- The `GoalsScreen` already exists at `lib/views/goals/presentation/goals_screen.dart`
- The `InsightsScreen` already exists at `lib/views/insights/presentation/insights_screen.dart`
- Checkpoints ensure incremental validation after major structural changes

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1", "2.1"] },
    { "id": 1, "tasks": ["1.2", "1.3"] },
    { "id": 2, "tasks": ["4.1", "4.2"] }
  ]
}
```
