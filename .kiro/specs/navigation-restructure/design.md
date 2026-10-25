# Design Document

## Overview

This document describes the architecture and implementation design for restructuring the SpendSmart app's bottom navigation. The existing custom `BottomAppBar` with `Row`-based tabs and center-docked FAB is replaced with a custom bottom bar containing a `Row` with 4 navigation items and a circular "+" button embedded at the end of the same row. The "+" button is NOT a floating action button — it sits inline in the nav bar as a 5th element. Additionally, a profile icon is added to the Home screen header, the standalone chat FAB is removed, and the balance card is removed from the envelope screen.

## Architecture

The restructuring is contained within the navigation layer of the app. The core change replaces the current center-docked FAB approach with an inline circular "+" button at the end of the bottom navigation row. The nav bar layout becomes: [Home] [Wallet] [Plan] [History] [+], all in a single row within a `BottomAppBar` or `Container`.

### Component Diagram

```
┌─────────────────────────────────────────────────────────┐
│                    NavigationScreen                       │
│  ┌───────────────────────────────────────────────────┐  │
│  │  Scaffold                                          │  │
│  │  ├── body: Stack                                   │  │
│  │  │   ├── Column (trial banner + IndexedStack)      │  │
│  │  │   │   ├── [0] EnvelopeScreen (Home)             │  │
│  │  │   │   ├── [1] WalletScreen (Wallet)             │  │
│  │  │   │   ├── [2] GoalsScreen (Plan)                │  │
│  │  │   │   └── [3] InsightsScreen (History)          │  │
│  │  ├── floatingActionButton: NONE                    │  │
│  │  └── bottomNavigationBar: BottomAppBar/Container   │  │
│  │       └── Row                                      │  │
│  │            ├── NavItem("Home", home icon)           │  │
│  │            ├── NavItem("Wallet", wallet icon)       │  │
│  │            ├── NavItem("Plan", calendar icon)       │  │
│  │            ├── NavItem("History", time icon)        │  │
│  │            └── CircularAddButton("+")               │  │
│  └───────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────┘
```

## Components and Interfaces

### 1. NavigationScreen (Modified)

**File:** `lib/views/home/navigation_screen.dart`

The main shell widget that hosts the bottom navigation and page content.

**Changes:**
- Remove `floatingActionButton` and `floatingActionButtonLocation` entirely (no FAB)
- Replace the existing `BottomAppBar` content with a `Row` containing 4 nav items + a circular "+" button
- Update `_pages` list to: `[EnvelopeScreen, WalletScreen, GoalsScreen, InsightsScreen]`
- Refactor the `_navItem` helper to use new tab labels/icons (Home, Wallet, Plan, History)
- Remove the `Positioned` chat FAB from the `Stack`
- Remove `CircularNotchedRectangle` shape (no notch needed)
- Add a circular "+" button as the last item in the nav bar row

### 2. Custom Bottom Bar with Inline "+" Button

The bottom bar uses a `BottomAppBar` (without notch) containing a `Row` with 4 navigation items evenly spaced, plus a circular "+" button at the far right end.

```dart
bottomNavigationBar: BottomAppBar(
  color: Theme.of(context).bottomAppBarTheme.color ??
      Theme.of(context).colorScheme.surface,
  child: SizedBox(
    height: 60,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _navItem(Ionicons.home_outline, Ionicons.home, "Home", 0),
        _navItem(Ionicons.wallet_outline, Ionicons.wallet, "Wallet", 1),
        _navItem(Ionicons.calendar_outline, Ionicons.calendar, "Plan", 2),
        _navItem(Ionicons.time_outline, Ionicons.time, "History", 3),
        _buildAddButton(),
      ],
    ),
  ),
),
```

### 3. Inline Circular "+" Button

The "+" button is embedded in the nav bar row as the 5th element. It is styled as a small circular button (not a FloatingActionButton) that opens the TransactionSelectorSheet.

```dart
Widget _buildAddButton() {
  return GestureDetector(
    onTap: () => showTransactionSelectorSheet(context),
    child: Container(
      width: 42,
      height: 42,
      decoration: const BoxDecoration(
        color: AppColors.primary,
        shape: BoxShape.circle,
      ),
      child: const Icon(Ionicons.add, size: 24, color: Colors.white),
    ),
  );
}
```

**Key design decisions:**
- Do NOT use `FloatingActionButton` or `floatingActionButtonLocation`
- The button is a `Container` with `BoxShape.circle` inside the `Row`
- It uses `GestureDetector` for tap handling
- It opens the same `TransactionSelectorSheet` (which now includes Chat)

### 4. TransactionSelectorSheet (Modified)

**File:** `lib/views/home/widgets/transaction_selector_sheet.dart`

**Changes:**
- Add a "Chat" option as the first item in the list
- Chat option navigates to `ChatbotScreen`
- Order becomes: Chat, Transfer, Income, Expense

