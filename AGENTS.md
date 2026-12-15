# VELORA — Working Instructions

## 1. Project Overview

VELORA is a Flutter-based smart inventory and AI recipe recommendation application for food and beverage businesses, developed for a Final Year Project (FYP) and initial production readiness.

- Repository: ariffsofi9/velora
- Branch: main
- Local repository: C:\Users\23000\velora
- Primary platform: Android mobile
- Secondary platform: Chrome for development and verification
- Tablet and iOS acceptance are deferred.
- Firebase project: velora-73222
- Firebase plan: Spark
- Backend: Cloudflare Worker
- Worker name: rest-api
- Worker endpoint: https://rest-api.velora-smart-inventory.workers.dev
- AI providers: Gemini primary, Groq conditional fallback
- Email provider: Brevo

Keep the application practical, maintainable, secure and suitable for FYP requirements. Avoid unnecessary enterprise-level complexity, paid infrastructure and architectural expansion.

## 2. Development Workflow

Before starting any development phase:

- Read docs/PROJECT_STATUS.md and docs/ROADMAP.md.
- Inspect Git status, history and relevant implementation.
- Verify previous checkpoint claims against actual source code and available evidence.
- Preserve existing user changes and unrelated development work.
- Continue from the latest implementation instead of restarting completed phases.
- Follow the latest user-approved scope and design decisions.
- Create scoped backups before modifying important files.
- Protect unrelated and locked functionality through source guards and regression tests.

Prefer consolidated implementation batches that complete multiple related improvements or entire pages safely.

Avoid unnecessary repeated audits, fragmented implementation steps and speculative refactoring.

Never claim implementation, deployment or live verification has passed without supporting evidence.

## 3. Architecture

Preserve the existing architecture:

- Flutter UI: lib/screens and lib/widgets
- Domain models and business logic: lib/models and lib/logic
- Workspace repositories: lib/repositories
- Application services: lib/services
- Shared layout, theme and localization: lib/core
- Firebase Auth and Firestore integration in Flutter
- Cloudflare Worker entry points: functions/runtime
- Shared backend application: functions/backend
- Backend domain services: functions/src
- HTTP handlers: functions/https
- Flutter tests: test
- Backend tests: functions/test

Use existing repositories, services, shared components and security boundaries.

Do not introduce new infrastructure, duplicate service layers or alternative architectures without explicit approval.

## 4. Workspace Security and Authorization

Require verified workspace context for all cafe-scoped reads and protected operations.

Authorization depends on active, schema-valid canonical records:

- user_cafe_memberships/{uid}
- cafes/{cafeId}/members/{uid}
- Valid cafe and owner relationships

Never trust users.role, UI state or client-supplied cafe and actor identifiers as authorization.

The Worker must derive identity from verified Firebase Auth and recheck canonical workspace membership for protected operations.

Fail closed when authorization or workspace context is invalid.

Never restore global inventory, inventory records, activity, notification, AI, cache or quota access.

Preserve workspace isolation, role permissions, Firestore Rules, backend validation and the Worker workspace creation boundary.

Do not introduce unnecessary MFA, additional OTP flows or enterprise security layers without approval.

## 5. Owner and Staff Management

Owner and Staff functionality is approved and locked.

Preserve:

- Owner registration and direct Business Setup flow.
- Owner access without mandatory email verification.
- UID-based workspace ownership.
- Shared role-based Team Management.
- Owner-controlled Staff invitations.
- Brevo invitation email delivery.
- Staff email verification.
- Automatic invitation redemption after successful verification.
- Automatic navigation to the verified Staff Dashboard.
- Existing invitation recovery, revoke and sharing functionality.
- Manual Join a Business fallback when automatic redemption cannot proceed.

Staff should enter their invitation code once during the normal registration flow.

Do not automatically replay uncertain invitation mutations.

Do not reopen Staff development unless a confirmed regression requires a scoped correction.

## 6. Inventory Management

Preserve direct, workspace-scoped Firestore SDK inventory transactions and the existing journal-backed HTTPS rollback and recovery mechanisms.

Quantity changes belong to stock operations, not metadata edits.

Preserve:

- Positive integer stock adjustment amounts in canonical quantity representation.
- Nonnegative resulting inventory quantities.
- Optimistic version checks.
- Stable idempotency keys for unchanged retries.
- Payload-conflict rejection.
- Atomic inventory, movement and activity audit writes.
- Server-derived identity and timestamps.
- Initial-stock audit creation.
- Read-only Stock History.
- Limited Offline Mode and existing recovery journals.
- Inventory catalog photos and category icon fallback.

