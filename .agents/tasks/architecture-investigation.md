# SpendSmart — System Architecture Investigation

## Summary Answer

SpendSmart is a **3-Tier Architecture** application deployed as a Flutter mobile app backed by Firebase. The three tiers map cleanly to the standard model:

| Tier | Role | Technology |
|---|---|---|
| **Tier 1 — Presentation** | UI, user interaction, navigation | Flutter (Dart), `lib/views/`, `lib/common/widgets/` |
| **Tier 2 — Application Logic** | Business rules, state, orchestration | Riverpod providers (`lib/providers/`), Services (`lib/services/`), Firebase Cloud Functions (`functions/src/`) |
| **Tier 3 — Data** | Persistence, external APIs, auth | Cloud Firestore, Firebase Auth, Firebase Storage, OpenRouter AI, UnionBank API, PayMongo/Brevo/Resend |

The architecture is **not monolithic on the client** — it deliberately separates computation-heavy and security-sensitive logic into server-side Firebase Cloud Functions (Node.js/TypeScript), keeping the client thin for those operations while using Riverpod for all local state management.

---

## Tier 1: Presentation Layer

### Framework
Flutter (Dart, SDK `^3.9.2`). Targets Android and iOS (confirmed by `flutter_native_splash` configuration and the presence of `android/` and `ios/` directories).

### Key Folders
```
lib/views/          — Feature screens organised by domain
  auth/             — Sign-in, sign-up, complete profile
  home/             — Navigation shell
  chatbot/          — AI chatbot screen
  envelope/         — Envelope budgeting screens
  bills/            — Bills management
  profile/          — Wallet, settings, profile edit
  insights/         — Charts and analytics
  goal/             — Savings goals
  plan/             — Subscription / plan screen
  recurring_expenses/
  notifications/
  checkout/
  onboarding/
  bank_linking/

lib/common/widgets/ — Shared design-system components
  widget_button.dart
  widget_text.dart
  widget_text_field.dart
  widget_icon.dart
  widget_snackbar.dart
  idle_timeout_guard.dart
  ...

lib/app/themes/     — AppTheme, AppColors, typography
```

### Navigation
`lib/views/home/navigation_screen.dart` is the root navigation shell. `lib/main.dart` bootstraps the app, initialises Firebase, loads `.env`, and wraps the widget tree in `ProviderScope` (Riverpod) and `IdleTimeoutGuard`.

### Notable UI Packages
- `flutter_screenutil` — responsive sizing (all spacing uses `.w`/`.h` extensions)
- `fl_chart` — charts in the Insights screen
- `carousel_slider` / `smooth_page_indicator` — onboarding carousels
- `shimmer` — skeleton loading states
- `tutorial_coach_mark` — in-app feature tutorials

---

## Tier 2: Application Logic Layer

This tier splits across two sub-layers: **client-side** (Riverpod providers + service classes) and **server-side** (Firebase Cloud Functions).

### 2a. Client-Side Logic — Riverpod Providers + Services

#### Riverpod State Management (`lib/providers/`)
Each feature domain has a corresponding provider file:

| Provider File | Responsibility |
|---|---|
| `auth_provider.dart` | `authStateProvider` (stream), `userDataProvider` (stream) — Firebase Auth state |
| `wallet_provider.dart` | `WalletNotifier` / `WalletState` — CRUD, tab filtering, net worth computation, UnionBank balance refresh |
| `envelop_provider.dart` | Envelope stream, all-transactions stream |
| `bill_provider.dart` | Bill envelope state |
| `balance_provider.dart` | `unallocatedBalanceProvider` — "Ready to Assign" computed balance |
| `recurring_expense_provider.dart` | Recurring expense state |
| `theme_provider.dart` | Dark/light mode preference |
| `notification_provider.dart` | Push notification state |
| `profile_provider.dart` / `profile_edit_provider.dart` | User profile |

Pattern observed: providers are thin orchestrators. They watch stream providers and delegate all Firestore writes to `Service` classes.

#### Service Classes (`lib/services/`)
Service classes own all Firestore read/write logic and input validation. They are instantiated with the current `uid` and injected via provider:

