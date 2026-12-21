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
- AI provider: Groq only, with model openai/gpt-oss-20b. Gemini, DeepSeek and cross-provider fallback are cancelled.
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

### Android recovery

Keep Android SQLite and compatibility code. `MainActivity` registers `AndroidSqliteJournalPlugin`, and Flutter uses the platform journal integration with `noBackupFilesDir/inventory-journal-v1.sqlite`. The journal persists pending operation identities before dispatch for Add Item, Edit Item, Stock In, Stock Out, inventory archive/restore, Saved Recipes mutations, Business Setup and journal-backed Staff operations. Cook Now uses it when production qualification is satisfied. Recovery checks original SDK evidence or protected REST outcomes during verified workspace and app lifecycle events. Commit `82ebe22b91caf8575b0a22387d5051e876a429d7` removed the dedicated Inventory Recovery button, bottom sheet and manual Check outcome workflow.

Cloud Firestore remains the authoritative business database. SQLite stores operation recovery records. Limited Offline Mode allows read-only access to previously confirmed data within a verified session. Direct inspection of the accepted APK’s SQLite database and interrupted transaction recovery remain unverified.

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

Groq is the sole approved AI provider.

Do not restore dual-provider routing or automatic cross-provider fallback.

Preserve:

- Generate 1, 2 or 3 recipes.
- Structured recipe output.
- Workspace category relevance.
- Actual inventory ingredient matching.
- Valid ingredient IDs, quantities and units.
- Available stock and expiry validation.
- Canonical recipe validation for Groq responses.
- Valid sibling recipes when other generated recipes are invalid.
- Secure quota accounting.
- Smart Cache.
- Recipe diversity and recent-title deduplication.
- Recipe photo resolution.
- Shared Recipe Details for generated and saved recipes.
- Saved Recipes with simple list, search and deletion.
- Integrated Restock Suggestions.

Gemini and DeepSeek are cancelled. Do not restore them or introduce another provider without explicit approval.

Do not automatically retry unknown or uncertain provider failures.

Preserve secure failure handling, quota settlement and request recovery. Do not automatically retry uncertain failures.

Never expose provider credentials in Flutter source code, client configuration, APK files, logs or GitHub.

### Approved V23 naming direction

Keep familiar Malay names for Malaysian dishes and authentic or commonly recognized names for international dishes in both locales. Localize descriptions, ingredient text and cooking instructions to English or Bahasa Melayu. Avoid literal translations, mixed-language constructions and names unsupported by the recipe. Preserve inventory identities and units. V23-B implemented stable titles and locale-bound generation locally. Deployment and acceptance are pending.

### Current Discover AI Status

- Approved provider architecture: Groq only.
- Accepted application baseline: V22.
- Remaining refinement and acceptance must follow the latest approved roadmap.
- Historical HTTP 404 and Gemini runtime blockers must not be treated as current without fresh evidence.
- Verify actual provider routing, recipe generation, Smart Cache, diversity, photos and related acceptance evidence before assigning completion.
- Preserve existing working functionality and do not repeat completed repairs without a confirmed defect.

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
- Normal generation: one authorized Groq request, subject to the verified runtime contract.
- Cross-provider fallback: cancelled. Preserve approved quota and failure handling.

Do not regenerate recipes unnecessarily.

Do not consume production AI quota for routine automated tests.