Never introduce unsafe offline mutation queues or silently replay uncertain transactions.

Do not restore legacy global inventory services.

Batch Management and Automatic FEFO are cancelled features. Preserve necessary expiry validation and existing shared dependencies until obsolete implementations can be safely removed.

## 7. UI/UX Design System

Follow the approved VELORA design system:

- Cinnamon brand identity.
- Pure white primary background in Light Mode.
- Dark charcoal text in Light Mode.
- Dark charcoal surfaces in Dark Mode.
- Soft gray supporting surfaces.
- Plus Jakarta Sans typography.
- Consistent spacing, icons, typography and component styling.
- Responsive layouts across mobile screen sizes.
- English and Bahasa Melayu localization.
- Appropriate page transitions and lightweight animations.
- Clear loading, empty, error and success states.

Avoid green branding, excessive decorative cards, oversized controls, unnecessary gradients, generic AI-generated styling and duplicated navigation.

Use shared components and adaptive layouts rather than fixed device-specific dimensions.

Do not redesign approved pages without explicit user authorization.

## 8. Approved and Locked Application Scope

The following approved pages and functionality must be preserved:

- Splash and Welcome
- Login
- Sign Up
- Forgot Password
- Business Setup
- Dashboard and Navigation
- Inventory
- Item Details
- Add Item
- Edit Item
- Ingredient Photo Catalog
- Stock In and Stock Out
- Stock History
- Alerts and notification bottom sheet
- Profile and Settings
- Appearance
- Business Information
- Owner and Staff Team Management
- Staff Invitation
- Staff Email Verification
- Staff Automatic Redemption
- Staff Dashboard
- Shared Recipe Details
- Saved Recipes
- Restock Suggestions

LOCKED means approved scope and functionality are protected. It does not prevent a necessary, explicitly authorized regression fix.

Do not restore rejected designs or obsolete pages as default implementations.

## 9. Discover AI and Recipes

Discover AI uses the existing secure, workspace-scoped backend implementation.

Gemini is the primary provider.

Groq is the conditional fallback only after a confirmed Gemini HTTP 429 response and fresh authorized fallback admission.

Preserve:

- Generate 1, 2 or 3 recipes.
- Structured recipe output.
- Workspace category relevance.
- Actual inventory ingredient matching.
- Valid ingredient IDs, quantities and units.
- Available stock and expiry validation.
- Shared recipe validation across providers.
- Valid sibling recipes when other generated recipes are invalid.
- Secure quota accounting.
- Smart Cache.
- Recipe diversity and recent-title deduplication.
- Recipe photo resolution.
- Shared Recipe Details for generated and saved recipes.
- Saved Recipes with simple list, search and deletion.
- Integrated Restock Suggestions.

Do not introduce DeepSeek or another provider without explicit approval.

Do not automatically retry unknown or uncertain provider failures.

Do not use Groq fallback for arbitrary timeouts, authentication failures or validation failures.

Never expose provider credentials in Flutter source code, client configuration, APK files, logs or GitHub.

### Current Discover AI Status

- Secure generation implementation: IMPLEMENTED
- Generate 1–3: IMPLEMENTED
- Smart Cache: IMPLEMENTED
- Recipe Diversity: IMPLEMENTED
- Recipe Photos: IMPLEMENTED
- Live generation: BLOCKED
- Live cache, diversity and photo acceptance: PENDING

The current reported blocker is HTTP 404 from the AI issue and generation endpoints.

Inspect Worker runtime configuration, route registration, feature gates and secret binding names before replacing credentials or changing providers.

Do not assume that the existing API keys are invalid or that provider quota has been exhausted.

## 10. Smart Cache and AI Quota

Smart Cache must minimize unnecessary AI provider requests.

Preserve:

- Eligible cached recipe reuse without provider calls.
- Workspace-scoped cache isolation.
- Inventory revalidation before cached recipes are presented.
- Recipe rotation and recent-title deduplication.
- Stock, quantity, unit and expiry validation.
- Stale session result protection.
- Existing request recovery and quota settlement.

Expected provider usage:

- Eligible cache hit: zero provider requests.
- Normal generation: one Gemini request.
- Authorized HTTP 429 fallback: one Gemini request and one Groq request.

Do not regenerate recipes unnecessarily.

Do not consume production AI quota for routine automated tests.

## 11. Recipe Photos

Use the existing verified local recipe photo catalog and shared photo resolver.

Generated, cached and saved recipes should use consistent photo resolution across all supported recipe views.

Preserve title normalization, catalog aliases, attribution and verified image assets.