| Service | Responsibility |
|---|---|
| `wallet_service.dart` | Full wallet + wallet-transaction CRUD; Firestore atomic transactions for transfers, balance updates |
| `envelope_service.dart` | Envelope CRUD; atomic multi-document writes (envelope + wallet deduction in one transaction) |
| `bill_service.dart` | Bill payment recording |
| `goal_service.dart` | Savings goals |
| `auth_service.dart` | Sign-in, sign-up, sign-out, Google Sign-In |
| `ai_service.dart` | Calls `getBudgetTip` Cloud Function; `AiTipNotifier` (StateNotifier) triggers fetches every 5 transactions |
| `unionbank_service.dart` | OAuth token exchange and UBP API proxy |
| `activity_log_service.dart` | Writes to `users/{uid}/activityLog` for audit trail |
| `export_service.dart` | Builds CSV from transaction data and shares via `share_plus` |
| `notification_service.dart` | `firebase_messaging` + `flutter_local_notifications` |
| `biometric_service.dart` | Local biometric auth via `local_auth` |
| `image_service.dart` | Profile photo upload via `firebase_storage` |

#### Input Validation Pattern
Validation is embedded in service methods using `ArgumentError` (e.g., `WalletService.validateAddTransaction`, `WalletService.validateTransfer` are static methods, unit-testable without Firestore). Firestore writes use `runTransaction` for atomicity wherever multiple documents must be consistent.

### 2b. Server-Side Logic — Firebase Cloud Functions (`functions/src/`)

All functions are **Firebase Functions v2** written in TypeScript. They are deployed as callable HTTPS functions (invoked by the client via `cloud_functions` SDK) or scheduled functions.

| Function File | Type | Responsibility |
|---|---|---|
| `ai.ts` | `onCall` | `parseExpenseChat` — AI expense logger (reads Firestore context, calls OpenRouter, returns structured JSON); `getSmartSuggestions` — personalised budget suggestions |
| `budget_tip.ts` | `onCall` | `getBudgetTip` — AI-generated budget tip for the home screen |
| `spending_prediction.ts` | `onCall` | Predicts month-end spending based on transaction history |
| `recurring_expenses.ts` | `onSchedule` | Scheduled function: auto-deducts recurring expenses from wallets at the correct interval |
| `recurring_bills.ts` | `onSchedule` | Scheduled function: resets monthly bill envelopes |
| `envelope_reset.ts` | `onCall`/`onSchedule` | Rollover envelope budgets at period end |
| `unionbank.ts` | `onCall` | Proxies UnionBank API (OAuth token fetch, account balance, fund transfer) — keeps secrets server-side |
| `linked_bank_operations.ts` | `onCall` | Syncs linked bank transactions into Firestore |
| `checkout.ts` | `onCall`/`onRequest` | PayMongo subscription checkout, plan pricing update (admin) |
| `otp.ts` | `onCall` | OTP generation and email delivery |
| `notifications.ts` | `onCall`/`onSchedule` | Push notification triggers |
| `account_deletion.ts` | `onCall` | Cascading user data deletion |
| `account_lock.ts` | `onCall` | Locks account after repeated failed attempts |
| `trial_warnings.ts` | `onSchedule` | Sends trial expiry reminders |

**Why Cloud Functions for AI and banking?** Secrets (`OPENROUTER_API_KEY`, `UBP_CLIENT_ID`, `UBP_CLIENT_SECRET`, `PAYMONGO_SK_KEY`) never reach the client — they are Firebase secret manager values resolved at function runtime. This is the correct security boundary for a financial app.

---

## Tier 3: Data Layer

### Primary Database — Cloud Firestore
Document-oriented NoSQL database. Data model (inferred from service code):

```
/users/{uid}
  /wallets/{walletId}
    /transactions/{txId}
  /envelopes/{envelopeId}
  /transactions/{txId}        ← root transaction log
  /goals/{goalId}
  /bills/{billId}
  /linkedBanks/{bankId}
  /chatHistory/{msgId}
  /activityLog/{logId}
  /aiUsage/{logId}
  /walletOperations/{opId}

/config/ai_prompts            ← CMS for chatbot system prompt
/config/plan_pricing          ← Subscription plan config
/cms/main_content             ← Landing page / guide content
```

### Authentication — Firebase Auth
`firebase_auth` package. Supports email/password and Google Sign-In (`google_sign_in`). Auth state is streamed via `authStateProvider` (`StreamProvider<User?>`).