```dart
_TransactionOption(
  icon: Ionicons.chatbubble_ellipses_outline,
  title: 'Chat',
  subtitle: 'Ask the AI chatbot for help',
  onTap: () {
    Navigator.pop(context);
    context.navigateTo(const ChatbotScreen());
  },
),
```

### 5. EnvelopeScreen (Modified)

**File:** `lib/views/envelope/presentation/envelope_screen.dart`

**Changes:**
- Remove the `_buildTotalBalanceCard` method call from the `build` method's column
- Remove the `_buildTotalBalanceCard` method itself
- Remove the `_showDepositModal` method (no longer needed on this screen)
- Add a profile icon button to the AppBar `actions`

```dart
appBar: AppBar(
  forceMaterialTransparency: true,
  title: const WidgetText(
    text: "My Envelopes",
    fontWeight: FontWeight.bold,
  ),
  actions: [
    IconButton(
      onPressed: () => context.navigateTo(const ProfileScreen()),
      icon: const Icon(Ionicons.person_circle_outline),
    ),
    IconButton(
      onPressed: () => context.navigateTo(const NotificationsScreen()),
      icon: const Icon(Ionicons.notifications_outline),
    ),
  ],
),
```

### 6. Chat FAB Removal

The `Positioned` widget containing `FloatingActionButton.small` with `heroTag: 'ai_chat'` is removed from the `Stack` in `NavigationScreen`. Chat access is now exclusively through the "+" button's menu.

### State Interface

```dart
class _NavigationScreenState extends ConsumerState<NavigationScreen> {
  int _selectedIndex = 0;

  // Updated page list with new tab mapping
  final List<Widget> _pages = [
    const EnvelopeScreen(),   // Home tab
    const WalletScreen(),     // Wallet tab
    const GoalsScreen(),      // Plan tab
    const InsightsScreen(),   // History tab
  ];

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
  }
}
```

### Tab-to-Screen Mapping

| Tab Index | Label    | Screen          |
|-----------|----------|-----------------|
| 0         | Home     | EnvelopeScreen  |
| 1         | Wallet   | WalletScreen    |
| 2         | Plan     | GoalsScreen     |
| 3         | History  | InsightsScreen  |

### FAB Menu Options

| Order | Label    | Action                          |
|-------|----------|---------------------------------|
| 1     | Chat     | Navigate to ChatbotScreen       |
| 2     | Transfer | Show Transfer modal             |
| 3     | Income   | Show Income modal               |
| 4     | Expense  | Show Expense modal              |

## Data Models

No new data models are introduced. This feature only restructures the UI navigation layer. Existing models (`EnvelopeModel`, `WalletModel`, `GoalModel`, etc.) remain unchanged.

## Testing Strategy

This feature consists of deterministic UI restructuring with fixed mappings. The appropriate testing approach is:

- **Widget tests (example-based):** Verify the NavigationBar contains 4 tabs with correct labels, that tapping each tab displays the correct screen, that the FAB menu shows 4 options in order, and that selecting each option triggers the correct navigation/modal.
- **Smoke tests:** Verify absence of removed elements (BottomAppBar, CircularNotchedRectangle, balance card, chat FAB, Profile tab).
- **Integration tests:** Verify end-to-end navigation flows work correctly on device.

Property-based testing is not appropriate for this feature because all behaviors are input-independent (fixed tab labels, fixed screen mappings, fixed menu options). There is no input space to generate over.

## Error Handling

- **Tab index out of bounds:** The `IndexedStack` is bounded by the `_pages` list length (4). The `NavigationBar` widget constrains `selectedIndex` to valid destination indices.
- **Navigation failures:** Screen navigation uses the existing `context.navigateTo` extension which handles standard Flutter navigation. No new error paths are introduced.
- **Trial expired gate:** The existing `TrialExpiredGate` check remains in place before rendering the navigation shell.

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system — essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

Based on the prework analysis, this feature consists primarily of fixed structural UI changes (tab labels, screen mappings, widget presence/absence) that are best validated through example-based widget tests rather than property-based tests. The acceptance criteria involve:
- Fixed 4-tab structure with predetermined labels and screen mappings
- Presence/absence of specific widgets (balance card, chat FAB, notch)
- Fixed FAB menu with 4 predetermined options
- Specific navigation actions from fixed UI elements

These are deterministic, input-independent behaviors with no meaningful variation across inputs. Property-based testing (which excels at testing behavior across many generated inputs) is not appropriate here. The correct testing strategy is example-based widget tests that verify the widget tree structure and navigation behavior.

### Property 1: Tab selection displays the correct screen

*For any* valid tab index (0–3), tapping that tab in the NavigationBar SHALL cause the IndexedStack to display the screen at the corresponding index in the pages list, maintaining the invariant that exactly one screen is visible at any time.

**Validates: Requirements 1.2, 1.3, 1.4, 1.5**

### Property 2: FAB menu action routing consistency

*For any* option in the FAB menu, selecting that option SHALL trigger the navigation or modal presentation defined in the option's action mapping, and the menu SHALL dismiss before the action executes.

**Validates: Requirements 6.2, 6.3, 6.4, 6.5**