V22 used separate issued-ticket, provider-slot and successful-recipe counters with a UTC reset. The V23-B Worker source uses one shared budget of 20 admitted attempts per workspace per Malaysia calendar day. Eligible cache reuse and receipt recovery spend no additional attempt. V23-C is published at `851b4c219a60481eaa13b2239888b6977613ad62`. V23-D1 verified that dual-writing cannot make the unchanged legacy quota path safe. V23-D2 prepared a local rollback candidate with the same Malaysia-day cap and receipt handling. V23-D3 reconciled seven integration assertions and fixtures with the approved quota contract. V23-E publication is verified at `930fcc693b5a591cde3989e7e0bfd8b03442e608`. V23-F verified the candidate artifacts and active Worker configuration. V23-F1 is read-only investigation and documentation only. V23-F2 supplied manual Firebase Console evidence. V23-F3 reconciled it and passed local drain tests. V23-G documentation publication was verified at `0c3b5bafdc65d65d50f48ca5785cde5c3b9f20d5`. V23-I implements the transactional AI-only admission gate locally. V23-I publication is verified at `0682ade206337f0dabab08e078a561e5d1deec36`. V23-J publication is verified at `596f949e0f689f91c9bd04e51f80dc20759a2f22`. V23-K qualified the setter against a local adapter fixture. V23 simplified finalization cancels Google Cloud CLI installation, ADC setup and additional Firestore SDK tooling. Complex production cutover is deferred. Preserve the active Worker, transactional AI admission checks, approved architecture and existing recovery safeguards. Consolidate 10 to 20 related tasks where safe, with one implementation and verification cycle, same-batch documentation and authorized GitHub synchronization. Pause for genuine blockers, scope decisions or mandatory acceptance gates. Inactive upload remains blocked pending a supported operator barrier, impact approval and fresh production evidence. AI-only barrier feasibility is proposed and remains outside the approved implementation scope. Permanently lock approved UI/UX and unrelated functionality, including responsive presentation, branding, typography, transitions, both themes and locales, workspace permissions, SQLite recovery and accepted APKs. Physical acceptance remains pending. Foreground Alerts are implemented and background push delivery remains unverified.

## 11. Recipe Photos

Use the existing verified local recipe photo catalog and shared photo resolver.

Generated, cached and saved recipes should use consistent photo resolution across all supported recipe views.

Preserve title normalization, catalog aliases, attribution and verified image assets.

Use an appropriate neutral fallback when no verified matching photo exists.

Never display an unrelated recipe photo merely to fill an empty thumbnail.

Do not add unnecessary runtime image APIs, paid image services or AI image generation dependencies.

## 12. Simplified Cook Now

Status: approved bottom-sheet workflow. Deduction requires the Android production qualification, an SDK preflight, durable storage and the qualified Worker REST route. The accepted APK flags and deployed configuration require separate verification.

Preserve the existing Cook Now implementation. Reopen only confirmed defects or explicitly authorized refinements.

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

- Standalone Menu Management and dedicated cooking timers are cancelled.
- Inventory CSV export and the redundant Available Ingredients strip were removed from the approved UI.

The Worker replaces the Firebase Cloud Functions deployment for privileged operations under the Spark-only billing constraint. Cloud Run is retired as an active host candidate.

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

Perform scoped cleanup after relevant functionality is verified. Final repository cleanup follows remaining acceptance and global verification.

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

`VELORA_PROGRESS.md` is absent from the repository. Keep project status in the existing documentation. The final cleanup pass removed only the unreferenced Dashboard style file and retained compatibility, recovery and test consumers.

## 18. Latest verified implementation and acceptance checkpoint

V22 application source checkpoint: `80e7e7cbe3ee4b56ffe745d08aa37b80db7dd749` on `ariffsofi9/velora` main. The V22 GitHub checkpoint was synchronized. The recorded V22 outcomes are 6/6 physical Android checks and 271 regression passes. The separate user-confirmed inventory and offline consistency test recorded 10 passes and zero failures. See [Project Status](docs/PROJECT_STATUS.md) for attribution and limits.

Accepted APK record: `VELORA-V22.apk`, `com.example.velora`, version `1.0.0`, build `22`, SHA-256 `F96FD9A7AA3CB63C87CE8D53F5C84C4D5A687FBA68E21D5A5DD08A0DF8E04D30`. The documentation reconciliation did not reverify APK bytes, signer or embedded build flags.

Preserve the accepted APK and existing unrelated work, including the local Wrangler cache.

## 19. Master plan and documentation maintenance