### File Storage — Firebase Storage
`firebase_storage` — used by `image_service.dart` for profile photo uploads.

### Push Notifications — Firebase Messaging (FCM)
`firebase_messaging` + `flutter_local_notifications` — push + local notification delivery.

### AI — OpenRouter (via Cloud Functions)
The chatbot and suggestions features call `https://openrouter.ai/api/v1/chat/completions` from Cloud Functions. Current models:
- Chatbot: `openai/gpt-5-mini`
- Suggestions: `openai/gpt-4o-mini`
Token usage is tracked per user in `users/{uid}/aiUsage`.

### Banking Integration — UnionBank API
`functions/src/unionbank.ts` proxies calls to `https://api-uat.unionbankph.com/partners/sb`. Credentials are server-side secrets. The Flutter client (`unionbank_service.dart`) calls the Firebase Function, never the bank API directly.

### Payments — PayMongo
`functions/src/checkout.ts` handles subscription checkout via PayMongo. The secret key (`PAYMONGO_SK_KEY`) is a Cloud Functions secret.

### Email — Brevo / Resend
`functions/package.json` lists `@getbrevo/brevo` and `resend` as dependencies. Used for OTP delivery and trial warning emails.

### Local Persistence
`shared_preferences` — stores theme preference, onboarding completion state.  
`flutter_secure_storage` — stores sensitive local data (e.g., biometric tokens).

---

## How the Tiers Communicate

```
┌──────────────────────────────────────────────────────────────┐
│  Tier 1: Flutter UI (Views)                                  │
│  ConsumerWidget / ConsumerStatefulWidget                     │
│  Reads state via ref.watch(provider)                         │
│  Triggers actions via ref.read(provider.notifier).method()   │
└────────────────────┬─────────────────────────────────────────┘
                     │ Riverpod dependency injection
┌────────────────────▼─────────────────────────────────────────┐
│  Tier 2a: Providers + Services (Client)                      │
│  Notifiers hold WalletState / EnvelopeState / etc.           │
│  Services call Firestore SDK directly (reads/writes)         │
│  Services call CloudFunctions.httpsCallable() for AI & UBP  │
└────────────┬──────────────────────────┬──────────────────────┘
             │ Firestore SDK             │ Firebase Functions SDK
             │ (real-time streams        │ (HTTPS callable)
             │  + atomic transactions)   │
┌────────────▼──────────┐  ┌────────────▼──────────────────────┐
│  Tier 2b: Cloud       │  │  Tier 3: Data                     │
│  Functions (Server)   │  │                                   │
│  TypeScript / Node 24 │  │  Cloud Firestore                  │
│  AI, scheduling,      │  │  Firebase Auth                    │
│  payments, banking    │  │  Firebase Storage                 │
│  proxy                │  │  FCM                              │
└────────────┬──────────┘  └───────────────────────────────────┘
             │ REST / axios
┌────────────▼────────────────────────────────────────────────┐
│  External APIs                                              │
│  OpenRouter (AI)  UnionBank API  PayMongo  Brevo  Resend    │
└─────────────────────────────────────────────────────────────┘
```

**Key communication rules:**
1. UI → Provider: Riverpod `ref.watch` / `ref.read`.
2. Provider → Service: dependency injection via `ref.read(serviceProvider)`.
3. Service → Firestore: direct Firestore SDK (streams for reads, `runTransaction` for writes).
4. Service → Cloud Function: `FirebaseFunctions.instance.httpsCallable('functionName').call(data)`.
5. Cloud Function → External API: server-side `axios` HTTP calls with secrets.

---

## Architectural Patterns Within the Tiers

### MVVM (Model-View-ViewModel) — adapted for Riverpod
- **Model**: `lib/models/` — pure Dart classes with `fromMap`/`toMap` serialization.
- **View**: `lib/views/**/*_screen.dart` — Flutter widgets that read Riverpod state.
- **ViewModel**: `lib/providers/*_provider.dart` — Notifiers hold screen state and expose actions. This is the standard Riverpod equivalent of a ViewModel.

### Repository Pattern
`lib/services/` classes act as repositories — they abstract Firestore behind typed methods. Providers consume services via `Provider<ServiceClass?>` (null when user is logged out). Example: `walletServiceProvider` returns `WalletService(uid)` or `null`.