Use an appropriate neutral fallback when no verified matching photo exists.

Never display an unrelated recipe photo merely to fill an empty thumbnail.

Do not add unnecessary runtime image APIs, paid image services or AI image generation dependencies.

## 12. Simplified Cook Now

Status: APPROVED SCOPE — IMPLEMENTATION UPCOMING.

Implement only after Discover AI live acceptance.

Use a single bottom sheet with:

- Servings selection.
- Required ingredient quantities.
- Available stock information.
- Insufficient stock warnings.
- Confirm action.
- Success feedback.

Reuse existing inventory stock transaction and history infrastructure.

The implementation must validate ingredient IDs, units, quantities, expiry, permissions and available stock.

Aggregate duplicate ingredients and deduct all required stock atomically.

Prevent duplicate deductions through stable idempotency and recovery handling.

Invalid or legacy recipes may remain viewable, but automatic stock deduction must be disabled when required structured data is missing or invalid.

Do not introduce cooking sessions, timers, dedicated cooking history pages, substitution engines, new databases, additional AI requests or unnecessary backend services.

## 13. Cancelled and Removed Scope

Do not restore:

- Dedicated Batch Management.
- Automatic FEFO.
- Dedicated cooking sessions and cooking history.
- Advanced Saved Recipes filters and grid view.
- Separate generated and saved Recipe Details implementations.
- Standalone Restock Suggestions page.
- Redundant notification pages.
- Notification Preferences page.
- Rejected UI designs.
- Legacy global data workflows.
- Retired demo and staging application profiles.

Remove obsolete implementations only after verifying references, dependencies and regression coverage.

## 14. Firebase and Backend Policies

Use the existing Firebase Spark project only.

Do not create additional Firebase projects, upgrade billing or introduce paid services without approval.

firebase.json points to docs/firebase/workspace.firestore.rules.

Preserve tracked Rules contracts and distinguish them from currently deployed live Rules.

Do not assume that local Rules changes have been deployed.

Do not start Firebase Emulators or deploy Cloud Functions.

Spark TEST and staging application profiles are retired.

Historical emulator harnesses, callable wrappers and unused Cloud Run infrastructure are cleanup candidates, subject to dependency verification.

Cloudflare Worker deployments require explicit approval and qualified local verification.

Preserve Brevo sender configuration and working Staff email delivery.

## 15. Testing and Verification

Use local and fake tests for routine verification.

Preferred commands:

- flutter analyze
- flutter test --no-pub
- npm test from functions with installed dependencies
- Relevant focused backend and Flutter regression tests
- flutter build apk --release when authorized

Use offline Rules source tests to verify tracked contracts.

Never use production data or live provider APIs for routine automated tests.

Live acceptance must be explicitly authorized, narrowly scoped and performed using designated accounts and data.

Do not install dependencies without authorization.

Distinguish:

- IMPLEMENTED: source implementation exists.
- OFFLINE PASS: relevant local tests passed.
- LIVE VERIFIED: actual runtime behavior was verified.
- LOCKED: user-approved functionality or design scope.
- PENDING: required work or verification remains.
- BLOCKED: a confirmed issue prevents continuation.
- CANCELLED: excluded from approved project scope.

A successful APK build does not prove runtime functionality or real-device acceptance.

## 16. GitHub and Secret Management

GitHub progress saving remains under the user's manual control.

Never stage, commit, push, force push, reset, stash, discard changes, rewrite history or deploy without explicit authorization.

Before an approved checkpoint:

- Verify repository, branch and remote.
- Preserve unrelated changes.
- Create a local backup.
- Review selected files.
- Run relevant verification.
- Inspect staged changes.
- Perform secret scanning.
- Exclude credentials, local caches, build artifacts and unauthorized configuration changes.
- Verify the resulting remote commit.

Do not commit API keys, private keys, service account credentials, local environment files or recovery journals.

Never disable secret scanning to bypass a finding.

Existing synthetic test fixtures may receive narrowly scoped exceptions only after contextual verification.

A pattern-based secret scan is not a complete Git history or credential audit.

## 17. Final Cleanup

Perform cleanup after remaining functionality and global verification are completed.

Cleanup scope includes:

- Flutter codebase simplification.
- Obsolete UI, routes and widgets.
- Unused services and backend endpoints.
- Cancelled feature implementations.
- Unused dependencies and assets.
- Redundant tests and scripts.
- Retired infrastructure configuration.
- Outdated and duplicate documentation.
- GitHub repository hygiene.
- Local computer development caches and obsolete builds.

Preserve active security contracts, shared dependencies, production data, recovery journals, useful backups and Git history.

