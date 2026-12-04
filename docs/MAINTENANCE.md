# VELORA maintenance and troubleshooting

This guide helps a developer understand, debug and maintain VELORA
without relying on AI-assisted development.

## 1. Understand the project

- `lib/main.dart`: application startup.
- `lib/core/theme/`: shared theme and design tokens.
- `lib/screens/`: application pages grouped by feature.
- `lib/widgets/`: reusable UI widgets.
- `lib/models/`: data models.
- `lib/logic/`: shared business rules and recipe parsing.
- `lib/repositories/`: data access and inventory transactions.
- `lib/services/`: authentication, integrations, API and recovery services.
- `functions/src/`: backend domain logic.
- `functions/https/`: backend HTTP request handlers.
- `functions/backend/`: shared backend adapters and composition.
- `functions/runtime/`: Worker runtime and deployment configuration.
- `test/`: Flutter tests.
- `functions/test/`: Node tests.
- `docs/`: architecture, status, contracts and runbooks.

The active backend uses Firebase Authentication, Firestore Spark
and Cloudflare Workers REST. Brevo handles transactional email.
Firebase Cloud Functions and emulator launchers are retired.

The backend folder retains its historical `functions/` name.

## 2. Find the source of a problem

| Problem | Start here |
| --- | --- |
| App fails to start | `lib/main.dart`, `lib/services/firebase_startup_config.dart` |
| Login or workspace access | `lib/screens/auth/`, `lib/services/workspace_session.dart` |
| Business Setup | `lib/screens/business_setup/` |
| Dashboard | `lib/screens/dashboard/`, `lib/screens/home/` |
| Add, Edit or Stock adjustment | `lib/screens/inventory/` |
| Incorrect stock data | `lib/repositories/firestore_inventory_mutations.dart` |
| Pending inventory operation | `lib/services/mutation_recovery_service.dart`, `lib/services/platform_journal_store.dart` |
| Offline banner or reconnect | `lib/screens/auth/workspace_session_boundary.dart` |
| Staff invitation and team | `lib/screens/team/`, `lib/services/staff_invitation_service.dart` |
| Dark Mode | `lib/core/theme/`, affected screen |
| Profile editor | `lib/screens/settings/` |
| Recipe parsing | `lib/logic/recipe_parser.dart`, `lib/logic/suggestion_helper.dart` |
| Discover | `lib/screens/suggestions/` |
| Saved Recipes | `lib/repositories/workspace_saved_recipe_repository.dart` |
| Notifications | `lib/screens/notifications/` |
| REST API | `functions/runtime/worker-entry.mjs`, `functions/backend/application.mjs`, `functions/https/` |

The table gives starting points, not an exhaustive call graph.

Discover and Shared Saved Recipes have gated source paths.
Smart Notifications end-to-end behavior remains a planned milestone.

## 3. A simple debugging process

1. Reproduce the problem.
2. Record the screen, account role and action.
3. Read the actual error message.
4. Find the affected file using VS Code global search (Ctrl+Shift+F).
5. Identify the smallest relevant code change.
6. Preserve pending user changes before editing.
7. Run the affected tests.
8. Run strict Flutter analysis.
9. Build and test on Android when runtime behavior changes.
10. Save a verified Git checkpoint manually.

Do not change several unrelated systems just to silence one error.

## 4. Local verification

Open PowerShell in the repository root.

    flutter analyze --no-pub --fatal-infos --fatal-warnings

Run a single test file:

    flutter test --no-pub test/business_setup_test.dart

Run all Flutter tests:

    flutter test --no-pub

Run improved Profile tests:

    flutter test --no-pub --dart-define=VELORA_PROFILE_AVATAR_UPLOAD=true test/profile_avatar_transaction_test.dart test/edit_profile_page_test.dart test/profile_photo_picker_test.dart test/profile_avatar_display_test.dart

Run the default Node regression:

    Push-Location functions
    npm test
    Pop-Location

Use the installed Flutter SDK and existing dependencies.
Do not add packages or activate paid services just to fix an error.

## 5. Common errors

### Unused import

Remove only an import that is confirmed unused by Flutter Analyzer.

### Constant expression error

Runtime values such as Theme.of(context) cannot be used inside const
widget expressions. Remove the incompatible const modifier from the
correct enclosing expression.

### Old Profile editor appears

Verify VELORA_PROFILE_AVATAR_UPLOAD=true is included in the release
build. Do not change Firestore Rules to fix a missing build flag.

### Offline Add Item is blocked

This is expected. Limited Offline Mode allows confirmed cached reads.
New protected mutations require online authority.

### Confirmation pending

Do not submit the same inventory mutation with a new request key.
Reconnect, verify authority and check the original operation outcome.

### Staff invitation email fails

Separate invitation creation, provider acceptance, email delivery
and invitation redemption. Do not assume these are one operation.

### APK is missing

Check the actual Flutter build output before rebuilding.

    Get-Item build/app/outputs/flutter-apk/app-release.apk

### PowerShell shows a continuation prompt

Press Ctrl+C to cancel an incomplete command.
Paste the command itself, not previous terminal output.

## 6. Android release

Follow the canonical build command in the root README.
All four release flags are required by the accepted configuration.

The release output is:

    build/app/outputs/flutter-apk/app-release.apk

Preserve the previous working APK before rebuilding.

Use SHA256 to verify an APK copy:

    Get-FileHash build/app/outputs/flutter-apk/app-release.apk -Algorithm SHA256

Send the verified APK as a document and install it as an update.
Do not uninstall the existing application or clear app data.

Build success is not physical-device acceptance.

## 7. Git and recovery

Before saving changes:

    git status --short
    git diff --stat
    git diff --check

Review exact file changes and stage only approved paths.
Commit and push manually after verification.

Do not use broad reset, clean or force-push commands as a shortcut.

Keep historical recovery branches until their unique content has
been reviewed. Never push a branch that may contain old credentials.

## 8. Secrets and production data

Keep provider credentials in server-side secret storage.
Never put Groq, DeepSeek, Brevo or service-account secrets inside
Flutter source, APK configuration, Git commits or diagnostic logs.

Preserve workspace isolation and private account data.

Never weaken Firestore Rules just to make a test pass.
Live Rules publication, Worker deployment and paid API activation
require separate approval.

## 9. Keep the code maintainable

- Use clear filenames and consistent naming.
- Put shared business logic outside UI folders.
- Avoid duplicated business rules.
- Split large files only when responsibilities can be separated clearly.
- Keep public API contracts and database schemas stable.
- Update the relevant tests when behavior changes.
- Keep current architecture and release documentation accurate.
- Remove unused files only after checking their consumers.
- Preserve working functionality before cosmetic reorganization.

Automated tests detect regressions; they do not automatically
repair every application bug.

## 10. Canonical references

- [README](../README.md)
- [Architecture](ARCHITECTURE.md)
- [Project status](PROJECT_STATUS.md)
- [Roadmap](ROADMAP.md)
- [Product specification](SPEC.md)
- [Inventory cutover](firebase/inventory-cutover.md)


## REAL-only application maintenance

The supported application uses the REAL Firebase project velora-73222.
Spark TEST and staging application configurations are retired.

The standalone Android diagnostic, qualification and preview projects
are retired. Shared SQLite and IndexedDB recovery infrastructure remains.

The Web journal engine is in lib/services/indexed_db_journal_engine.dart.
Synthetic diagnostic and browser recovery fixtures are under test/helpers.

Keep automated REAL application regression tests and isolated Worker tests.
The default Node test script is a subset; supplemental HTTP, provider,
security and Worker runtime tests remain necessary.