### Stream-Based Reactivity
Real-time Firestore `snapshots()` streams are exposed as Riverpod `StreamProvider`. UI automatically rebuilds when data changes in Firestore — no polling. Example: `walletsStreamProvider` in `wallet_provider.dart`.

### Atomic Multi-Document Writes
`FirebaseFirestore.runTransaction` is used wherever consistency across multiple documents is required (wallet balance + envelope budget + transaction record in one commit). This is the Firestore equivalent of a database transaction. See `wallet_service.dart::transferBetweenWallets`, `envelope_service.dart::addEnvelope` with wallet deduction.

### Server-Side Validation + Prompt Injection Protection
`functions/src/ai.ts` sanitizes all user input (`sanitizeUserInput`) before including it in the LLM prompt, strips injection keywords, limits string length to 500 chars, and limits conversation history to the last 10 messages. This is a deliberate security layer in Tier 2b.

### CMS-Driven System Prompt
The chatbot system prompt is stored in Firestore at `config/ai_prompts.chatbotSystemPrompt` and fetched at runtime by the Cloud Function. This allows the prompt to be updated without a code deployment. The hardcoded fallback prompt in `ai.ts` is the version from the original user message.

---

## External Services Summary

| Service | Where Integrated | Purpose |
|---|---|---|
| **Firebase Auth** | `lib/services/auth_service.dart` | User authentication, Google SSO |
| **Cloud Firestore** | All service classes | Primary data store |
| **Firebase Storage** | `lib/services/image_service.dart` | Profile photo uploads |
| **Firebase Cloud Functions** | `lib/services/ai_service.dart`, `unionbank_service.dart` | Serverless logic execution |
| **FCM** | `lib/services/notification_service.dart` | Push notifications |
| **OpenRouter** | `functions/src/ai.ts`, `budget_tip.ts`, `spending_prediction.ts` | LLM inference (GPT-4o-mini / GPT-5-mini) |
| **UnionBank API** | `functions/src/unionbank.ts` | Bank account balance sync, fund transfers |
| **PayMongo** | `functions/src/checkout.ts` | Subscription payment processing |
| **Brevo / Resend** | `functions/src/otp.ts`, `trial_warnings.ts` | Transactional email (OTP, alerts) |

---

## Conclusion: It Is 3-Tier Architecture

For your capstone defense, you can describe SpendSmart as a **3-Tier Architecture**:

- **Presentation Tier** — Flutter mobile app. Responsible only for rendering UI and capturing user input. All state is managed by Riverpod; the UI reads from providers, it does not talk to Firestore directly.
- **Application / Logic Tier** — Split between Riverpod Notifiers + Service classes (on-device) and Firebase Cloud Functions (server-side). This tier enforces business rules (e.g., "transfer amount must not exceed balance"), orchestrates multi-step workflows, and calls external services.
- **Data Tier** — Cloud Firestore (primary database), Firebase Auth, Firebase Storage, and external service APIs. This tier is responsible for persistence and external data integration.

### 3-Tier Architecture Defined
The 3-tier (or N-tier) architecture separates an application into three logical and physical computing tiers:
1. **Presentation tier** — the user interface; responsible for displaying information and collecting input.
2. **Logic/Business tier** — processes commands, makes logical decisions, performs calculations, and moves data between the other two tiers.
3. **Data tier** — stores and retrieves data from databases or external systems.

The key benefit is **separation of concerns**: each tier can be developed, maintained, and scaled independently. In SpendSmart, you can update the Cloud Functions (logic tier) without redeploying the Flutter app, and you can swap Firestore rules (data tier) without touching the UI.

### Relevant Note on the AI Chatbot Loop Bug
The conversation history mechanism is in `functions/src/ai.ts` — the client sends `{ message, history }` to `parseExpenseChat`. The fix for the looping behavior belongs in the system prompt stored at `config/ai_prompts.chatbotSystemPrompt` in Firestore, and in the `_ChatbotScreenState` class in `lib/views/chatbot/chatbot_screen.dart` (specifically the `_PendingExpense` accumulator logic at line ~53–100). The hardcoded fallback prompt already includes `"When you have all the info needed (amount + what was bought), return 'log' or 'no_match' immediately. Do not ask for confirmation"` — if the loop persists, the live CMS prompt in Firestore likely lacks these instructions.
