# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

SpendWise (package `com.bytesforges.spendwise`, Dart package `expense_tracker`) is a Flutter expense tracker on Firebase Auth + Cloud Firestore, with a Node.js 22 Firebase Functions backend (`functions/`). `AGENTS.md` holds the repository guidelines (style, commit, security); `PLAY_STORE_RELEASE.md` is the authoritative release/deploy guide; `FINANCIAL_DATA_MIGRATION.md` documents money/income schema semantics.

## Commands

Flutter (repo root, Dart `^3.10.0`):
- `flutter pub get` / `flutter run`
- `flutter analyze --no-fatal-infos` (many pre-existing info-level lints; errors/warnings should stay at zero)
- `dart format lib test`
- `flutter test` — all tests; single file: `flutter test test/financial_regression_test.dart`; single test: `flutter test test/financial_regression_test.dart --plain-name "<test name>"`
- Release bundle: `tools/build-play-release.ps1 -ApiUrl <https url> -PrivacyPolicyUrl <https url>` (requires ignored `android/key.properties` + upload keystore); verify with `tools/verify-play-bundle.ps1`.

Backend (`functions/`, CommonJS):
- `npm ci --prefix functions`
- `npm test --prefix functions` — pure validation tests (`node --test`, no emulator)
- Rules tests: `firebase emulators:exec --only firestore --project demo-spendwise "npm.cmd --prefix functions run test:rules"`
- API integration: `firebase emulators:exec --only auth,firestore,functions --project demo-spendwise "npm.cmd --prefix functions run test:integration"` (needs ignored `functions/.secret.local` with a placeholder `DEEPSEEK_API_KEY`)
- Emulator ports are set in `firebase.json` (functions 5101, firestore 8180, auth 9199). Always use the `demo-spendwise` project for tests; never production (`emergio-f2ef7`). Do not deploy rules/functions/hosting without explicit user approval — the Firebase project is shared with other apps.

## Architecture

Layering: screens (`lib/presentation/`) → `ChangeNotifier` providers (`lib/providers/`) → repositories (`lib/data/repositories/`) → Firestore. Core services (`lib/core/services/`) handle notifications, privacy prefs, and backend calls.

**Session scoping (important).** In `lib/main.dart`, `AuthProvider` and `ThemeProvider` are app-wide; all data providers live in a nested `MultiProvider` keyed by the signed-in user id, so they are destroyed and recreated on account switch. Data providers extend `SessionNotifier` (`lib/providers/session_notifier.dart`), which owns Firestore stream subscriptions via `watch(key, sub)`, cancels them on dispose, and suppresses `notifyListeners` after disposal. New providers/streams must follow this pattern to avoid leaking one account's data into another. `AuthWrapper` routes to login, income onboarding, spending-limit confirmation, or `MainNavigationScreen` based on the user profile.

**Firestore layout.** All user data is under `expense_tracker/users/users/{uid}/<subcollection>` (expenses, budgets, bill_reminders, borrowed_money, savings_goals, savings_transfers, friends, groups, split_expenses, …). The profile doc is `{uid}` itself. Repositories build these paths themselves and accept an optional `FirebaseFirestore` in the constructor so tests can inject `FakeFirebaseFirestore`. `firestore.rules` restricts that tree to `request.auth.uid == uid`, blocks profile enumeration and backend-owned paths, and deliberately preserves the legacy permissive policy for unrelated top-level collections belonging to other apps — keep that when editing rules, and extend `functions/test/firestore.test.js`.

**Money and income ledger.** Use `lib/core/utils/money.dart` (`Money.parseMinor`, `Money.minor`, `Money.split`) — arithmetic is in integer paise; splits distribute leftover paise to earlier participants. Income entries are maintained transactionally with a per-month ledger on the profile (`incomeMonths` with `openingMinor`/`recordedMinor`, via `lib/data/repositories/income_ledger.dart`); any add/update/delete of an income expense must update the ledger in the same Firestore transaction (see `ExpenseRepository`). Savings deposits/withdrawals likewise write a `savings_transfers` record with the goal balance in one transaction. Profiles carry `financialSchemaVersion` / `incomeLedgerVersion`; `savingsGoal` and `spendingLimit` have distinct meanings — read `FINANCIAL_DATA_MIGRATION.md` before changing these fields.

**Backend.** The app never holds AI keys. `BackendService` POSTs `{action, ...}` with a Firebase ID token to `SPENDWISE_API_URL` (a `--dart-define`; unset ⇒ features show "not configured"). `functions/index.js` exports `spendwiseApi` (actions: `ai`, `findFriend`, `reportAi`, `deleteAccount`, with per-account daily limits) and the scheduled `retryAccountDeletions`; input validation lives in `functions/validation.js`, recursive deletion in `functions/deletion.js`. AI features (`deepseek_service.dart`) are opt-in via privacy consent and fall back to deterministic logic (`core/utils/fallback_budget.dart`, 50/30/20) when unavailable.

**Device features.** Receipt OCR is on-device ML Kit (`data/services/ocr_service.dart` + pure `receipt_parser.dart`); images are never uploaded. UPI QR parsing in `qr_processor_service.dart`. Local notifications (daily reminder, bill reminders, savings reminders with a capped schedule budget) in `core/services/notification_service.dart`; timezone is initialized in `main.dart`.

## Testing notes

Tests use `fake_cloud_firestore` and inject it into repositories/providers; widget tests set `GoogleFonts.config.allowRuntimeFetching = false` (as `main.dart` does) since fonts are bundled in `assets/fonts/`. Pure logic (receipt parsing, split preview, savings reminder planning, money) lives in `lib/core/utils/` and `lib/data/services/` so it can be unit tested without Firebase. Cover financial logic and account isolation when changing them.