Do not delete production Firebase collections or user data without explicit approval.

Keep AGENTS.md, docs/PROJECT_STATUS.md, docs/ROADMAP.md and README.md accurate.

Remove VELORA_PROGRESS.md after confirming that no active tooling depends on it.

## 18. Latest Verified Development Checkpoint

Date: 14 December 2026

GitHub repository: ariffsofi9/velora

Branch: main

Verified commit:

b712636f6bb40c7e2ae95a6f1592f7a08ed09e7d

Checkpoint results:

- Files committed: 195
- Flutter Analyzer: PASS
- Staged whitespace check: PASS
- Scoped secret scan: PASS
- Blocked credential matches: 0
- GitHub push and remote verification: PASS
- Release APK build: PASS
- Staff Onboarding: LOCKED
- Firebase deployment: NONE
- Cloudflare deployment: NONE
- Firebase Rules changes: EXCLUDED

APK location:

C:\Users\23000\OneDrive\Desktop\VELORA.apk

APK size: 65.54 MB

APK SHA256:

F1CBD6E7F6A045004B6D2B3CC0CDB6FCF1E795D752B8EA650BFB766BC2492167

Checkpoint backup:

C:\Users\23000\AppData\Local\VELORA-Checkpoints\20261214-080830-321

This is a development checkpoint, not the final production release.

The local worktree still contains uncommitted changes. Preserve and inspect them before further development.

## 19. Remaining Master Plan

Continue in the following approved order:

1. Gemini Runtime Fix.
2. Discover AI Live Acceptance.
3. Smart Cache, Recipe Diversity and Recipe Photo live verification.
4. Simplified Cook Now implementation and verification.
5. Final Global UI/UX and Functional Verification.
6. Final Bug Fixing and Regression Testing.
7. Final Codebase Cleanup.
8. Backend Cleanup.
9. GitHub Repository Cleanup.
10. Computer Cleanup.
11. Final GitHub Commit and Push.
12. Final VELORA.apk Build.
13. Android Real Device Acceptance.
14. User Acceptance Testing and User Survey.
15. FYP Documentation and Final Submission.

Do not reopen completed design reviews or locked functionality unnecessarily.

## 20. Communication and Reporting

Provide concise, practical instructions suitable for manual PowerShell execution.

Prefer one consolidated command for multiple related tasks when safe.

After each execution report:

- Identify confirmed successes and failures.
- Update the master plan.
- Distinguish implementation from live verification.
- Report remaining blockers and verification limitations.
- Preserve approved scope decisions.
- Wait for the user's instruction before starting the next implementation phase.

Never invent progress, conceal errors or claim that local source and deployed runtime are identical without verification.

## Strict UI/UX and Functional Lock Policy

- All approved UI/UX and verified working functionality are LOCKED.
- Modify only the exact issue or component explicitly authorized.
- Preserve unrelated behavior even within the same file or page.
- Do not redesign approved layouts, typography, colors, spacing,
  navigation, responsive behavior, or transitions.
- Do not refactor working functionality without authorization.
- Shared changes affecting other locked components require approval.
- Every modification requires scoped backup, source protection,
  targeted regression, and rollback on failure.
- Cleanup must remove only verified unused code and assets.
- Never delete production data without explicit authorization.
- Automated regression failures must be investigated individually.
- Never weaken valid assertions merely to obtain passing tests.
- Preserve authentication, workspace isolation, stock integrity,
  transaction atomicity, and idempotency.

### Current authorized repair scope

- Exact confirmed automated regression failures.
- Item History automatic quantity display.
- Remaining confirmed quantity display inconsistencies.
- AI ingredient quantity validation.
- Invalid saved recipe handling without silently changing quantities.
- Cook Now production transaction diagnosis and repair.

All unrelated approved components remain LOCKED.
Discover AI live generation and recipe thumbnail recovery remain deferred.
Android APK distribution uses manual WhatsApp installation.
ADB is not required for the approved acceptance workflow.


## Strict Codebase Simplification Policy

- Do not create new pages or repository files without explicit user approval.
- Implement repairs within existing source and test files.
- Reuse existing widgets, helpers, services and components.
- Do not introduce new dependencies, APIs, services or architectural layers.
- Avoid duplicate implementations and unnecessary abstractions.
- Preserve all locked UI/UX and verified working functionality.
- Temporary backups and test logs must remain outside the repository.
- Cleanup may remove only verified unused implementations.
- Preserve production data and existing user changes.
- If a new repository file is genuinely necessary, stop and report the blocker.
- Verify zero unauthorized new pages, files and dependencies after each batch.