[Roadmap](docs/ROADMAP.md) records completed milestones and the ordered on-hold work. FYP Report Writing remains open and is deferred until production completion, final APK, physical acceptance and handover. V23-A is the completed read-only audit. V23-B is the approved local AI repair and verification scope. V22 remains frozen outside that scope. GitHub synchronization, deployment and APK acceptance require separate approval. Treat documentation synchronization and eventual final-release synchronization as separate milestones.

Update the relevant existing documents for every approved scope, architecture or progress change. Use AGENTS.md for constraints, Architecture for implementation and decision history, Project Status for evidence, Roadmap for milestones, Specification for mobile requirements, and README for the overview and setup.


## 20. Communication and Reporting

Development uses manual PowerShell through VS Code Terminal. Codex is no longer part of the approved development workflow.

Prefer consolidated commands covering related changes when safe.

Before implementation:

- Read the latest approved Master Plan and docs/ARCHITECTURE.md.
- Read AGENTS.md, docs/PROJECT_STATUS.md and docs/ROADMAP.md.
- Inspect actual source and the latest verified terminal reports.
- Report conflicts before proceeding.
- Protect unrelated files and preserve the accepted APK.
- Use verified backups and scoped rollback protection.

After every development execution, report:

- MODIFY: Exact files and reasons.
- REMOVE: Exact obsolete components and reasons.
- ADD: Approved additions.
- KEEP: Protected functionality, UI/UX and architecture.
- GITHUB: Repository and synchronization status.
- FIREBASE & BACKEND: Database, security and deployment impact.
- RISKS & BLOCKERS: Unresolved issues and limitations.
- ROLLBACK: Verified recovery procedure.

Maintain docs/ARCHITECTURE.md and AGENTS.md whenever approved plans, architecture, scope, implementation status or development progress changes.

Record previous decisions, replacement decisions, additions, modifications, cancellations, removals and reasons. Keep planned changes separate from verified results.

Reconcile docs/PROJECT_STATUS.md, docs/ROADMAP.md and README.md when their documented status becomes outdated.

Continue with the next appropriate scoped command unless explicit approval, clarification or physical acceptance is required.

Never invent progress, conceal errors or assume deployed runtime matches local source.

## Strict UI/UX and Functional Lock Policy

Production metadata verification confirmed the existing Worker version and bindings. V23 APK readiness remains blocked pending backend contract compatibility evidence. Permanent FULL LOCK applies to approved UI/UX, functionality and architecture, including active pages, navigation, themes, localization, assets, typography, animations, responsive layouts, authorization, backend contracts and data integrity. Final system verification is read-only for source, tests and configuration. Report confirmed defects before any separately approved repair.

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

### Current execution scope

Approved V22 application development remains frozen under the full lock. V23-B authorizes the scoped AI repairs in existing files. Cleanup and subsequent release work require separate approval.

## Strict Codebase Simplification Policy

Resolve confirmed problems using existing source, services, dependencies and infrastructure. Additional technologies, files, dependencies, credentials, APIs or infrastructure require explicit user approval. Do not reintroduce canceled tooling to resolve deferred blockers.

**CANCEL** Google Cloud CLI installation, Google ADC setup and additional Firestore SDK operator tooling. This supersedes the previous V23-L tooling approval. These tools were neither installed nor used during V23 simplified finalization and are excluded from approved VELORA requirements. **DEFER** complex production cutover. **KEEP / LOCK** Groq, Cloudflare Workers, Firebase, Flutter, transactional security and recovery, all approved UI/UX and unrelated functionality.

V23-B replaces conflicting behavior in existing source, functions, widgets, services and tests. Reuse current helpers, the recipe catalog and the shared photo resolver. New pages, widgets, source, tests, documents, APIs, dependencies and architectural layers require separate approval. Recipe image assets are the only file exception. Reuse the existing recipe image directory when suitable. Use short lowercase snake_case names for approved additions and preserve working assets and paths. Image downloads require separate approval. This batch adds no images or other repository files.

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
