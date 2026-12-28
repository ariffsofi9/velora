## V41 release and future architecture boundaries

KEEP the existing Flutter, Firebase Authentication, Firestore, Cloudflare Worker REST, Groq, Brevo, SQLite recovery and Shared Preferences architecture.

V42 uses the existing architecture, API, dependencies, database and provider.

V43 import requires qualified schema mapping, permissions, validation, duplicate handling, preview and confirmed persistence. Ingredient costing and historical cost contracts must be resolved where required. No schema migration or live population is authorized in V41.

## V41 Smart Menu architecture

The existing authenticated `POST /ai/smart-menu` binds the menu name, workspace, membership generation and ticket purpose. Groq receives only the menu name and returns one to ten named per-serving ingredients. The Worker validates exact base quantities, normalizes names, uses the existing catalog display-name translations and a small set of exact equivalents and links only unambiguous, dimension-compatible active inventory items. It checks the inventory snapshot around provider dispatch. Empty inventory produces unresolved requirements. The schema-version-1 matched/unmatched response and stored receipt shape stay compatible.

V41 status reads can request `resumeIssued: true`. Only a verified, unexpired issued ticket with no receipt returns `issued`. The existing atomic admission transaction grants dispatch once. Legacy clients see `pending` for that state. Admitted and dispatched tickets use receipt recovery. Success settlement retains the shared 20-success fixed 24-hour workspace allowance and existing provider attempt guards.

The editor uses the existing Add Item route and WorkspaceMenuCoordinator with SQLite-backed mutation recovery. See the project status for release evidence.

## Historical checkpoint - V39 Unified Workspace Menu architecture

SecureAiService uses the verified Owner scope and existing authenticated SecureAiHttpsTransport for POST /ai/smart-menu. The action is issue, generate or status. Requests bind the exact menu name, cafe ID and membership generation. Generate and status use the purpose-bound ticket. The shared HTTP layer applies existing timeout, bounded response and session fences. A pending ticket is held in the workspace transport scope and recovered by status. The Worker shares the Groq attempt controls and fixed 24-hour workspace allowance of 20 successful generations.

Find Match validates returned IDs, quantities and units against active inventory. Add to Menu transfers generated requirements for one serving to the same editor. Both use the existing WorkspaceMenuCoordinator and its SQLite-backed mutation journal after explicit confirmation. Registration accepts zero stock. Cook Now uses its separate readiness and atomic deduction path.

The legacy Saved Recipes repository remains available to Business Insights for historical reads and to existing receipt reconciliation paths. Existing menu edits preserve the savedRecipeId association.

<!-- VELORA-V38-ACCEPTED BEGIN -->
## V38 accepted checkpoint

V38 retains the existing Flutter architecture and Business Insights feature gate. The complete release configuration activates BusinessInsightsService, WorkspaceMenuCoordinator and Sales integration. No application source changes were required for V38 recovery.

Production Worker: 02778d8a-1b3b-40f7-abfe-ab3326fe88b7
Verified remote module SHA256: 8A8790854FAEBC76F12C7ACBF8D152D2EAF5F4BDA215715D50F7A885B9A63A2E

Firestore remains primary. SQLite transaction recovery and read-only Limited Offline Mode are preserved. Groq remains the sole approved AI provider.

<!-- VELORA-V38-ACCEPTED END -->

# VELORA architecture
## Current checkpoint — 25 December 2026

Historical checkpoint (superseded): V38 was FULL LOCKED when V39 local development began. See the current V41 checkpoint above.
## Approved scope and decisions

- Android smartphones and tablets; iOS cancelled, Web excluded from FYP, Chrome internal preview only.
- Firebase Auth and Firestore, Cloudflare Worker REST, Groq only, Brevo, Android SQLite recovery and Shared Preferences; Flutter/Dart/Kotlin/Gradle.
- Verified Owner and Staff share authorized workspace workflows; Owner manages membership and Menu mutations. Workspace identity is cafeId, not the business category.
- Inventory includes item management, stock movements, history, expiry tracking and alerts. Limited Offline Mode is read-only; SQLite is not a full database backup.
- Workspace Menu is integrated into Inventory: Create, Edit, Active/Inactive, Activate/Deactivate. Internal archive/restore operations and archived state retained. Dedicated Archive Page cancelled. Inactive menus excluded from preparation and active recommendations.
- Registered Menu uses linked ingredients, batch yield, an optional private thumbnail, live readiness and maximum servings. Cook Now uses confirmed portions and atomic deduction; no automatic revenue. Record Sale does not deduct stock again.
- Shared Recipe Details, Groq generation, existing Smart Cache and photo catalog retained. Fixed 24-hour successful-generation allowance of 20 per workspace, separate provider safeguards; final integrated qualification remains pending.
- Business Insights V36 locked; deterministic seven-day demand forecasting implemented locally with Moving Average, Linear Regression, chronological evaluation, MAE/RMSE/applicable MAPE and insufficient-data handling.
- Business-First Discover AI: Prepare, Promote, Restock and existing Explore New Recipes; trusted business context and integrated presentation pending. Near-expiry prioritization cancelled as strategy; source/production removal pending. Keep expiry safety and expired ingredient exclusion.
- Dataset Import approved by project owner, not supervisor approval: Excel/CSV inventory and Menu, proposed standard template, validation, preview, duplicate detection and confirmation. Manual Add Item/Menu retained. Exact permissions, formats and persistence require design qualification. No live population authorized.
- Owner gallery photos for existing registered Menus use private Firestore thumbnails. Build 52 and production acceptance are pending.

## System and client

```mermaid
flowchart LR
  App["Flutter and Dart mobile app<br/>Android phone and tablet"] --> Auth["Firebase Authentication"]
  App -->|"Scoped reads and SDK inventory transactions"| Data["Cloud Firestore"]
  App -->|"Protected REST with Firebase ID token"| Worker["Cloudflare Worker rest-api"]
  Worker --> Auth
  Worker --> Data
  Worker --> Admission["Admission Coordinator Durable Object"]
  Worker --> Brevo["Brevo transactional REST API"]
  Worker --> Groq["Groq REST - sole approved AI provider"]
```

`lib/main.dart` validates the Firebase startup profile before initialization. The Android FYP build uses the unflavored REAL profile. Spark TEST, staging and demo profiles are retired. REAL is the only supported Firebase project. Legacy emulator, staging, demo and AI defines fail closed, including explicitly supplied false values. Stateful widgets, streams and the `WorkspaceSession` notifier manage UI and session state. Auth screens hand off to `WorkspaceGate`, which resolves workspace membership and routes to setup or verified home. `HomePage` composes business-scoped repositories and services for dashboard, inventory, histories and settings. Screens and reusable widgets live in `lib/screens` and `lib/widgets`. Models, domain logic, repositories and services keep data and mutation behavior outside presentation.

Firebase Authentication manages individual accounts, email verification and password reset. On cold start the app resolves membership online. The verified user ID and canonical active membership determine business access. Validate the business, both membership links and Owner consistency, including membership generations where applicable. Client-provided IDs and profile roles carry no authority. The system fails closed when membership cannot be verified.

The Android application uses Kotlin for native integration and Gradle for builds. Flutter supplies responsive smartphone and tablet layouts, Light/Dark Mode, English and Bahasa Melayu, and locally bundled ingredient and recipe photo catalogs. Shared Preferences stores local settings. The JavaScript Worker uses the existing SQLite-backed Durable Object for admission control. The Durable Object and Android journal are separate stores.

## Firestore data and authorization

The internal key is `cafeId`. User-facing **Workspace** is a category label, and **Business Name** identifies the individual business. Authorization and data isolation follow `cafeId` across unrelated businesses in the same category.

| Document path | Responsibility |
| --- | --- |
| `users/{uid}` | Personal profile. |
| `user_cafe_memberships/{uid}` | Canonical account-to-business mapping. |
| `cafes/{cafeId}` | Business, Owner link, category and workspace preferences. |
| `cafes/{cafeId}/members/{uid}` | Role and membership state for that business. |
| `cafes/{cafeId}/inventory/{itemId}` | Item metadata, stock, version and lifecycle state. |
| `cafes/{cafeId}/inventory_movements/{movementId}` | Initial stock and Stock In or Stock Out history. |
| `cafes/{cafeId}/activities/{activityId}` | Activity history and deterministic inventory operation evidence. |
| `workspace_invitations/{invitationId}` | Backend-managed business and recipient binding, expiry, status and credential hash. |
| `workspace_invite_requests/{id}`, `workspace_invite_limits/{id}` | Backend issuance receipts, duplicate guard and rate counters. |
| `cafes/{cafeId}/membership_requests/{requestHash}`, `cafes/{cafeId}/membership_events/{eventId}` | Backend receipts and events for membership changes. |
| `cafes/{cafeId}/saved_recipes/{recipeId}`, `cafes/{cafeId}/saved_recipe_requests/{requestHash}` | Shared Saved Recipes data and request receipts. Shared Saved Recipes workflow; consult current qualification evidence. |

Firestore Rules enforce client scope. Worker code derives identity from Firebase tokens, rechecks current authorization, and enforces validated domain transactions because its trusted Firestore access has its own authority. Active verified Owners and Staff share standard inventory access. Membership administration remains Owner-only. Preserve scoped storage and keep legacy global data access disabled.

## Direct inventory transactions

```mermaid
flowchart LR
  Action["Verified inventory action"] --> Journal["Durable pending record"]
  Journal --> Check["Online authority and server preflight"]
  Check --> Tx["Firestore SDK transaction"]
  Tx --> Atomic["Atomic item and activity writes<br/>Movement for stock actions"]
  Atomic --> Outcome{"Definite response?"}
  Outcome -->|Yes| Settle["Settle the journal"]
  Outcome -->|No| Observe["Check the original operation evidence"]
```

`firestore_inventory_mutations.dart` binds the operation to its verified actor and business and derives deterministic document addresses from the request key. Stock actions use positive integer adjustments, optimistic versions and a nonnegative balance. Metadata edits preserve stock. Item creation records initial stock alongside the item and activity. A known success or definite rejection settles the originating journal record. Ambiguous results are reconciled by inspecting the original operation evidence.

REAL clients default to SDK inventory. `VELORA_FIRESTORE_INVENTORY=false` selects the protected REST transport for rollback. The journal identifies the original transport for historical recovery. Reuse the original request identifier for a verified unchanged retry and reject conflicting payloads. Follow the [inventory cutover runbook](firebase/inventory-cutover.md).

## Protected Worker APIs

`functions/runtime/worker-entry.mjs` composes the Worker. `functions/backend/application.mjs` binds HTTP, Firebase identity and Firestore adapters to the domain logic in `functions/src`. The Worker serves business creation through `/workspace/create`, including the initial business preferences. Scoped reads use canonical membership. A separate post-setup business-settings mutation route is unverified in the current router. Any future shared settings writes require verified Owner authority.

The Worker serves Team Management through `/staff/list`, invitation issue, redeem, revoke and reconcile through `/staff/*`, and removal through `/staff/remove`. Google access comes from the private `VELORA_GOOGLE_TOKEN_SOURCE` binding. The admission coordinator uses a SQLite Durable Object for project, pre-authentication and per-account limits. Pre-authentication and aged attributed permits have different reclamation windows. Preserve tracked OAuth settlement, the namespace and migration tag. Business Setup creates workspaces through the REAL Worker and keeps pending creation state in its recovery journal. The shared domains under `functions/src/` support the Worker and offline tests. Firebase callable entrypoints have been retired. Standalone historical Menu page remains cancelled; the newer Workspace Menu is integrated into Inventory with protected REST and journal recovery.

```mermaid
sequenceDiagram
  participant O as Owner
  participant W as Worker
  participant F as Firestore
  participant B as Brevo
  participant S as Verified Staff
  O->>W: Send Invitation with recipient email
  W->>F: Verify Owner and commit independent invitation
  F-->>W: Confirm issuance
  W->>B: Attempt transactional email once
  W-->>O: Issuance and provider outcome
  S->>W: Redeem with matching verified account
  W->>F: Consume invitation and create active membership
```

Brevo sends the credential for the existing redemption flow. A provider acknowledgement records acceptance of the request. Delivery and redemption are separate acceptance checks. A failed or uncertain email attempt preserves the invitation and the app can offer private code sharing.

Staff removal atomically revokes both membership links and creates a matching audit event and receipt. The client records the original request in the platform journal before sending it. An unconfirmed request uses the Owner-scoped, read-only `/staff/remove/reconcile` endpoint. An absent receipt leaves the operation unconfirmed. The committed transaction's new receipt grants one Brevo attempt using the Staff UID's verified Firebase email and the canonical business name. Provider outcomes are logged without identifying details, and retries and reconciliation leave delivery alone. A Staff session fences workspace access as authority disappears and routes to Login when a canonical removal is confirmed.

## Limited Offline Mode

```mermaid
flowchart LR
  Start["Cold start"] --> Online["Online Auth and membership verification"]
  Online --> Session["Verified business session"]
  Session --> Loss["Connectivity lost"]
  Loss --> Cache["Bounded confirmed reads<br/>Offline banner and last data sync"]
  Cache --> Reconnect["Refresh Auth and revalidate membership"]
  Reconnect -->|Verified| Recovery["Observe original journal outcomes"]
  Recovery --> Session
  Reconnect -->|Access invalid| Closed["Clear cached access"]
```

Keep Android SQLite and compatibility code. `MainActivity` registers `AndroidSqliteJournalPlugin`, and Flutter uses the platform journal integration with `noBackupFilesDir/inventory-journal-v1.sqlite`. The journal persists pending operation identities before dispatch for Add Item, Edit Item, Stock In, Stock Out, inventory archive/restore, Saved Recipes mutations, Business Setup and journal-backed Staff operations. Cook Now uses it when production qualification is satisfied. Recovery checks original SDK evidence or protected REST outcomes during verified workspace and app lifecycle events. Commit `82ebe22b91caf8575b0a22387d5051e876a429d7` removed the dedicated Inventory Recovery button, bottom sheet and manual Check outcome workflow.

Cloud Firestore remains the authoritative business database. SQLite stores operation recovery records. Limited Offline Mode allows read-only access to previously confirmed data within a verified session. Direct inspection of the accepted APK’s SQLite database and interrupted transaction recovery remain unverified.

## Configuration and development tools

Public Android configuration includes the Firebase project, Worker origin, direct inventory toggle and avatar upload toggle. The README records the baseline build command and separate Cook Now qualification. Chrome is an internal development profile.

- `BREVO_API_KEY` is a Worker Secret. `BREVO_SENDER_EMAIL` and `BREVO_SENDER_NAME` are server-side sender settings.
- Groq credentials belong exclusively in server-side Worker Secrets. The tracked adapter reads the VELORA_GROQ_API_KEY binding. Deployed binding parity remains a separate live check. Never expose credential values.
- Provider secrets and Google service credentials belong server-side. The user configures them manually.

For local verification, use strict Flutter Analyze, offline Flutter test doubles, the default Node regression and targeted offline Worker and HTTP tests. Emulator launchers and direct client workspace bootstrap tools belong to historical qualification. The static recipe presentation and explicit offline recipe test doubles do not select a provider.

## Evidence and precedence

Current sections supersede historical decisions. Full original section evidence is retained in [PROGRESS.md](../PROGRESS.md) under the historical evidence registry. Historical records are not active instructions. Consult actual source for unresolved contracts.

Menu authorization is locally qualified for stale Owner/Staff reads, cross-workspace cursors, inactive Staff rejection and all four Staff mutation restrictions. Active Staff reads reach the existing transport. Unauthorized Staff mutations produce no network dispatch or journal commit.

## Current approved checkpoint - 2026-12-25

### Release status
- Qualified V41 source: 92a2909efefc347da25dcef2c0735353f763a452.
- V41 qualified and deployed Worker: 24a71769-9b3c-4db8-9f7f-87cd39b8f2ac.
- Production is V41: 24a71769-9b3c-4db8-9f7f-87cd39b8f2ac at 100%.
- Remote module and configuration qualification completed.
- V41 APK build completed; physical acceptance remains pending.
- V41 production promotion completed; no Firebase data mutation performed by the release batch.

### Latest approved development direction
AI First + ZUS-inspired global UI/UX + existing code modification only.

- MODIFY: Dashboard, Inventory, Menu and Discover/Insights within approved scope.
- MODIFY: Centralized global theme and design tokens across existing pages.
- KEEP: Other page layouts, functionality, branding, permissions and architecture.
- KEEP: Flutter, Dart, Kotlin, Firebase, Cloudflare Workers, Groq, Brevo, SQLite recovery and Shared Preferences.
- MERGE: Related AI outputs into Dashboard and existing Insights/Discover components.
- CANCEL: Proposed redundant Dashboard Inventory/Menu quick actions.
- REMOVE: No source files authorized for deletion in this batch.
- ADD: Required logic within existing files only.
- REPLACE: Obsolete scoped logic only after consumer verification.
- LOCK: All unrelated components; unlock by explicit approval only.

### Approved global visual direction
- Primary Deep Teal: #146B70.
- Secondary Soft Teal: #DCEFF0.
- Accent Champagne Gold: #BCA47C.
- Compact cards, consistent spacing, subtle borders and minimal shadows.
- Preserve existing typography, logo and branding.
- Preserve accessibility, responsive smartphone/tablet layouts, English/Malay and Light/Dark Mode.
- Other pages receive global visual refinement only, not structural redesign.
- Exact sizing and dark-mode mapping require implementation verification.

### Development constraints
- Reuse existing widgets, services, repositories, APIs and assets.
- No duplicate pages, unnecessary files, dependencies or infrastructure.
- No database schema change or live dataset import without approval.
- No fabricated forecasting, financial figures or model evaluation.
- Preserve workspace isolation, atomic mutations, quotas and recovery.
- V41 release completed; unresolved physical checks remain open during authorized continued development.
- Update all eight project documents after every verified batch.

### Architecture reconciliation
Existing Dashboard and Business Insights source are retained. Reuse business_insights_service.dart, business_insights_page.dart, functions/src/insights.js and existing sales logic. Global styling is centered on app_theme.dart and app_tokens.dart. Model correctness and data contracts remain subject to verification.

## V41 qualified release candidate - 2026-12-25

- Source checkpoint: 92a2909efefc347da25dcef2c0735353f763a452.
- Worker version: 24a71769-9b3c-4db8-9f7f-87cd39b8f2ac.
- Production traffic: 100% verified.
- Previous Worker: e82ef89d-76bf-4b41-8c29-074433587f9e.
- Remote module SHA256: A1D44D749F22B5362758A049814849050B6404ABCC513563018E64883370E047.
- Compatibility date, flags and bindings: verified against V40.
- APK: VELORA-V41.apk.
- Package: com.example.velora.
- Version: 1.0.0+41.
- ABIs: armeabi-v7a, arm64-v8a, x86_64.
- APK SHA256: 191C76193E7898499E3C66DF2CB5CDEC6E28CDA1C110B0A3902C6DE701FD194D.
- Signer SHA256: D34D110BA42EB61D5A3643A9E8A9AC49E148E0074AB13268401564498ABB403D.
- APK Signature Scheme v2 and Android Debug certificate retained.
- V38, V40 and V41 signer continuity verified.
- Previous signer mismatch was an output-format parsing defect, not a signing-key change.
- Existing V41 build reused without rebuilding or re-signing.
- Protected source and previous APKs remain unchanged.
- No Firebase data mutation performed by this release batch.
- Physical acceptance and live AI functional verification: PENDING.
- V38 remains the physically accepted full-lock baseline.
- V41 is a qualified testing candidate, not final production-signed FYP release.
- Retained Gemini and DeepSeek secret bindings require consumer verification before approved final cleanup.

### Latest approved development direction

- AI First with ZUS-inspired global UI/UX.
- Major structural refinement limited to Dashboard, Inventory, Menu and Discover/Insights.
- Other pages receive global visual refinement only.
- Preserve existing typography, branding, layouts outside approved scope and functionality.
- Global palette: Deep Teal #146B70, Soft Teal #DCEFF0, Champagne Gold #BCA47C.
- Existing source modification only.
- No unnecessary new files or file deletion.
- Full lock by default; unlock by explicit approval only.
- Superseded: User authorized continued development after partial V41 physical acceptance.

## V42 lifecycle and presentation

- The editor serializes integer sen through the shared money parser and validates quantities with the existing base-unit codec. Optional catalog lookup stays off the save path. Menu submission keeps the draft open while the coordinator claims the journal, sends one write and observes its receipt. Definitive failures retain the draft. Unknown outcomes lead to existing receipt observation.
- The Smart Menu transport records the issued ticket in its existing scoped state before token acquisition for generation. Explicit status recovery can resume that ticket only when atomic admission permits dispatch. HTTP identity, account verification, membership and request fences remain separate trust boundaries. Ticket issuance uses one account check before the synchronous secret and provider checks. Generate and status retain their checks across asynchronous boundaries. Inventory snapshots protect result linkage. Menu mutation journal recovery never replays a write.
- Discover selection version 2 filters expired stock before deterministic stock selection. The provider receives eligible names, identifiers, quantities and units without expiry dates. Fully covered recipes rank first. Older selection versions remain supported for receipt reconstruction. Current client cache keys replace expiry-ranked preview keys without deleting historical receipts, saved recipes or quota records.
- Dashboard reuses the feature-gated BusinessInsightsService, inventory and activity repositories, and existing Discover route. Service and authority changes invalidate the displayed futures. Existing authorized Owner/Staff access applies. Demand forecast availability uses the existing Moving Average and Linear Regression evaluation, with chronological validation and MAE, RMSE and applicable MAPE. Dashboard reads never generate Groq requests.
- Theme roles use Deep Teal, Soft Teal and Champagne Gold with separate dark-mode surfaces and semantic status colors. Theme changes preserve Plus Jakarta Sans, branding and unrelated page structure.

## V43 workspace catalog and financial boundary

V43E-A.1 uses one shared visible search field with the existing tab-specific controllers. The Menu heading count is derived from the same authorized and filtered groups rendered in the catalog. The count covers loaded pages and is withheld when the list is unavailable.

Before V43F, the existing Inventory page owned the Ingredients/Menu tab controller and verified inventory snapshot used by both panels. Menu paged through the existing workspace list route. The sidebar grouped the loaded rows by verified linked Inventory category when all references resolve to one category, **Mixed ingredients** when they span categories, and **Unclassified** when a reference cannot be verified. **All Menu** is used when no verified stock snapshot is available. Grouping and search are client-only. Persistent menu categories would require an optional workspace-scoped category reference on each registered menu, an Owner-managed category identity and display name, and compatible Menu list, mutation and receipt handling for existing uncategorized records. This contract is pending approval. Scroll offsets are derived from the responsive grid and the sidebar selection follows the visible section.

The V43E-A catalog uses the shared stock preview for one serving. Missing, expired or insufficient usable stock maps to red Out of stock. Unreliable stock maps to Stock unavailable. Configured batch readiness is evaluated in Details and preparation. Variable row extents include the exception only where a row needs it, and category navigation uses the same extents. Details uses a full-screen Material route within the same Inventory source and updates from the shared stock snapshot. Its compact title follows the measured scroll viewport boundary. A separate Scaffold footer reserves its own space, while Owner actions return an existing route result through the top management menu. The route and caller both check current workspace authority. The existing Cook Now path remains the sole deduction path. Menu writes and receipt observation use WorkspaceMenuCoordinator. Smart Menu uses V42 same-ticket recovery and atomic admission.

Before V43F, there was no ingredient purchase rate. Inventory items and stock movements continue to carry no purchase cost fields. The existing sales event unitCostSen is a nullable sale-time snapshot and cannot supply ingredient costs. Registered menus persist a stored sellingPriceSen and a serving yield but the current contract does not designate the price as per serving or per batch. Consequently no batch cost, per-serving cost, gross profit or margin can be derived. An approved costing contract needs an exact sen amount and positive quantity/unit basis, a policy for rate changes and rounding, a price basis and an Owner-authorized read/write boundary outside Staff-readable inventory documents. Keep historical sales receipts unchanged.

## V43D Dashboard integration boundary

The V43D Dashboard uses the existing verified inventory stream, Workspace Menu list, business analytics service, Discover cache and activity repository. Home maps four navigation destinations to existing pages and uses an Inventory tab request for Menu entry. Current workspace name is displayed. Multi-workspace selection remains outside this architecture. V43E-A keeps these integrations locked.

## V43E-B Dashboard and floating navigation

**Latest V43E-B.1 decision:** Dashboard presentation merges the existing sales performance widget and inventory summary inside one local 12dp card. AI briefing uses a second local 12dp card. Existing sales coverage, revenue, gross profit, forecast calculations, chart painter, callbacks, workspace authorization and backend contracts remain unchanged. No chart dependency or runtime AI provider was added.

Dashboard retains its existing state, calculations and callbacks. Home retains the IndexedStack and reserved Scaffold bottomNavigationBar space. Floating presentation is confined to VeloraBottomBar.

## V43E-C Layout Lock and Android Acceptance

- STATUS: V43E-C Android APK built, verified and physically accepted.
- ACCEPTANCE DATE: 2026-12-25.
- SMARTPHONE: 11/11 PASS.
- TABLET: 11/11 PASS.
- TOTAL: 22 PASS, 0 FAIL, 0 PENDING for changed UI/UX scope.
- DASHBOARD: 12/12 checks across both devices.
- INVENTORY AND MENU HEADER: 6/6 checks across both devices.
- FLOATING NAVIGATION: 4/4 checks across both devices.
- LOCK: All accepted UI/UX and unrelated functionality.
- KEEP: Existing branding, typography, global setup, responsive
  layouts, animations, transitions, Light/Dark Mode and English/Malay.
- KEEP: Authentication, authorization, workspace isolation,
  database integrity and existing architecture.
- MODIFY: Existing documentation only in this acceptance batch.
- ADD: Physical acceptance evidence and final UI/UX lock decision.
- REMOVE / DELETE / REPLACE / MERGE: No application source changes.
- CANCEL: Standalone mass source cleanup remains cancelled.
- DEFER: Selective Firebase cleanup until approved dedicated batch.
- APK: VELORA-V43EC-TEST.apk.
- PACKAGE: com.example.velora.
- VERSION: 1.0.0+43.
- SIZE: 71.08 MiB.
- BUILD: Gradle assembleRelease, existing test signing certificate.
- SHA256: F1643F1509CDD85DF09914705362BFF6D3264DFF0014021B2120F4FFCA88C1BE
- BUILD VERIFICATION: Package, version, ABI, signature and hashes passed.
- SOURCE VERIFICATION: Previous V43E-B.1 regression 153 passed,
  0 failed, 2 skipped; separate raster test passed.
- FIREBASE / BACKEND: No mutation or deployment in acceptance batch.
- GITHUB: V43E-C synchronized and verified. Commit 4b2e6a99ca8b8f3c6b15dd32b0ff7680e688fbd7; local and remote main identical; 46 approved files committed; local .wrangler/cache/cf.json modification deliberately excluded and preserved.
- LIMITATION: Physical UI/UX acceptance is not final AI, backend,
  security or production release acceptance.
- ROLLBACK: Preserve V43E-C accepted APK and verified source baseline.
- DOCUMENTATION BACKUP: C:\Users\23000\AppData\Local\Temp\VELORA-V43EC-Acceptance-20261225-221957-315

### Architecture Decision

- No architecture change is introduced by physical UI/UX acceptance.
- Preserve Flutter, Dart, Kotlin, Gradle, Firebase Authentication,
  Firestore, Cloudflare Workers REST API, Groq, Brevo, SQLite and
  Shared Preferences.
- Firestore remains the primary database.
- SQLite supports transaction recovery, not full offline editing.
- Limited Offline Mode remains read-only.
- Antigravity is a development tool, not a runtime AI provider.
- Production Worker compatibility remains subject to verification.
- Future costing, category and dataset contracts require approval.

## Smart Menu matching (AI Batch 01)

Groq receives only the dish name. The Worker matches proposed ingredients deterministically: exact normalized names, catalog bilingual names, then a reviewed synonym table whose terms must be a listed alias of exactly one catalog item. Matches also require a single candidate, a compatible unit dimension and, for reviewed synonyms, a compatible catalog category when the inventory item carries one. Everything else is returned in missingIngredients, which the existing Owner review links or registers. Response contract unchanged.

## AI Batch 02B - Forecast Regression Qualification

- Status: Locally verified, test-only development.
- Baseline: V43E-C commit 4b2e6a99ca8b8f3c6b15dd32b0ff7680e688fbd7.
- AI Batch 01 Smart Menu matching preserved.
- Production forecasting source unchanged.
- Added 18 deterministic synthetic regression cases.
- Forecast qualification: 18 PASS, 0 FAIL, 0 SKIP.
- Existing test-file result: 00:03 +47: All tests passed!
- Targeted static analysis: PASS.
- No new repository files, dependencies or endpoints.
- No deployment, Firebase mutation, APK rebuild, commit or push.
- Accepted UI/UX and unrelated functionality remain locked.
- Forecasting remains local deterministic/statistical computation.
- Verified current-month input, minimum observations, reversals, chronological validation and seven-day horizon.
- Zero-quantity events remain invalid under the current sales contract.
- Genuine zero-demand observations and public MAPE-zero coverage remain unresolved.
- No architecture or production algorithm changes.

## AI Batch 03 - Forecast Baseline Evaluation

- Status: Locally verified evaluation-only batch.
- Baseline: V43E-C commit 4b2e6a99ca8b8f3c6b15dd32b0ff7680e688fbd7.
- Preserved AI Batch 01 and Batch 02B.
- Five synthetic demand patterns, 20 observations each.
- Identical rolling chronological validation: four targets per pattern.
- Naive last-value, trailing seven-day average and linear regression compared.
- Existing production model selection and selected-model metrics cross-checked.
- Verification: 52 PASS, 0 FAIL, 0 SKIP.
- Targeted static analysis: PASS.
- Production forecasting logic and approved UI/UX unchanged.
- Synthetic results are not real-business accuracy measurements.
- Naive predictor remains evaluation-only, not a production model.
- No new repository files, dependencies or endpoints.
- No live Groq call, Firebase mutation, deployment, APK rebuild or Git push.
- Test-only reference predictors mirror the existing contiguous-day evaluation behavior.
- Naive last-value is a comparison baseline only.
- Pooled RMSE is derived from combined squared errors, not an average of individual RMSE values.
- Production model selection remains Moving Average versus Linear Regression.
- Genuine zero-demand and multi-month history remain unresolved.
## AI Batch 04B - Smart Prepare

MODIFY Dashboard Prepare recommendation in lib/screens/dashboard/dashboard_page.dart. ADD read-only recipeServingCapacity and recommendedPreparationServings to lib/logic/recipe_stock_preview.dart. Capacity is the minimum whole-serving capacity across validated ingredients. Existing per-serving quantity contract, unit codec, expiry exclusion and stock plan are reused. No database, backend or API change.

Verification: 00:05 +123: All tests passed!
Rollback: C:\Users\23000\AppData\Local\Temp\VELORA-AI-BATCH04B-20261225-230921-929
Limitations: synthetic evidence only; no multi-menu allocation, production deployment or device acceptance.

## AI Batch 05B - Smart Restock

Dashboard combines existing demand forecasts with forecastRestockShortages in recipe_stock_preview.dart. Exact base-unit requirements are aggregated by inventory ID, expired stock is excluded, and shortages are ranked by relative unmet demand. No new storage or provider calls.

## AI Batch 06B - Recipe Accuracy

MODIFY validateProviderDish in recipe-validation.js. Recognized spaghetti ingredient identities are checked against required inventory and missing ingredients. Existing fresh-provider call path and stored recipe validation remain unchanged.

## AI Batch 06C - Complete Recipe Generation

ADD complete-dish guidance to the existing Groq prompt in functions/src/secure-groq-handler.js. KEEP every original prompt instruction, deterministic validator, model, schema, endpoint, quota and storage contract. The first Batch 06C attempt was rolled back because replacing prompt wording broke an existing assertion.

## AI Batch 07C - Bilingual Photo Matching

MODIFY assets/recipe_catalog/recipes.json by adding five bilingual aliases. KEEP existing matching engine, assets, attribution, fallback and storage architecture.

## AI Batch 08E - Memory Preview Validity

MODIFY secure_ai_service.dart and secure_ai_suggestions.dart. ADD timestamp-aware preview restoration while retaining the existing Dashboard restoreCached return contract. Persistent schema and key remain unchanged. Rotated or unqualified merged previews do not refresh the memory cache timestamp.

## AI Batch 08F - Candidate Qualification

Existing candidate selection reuses unchanged or sufficient stock and bypasses cached candidates for insufficient, renamed, expired, removed, incompatible-unit or unknown inventory. No production source changes in Batch 08F.

## AI Batch 08G - Rotation Lifecycle

MODIFY lib/screens/suggestions/widgets_suggestions/secure_ai_suggestions.dart. Rotated memory previews reuse the original candidate timestamp and preserve the oldest qualified merged-preview timestamp. Existing persistent schema, Dashboard API and candidate selection remain unchanged.

## AI Batch 08H - Fresh Preview Integrity

MODIFY fresh memory preview retention. Preserve current browsing while storing only the fresh result when merged-preview validity is expired or unavailable. Existing persistent schema, candidate selection and Dashboard API remain unchanged.

## AI Batch 09 - Quota and recovery qualification

The canonical Worker checks capacity in atomic admission. One committed success is counted with persisted history or a bound purpose receipt. Discover, Smart Menu and Smart Promote share 20 successes per workspace. The first persisted success starts a server-timed 24-hour window. Legacy accounting remains compatibility code. Malaysia calendar time governs the separate provider-attempt safeguard; the former Malaysia calendar success reset is superseded.

## V43F - Menu category and costing

V43F uses optional categoryId (food or beverage, with null/absence Unclassified) and sellingPriceBasis (per_serving or unspecified) on existing registered Menu records. Legacy mutation hashes retain their original shape; an older writer that changes a confirmed amount without its basis clears confirmation. Owner rates live at cafes/{cafeId}/ingredient_cost_rates/{itemId}, with schemaVersion, cafeId, itemId, rate, updatedAt and updatedBy. The rate holds amountSen, quantity and unit. Existing Inventory create/update writes the rate within the item transaction and includes its normalized intent in the receipt digest. An explicit removal stores rate null. Firestore permits verified Owner document gets and denies client list/write. Existing receipts expose only mutation status. Exact rational cost totals use the shared unit codec and round once per displayed serving or batch. Sales events and historical cost snapshots are untouched.

## V44A - Read-only dataset preview

V44A opens an Android system document URI through an internal Flutter channel and reads bounded bytes without retaining URI access. Dart parses strict UTF-8 CSV in memory, detects English/Malay headers, and compares them against fresh Owner-authorized inventory reads and existing active/archived Menu list pages. Canonical bilingual catalog names participate in compatible-unit matching; broader aliases trigger review. The preview has no mutation or AI dependency. Fail closed on incomplete workspace lookup or changed authority. V43F private rates and historical sales remain untouched.

V44B.1 derives a detached, immutable plan from the same validated rows. Existing ingredient references carry actual item IDs. New ingredient dependencies carry source row numbers until a matching inventory creation receipt supplies the canonical item ID. Only then can the menu configuration be constructed. The plan uses the inventory quantity codec and existing create DTO. V44B.2 must bind receipt provenance and operations to the workspace and import session. The menu coordinator generates its own operation key and clears resolved journal entries, so dataset-wide durability requires additional integration. V44B.2 adds verified Owner-only POST /dataset-import/row and POST /dataset-import/status. Requests carry the workspace episode, a complete manifest and a row selector. Submission also carries the server-derived dataset ID and operation key from status. The server validates up to 500 rows and a 64 KiB encoded request including envelope overhead. Both import routes previously passed 256 KiB to the shared authenticated HTTP factory, which rejects values above 64 KiB before authorization or transactions. The Worker and Dart transport now match the existing ceiling. The CSV preview retains its independent 256 KiB file limit. The server orders canonical rows and links by identity, and derives content and payload digests. Under cafes/{cafeId}/dataset_imports/{datasetId}, the server writes an Owner and generation binding plus a committed row in rows/{rowId}. Row records retain the durable key, original payload and digest, resolved payload and actual created ID. Firestore Rules continue to deny client access to these paths by default.

The admission checks, existing inventory or menu create callback, and row receipt join the same Firestore transaction. Rollback leaves neither a shared claim nor domain writes. A commit publishes both together. Contention aborts safely and the status route observes without acquiring dispatch ownership. Existing ingredient links are checked for identity, lifecycle and compatible units in the create transaction. New links require committed receipts in the same dataset. Inventory retains atomic stock, movement, activity and private rate writes. Menu retains its existing domain validation and receipt behavior. Manual clients continue using the original coordinators and routes.

Android SQLite compare-and-set stores a chunked snapshot and per-row dispatch and result states in existing storage. The headless client requires explicit confirmation and current Owner authority. Recovery loads the saved snapshot and only observes server status. Missing receipts remain inconclusive. Separate row transactions permit durable partial completion. V44B.3 connects these states to the locally qualified Owner import UI.

Physical Android picker acceptance, live Firestore Rules behavior, and coordinated Worker/client compatibility remain unverified. Persistent cache ingredient identity is open.

V44B.2 fixture qualification covers transactional admission, receipt-only recovery and the shared 64 KiB request ceiling.

V44B.3 injects the existing business service and Android journal engine from Home. Bind measures each full JSON submission in UTF-8 with fixed-width server identifiers before dispatch. Coordinator progress reports checked outcomes. The UI observes saved journal snapshots and refreshes Inventory and Menu after verified receipts.

The extended UI fixture drives the existing CSV picker, HTTP transport and journal. It delays a mutation to inspect progress, returns an unknown outcome for one row and observes stored receipts after partial completion. Application code and contracts were preserved in V44B.3-FINAL.

Flutter AlertDialog lays out an outer padded alignment wrapper at viewport width. The constrained Material card contains the 560 logical pixel preview body. The R1 fixture measures those inner surfaces and their viewport bounds.

V44A and V44B.1 through V44B.3 are locked at the locally qualified contracts above. Widget qualification covers mocked receipt observation and makes no claim about live Worker or physical Android behavior.

V45 reuses the existing authorized monthly Business Insights reader. During Malaysia business days 1 to 14, eligible previous-month sales can be combined with the current month. Validate workspace, exact month and complete coverage for both, and reject duplicate event IDs across the combined history. Dashboard reuses its prior-month read. Insights loads the prior snapshot separately from current sales presentation. Forecast-backed Prepare and Restock check stock for the forecast calendar date.

V45-R1 corrects a fixture input. The third rolling origin contained three zero-quantity sale events, which production rejects before aggregation. The test series now declines from 67 to 1. Production eligibility and selection are unchanged.

V45 and the test-only R1 correction are locally qualified and locked. Production Moving Average and Linear Regression and existing validation remain authoritative. The fixture-only Naive comparison does not participate in selection. Deployment and real-data evaluation remain outside this checkpoint.

## V45A historical sales admission gate

The existing sales ledger supports original Malaysia business dates and separate server creation timestamps. Sales recording and correction write ledger records without touching inventory. Existing analytics accept exact integer sen unit prices, derive revenue as quantity times unit price, and allow unknown costs. Normal sales operation IDs are bound to workspace, actor, membership generation and idempotency key. They carry no source-system transaction identity. The existing normal sale path allows backdated dates, so import receipt deduplication alone cannot prevent overlap with the normal ledger. Option A authorizes a transactionally enforced source-exclusive historical period.

V45A reuses the existing dataset row and status endpoints. The shared historical-periods-v1 guard is stored in the existing workspace dataset_imports collection. Normal sales and first historical import writes share the guard. Period reservation checks the date range inside the same Firestore write transaction and commits with the first accepted sale. Period overlap and existing dated ledger events prevent reservation. Historical sales use the existing sales_events ledger with a stable ID derived from workspace, source and source transaction ID, plus a payload hash and source marker. Event rows preserve original business dates, use server timestamps for imports and carry null cost and profit. The existing date-filtered analytics and ledger-only reversal paths are reused. SQLite stores and observes uncertain import operations using the existing journal.

The guard document is cafes/{cafeId}/dataset_imports/historical-periods-v1. It stores schemaVersion, cafeId, periods and server updatedAt. Each period records source, start and end. A new normal sale reads the guard and rejects any inclusive reserved date. An admissible sale creates or updates the same guard without changing its periods, in the transaction that writes the ledger event. The first historical sale checks existing dated ledger events and overlapping reservations and appends its period in the same transaction as its ledger write. This shared write enforces contention between the two admission paths.

Receipt reads are Owner-authorized and do not dispatch a mutation. Matching source transaction identities and payloads resolve to the committed event. Conflicting values are rejected. The period remains protected after partial completion and ledger-only corrections. R3 transaction fixtures passed locally; production concurrency and physical Android acceptance remain pending. The shared AI engine continues to isolate workspace-specific data.

V46 reuses the V45 forecast, the existing full-batch stock plan and shared restock aggregation. Prepare keeps seven-day demand as the primary key, compares exact target-day demand on ties, then prefers a near-expiry ingredient and finally orders by menu ID. Existing Malaysia today-through-day-three expiry applies after stock is usable on the target date. No provider or backend changes.

V46 ranks batch-ready candidates by seven-day forecast, target-day forecast, eligible near-expiry preference, then menu ID. The expiry window is today through day three inclusive and does not guarantee food safety. Before R1, the revenue comparison parsed date-only values as device-local midnight. An offset transition can make consecutive business dates less than 24 hours apart and suppress the comparison. V46-R1 corrects this with UTC calendar-date arithmetic.

V46-R1 constructs UTC dates from validated YYYY-MM-DD ledger labels before calculating adjacency. The current Malaysia date remains the cutoff. This avoids device-local offset transitions without changing stored dates or coverage requirements.

V46-R1.1 leaves calendar-date, forecasting, ranking and stock algorithms unchanged. Dashboard fixtures exercise the authorized menu and monthly reads and the Inventory repository archive filter before inspecting recommendation output.

V46 combines deterministic Moving Average and Linear Regression with existing authorized workspace snapshots. Full-batch readiness gates Prepare. Seven-day and target-day demand precede bounded near-expiry preference and deterministic menu ID ordering. Restock aggregates shortages before subtracting usable stock and uses threshold reminders as fallback. Actual revenue comparisons use UTC calendar-date arithmetic and a Malaysia business-date cutoff.

## Groq Business AI integration

Flutter and Dart provide the Android interface with Kotlin-backed SQLite recovery and Shared Preferences. Firebase Auth and Firestore provide identity and workspace data. The Cloudflare Worker exposes authenticated REST operations, Groq is the sole runtime LLM provider, and Brevo supports invitations.

Business Insights reuses POST /ai/promotion with issue, generate and status, resultVersion 2, month and workspace episode. The Owner preflight validates only the workspace episode fields and preserves quota-domain denials as HTTP 403. The lifecycle validates the full request, assembles trusted current-month workspace evidence and constrains and validates the Groq response against eligible candidates before atomic settlement. Generate and status bind the original ticket. Flutter atomically claims dispatch with a separate journal key and observes status for receipt recovery. Its captured account, workspace, role and generation guards discard stale responses. The Discover Smart Cache retains its independent lifecycle. Limited Offline Mode is read-only and SQLite is a recovery journal.

Deterministic analytics use chronological sales observations and seven-day Moving Average and Linear Regression forecasts with eligibility checks and error metrics. Groq supplies advisory selections grounded in trusted menu, sales and stock evidence. Exact calculations and durable state changes remain in deterministic application services. The integration is locally qualified and locked.

## Pre-training baseline APK and Worker compatibility

The baseline client uses `https://rest-api.velora-smart-inventory.workers.dev`. Cloudflare reports deployment `6826d86a-96da-4c00-9f21-17a254c8321f` on version `24a71769-9b3c-4db8-9f7f-87cd39b8f2ac` (71) at 100% traffic. The V41 release record links that version to source checkpoint `92a2909efefc347da25dcef2c0735353f763a452`. Read-only bundle inspection found the Business Insights and promotion handlers, the older Smart Menu-only issuance guard, and neither dataset import route. The locally qualified baseline adds shared transactional dataset import, historical-period handling and the canonical promotion Owner preflight and ticket checks. The deployed bundle therefore cannot qualify the full baseline contract.

## Qualified Real Cloud Worker preparation

The REAL Worker uses installed Wrangler 4.173.1, `functions/runtime/wrangler.jsonc`, environment `real`, and `worker-entry.mjs`. Runtime compatibility is configured for 2026-06-11 with nodejs_compat and enable_request_signal. Keep the existing ADMISSION Durable Object, token-source service, production variables and secret bindings. The release sequence separates inactive upload, byte-for-byte and binding verification, and traffic promotion. The candidate module derives from the qualified commit and its source map matches the qualified sales, import, authorization and AI modules.

## Firestore Rules readback and deployment readiness

The APK reads `cafes/{cafeId}/ingredient_cost_rates/{itemId}` directly through the Firestore SDK. The active default release points to ruleset `51da4051-3d8a-4b76-9f2c-04150f9751cc`. It lacks the qualified explicit match for this collection, so the catch-all denies the read even to a verified Owner. The qualified match permits only a single-document get by the canonical verified Owner and denies list and client writes. Worker server transactions do not supply the missing SDK permission.

## Qualified Firestore Rules and REAL Worker release preparation

The native release contract publishes only the existing default Firestore Rules in velora-73222, exports and hashes the active ruleset, uploads the exact Worker module without bundling, and checks the version-specific module API and runtime parity before promotion. Production route preflights return before request admission. Protected POST verification remains outside this release because the REAL HTTP policy acquires shared admission before handling those requests.

## Release Integrity Guard Repair

The release manifest pins the checkout configuration's raw bytes. The archived packaging configuration has its own raw digest and both files resolve to the same committed Git blob after the repository's line-ending filters. Apply both checks before invoking Wrangler from the archived checkout.

## Worker Upload Reconciliation

Cloudflare version metadata and byte-level module readback found no qualified candidate among the latest eight versions after the denied upload. The existing resume flow requires an identity authorized for the version upload endpoint, followed by remote digest and runtime verification.

## Rules Readback Reliability Repair

The Rules helper creates a unique evidence directory per invocation and retains exclusive writes. PowerShell verifies active and rollback SHA256 from the returned directory. The promoted release verification path checks the existing deployment and performs only read-only route preflights.

## Final Production Evidence Reconciliation

The production baseline fixes source `cb85278c69455799b2dc1bf596f2d3cb334c913b`, Worker version 72 and the qualified Rules. The evidence pins `secure-groq-handler.js` (recipe at line 306, Smart Menu at 1589, promotion at 1601) and its exact validators, matching and unit normalization, `ai-quota.js`, the HTTP and sales contracts, catalog data, `secure_ai_service.dart` and `business_insights_service.dart`. Groq uses `openai/gpt-oss-20b`, temperature 0.2, low reasoning effort, reasoning excluded and JSON object mode. Recipe generation caps output at 4096 completion tokens, and Smart Menu and promotion each at 1024. Deterministic seven-day forecasts use Moving Average and Linear Regression. Discover retains its 12-hour Smart Cache. Business Insights retains scoped pending ticket identity and status-only recovery. The shared allowance is 20 committed successes per workspace per fixed 24-hour window.

## Dataset Requirements and Preparation

CSV parsing and link validation occur in `DatasetPreview.read`, `readHistoricalSales` and `_qualifyPlan` in `lib/logic/dataset_preview.dart`. `DatasetImportCoordinator.confirm`, `recover` and `_run` use the authenticated `BusinessInsightsTransport.post` and the current workspace episode. The Owner dialog is in `lib/screens/inventory/inventory_page.dart`. The Worker registers the row and status routes through `functions/backend/application.mjs` and `createSalesHttp`. `validatedImport` and `datasetOperation` in `functions/https/sales-http.mjs` validate manifests, derive workspace-bound identities and transact one row at a time. Source file names and row offsets do not identify server writes. Session and row receipts are under `cafes/{cafeId}/dataset_imports`. Purchase costs use private `ingredient_cost_rates`; historical events use `sales_events` and the shared historical period guard. Ingredient creation receipts precede dependent Menu writes. Status-only recovery observes receipts and does not replay uncertain writes. Independent rows can remain committed after a partial import.

The statistical implementation is `businessDemandForecasts`, `businessForecastPriorMonth`, `_demandAverage`, `_demandRegression` and `_evaluateDemand` in `lib/services/business_insights_service.dart`. Current Malaysia month is required. An optional immediately previous same-workspace month is eligible through local day 14. Each supplied snapshot needs complete sales coverage and at most 120 events. The code excludes unfinished today, reconciles reversal identity, and aggregates valid sales by menu and business day. At least 14 observed days and a latest observation within seven days are required. Missing dates are omitted. The average uses observations from the preceding seven calendar days and recursively appends predictions, using today's prediction internally. Regression uses OLS over elapsed calendar days and the available prefix, with nonnegative predictions. Forecast output is an unrounded double for tomorrow through day seven. Production compares models on the same expanding prefix over the final fraction after floor(0.8 ? observations), selects by MAE then RMSE, and leaves MAPE unavailable when any actual is zero.

## Dataset Qualification, Transformation and Ground Truth Preparation

The external package separates supported CSV write inputs from observation calendar, logical links, forecast splits and AI ground truth. The existing importer resolves real workspace identities after Owner review. Register ingredient rows first, then resolve dependent Menu links through the supported continuation, and confirm the historical period and registered Menu mapping before any authorized import. No synthetic Firestore IDs or receipts were created.

## Unified Dataset Preparation and Offline Validation

Existing Owner-only CSV imports retain preview, explicit confirmation, workspace-scoped row transactions, ingredient dependencies, partial import, the historical period guard and receipt-only recovery. The future unified workbook flow should reuse these contracts and process Ingredients, Menus and optional Historical Sales in dependency order. Catalog images are bundled developer-controlled assets resolved through verified name mappings and existing fallbacks. Users need no images in dataset uploads. Bundled image replacements become available through an updated build.

## Ground Truth Review and Controlled Baseline Pilot Preparation

Use verified canonical Owner and workspace episode for a separately approved isolated synthetic workspace. Register ingredients before dependent Menus and confirm the inclusive historical period only for the existing-business scenario. Keep receipt-only recovery and verify partial results. Worker current Malaysia-month business context and usable stock gates make the original February/March 2026 sales and dated expiry snapshots unsuitable as a later live snapshot without approved synthetic derivation. Preserve original dates and splits for offline statistics.

## Live Evaluation Dataset Alignment and Documentation Synchronization Preparation

For the reference date 2026-12-26 Asia/Kuala_Lumpur, the derivative shifts all sale and calendar dates by 286 days and stock expiries by 293 days relative to their own source reference. The closed ledger ends 2026-12-25, preserving event identities, intervals and amounts. Forecast December snapshots and current-month Business AI candidate inputs were qualified offline, with actual runtime workspace identities, coverage and receipts still gated.

## AI Baseline Evaluation

Frozen production forecast selection ran in an external offline harness on 12 original splits. Independent calendar-window and elapsed-day regression arithmetic matched the selected outputs. Worker invocation logs and Discover failure stages lack a complete correlated provider-attempt record across the three generation paths. A future pilot must reconcile actual dispatch and receipts before the next generation.

### Remaining baseline qualification

The frozen Worker exposes invocation logs. Discover failure-stage diagnostics are partial, and admission, quota and receipt state do not prove an outbound Groq attempt. The observed preflight events expose request, ray and trace identifiers without a correlated provider lifecycle. The application transport path allows at most one explicit provider fetch per generation when reached. Production stop controls still require evidence of actual dispatch and terminal outcome.

### Minimal provider observability

The existing REAL HTTP composition supplies a structured console sink. At the two existing Groq transport sites, an attempt records a UUID, UTC time and digests of workspace and ticket references. Transport terminal means HTTP headers received, abort before response, or rejected transport. It is separate from output rejection, successful quota commit and status-only recovery. The structured provider helper serves Smart Menu and Business AI. The REAL Fetch adapter uses manual redirects and the generation paths make at most one explicit transport call. Client Smart Cache remains outside Worker logging.

### Qualified production telemetry release

The production Worker now emits the approved transport observability events. Route preflights verified routing. End-to-end provider correlation remains pending.

### Historical sales Android acceptance

Android streams the selected content URI as bounded bytes into the Dart preview. The preview checks the period before decoding, then resolves registered workspace menus. `historical-period` currently uses the generic encoding notice. Confirmation and shared transactional admission are downstream. Saved imports recover from the local journal using status-only requests.

### Historical sales partial import

The coordinator serializes status then optional mutation per row. SQLite compare-and-set records dispatch before the mutation. A failed status request can interrupt progress before the next dispatch. Recovery reads receipts and local state, leaving rows with no receipt or local marker pending. Rows with a dispatch marker and no authoritative receipt remain uncertain. The historical guard and receipt commit with the ledger row.

### Historical sales recovery readiness

Saved import snapshots are scoped to the project, Owner UID, workspace and membership generation. The status-only run uses the saved manifest and operation identities. Explicit reconfirmation of an identical plan can submit rows without a dispatch marker. A changed manifest can select a different journal and is outside this recovery procedure.

### Interrupted import dismissal

The Dataset Import dialog disables Close and blocks back navigation while running. Its asynchronous execution clears the running state in finally when mounted. A completed, interrupted or rejected run enables Close, which pops the dialog route. Ingredient, menu and historical import share this implementation.

### Dataset import reliability investigation

At 23:14:39.042 Malaysia time, Worker 73 terminated a dataset status request with exceededCpu and HTTP 503. The status handler validates and sorts the entire manifest and derives identities before receipt observation. Per-stage CPU attribution is unavailable. The existing dialog owns the execution future and visible progress. Navigation-safe hide and reopen require a workspace-scoped session owner and cancellation checks before new admission and mutation dispatch.

### Dataset import session and status optimization

The workspace coordinator owns progress, error, authority revision and terminal acknowledgement. The dialog observes it. Cancellation gates the next mutation before send, leaves an in-flight request to settle and preserves uncertain markers. The historical status and row routes reuse strictly checked dates within one request, pin one business clock reading, and retain canonical sorting, digests, authorization and transaction checks.

### Dataset Import production deployment

The deployed Worker uses canonical per-request manifest validation with repeated date checks reused only within the request. Module, full binding metadata and runtime configuration matched the release gates. The locally qualified Android client owns import progress in the workspace coordinator and cooperatively stops future dispatch on cancellation. The corrected client has not been released.

### Consolidated AI evaluation readiness

Groq produces Discover recipes, Smart Menu requirements and advisory wording. Deterministic validators resolve ingredient identity, units and quantities, enforce stock and expiry, and map photos. Forecasting and exact sales, readiness, preparation and restock calculations remain deterministic or statistical. Provider-boundary telemetry is deployed, with real dispatch and terminal correlation still pending qualification.

### Discover retirement and Insights consolidation

Home now hosts BusinessInsightsPage in the existing Insights tab. The page reuses sales, forecasting and advisory services. Forecast exposes a read-only map of the observations already used by the statistical model. The former Home Discover route, Dashboard fallback route and Dashboard Discover cache preview are removed. Existing Dashboard forecast and sales deep links remain. Retain dormant SuggestionsPage and recipe widgets, secure AI transport and Worker issue/generate/status/history for older APKs and existing receipt compatibility. Shared Menu, Cook Now, recipe detail and photo consumers are preserved.

### Smart Menu baseline HTTP failure

Smart Menu uses an in-memory client ticket bound to the workspace, and a server-side ticket and receipt. Recovery observes the original ticket and may resume only a still-issued ticket through atomic admission. A successful result and shared success-quota increment commit atomically. The Android SQLite journals for sales and import are separate from the Smart Menu pending ticket.

### Groq request compatibility diagnosis

The shared Groq transport emits numeric upstream HTTP status for valid HTTP responses and a fixed status-derived category for failures. It does not read provider error bodies for telemetry. Smart Menu and Business AI share the structured builder. Retained recipe clients use the existing recipe builder.

### Controlled Groq compatibility repair

The shared structured Groq builder omits response_format for Smart Menu and Business AI V2. Legacy promotion and retained recipe generation continue using JSON Object Mode. Existing explicit JSON prompts, strict parsing, transport telemetry and atomic settlement remain in place.

### Groq compatibility production release

Worker 75 (9696384f-2344-4981-a3d8-d8282741463c) serves 100% under deployment ccc5a841-25fe-468a-acf6-db204c4bcdf9. Source checkpoint is 05fcc665f7f1f79b1729d5480a0560eecef380c3 and module SHA256 is 11C9C41AC97319B1C5A7B77177520004ADBD37E27405F9F6D2DF4CD5922AD900. Runtime parity, Firestore Rules readbacks and route preflights passed. Smart Menu and Business AI V2 omit response_format and retain strict output validation. Targeted backend qualification remains 42/42. Live application qualification remains pending within milestone 6 of the existing 12-milestone Master Plan. Release evidence: C:\Users\23000\AppData\Local\Temp\VELORA-Groq-Production-Handoff-05fcc665\evidence\Deploy-20261227-005917-611.

### Worker 75 Smart Menu delivery diagnosis

Smart Menu commits validated output and one success atomically, then runs a final bounded authenticated account check before responding. Baseline transport clears its in-memory pending ticket on a definitive post-dispatch 401. A secure recovery repair would retain the original ticket for authenticated status-only lookup.

### Smart Menu secure recovery and preparation terminology

After a post-dispatch 401, Smart Menu marks its existing in-memory ticket status-only. Recovery omits resumeIssued and cannot enter generation. The final Worker account check emits a privacy-safe stage and outcome, distinguishing lookup failure, deadline, rejected account and rejected token.

<!-- VELORA-SMART-MENU-RECOVERY-NATIVE-QUALIFICATION-20261227 -->

## Smart Menu recovery and Prepare native qualification


STATUS:
- Smart Menu secure result recovery is implemented and
  locally qualified.
- Registered-menu Prepare terminology is implemented
  and locally qualified.
- Production recovery and Android physical acceptance
  remain pending.
- The existing 12-milestone Master Plan remains unchanged.

MODIFY:
- lib/services/secure_ai_https_transport.dart retains the
  original ticket after a post-dispatch HTTP 401.
- Recovery uses authenticated status-only lookup without
  resumeIssued or another generation dispatch.
- functions/https/ai-http.mjs and
  functions/src/secure-groq-handler.js provide fixed,
  privacy-safe final account-check outcome categories.

REPLACE:
- Registered-menu display terminology:
  Menu Details, No menu photo, Prepare, Prepare Menu,
  Ready to prepare, Confirm & Prepare and ingredient
  quantity wording, including Malay equivalents.
- Internal identifiers and shared recipe terminology
  remain unchanged.

ADD:
- Regression coverage within existing test files.
- No new repository files, dependencies or infrastructure.

REMOVE / CANCEL:
- No files, workflows or additional scope removed
  or cancelled.

MERGE:
- Secure recovery and approved display terminology
  refinements are consolidated in one release batch.

KEEP / FULL LOCK:
- Groq-only architecture and existing quota settlement.
- Final account authorization and workspace isolation.
- Existing Business AI recovery contract.
- Inventory, Menu, Sales and SQLite recovery contracts.
- Card sizing, typography, spacing, layouts, animations,
  Light/Dark Mode and English/Malay behavior.
- Previous baseline APK and production Worker 75.

VERIFICATION:
- Backend regression: 453 reported passes.
- Smart Menu transport: 109 reported passes.
- Preparation terminology and quantity: 61 reported passes.
- Workspace Inventory: 261 reported passes.
- Total: 884 reported test passes.
- Static analysis and protected integrity passed.
- Evidence is the supplied native terminal report.
- These are local regression results, not proof of live
  production recovery or physical Android acceptance.

RISKS:
- The precise original final account-check failure
  remains unknown.
- Recovery of the incident ticket discarded by the old
  client remains unverified.
- Smartphone and tablet text fit and physical behavior
  remain pending acceptance.

RELEASE CONTROL:
- GitHub synchronization is authorized for this batch.
- Production activation and APK build require separate
  approval.
- No Firebase mutation or live AI generation authorized.


Architecture:
A dispatched Smart Menu ticket remains recoverable after
uncertain result delivery caused by HTTP 401.
Status-only recovery cannot initiate another generation.
Final account verification remains mandatory.
Business AI continues to use its existing recovery contract.
No new service, API, database or dependency is introduced.

ROLLBACK:
- Implementation backup: C:\Users\23000\AppData\Local\Temp\VELORA-SmartMenu-Recovery-20261227-011201-215
- Release preparation backup: C:\Users\23000\AppData\Local\Temp\VELORA-Consolidated-Release-20261227-012610-940
- Restore only the relevant verified scope.
- Never force-push or rewrite published history.

Static candidate inspection confirmed post-commit account verification and outcome reporting (`lookup-failed`, `lookup-deadline`, `account-rejected`, `token-rejected`, `verified`). The client ticket retention change belongs to the Android source. The original incident's account-check outcome and discarded-ticket recoverability remain unknown.

Android Gradle obtains release metadata from Flutter. The failed isolated build retained `flutter.versionCode=43` in `android/local.properties` despite the requested code 45. The corrected build aligns canonical `pubspec.yaml`, isolated Flutter properties and release arguments to code 45. Worker 76 serves the recovery backend.

Stage 1 verified the existing route from the menu editor through the bound ticket, Groq request, strict result validator and workspace-only matching. The client keeps the original post-dispatch HTTP 401 ticket for authenticated status-only recovery. Menu persistence and confirmed Prepare remain separate from generation and stock is not deducted by matching.

The editor filters deselected ingredients before sending the existing menu save payload. Prepare still validates the full registered recipe.

Subset requests add an explicit flag to the existing stock plan. SQLite persists the original request and recovery observes the bound receipt. Full-recipe requests retain their existing shape.

Business AI v2 builds bounded canonical monthly context and validates opaque recommendation references before binding settlement to the ticket. Forecasting runs separately in Dart using Moving Average and Linear Regression.

Smart Menu and Business AI V2 independently resolve to openai/gpt-oss-20b through the structured request builder. The retained legacy promotion branch also references that model. Dashboard recommendations and Sales Forecast are deterministic.

The retained 12-hour Discover preview key binds project, user, workspace, Owner, role, membership generation, business type and locale. Business AI stores pending receipt identity only. Original-ticket recovery checks canonical scope and request identity.

Read-only Stage 5 verification confirmed Worker 76 at 100% with the qualified module and 18 runtime bindings. Cloudflare configuration readback does not establish application membership or quota state.

Fresh live AI evaluation and comparative optimization are deferred. Preserve the pinned SM01 and BA01 inputs, authored ground truth, frozen configuration and approved protocol.

Reuse DatasetPreview and DatasetImportCoordinator after bounded workbook decoding, the existing Android document picker and SQLite receipt journal, and Worker row/status transactions. Current manifests separate ingredient/menu and historical sales plans. XLSX, export pagination and durable identity mapping require qualification. The existing archive package is transitive and does not provide the workbook contract.

The Android CSV bridge and existing manifest, journal and Worker row/status contracts are unchanged. Header routing happens before the full parser validates the selected CSV. New XLSX parsing must bound archive expansion before decoding and reject unsafe OOXML constructs.

The import manifest now carries a matched menu photoId only when present. Worker validation checks the existing catalog allowlist before admission. Existing receipt manifests retain their original shape.

Excel Plus 2.29.4 decodes XLSX through Archive ZIP decoding. An independent bounded OOXML preflight must verify actual expanded bytes, canonical entry paths and relationship targets before the workbook decoder runs.

The optional ingredient imageUrl uses the existing bundled reference namespace and a server allowlist generated from the catalog. The isolated OOXML prototype counts streamed expanded bytes before its structural XML checks.

The Dart probe counts actual inflater output and repackages checked parts before Excel Plus decoding. It does not yet prove complete OOXML namespace, relationship or typed-cell validation for production.

The isolated adoption probe binds workbook and worksheet XML namespaces and exact worksheet relationship types and restricts cell types. Production integration still needs package-wide relationship and typed-value validation. Plan workspace deletion against an explicit ownership and retention inventory, including local cache verification.

The Worker stores schemaVersion, cafeId, kind, namespace, externalId, fingerprint, createdId and createdAt under cafes/{cafeId}/dataset_source_records/{digest}. The binding, domain write and manifest receipt share one transaction. Existing client Rules deny direct access.

A mixed workbook cannot directly use the existing snapshot: it selects either the historical-sales manifest or the ingredient/menu manifest. Production integration requires a prevalidated multi-plan confirmation and receipt boundary.

Existing receipt status can return unknown for an unresolved menu ID. It does not authorize future writes. A mixed workbook needs a separate preflight over existing bindings and prospective dependencies, then per-row transaction revalidation.

Preserve Groq GPT-OSS 20B, deterministic forecasting, workspace-bound receipt recovery and the separate provider-attempt safeguard.

Worker 76 serves 100% traffic with 18 bindings and invocation logs enabled. Workspace authority, quota, pending ticket and correlated telemetry still require authenticated verification.

Use authorized Cloudflare observability and Groq Console readback for provider dispatch, terminal outcome and settlement correlation. No device debugging or credential sharing.

Match the evaluation workspace through the Owner UID mapping, active workspace and Owner membership records, including membership generation where applicable. Bind scenario provenance through the original workspace-scoped import receipts and the pinned input evidence.

<!-- END VELORA-SMART-MENU-RECOVERY-NATIVE-QUALIFICATION-20261227 -->

<!-- VELORA-SM01-CANDIDATE-BINDING -->
## SM01 Candidate Evaluation Workspace Binding

- APPROVED: VELORA Evaluation is the candidate SM01 evaluation workspace.
- This supersedes the requirement to recover original import-to-workspace linkage when that linkage is unavailable.
- The original pinned New Cafe dataset and evaluation evidence remain unchanged.
- Candidate binding is conditional on verified canonical workspace identity, active Owner authority, membership consistency, and comparison of current inventory and registered menus against the pinned dataset.
- Record all material dataset differences. Do not silently substitute evaluation inputs.
- Current usable stock, expiry, APK provenance, success allowance, provider-attempt headroom, pending-ticket state, cache and telemetry gates remain mandatory.
- SM01 remains BLOCKED until authenticated verification passes.
- Live dispatch requires separate explicit approval.
- BA01 historical receipt coverage remains separately gated.
- AI Feature Finalization remains current. Dataset Import & Export and Full Image Catalog Replacement remain on hold.
- Preserve the 12-milestone Master Plan.
- Pure PowerShell for audits and documentation; Codex Light for coding; Gradle for APK builds; manual physical testing; NO ADB.

For SM01, the fixed success window and Malaysia-day attempt records yielded 18/20 successes remaining and 16/20 provider-attempt headroom. Two Smart Menu payloads were stored as original-ticket receipts. Firestore records do not establish client ticket state or Cloudflare/Groq log availability.

In V45, Smart Menu status reads only inspect the original ticket and receipt. The client may follow an issued response with generation on the same ticket when resumeIssued was requested. The retained post-dispatch HTTP 401 path omits resumeIssued and performs status only. The editor reads only the pending menu name. It does not expose the in-memory ticket identifier or recovery mode.

Existing Worker lifecycle telemetry can correlate an observed server request with a receipt. Without an existing client-side reference or observed request, it cannot reveal which ticket a still-open V45 draft holds before the tap. The Cloudflare query returned a Smart Menu transport-terminal event with lifecycle and attempt references, establishing access to existing correlation telemetry.

BA01 readback verified workspace-scoped historical IDs, reservation and payload digests. A missing original receipt leaves a row unknown. Android journal evidence is needed to distinguish local rejected and pending states. Admin readback verifies canonical linkage while the Android Owner session remains a separate check.

Preserve exact matching and abstention, usable-stock checks, selected-only Flexible Prepare, deterministic Moving Average and Linear Regression, and eligibility-limited near-expiry ties. Reuse Groq-only validation, quota, Smart Cache and original-ticket recovery. Existing synthetic checks establish these behaviors only within their fixture scope.

The client snapshot selects a historical-sales manifest or an ingredient/menu manifest. The Worker status operation observes one row at a time and cannot establish whether a prospective menu and its transitive dependencies can be committed. Proposed preflight would resolve existing identities and classify prospective references, then pass a validated plan to existing per-row transactions. Only committed child receipts can turn prospective references into verified canonical bindings.

POST /dataset-import/preflight uses an authenticated read-only Owner transaction and returns the normalized graph digest, stable child operation keys and add, skip or review decisions. Existing row and status routes accept the same mixed graph and pinned child identities. Each write revalidates the graph, and sales referencing prospective menus require the original menu receipt. The existing SQLite journal stores the versioned confirmed manifest and child identities before dispatch and records original receipts and outcomes under the workspace and membership scope. Legacy CSV snapshots retain their format.

The compact prototype looked up 120 source bindings and 90 historical receipt documents, with another 120 canonical documents for catalog reuse. Owner and period checks add four point reads and one overlap query on an unreserved period. With at most 100 documents per batch, this projects eight read RPCs for new catalog and ten for reuse, excluding transaction setup, cleanup, authentication and mutation-specific reads. Current child mutations repeat whole-graph validation, so these read counts recur before each write. Keep original receipt recovery and the existing transaction boundary.

Moka Cafe uses source namespace moka-cafe-reference and ledger source moka-cafe-synthetic-pos. The 228 relationship rows become nested links and do not inflate the 565 combined graph rows. Encoded XML archive size is 32,741 bytes and expanded size is 243,253 bytes. The existing shaped JSON preflight and largest child are 94,474 and 94,679 bytes. The projected add and reused responses are 75,322 and 75,887 bytes. A new import has zero existing canonical references, and an identical re-import can resolve 120. The projected parent journal is 192,177 bytes in 55 chunks. These are local serialization results, without runtime or SQLite file-size qualification.

Compact wire version 1 uses positional catalog, relationship and sales records and abbreviated admission decisions. It expands into the legacy normalized graph before hashing and authorization. Journal version 2 pins this encoder against the original confirmed manifest. Version 1 journals retain verbose requests. Complete read-only validation remains in one transaction with batches of at most 100 documents. The 64 KiB request and response limits and 128 KiB decoded graph cap apply. Child mutations still revalidate the full graph, and historical writes remain ledger-only.

The coordinator restores the exact saved parent if a fresh identical preview changes only ADD decisions to SKIP and all child identities still match. It observes original receipts without rewriting the parent. A confirmed mixed execution conflict is durably recorded and halts later dispatch on execution or resume until the original outcome can be verified. Legacy CSV and the Actor and workspace checks remain unchanged.

Android uses its existing document intent and bounded stream read for both formats. Flutter verifies the selected format and validates the XLSX ZIP structure, expanded content and internal package relationships before Excel Plus decodes typed cells in an isolate. Selected sheets normalize through the existing catalog and ledger validators. The compact manifest supports catalog-only, historical-only and combined workbooks through the existing Owner preflight, row and status routes. SQLite journal version 2 pins the confirmed graph and original operation keys for recovery without the file. Version 1 CSV journals and legacy verbose requests retain their existing path.

For Production XLSX Export, the existing server-only Owner inventory read and cursor-based menu list can supply current stock and recipe data. The bounded monthly Insights API provides a coverage flag but lacks an export continuation and omits provenance from public sales events. Current source bindings are keyed by namespace, kind and external ID and the app has no complete authorized read projection for them. A read-only, paginated Owner projection and local save through the Android bridge require approval. Source bindings and receipt data stay behind the current trust boundary.

The Owner export route reads bounded pages of 12 with lookahead. The cursor binds the workspace membership episode, section, inclusive sales range, snapshot and receipt scope. Each request verifies current authority and reads from the same bounded Firestore read time. Catalog bindings and retained row receipts supply export provenance without exporting operation keys or actor identities. The Android document bridge creates a local XLSX through the system picker.
<!-- END VELORA-SM01-CANDIDATE-BINDING -->


### Unified Dataset Interface Refinement - 2026-12-28

Dataset interface terminology and menu visibility changed only at the Flutter presentation layer. Existing lifecycle handlers, import/export services, Owner authorization, SQLite recovery and backend contracts are retained.


### Owner-approved UI/UX APK Build Standard

After every completed and locally qualified UI/UX
refinement, build an Android release APK using the
existing Gradle release configuration.

Output:
C:\Users\23000\Downloads\Velora 1.0.apk

Preserve the existing package identity, internal
versioning policy, signing configuration and
approved build environment.

Back up and verify any previous output APK before
replacement. Verify package, version, signature
and SHA-256 of the new APK.

Use manual installation and physical acceptance.
Do not use ADB or USB debugging.

Every development command must state expected
results inside the app, outside the app and for
development progress.

Preserve all unrelated UI/UX and functionality.
Synchronize all eight existing project documents
within each approved development progress.

A qualified APK is not evidence of production
backend compatibility or physical acceptance.
Keep the existing Gradle release and signing architecture. No package or infrastructure change is authorized.


### Contextual Menu Recovery

MODIFY: Menu recovery visibility uses the existing
WorkspaceMenuJournal.pending() read-only contract.

The recovery action is hidden after a confirmed empty
journal read. Loading, failed or uncertain reads retain
recovery access. Existing mutation, receipt, SQLite
and authorization contracts are unchanged.

The normal-state Inventory UI regression and scoped
analysis passed. Dedicated pending, restart, journal
failure and authority-change visibility qualification
remain required before final qualification.

Owner decision: Physical UI/UX Acceptance is deferred
until development is complete. Do not interrupt
development for intermediate manual acceptance.

KEEP: Existing Gradle release build requirement and
C:\Users\23000\Downloads\Velora 1.0.apk output.

All unrelated UI/UX and functionality remain locked.
No production deployment or GitHub push performed.
Presentation reads the existing scoped journal; no recovery schema or transport change.


### Owner-approved AI Evaluation Priority - 2026-12-28

Complete Milestone 08 Unified Dataset Import and Export
Refinement before resuming the outstanding AI evaluation.

Then prioritize Milestone 06 AI Baseline Evaluation and
Milestone 07 AI Optimization and Comparative Evaluation.

Offline qualification is retained. Live evaluation,
measured AI accuracy, response time and comparative
improvement remain outstanding until verified.

Milestone 09 Full Image Catalog Replacement remains
on hold until the AI evaluation milestones are completed
and the Owner approves its continuation.

Continue with Final System Qualification and Cleanup,
Final APK and Physical Acceptance, and Final FYP Handover.

Intermediate physical UI/UX acceptance remains deferred.
Controlled live AI evaluation is a separate requirement.

Keep the existing Groq architecture. Do not introduce
new features, providers or speculative optimization.

After qualified UI/UX changes, use the existing Gradle
release configuration and output Velora 1.0.apk.

FULL LOCK all unrelated UI/UX and functionality.
Existing journal, recovery transport and Groq architecture remain unchanged.


### Contextual Menu Recovery - Transaction Accounting Qualification

Confirmed defect:
The previous build-time recovery visibility could hide
a newly created durable pending Menu operation.

REPLACE:
Stale build-time visibility with a fresh journal read
before opening Menu options.

MODIFY:
Reconcile existing Dataset Download and XLSX Import
tests with actual popup interaction.

Confirmed fixture discrepancy:
The expanded recovery test intentionally claims one
pending journal record and explicitly clears it after
simulated resolution. Each contributes one fixture
transaction.

ADD:
Separate transaction assertions for fixture claim,
reconstructed journal visibility, fixture resolution
and remaining recovery visibility checks.

VERIFICATION:
Original application transaction expectations remain
Owner 10 and Staff 0. The complete fixture expectation
is Owner 12 and Staff 0, accounting for exactly two
deliberate Owner journal writes.

Recovery visibility checks contribute zero extra
transactions in the tested fixture scenarios.

Scoped Flutter analysis and complete Inventory widget
regression passed.

KEEP:
Existing Menu action handlers, Owner authorization,
workspace isolation, SQLite journal, original receipt
recovery and no-mutation-replay contract.

KEEP:
Dataset import/export functionality and all unrelated
UI/UX, functionality, dependencies and architecture.

LIMITATIONS:
Journal reconstruction and simulated resolution are
isolated fixture evidence, not physical Android restart
or production recovery verification.

Dedicated concurrent popup opening and in-flight
authority transition remain pending qualification.

No backend deployment, Firebase mutation, GitHub push
or APK build performed.

Intermediate physical UI/UX acceptance remains deferred.

NEXT:
Complete outstanding contextual recovery qualification,
Final Dataset Qualification and consolidated Gradle
release build using Velora 1.0.apk.

Outstanding Milestones 06 and 07 must be completed
before approved Milestone 09.

FULL LOCK all unrelated UI/UX and functionality.


### Unified Dataset - Consolidated Local Qualification

KEEP:
Previously qualified contextual recovery implementation
and explicit transaction accounting.

Owner application commits remain 10, with two deliberate
journal fixture commits. Staff commits remain zero.

VERIFICATION:
Affected Flutter analysis, consolidated Dataset and
recovery regression, and existing backend test suite
passed during this qualification.

The approved MokaCafe_Dataset.xlsx and retained V45 APK
remain unchanged.

KEEP:
Unified CSV/XLSX import, durable source identity,
ADD/SKIP/REVIEW/KEEP reconciliation, current stock
preservation, ledger-only historical sales, XLSX export,
workspace isolation, SQLite recovery and original receipts.

LIMITATIONS:
Dedicated concurrent popup opening and in-flight authority
transition behavioural coverage require confirmation.
Passing existing tests alone does not close these gaps.

Production Worker compatibility, live Dataset execution,
physical Android document saving and SQLite restart
acceptance remain unverified.

APK release gate remains pending dedicated recovery
coverage. Existing Gradle release configuration and
Velora 1.0.apk output standard remain mandatory.

No production deployment, Firebase mutation, Groq request,
GitHub commit or push performed.

Intermediate physical UI/UX acceptance remains deferred.

Complete outstanding AI Milestones 06 and 07 before
approved Milestone 09.

FULL LOCK all unrelated UI/UX and functionality.


### Unified Dataset - Interrupted Codex Qualification

The interrupted Codex source changes were preserved.

MODIFY:
lib/screens/inventory/inventory_page.dart
test/inventory_secure_edit_test.dart
test/platform_journal_store_test.dart

The candidate includes concurrent popup protection
and additional recovery lifecycle test coverage.

VERIFICATION:
Scoped Flutter analysis, affected Inventory and
platform journal tests, shared Worker application
tests and shared Firestore store tests passed.

The previous 714-test qualification remains historical
evidence for the unchanged components.

The approved Moka workbook and previous V45 APK
remain unchanged.

KEEP:
Existing Dataset functionality, workspace isolation,
Owner and Staff permissions, SQLite journal recovery,
original receipts and unrelated UI/UX.

LIMITATIONS:
Review the exact new behavioural assertions before
declaring all concurrency and authority gates closed.

APK build, production deployment, GitHub synchronization
and physical Android acceptance remain pending.

No LLM training or fine-tuning performed.
Existing Groq architecture remains unchanged.

FULL LOCK all unrelated UI/UX and functionality.


### Unified Dataset - Verified Local APK

STATUS:
Local Dataset implementation, contextual recovery
qualification and APK verification passed.

VERIFICATION:
Affected Flutter regression: 140/140 PASS.
Shared Worker and Firestore regression: 439/439 PASS.
Scoped Flutter analysis: zero issues.
Gradle assembleRelease: exit code 0.
989 protected source hashes matched.
Previous regression evidence retained without double counting.

ADD:
Verified local APK: C:\Users\23000\Downloads\Velora 1.0.apk
Package: com.example.velora
Version: 1.0.0+45
Size: 71656397 bytes
APK SHA256: A1444DB38B03EBF98BAC99CB1F74511E98F008DE419CCAD21EAF0DEF6D40C7C9
Signing certificate SHA256: D34D110BA42EB61D5A3643A9E8A9AC49E148E0074AB13268401564498ABB403D

SIGNING:
APK Signature Scheme v2 verified.
Exactly one signer.
Existing signing certificate continuity verified.
Certificate DN identifies Android Debug signing.
Release build is not marked application-debuggable.

Existing signing identity retained for local candidate
compatibility. Production signing policy requires
explicit review before final release.

REPLACE:
Incorrect certificate extraction format replaced
in the external verification command.
Actual V2 Signer certificate output supported.

KEEP:
Existing successful APK build reused without rebuilding.
All application source, approved UI/UX, functionality,
Gradle configuration, Groq architecture, previous V45 APK
and approved Moka workbook preserved.

LIMITATIONS:
Latest Dataset Worker deployment remains pending.
Production API compatibility, physical Android saving,
restart recovery and smartphone/tablet acceptance pending.

This is a locally qualified APK candidate, not the
final production-qualified FYP release.

No application source modification, Firebase mutation,
production deployment, GitHub commit or push,
LLM training or fine-tuning performed.

NEXT:
Authorized deployment and GitHub synchronization.
Outstanding AI evaluation milestones 06 and 07
before approved Milestone 09.

ROLLBACK:
C:\Users\23000\AppData\Local\Temp\VELORA-Final-APK-Publication-20261228-023314-791

FULL LOCK all unrelated UI/UX and functionality.


### Unified Dataset Production Deployment

STATUS:
Unified Dataset implementation, local qualification,
APK qualification and production REST API deployment
completed. Live functional and physical acceptance
remain pending.

PRODUCTION:
Worker: rest-api
Environment: real
Previous version: fc64541e-df75-4f79-8a73-df96301fe357
Active version: 36020fdc-1f2d-4a20-a72f-957daba75c23
Allocation: 100 percent.
Wrangler: 4.100.0
Configuration preserved.
18 binding names and non-secret metadata verified.
Four existing secret binding names and types retained.

VERIFICATION:
Existing 140 Flutter and 439 backend regression results
retained. No redundant regression or APK rebuild.
989 protected source hashes matched.

APK:
C:\Users\23000\Downloads\Velora 1.0.apk
Version: 1.0.0+45
Package: com.example.velora
SHA256: A1444DB38B03EBF98BAC99CB1F74511E98F008DE419CCAD21EAF0DEF6D40C7C9

MODIFY:
Production REST API deployment and documentation.

ADD:
Verified production deployment evidence.

REPLACE:
Previous active REST API Worker version.

REMOVE / CANCEL / MERGE:
No application scope changes.

KEEP:
All approved UI/UX, functionality, dependencies,
Groq-only architecture, workspace isolation,
Firebase data, Firebase Rules, SQLite recovery
and existing signing identity.

DEFER:
Legacy DeepSeek and Gemini secret cleanup until
Milestone 10 dependency verification and approval.
Their presence does not establish active provider use.

LIMITATIONS:
Live import/export, Android document saving,
physical restart recovery, smartphone/tablet
acceptance and final signing review remain pending.
Secret values were not independently verified.
No Firebase data mutation or live AI generation
was requested or performed by this release command.

NEXT:
Outstanding Milestone 06 AI Baseline Evaluation
and Milestone 07 AI Optimization and Comparative
Evaluation before Milestone 09.

ROLLBACK:
Previous Worker: fc64541e-df75-4f79-8a73-df96301fe357
Previous Git baseline: 4c13055955f854740d7383390c035baf014fe839
Evidence and backup: C:\Users\23000\AppData\Local\Temp\VELORA-Unified-Dataset-Production-20261228-023629-715

FULL LOCK all unrelated UI/UX and functionality.

### AI Baseline and Comparative Evaluation - current

The frozen source configuration uses Groq openai/gpt-oss-20b for Smart Menu and Business AI, temperature 0.2, low reasoning effort, excluded reasoning output, a 1,024 completion-token limit and strict parsed-output validation. Preserve the fixed 24-hour workspace limit of 20 committed successes and separate Malaysia-day provider attempt controls. Cache and original-receipt outcomes receive distinct evidence classifications.

### Android Insights availability repair

HomePage composes the shared Business Insights service only when the release enables VELORA_BUSINESS_INSIGHTS_ENABLED and the existing REAL origin, Firebase project and workspace authority checks pass. That service also supports Workspace Menu and Dataset. Release checks should inspect the actual AOT route content for each ABI in addition to package and signer metadata.

## Insights Packaging Repair - Owner Acceptance

Checkpoint: 2026-12-28 03:21:26 +08:00

- STATUS: Packaging repair locally qualified and focused smartphone acceptance approved by Owner.
- ROOT CAUSE: Previous APK omitted compiled Insights, Menu and Dataset routes, as reported by the packaging diagnosis.
- REPLACE: Previous Downloads APK with the accepted rebuilt candidate.
- KEEP: Identical application source, dependencies, approved UI/UX and functionality.
- ADD: Owner-confirmed six focused Android acceptance checks.
- VERIFIED: Insights availability, Business Insights, Sales Forecast, Business AI entry point, Menu availability and Dataset entry points.
- QUALIFICATION: Two focused Flutter tests and three Worker Insights checks previously passed; 989 protected hashes previously matched.
- APK: C:\Users\23000\Downloads\Velora 1.0.apk
- PACKAGE: com.example.velora
- VERSION: 1.0.0+45
- SHA256: 604FEDFB59180D592F27A926C068BE3B58161ECE9B46EDE7C1C17A77DD2DA301
- SIGNER SHA256: D34D110BA42EB61D5A3643A9E8A9AC49E148E0074AB13268401564498ABB403D
- SIGNING: Existing Android Debug signing identity; final production signing review remains pending.
- BACKEND: Worker 36020fdc-1f2d-4a20-a72f-957daba75c23 unchanged by this repair.
- FIREBASE: No data mutation.
- REMOVE / CANCEL / MERGE: None.
- LOCK: Accepted packaging repair and all unrelated UI/UX and functionality.
- DEFER: Final tablet acceptance, complete Dataset live acceptance, live AI baseline and comparative evaluation.
- AI: Milestone 06 remains pending live qualification; Milestone 07 remains gated on valid baseline evidence.
- NEXT: Outstanding Milestones 06 and 07 before Milestone 09.
- ROLLBACK: C:\Users\23000\AppData\Local\Temp\VELORA-Insights-Acceptance-20261228-032124-689

Focused acceptance does not establish measured AI accuracy,
live Dataset round-trip qualification or final system acceptance.
No additional regression, deployment or APK rebuild was performed.

### Milestone 06 live eligibility - 28 December 2026

For baseline evidence, read existing point and query data through the authorized Firebase administrative session and attribute Android Owner continuity separately. Original historical receipt verification uses the original canonical menu and payload identity. A current active menu with the same display name does not bind historic sales to it. Existing quota, provider-attempt, cache and ticket contracts are preserved.

### Smart Menu result delivery repair

The Android Smart Menu transport owns the original ticket while Find Match is in flight. After an uncertain transport failure, one existing status call can surface a committed result without the resumeIssued option. The same session fence, authority revision, strict result parser and draft stale-response check continue to apply. Current matching still uses the existing trusted inventory and deterministic canonical identities.

## Smart Menu Single-Action Simplification

Previous implementation exposed different visible labels for generation and pending-result recovery.

Current implementation uses Find Match / Cari Padanan in both states, preserving the existing state-dependent handlers.

Affected application file: lib/screens/inventory/inventory_page.dart.

Internal ticket recovery, secure transport, Groq dispatch, Smart Cache, quota accounting, Firestore and SQLite contracts remain unchanged.

The Owner approved all eight initial R2 physical checks. Final smartphone and tablet release acceptance and live ticket-to-provider correlation remain open. R2 reused the archived REAL Android release arguments. Android Build Tools 37.0.0 verified the v2 signature and printed the certificate digest on stdout under V2 Signer. Verification compared the complete normalized signer sets.

The active quota allows 20 committed successes per workspace over a fixed 24-hour window from the first success. A separate 20-attempt Malaysia-day limit and issuance safeguards apply. Receipt reads do not dispatch or charge again.

REAL Worker provider logs emit groq-dispatch-initiated, groq-transport-terminal and groq-success-committed. Cloudflare event payloads expose source.event, source.feature, source.lifecycleRef, source.attemptRef and source.timestamp. Filter the API by event and lifecycleRef without the source prefix, and by $metadata.service and $workers.scriptVersion.id. Join the SHA-256 hex of UTF-8 JSON ["groq-lifecycle",ticketId] to lifecycleRef, dispatch to terminal by attemptRef, and the invocation by $metadata.requestId. Query bounds are Unix milliseconds in UTC, source.timestamp is ISO UTC, and MYT is UTC+08. Persisted invocation and Worker logs are enabled at 100% configured sampling, with traces disabled. Logs are best-effort.

The controlled SM01 readback captures the original-ticket reference set, inventory and registered menu fingerprints, plus both quota counters. The approved run captured those pre-action values at 11:27:41 MYT. Reconcile them against the correlated Worker events and original receipt after the Android action.

## Milestone 06 consolidated baseline

The consolidated baseline readback corroborated the active Worker request settings: Groq openai/gpt-oss-20b, temperature 0.2, low reasoning, excluded reasoning output and 1,024 completion tokens for Smart Menu and Business AI v2. These two routes omit response_format and retain strict JSON parsers. The retained recipe compatibility path uses JSON-object mode and 4,096 completion tokens. Discover Smart Cache remains a 12-hour compatibility path. Current Smart Menu and Business AI recovery uses the original ticket. The 20-success workspace window starts at the first commit, while the separate 20-attempt day resets at Malaysia midnight.

M07A verified businessDemandForecasts in lib/services/business_insights_service.dart. It requires at least 14 observations with recent, complete coverage. It selects by expanding one-step validation over the final 20% of observed days, then MAE, RMSE and Moving Average on a full tie. House Latte Moving Average won validation MAE at all three frozen origins with 4, 6 and 7 validation targets. Regression had lower MAE on their separate seven-day holdouts. This is an observed ranking difference across horizons, with no implementation defect demonstrated. Dashboard and Insights continue consuming the same forecast output. Smart Prepare, Smart Restock and other existing consumers remain preserved.

SM01 point-in-time inventory comparison uses canonical ordering of typed Firestore fields and compares document versions. All ten complete records matched at the two recorded timestamps. The prior unordered JSON field representation changed its digest when the key order changed. Offline BA03 route checks verified Staff denial before evidence reads and Owner withholding when sales coverage is incomplete, with no ticket, outbound call or write.

SM01 reconciliation joins the trusted workspace digest and original ticket lifecycle reference before attributing invocation, dispatch, transport, validation or receipt events. A same-window post-commit HTTP 401 lifecycle with a different workspace digest was excluded.

Smart Menu previously reconciled selected transport failures automatically and deferred pending or post-dispatch HTTP 401 responses to another Find Match interaction. The scoped transport now observes the original ticket once on these paths and on uncertain provider timeout, with resumeIssued omitted. A post-dispatch 401 retains a status-only binding. Session, revision, draft, receipt validation and explicit same-ticket admission safeguards remain. Smart Menu pending state retains its existing in-memory session scope. SQLite mutation recovery is separate.

Post-repair qualification must fingerprint the local candidate and retain the existing app package, signing continuity, real runtime configuration and session/receipt contracts. Live correlation requires the candidate APK identity, canonical workspace, original ticket lifecycle reference, transport attempt reference and Worker invocation. Measure Android action-to-result separately from provider transport and mark automatic recovery unobserved when the result returns directly.

SM01-R1 was built with the recorded REAL release arguments from an isolated hash-verified copy of the current checkout, including the already-qualified uncommitted Smart Menu repair. Repair source and targeted tests matched the retained qualification copy. Compiled repair markers passed in armeabi-v7a, arm64-v8a and x86_64. The APK package, signer, version code and Android compatibility declarations match accepted R2.

Menu Details previously compared a captured map by object identity against a refreshed catalog. Details and the editor now use the confirmed menu ID, version and state, and observe completed catalog reads. Refresh start leaves the last confirmed rows available to the open route. The editor and nested photo picker retain the active Owner, captured workspace revision and exact coordinator guard. Save Menu retains its expected-version transaction check.

Android main awaits Firebase initialization before runApp. The isolated evaluation build skipped Flutter plugin preparation and lacked GeneratedPluginRegistrant.java. Accepted R2 DEX contains Firebase Core, Firebase Auth and SharedPreferences markers absent from the evaluation DEX. Both artifacts contain the same Flutter asset path set. Startup and authentication source were preserved.

Build 46 startup packaging evidence is retained separately from the earlier evaluation APK. The SM01-R1 preflight compared typed canonical item IDs, names, quantities, units and expiry. Current Worker deployment verification remains open after the PowerShell Cloudflare request returned HTTP 403.

The current Smart Menu matcher normalizes exact ingredient names and reviewed aliases, requires a unique canonical inventory identity and compatible unit family, and separates unmatched rows from linked IDs. The editor applies validated links and preserves unresolved rows for Owner review. The offline replay linked Chicken Breast 150 g, Bread Slices 2 pcs and Lettuce Leaves 30 g against the frozen Evaluation inventory.

### Insights UI/UX refinement R3 - 2026-12-28 13:43:47

- MODIFY: Existing monthly revenue chart presentation.
- REPLACE: Revenue bars with a line chart and selectable points using the existing custom painter.
- Reason: Improve readability of recorded monthly sales trends without introducing new dependencies.
- KEEP: Actual revenue values, date gaps, zero and negative revenue, date selection, responsive layout and existing theme.
- REMOVE: Inventory Movements from the main Insights Sales presentation only.
- Reason: Reduce repeated information and visual clutter in the main Sales page.
- KEEP: Both existing secondary movement presentation references, inventory records, stock history and backend aggregation.
- MODIFY: English/Malay insufficient-data forecast guidance now explains the 14-day sales requirement and seven-day demand estimate.
- KEEP: Existing forecast message prefixes and widget test assertions.
- LOCK: Forecast algorithms, eligibility rules, sales calculations, Business AI, Dashboard, Inventory, Smart Menu, authorization and workspace isolation.
- ADD/CANCEL/MERGE: None.
- Affected source: lib/screens/suggestions/business_insights_page.dart
- Verification: Scoped static analysis and existing Insights regression suite passed.
- Previous attempt: 68 passed and 6 failed because the revised forecast wording removed text expected by existing widget tests. Scoped rollback verified 7/7.
- Resolution: Preserve existing bilingual insufficient-data prefixes while improving the explanatory text. No test assertions weakened or removed.
- Risk: Android visual acceptance and actual secondary movement access remain pending.
- Build 46 retained. No APK rebuild, live generation, Firebase mutation or backend deployment.
- Milestone 06 remains ACTIVE and PARTIAL. Existing frozen evaluation evidence and outstanding live qualification requirements remain unchanged.
- GitHub synchronization pending authorization.
- Rollback: C:\Users\23000\AppData\Local\Temp\VELORA-Insights-UI-20261228-134021

### Business AI single-action refinement - 2026-12-28 13:48:29

- MODIFY: Business AI recommendation interaction.
- REMOVE: Separate Check original result button.
- MERGE: Generation and original-ticket recovery into the existing primary action.
- ADD: One bounded status-only check when the initial generation returns pending.
- KEEP: Existing promotion journal, ticket identity, result validation, workspace isolation, Owner authorization, duplicate request protection and quota rules.
- KEEP: No automatic retry of quota-rejected generation.
- KEEP: Existing service, REST endpoints, Groq configuration, Firebase and backend architecture.
- MODIFY: Existing widget test interaction contract for single-action delivery.
- KEEP: Provider action sequence, malformed-result, quota, stale-response and authority assertions.
- Test limitation: Replacement-workspace UI test confirms no automatic dispatch or stale result display; explicit empty-journal recovery interaction is no longer exposed by the UI.
- Affected files: lib/screens/suggestions/business_insights_page.dart and test/ai_insights_scoped_test.dart
- Verification: Scoped analysis and existing Insights regression suite passed.
- LOCK: Insights R3 line chart, Forecast algorithms, Sales, Inventory, Dashboard, Smart Menu and unrelated functionality.
- Milestone 06 remains ACTIVE and PARTIAL.
- Pending: Android acceptance, live AI qualification and independent review.
- No APK rebuild, live provider call, Firebase mutation, deployment, commit or push.
- Rollback: C:\Users\23000\AppData\Local\Temp\VELORA-Business-AI-Single-Action-20261228-134806-877

## M06 Consolidated Checkpoint - 2026-12-28 14:21 MYT

- KEEP existing Flutter, Firebase, Firestore, Cloudflare Workers,
  Groq, SQLite and Shared Preferences architecture.
- No architecture or security changes in this checkpoint.
- Smart Menu automatic matching and quantity/unit handling
  passed reported functional acceptance.
- Business AI single-action refinement reuses the existing
  journal and recovery contract; backend unchanged.
- Forecast model selection remains KEEP and LOCK.
- Cloudflare rest-api deployment metadata and live tail access
  were verified; historical telemetry query returned HTTP 403.
- Legacy Gemini and DeepSeek secret bindings were observed.
  Binding presence does not establish active provider usage.
  Cleanup remains subject to approval and dependency verification.

Home now constructs the compatible Business Insights service for an attached cache-readable workspace, independent of transient online authority. Requests still require the exact current workspace, verified Firebase user, matching session and active authority. Inventory keeps the tab shell during Limited Offline Mode, clears protected menu rows and fences outstanding requests on suspension, and reloads the selected Menu tab after revalidation. The Insights page retains its existing authority listener and reload path.

Server quota resetAt is authoritative. Removed lib/logic/ai_reset_helper.dart, which only had a self-test and reflected a retired local-calendar quota. Keep historical provider labels in recipe/history parsers, the inert legacy recipe service tested for fail-closed compatibility, standalone inventory compatibility, and Groq-only production dispatch. The reset plan includes nested records, account and workspace references, avatars and local recovery dependencies.

The reset inventory includes typed Firestore paths and descendants, UID-keyed profiles and avatars, canonical memberships, invitation references, stock and sales ledgers, dataset rows, AI tickets/receipts and usage. Account-specific preferences and SQLite journals are handled only after settlement or verified preservation. Preserve Firestore Rules, indexes, infrastructure, bundled catalogs and providers.

Auth restoration configuration and the typed Firestore snapshot are protected by local DPAPI and passed byte round-trip checks. Local decryption is separate from portable recovery and isolated restoration. Invite rate records carry count and time with no direct owner reference. Keep those counters. Retain original account, workspace and AI receipt links for evaluation.

The missing-ingredient dropdown previously excluded every inventory ID already in the draft. Adding a compatible ingredient manually first left the AI row unresolved and blocked Save Menu. The dropdown now permits explicit association to an eligible existing row, preserves its quantity and unit, prevents conflicting associations and clears links when a draft row is removed. The existing authority, validation and mutation gates remain.

Verified evolution: broader ingredient aliases gave way to reviewed exact identities, ambiguity abstention and exact unit conversion. Smart Menu and Business AI use one action and bounded original-ticket observation in current source. The receipt identity, authorization, atomic quota and duplicate-dispatch protections remain. Prior manual continuation and current bounded observation have no matched production latency or success-rate comparison. Forecast selection remains unchanged after M07A.

No repository artifact was removed in this batch. Existing generated-cache ignore rules remain. The restricted reset snapshot is locally decryptable with original typed records and Auth configuration. Portable recovery and isolated restoration are separate unverified gates.

### M10 final Firebase reset gates

Restore rehearsal uses the existing typed snapshot and exact-ID manifest. Re-encrypt the package for an independently held recovery key within an approved environment. In an empty isolated Firebase project, import Auth with original UIDs and supported source hash parameters, and restore typed Firestore fields and nested paths using create-only writes. Rebase only verified project-local reference values. Compare exact IDs, canonical typed fields and linked data, and verify authorized test sign-in against the isolated project.

Production cleanup is limited to approved exact application record IDs in `velora-73222`. The target project, catalogs, seven security counters, configuration, Rules, indexes and integrations are retained. The restoration rehearsal remains blocked by the current project-access boundary.

### M10 Workspace-Only Cleanup

Workspace cleanup removes only verified workspace descendants and bound top-level records. Preserve account records and user-level limits. Delete eligible descendants and workspace-bound references before workspace parents under a writer freeze, using Firestore version preconditions. Use the existing workspace-creation authorization contract for post-cleanup acceptance.

### M10 Selective Cleanup — Retain cafe alip

The selective manifest excludes the canonical cafe alip workspace, its descendants and linked mappings, invitations, AI records and account dependencies. Delete only independently verified records for the other workspaces, with descendants and bound references before parents and eligible Auth identities last after cross-workspace dependency checks.

### M10 Selective Cleanup Phase 1

No supported writer-freeze control covering all four production writer paths was verified. The authenticated pinned cafe alip document read matched the exact project and path and reported active. Prepare the scope only after the freeze has been applied and verified.

### M10 Temporary Freeze Control Preflight

Production project IAM includes privileged service identities and a project Owner. Firestore Rules alone cannot fence privileged writers. The deployed rest-api Worker has workers.dev enabled, an admission Durable Object and a Google token-source binding. A subdomain setting controls ingress and is insufficient evidence of in-flight completion.

### M10 Approved Maintenance Downtime

Read-only IAM capability checks confirmed reversible disable and enable permissions for three identified service writers and an independent cleanup Owner. Project IAM policy has no explicit Data Write audit configuration for Firestore, Datastore or Identity Toolkit. A service-account fence addresses credential use, while already accepted operations require separate settlement evidence.

### M09 current development sequence

M09 preserves the inventory catalog item ID and reserved bundled reference, plus recipe schema v1, filename-based photo IDs and normalized titles and aliases. Inventory, Menu, Discover and Business Insights consumers keep their existing rendering and fallbacks. Automated Firebase deletion, writer-freeze and maintenance workflows are retired from active development. Manual Firebase cleanup remains outside the development architecture.

### M08 Dataset Import Compatibility

The Moka XLSX package resolves internal worksheet relationships, uses inline text and numeric cells, and reaches the existing receipt-backed historical-sales planning path. The legacy VELORA workbook is stopped by the ZIP part allowlist before worksheet normalization. Keep the package, reference and admission guards.

### M08 Dataset Portability and Import Reliability

Portable plans resolve local references against their imported rows or the destination workspace snapshot. The authenticated destination controls admission, record lookup, duplicate decisions, row operations and receipts. The versioned export path keeps its original workspace check. This refinement changes preview validation and confirmation only. Production backend, workspace bindings and SQLite recovery are unchanged.

### Historical M09 ingredient and Menu image implementation

The Menu Editor, Grid and Details resolve bundled defaults through the existing recipe catalog. Save persists an allowed catalog photo ID or null through the existing mutation path. Existing stored choices remain for an unchanged name. The profile picker and thumbnail processor are reusable, but avatar storage is self-only and keyed by UID, while the Menu photo field is catalog-only. Future custom storage requires private cafe/menu scoping, Owner writes, authorized Staff reads and versioned, receipt-backed reference publication.

### M09 Completion and Build 48 Provenance

Add Item reuses the ingredient photo renderer in automatic-only mode and persists the existing exact catalog lookup. Edit Item retains its existing actions. Private menu upload still requires workspace and menu scoped binary storage plus a versioned opaque reference on the existing receipt-backed mutation path. The profile avatar mechanism and catalog-only menu field cannot provide authorized cross-device sharing.


<!-- VELORA-B48-R2-CHECKPOINT-20261228 -->
## M09 Image Architecture and Build 48 R2 Checkpoint

Automatic ingredient and menu image management is locally qualified.

- Ingredient registration uses existing catalog matching.
- Add Item and Smart Menu ingredient registration no longer require manual photo selection.
- Existing Edit Item photo controls remain available.
- Menu Editor uses automatic recipe catalog defaults.
- Existing placeholders remain available for unmatched menus.
- Menu image selection is optional for otherwise valid menu saves.
- Existing 183 ingredient and 94 recipe photos are preserved.

Private custom menu images remain unimplemented.

The storage preflight established that the existing profile picker and compressor are reusable, while avatar bytes are stored in self-only Firestore documents under profile_avatars/{uid}.

The existing menu coordinator supports canonical creation, expected-version checks, idempotency and receipt recovery, but has no private image publication contract.

A Firebase bucket reference exists. No Firebase Storage dependency or checked-in Storage Rules were established by the preflight. The Worker has no configured R2 bucket binding. Live bucket availability was not verified.

Custom menu images require a separately approved private object store, workspace/menu isolation, Owner-only writes, authorized active-member reads, versioned publication and safe recovery.

No storage provider was introduced or deployed. Existing avatar permissions, dataset isolation, mutation security and backend architecture remain unchanged.

Build 48 R2 used the latest local working tree and the established production Dart defines. All 996 protected source entries remained unchanged during compilation.
<!-- END-VELORA-B48-R2-CHECKPOINT-20261228 -->

### M08B Dataset Import Simplification

The existing XLSX decoder maps compatible worksheet and header names to canonical names and validates internal worksheet table relationships. It still rejects formulas and external content. Inventory derives a deterministic file namespace with the existing Android digest provider and computes inclusive sales dates from supplied rows. Workbook imports keep compact admission, dependency order and workspace-scoped row receipts. Destination ingredients and menus resolve during preflight and commit. Existing journals retain their original manifests. Files with different bytes receive different namespaces and remain subject to existing name, identity and sales-period guards. Workspace-bound export verification retains its existing path.

<!-- VELORA-M06A-SMART-MENU-CLOSURE-20261228 -->

### M06A - Simplified Smart Menu Evaluation Closure

Decision checkpoint: 28 December 2026.
Owner approval: M06A simplified evaluation scope.

This checkpoint supersedes earlier Smart Menu evaluation
closure requirements only where explicitly stated.
Historical plans, case assignments and evidence remain retained.

- KEEP SM01 deterministic evidence: 3/3 canonical links
  and exact per-serving quantities. Bread 2 pcs,
  chicken 100 g and lettuce 20 g. Yield three requires
  6 pcs, 300 g and 60 g.
- KEEP SM02 objective evidence: one exact bilingual link,
  precision/recall/F1 1.00, zero false links, three correct
  abstentions and exact quantity of 1 pcs.
- REPLACE the unresolved original SM03 overlay with revised
  case SM03-R: retained Milk 150 ml ambiguity, absence and
  incompatible piece-unit fixtures, 3/3 correct abstentions.
  Preserve the held-out assignment.
- REPLACE the unresolved original SM04 overlay with revised
  case SM04-R: retained Milk 150 ml to Susu 0.15 L exact
  match and incompatible piece-unit abstention, 2/2 correct
  decisions. Preserve the development assignment.
- Revised fixtures are supplementary historical evidence
  adopted under the revised scope. They are not executions
  of the original unresolved overlays. SM04-R does not
  establish an exact volume-to-mass test result.
- DEFER original SM01 live settlement. Original attributable
  receipt, quota delta, provider dispatch and Android latency
  remain unverified. Functional acceptance does not substitute
  for the controlled original evaluation.
- KEEP 15/15 passing Smart Menu transport tests from
  VELORA-M06-SmartMenu-R2-20261228-180112.
- The inventory widget test name filter returned exit code 79
  because no tests matched. This is not an application test
  failure and provides no additional passing widget evidence.
- MERGE remaining independent assessments into one reviewer
  session covering actual outputs, Malay label, revised cases,
  relevance, completeness, quantity plausibility and adjudication.
- No reviewer scores or new provider outputs are claimed.
- LOCK all existing application source, UI/UX, functionality,
  permissions, security and architecture.

Status:
M06A local technical evidence reconciliation is complete
under the approved revised scope.
Formal independent assessment remains pending.
Original SM01 controlled live settlement remains deferred.
M06 overall and M07 remain partial.
No new tests, provider calls or live mutations are required
for this documentation-only checkpoint.

M08B remains locally qualified, with live Dataset Import
and portability acceptance pending. Build 48 R2 retains
its previously reported 18/20 physical acceptance.
Custom Menu Image remains on hold.

#### Architecture impact

No implementation or architecture change.
Existing Groq integration, canonical inventory matching,
quantity and unit validation, workspace authorization,
ticket recovery and receipt handling remain unchanged.
The evaluation scope change does not alter runtime behavior.

<!-- VELORA-M06B-BUSINESS-AI-CLOSURE-20261228 -->

### M06B - Simplified Business AI Evaluation Closure

Decision checkpoint: 28 December 2026.
Owner approval: M06B simplified evaluation scope.

This checkpoint reconciles retained Business AI evidence
and supersedes earlier closure requirements only where
explicitly approved. Historical evaluation records and
original development/held-out assignments remain retained.

#### BA01 - Business recommendations

KEEP the verified offline synthetic evaluation using
100 December sales events. Retained evidence supports
Prepare, Promote and Restock recommendation qualification
and withholding when sales coverage is incomplete.

DEFER the original controlled live BA01 evaluation.
Historical evidence verified 17/66 November and 10/100
December original commitments, with 139 unknown and
no verified mapping to the current original case IDs.

The synthetic offline evidence does not establish live
production recommendation accuracy or authoritative sales
coverage. No replacement live dataset is approved by
this checkpoint.

#### BA02 - Cold-start and insufficient data

KEEP deterministic withholding when evidence is insufficient.
No provider output is expected for this retained case.
Unsupported sales, demand, quantities and financial claims
must remain withheld.

MERGE independent assessment of the actual Malay
insufficient-data explanation into the consolidated
reviewer session. No new reviewer score is claimed.

#### BA03 - Incomplete coverage and authorization

KEEP 2/2 retained offline route checks using real HTTP
composition with in-memory fixtures.

- Staff: HTTP 403 before advisory evidence reads.
- Verified Owner: HTTP 200 insufficient-data.
- Zero ticket creation, provider dispatch and writes
  in both retained checks.

Preserve workspace isolation, authorization, eligible
inventory, expiry exclusion, canonical references,
observed sales versus demand and unknown financial values.

Staff advisory assessment remains not applicable.
MERGE the remaining Owner explanation assessment into
the consolidated reviewer session. An actual authorized
Owner output or explicitly approved evaluation variant
is still required where retained evidence is insufficient.

#### Demand Forecast

KEEP completed and locked M07A optimization.
Retained original comparison used 84 predictions per model,
12 chronological splits and zero exclusions.

The M07A comparison retained 105 predictions per policy
with identical results and 400 additional predictor calls
for the alternative policy. Keep the existing selector.
No new forecast optimization or repeated evaluation.

#### Consolidated independent assessment

Combine Smart Menu and Business AI independent assessment
into one reviewer session while preserving case-level
results, revised case identifiers and original assignments.

Review actual available outputs for evidence fidelity,
relevance, completeness, language clarity, quantity
plausibility where applicable and appropriate withholding.

Record unavailable evidence explicitly. Do not fabricate
scores, substitute synthetic results for live results,
or claim reviewer agreement without actual assessments.

#### Status and scope

M06B local technical evidence reconciliation is complete
under the approved revised evaluation scope.

M06A and M06B local reconciliation are complete.
M06 overall remains partial because independent assessment
and deferred original live evidence remain unresolved.
M07 comparative and live reliability evidence remains partial.

No application source, runtime functionality, architecture,
security controls, permissions or UI/UX changes.

M08B remains locally qualified with physical Dataset Import
and portability acceptance pending.
Build 48 R2 retains the previously reported 18/20 physical
acceptance. Custom Menu Image remains on hold.

No new tests, Groq calls, production mutations, deployments,
APK builds or GitHub synchronization in this batch.

#### Architecture impact

No architecture or implementation changes.

Preserve the existing Groq-only advisory integration,
workspace-scoped evidence resolution, authorization,
ticket and receipt recovery, financial withholding,
and existing demand forecast model selector.

Business AI remains advisory. Evaluation reconciliation
does not authorize automatic business mutations.

<!-- VELORA-M07B-AI-EVALUATION-CLOSURE-20261228 -->

### M07B - Simplified AI Reliability and Comparative Evaluation Closure

Decision checkpoint: 28 December 2026.
Owner approval: M07B simplified evaluation scope.

Preserve all original evidence, case identities, approved
revised cases and historical development decisions.
This checkpoint changes evaluation closure scope only.
No runtime functionality or architecture is changed.

#### Matching accuracy

KEEP retained SM01 deterministic canonical matching
and exact quantity evidence.

KEEP SM02 bilingual matching, correct abstentions and
exact quantity evidence.

KEEP approved SM03-R and SM04-R revised fixtures under
M06A. Preserve original unresolved overlays as historical
records. Do not describe revised fixtures as executions
of the original cases.

Do not combine unrelated fixture populations into an
unsupported aggregate accuracy score.

#### AI reliability

KEEP existing deterministic quota enforcement,
authorization, workspace isolation, duplicate prevention,
ticket handling and receipt recovery evidence.

KEEP the latest 15/15 passing Smart Menu transport tests
from VELORA-M06-SmartMenu-R2-20261228-180112.

The retained transport evidence includes interrupted
delivery recovery, post-dispatch HTTP 401 recovery,
same-ticket handling, invalid response rejection,
Staff denial and cross-workspace protection.

Retain historical correlation evidence for five tickets.
Historical correlation does not establish a fresh
production run or a matched before/after experiment.

#### Quota and cache

KEEP existing quota and cache implementation unchanged.

Retain deterministic quota control evidence and historical
receipt correlation. Do not claim fresh live quota
consumption or settlement from these local results.

The retained 12-hour recipe compatibility cache is
historical evidence for that specific cache path.
Do not generalize its duration or effectiveness to every
Smart Menu or Business AI request.

DEFER fresh attributable live quota measurement,
cache-hit dispatch avoidance measurement and controlled
live recovery measurement.

No additional provider call is authorized by this checkpoint.

#### Response time

KEEP existing historical telemetry and timing evidence
in its original records.

Distinguish provider fetch-to-terminal duration,
Worker invocation duration and Android end-to-end latency.
These are separate measurement boundaries.

DEFER fresh Android end-to-end latency measurement,
matched production before/after timing comparison,
token consumption and provider cost measurements
where attributable evidence is unavailable.

Do not claim measured latency improvement, cost reduction
or cache savings without comparable supporting evidence.

#### Forecast comparison

KEEP the completed original forecast comparison:
84 predictions per model, 12 original chronological
splits and zero exclusions.

Retain the original MAE, RMSE and MAPE results with
their original targets, model definitions and evaluation
boundaries. Do not recalculate or replace historical
values without the original evidence.

KEEP M07A completed and locked.

The retained M07A comparison used 105 predictions per
policy, identical results and 400 additional predictor
calls for the alternative policy.

Retain the existing selector. Do not merge the original
84-prediction comparison with the separate 105-prediction
M07A experiment.

#### Consolidated FYP evaluation

MERGE retained Smart Menu, Business AI, forecast and
reliability evidence into the consolidated FYP evaluation.

Report separately:
- Verified deterministic and offline results.
- Historical production telemetry.
- Accepted functional behavior.
- Revised evaluation cases.
- Deferred or unavailable fresh live measurements.
- Independent subjective assessment.

Preserve original evidence references and experimental
boundaries. Do not invent reviewer scores, provider
outputs, performance gains or statistical significance.

Independent assessment remains pending and must use
actual available evidence. Unavailable evidence must
be explicitly recorded.

#### Status

M07B local technical evidence reconciliation is complete
under the approved revised evaluation scope.

M06A and M06B local reconciliation remain complete.
M07A forecast optimization remains complete and locked.

Original SM01 and BA01 controlled live evaluations
remain deferred.

Fresh live quota, cache efficiency, recovery and Android
latency measurements remain deferred and unverified.

Formal independent assessment remains pending.

M06 and M07 overall evaluation are not fully completed.
The approved local technical reconciliation work is
complete; deferred measurements are not passing results.

M08B remains locally qualified with physical Dataset
Import and workspace portability acceptance pending.

Build 48 R2 retains its previously reported 18/20
physical acceptance. Custom Menu Image remains on hold.

No new tests, provider calls, source modifications,
production mutations, deployments, APK builds or
GitHub synchronization are performed by this batch.

#### Architecture impact

No implementation or architecture change.

Preserve Groq as the sole active AI provider, existing
Cloudflare Workers REST integration, Firebase authorization,
workspace isolation, canonical reference validation,
quota enforcement, ticket recovery and receipt handling.

Retain the existing forecast selector and existing cache
contracts. The historical recipe compatibility cache
must not be generalized to all AI routes.

No new provider, dependency, endpoint, storage system
or infrastructure is introduced.

<!-- VELORA-M08C-R2-SIMPLE-RECOVERY-20261228 -->

### M08C-R2 - Simple Dataset Import Recovery

- MODIFY: Existing dataset import coordinator only.
- REPLACE: Immediate interruption after recoverable status failures
  with one additional read-only status request for network failure
  or request timeout during active import.
- MODIFY: Check the original receipt once after an uncertain mixed
  row mutation acknowledgement. Continue only after verified commit.
- KEEP: Durable dispatch CAS, operation identity, workspace authority,
  dependency checks, cancellation and duplicate prevention.
- KEEP: Unknown receipts and conflicts stop further unsafe dispatch.
- KEEP: Existing UI/UX, APIs, backend, validation and Import History.
- ADD: Automatic ingredient receipt recovery regression.
- MODIFY: Three existing ingredient, menu and sale regression
  expectations to reflect confirmed receipt recovery without replay.
- Previous batch: 49 passed, 3 failed, 1 skipped; scoped rollback passed.
- R2: Scoped analysis and dataset regression suite passed.
  Exact results retained in regression-test.log.
- The transient status retry branch has no new dedicated regression
  in this batch; production behaviour remains unverified.
- Build 49 Moka Cafe incident: 27/361 reported committed.
  Actual production receipt count and incident cause remain unverified.
- Next: Authorized APK build and physical Dataset Import acceptance.
- Separate Menu loading diagnosis remains deferred.
- No new source files, dependencies, APIs or architecture.
- No deployment, Firebase mutation, GitHub push or APK rebuild.

Recovery remains within lib/logic/dataset_preview.dart using existing receipt APIs.
Evidence and rollback: C:\Users\23000\AppData\Local\Temp\VELORA-M08C-R2-20261228-183026-746

### M08D-R7 Menu Read and Dataset Preview

- STATUS: Menu read resilience and Dataset Preview feedback locally qualified.
- MODIFY: Existing Business Insights service with one bounded Menu read retry after 400 ms.
- MODIFY: Existing Inventory page with bilingual Menu-specific preview failure feedback.
- ADD: Six dedicated regression cases in the existing platform journal test file.
- KEEP: Monthly Business Insights, strict validation, import sessions, committed records, receipts, duplicate protection and workspace authority.
- KEEP: All unrelated UI/UX, functionality and architecture.
- REMOVE / CANCEL / MERGE: None.
- VERIFICATION: Missing retry reproduced, scoped static analysis and dedicated regression group passed.
- HISTORICAL: R4 passed 140 existing regression tests before scoped rollback. R6 stopped before source modification.
- LIMITATION: Production root cause and actual Android incident resolution remain unverified.
- APK: Build 50 preserved. Build 51 approval pending.
- GITHUB / FIREBASE / BACKEND: Unchanged.


### Build 51 - M08D-R7 Technical Qualification

- STATUS: Build 51 technically verified and published from the retained candidate without recompilation.
- ADD: Android APK version 1.0.0+51 at C:\Users\23000\Downloads\Velora 1.0 - Build 51-20261228-191422-896.apk.
- SHA256: 6B1E802593AA6BBDF3D8DC6B0557CCC5CE7A153C6018588B977301C0AF4C623E.
- KEEP: Qualified M08D-R7 source, six dedicated regression passes, strict Menu validation, Dataset Import receipts and workspace security.
- VERIFICATION: Original compilation, package, SDK, ABI, signature, 289 packaged asset paths and required plugins passed. Candidate hash, package and signature rechecked.
- PRESERVATION: Owner confirmed five historical APKs were intentionally deleted outside the build command. Revised baseline of seven retained historical APKs verified against original hashes.
- KEEP: All remaining APKs and unrelated application source.
- REMOVE / CANCEL / REPLACE / MERGE: No application changes in this batch.
- APK: Physical Android acceptance pending. Existing Android debug signing identity retained for compatibility.
- LIMITATION: Production Menu loading and Dataset Preview incident resolution remain unverified.
- M09: Parallel read-only preflight completed. Custom Menu image storage architecture remains pending approval. No billing activation or storage provisioning.
- GITHUB / FIREBASE / BACKEND: Unchanged.
- EVIDENCE: C:\Users\23000\AppData\Local\Temp\VELORA-B51-Finalize-20261228-192114-640.

### M08E-R3 - Explicit Dataset Import Resume

Checkpoint: VELORA-M08E-R3-EXPLICIT-RESUME-20261228

- MODIFY: Existing DatasetImportCoordinator.startRecovery accepts
  explicit resumeUndispatched, defaulting to false.
- ADD: Owner-confirmed Resume Import within existing Import History.
- ADD: Coordinator regressions for pending-row continuation,
  receipt-only history, repeated Resume and uncertain-child protection.
- KEEP: Original dataset identity, admission, operation keys,
  journal, workspace authority and duplicate protection.
- KEEP: All original recovery regressions.
- KEEP: Hide remains presentation-only; Menu loading remains locked.
- VERIFICATION: Scoped analysis and dataset/inventory suites passed.
- Build 51 incident: 28/361 committed; Menu loading physically passed.
- Original live interruption cause remains unconfirmed.
- Resume cannot force replay of uncertain or rejected mutations.
- Dedicated Resume UI interaction and live completion remain pending.
- REMOVE / CANCEL / REPLACE / MERGE: None.
- No new source files, pages, dependencies or infrastructure.
- No deployment, Firebase mutation, APK rebuild or GitHub push.
- M09 remains approved but not implemented; no billing activation.
- Rollback evidence: C:\Users\23000\AppData\Local\Temp\VELORA-M08E-R3-20261228-193644-960

### M09-R5 - Simplified Image Management

Decision ID: VELORA-M09-R5-SIMPLIFIED-IMAGE-MANAGEMENT

Historical decision. M09-R6B applies the revised scope below.

- KEEP automatic ingredient catalog matching and existing
  ingredient photo controls.
- REPLACE registered Menu image priority:
  previous Custom > Catalog > Placeholder;
  revised Custom > Placeholder.
- REMOVE automatic catalog presentation from registered
  Menu only, during the subsequent implementation.
- ADD optional Owner gallery photo upload, replacement
  and removal after successful Menu registration.
- KEEP Save Menu independent of image availability.
- KEEP manual Menu registration, Smart Menu AI-assisted
  registration and CSV/XLSX Dataset Import.
- KEEP recipe photo catalog and active AI photo consumers.
  Do not delete shared assets or catalog infrastructure.
- KEEP Staff read-only access to Menu photos.
- KEEP existing workspace isolation, authorization,
  version checks, transaction receipts and recovery.
- KEEP Firestore-only bounded custom thumbnail storage.
- No billing activation, Firebase Storage, R2, new
  dependencies or new infrastructure.
- No global request-limit or journal-limit increase.
- No unrelated UI/UX or functionality modifications.

This decision superseded automatic registered Menu photos. See M09-R6B
for the current implementation and release status.

### M09-R6A-R5 - Registered Menu Renderer Qualification

Status: Locally implemented and targeted regression passed.

R4 static analysis passed and regression reported 81
passed, one skipped and one failed. The failed assertion
at inventory_secure_edit_test.dart:919 required automatic
Cappuccino catalog rendering, which the approved M09
simplification superseded. R4 source was rolled back.

R5 reconciles the exact affected assertion. Registered
Cappuccino without a custom photo must display the
existing placeholder and must not render the automatic
Cappuccino catalog asset.

MODIFY:
- lib/screens/inventory/inventory_page.dart
- test/inventory_secure_edit_test.dart

REMOVE automatic registered Menu catalog rendering,
asynchronous renderer state and unused listEquals import.

REPLACE the superseded catalog assertion with positive
placeholder and negative automatic-image assertions.

KEEP all other Menu lifecycle assertions, Save Menu,
archive/restore, workspace security, image geometry,
ingredient images, AI recipe catalog and shared assets.

At this checkpoint, assignment and editor wording remained open.
M09-R6B supersedes that interim state.

### M09-R6B private thumbnail contract

- The existing REAL Worker in functions/runtime/wrangler.jsonc exposes
  /workspace-menu/photo-read, /workspace-menu/photo-write and
  /workspace-menu/photo-reconcile through functions/https/sales-http.mjs.
  Verified identity and canonical membership are checked in functions/src/sales.js.
  Owners mutate photos and can read archived photos. Staff can read active
  Menu photos through the current workspace.
- cafes/{cafeId}/menu_photos/{menuId} stores one canonical 256 ? 256 baseline
  JPEG as a bounded Base64 string. The 32 KiB image limit expands to at most
  43,692 characters. The write route has a 48 KiB JSON limit. Normal Menu
  writes retain their 8 KiB request limit and the existing Firestore codec
  and Android journal bounds apply. The current Rules deny direct access
  to both new collections. The Worker uses its existing service identity.
- The atomic write updates only customPhotoVersion and hasCustomPhoto on
  the canonical Menu, writes the thumbnail or clears its image payload,
  and records the receipt at cafes/{cafeId}/menu_photo_receipts/{key}.
  Both the Menu version and photo version must match. List responses expose
  the version and presence flag. The preparation sheet uses the same authorized
  thumbnail service. AI recipe details continue to resolve bundled recipe
  assets. Historical sales retain their original catalog metadata. Dataset
  portability excludes private photos.
- The journal persists the operation descriptor and digest, with its own
  slot under the project, user, workspace and membership generation.
  Reconciliation reads an existing receipt or atomically creates a
  cancellation receipt to fence a delayed upload. Recovery never resends
  image bytes. The client uses route-specific request sizing, serial thumbnail
  reads and a short-lived 40-entry cache keyed by Menu ID and photo version
  within the current workspace authority.
- REAL Worker version 78 (52766d78-6311-4eac-bd5a-58d8b6c48286) carries
  the photo routes. The deployment preserved the 18 existing bindings,
  compatibility date, flags, migration and published settings. Active
  Firestore Rules matched the qualified digest before and after promotion.
  Version 77 remains the Worker traffic rollback target. Neither traffic
  promotion nor Worker rollback changes Firestore data or stored Rules.
- With one maximum-size photo on each of 35 Menus, budget about 1.09 MiB of
  JPEGs or 1.46 MiB of Base64 fields, plus document, receipt and index
  overhead. Initial upload is 105 document writes and about 175 transaction
  reads. One uncached pass is about 175 reads for an Owner or 245 for Staff.
  These estimates exclude the Menu list, retries, archived views and future
  photo edits. Actual project usage and headroom require live observation.


### M11A - Build 52 Smartphone Acceptance

Decision ID: VELORA-M11A-B52-PHONE-ACCEPTANCE
Date: 2026-12-28
Evidence: User-confirmed physical acceptance report.

- Build 52: com.example.velora, version 1.0.0+52.
- APK SHA256: 2EBC0E19AB0EB717B641B47016CBFC619B047AEB9ABCF395CC173F00D2466B9F.
- REAL Worker 78: previously verified at 100% production traffic.
- Smartphone: 34 passed, 0 failed, 0 pending.
- Tablet: 0 passed, 0 failed, 34 pending.
- Observations: none reported.
- Smartphone UI/UX and functionality are approved and locked.
- Moka Cafe dataset: 361/361 rows committed, 50 ingredients,
  35 registered Menus, 276 historical sales and 157 ingredient links.
- Hide, View Progress and explicit Resume Import passed.
- No duplicate committed rows reported.
- Smart Menu and Business AI functional acceptance passed on smartphone.
- Quantitative live AI evaluation and independent comparative evidence
  remain pending.
- Actual Firebase quota usage remains unverified.
- No new feature development is authorized.
- Final release remains pending tablet acceptance and approved GitHub
  synchronization. Confirmed defects require scoped repair only.

This checkpoint supersedes earlier pending smartphone acceptance
and 28/361 dataset progress records without deleting historical evidence.

**Architecture acceptance:** Private Firestore Menu thumbnails,
Owner photo mutations, Staff read-only access, automatic ingredient
images and receipt-based dataset recovery passed the reported
smartphone checks. No architecture changes were made in M11A.


### M11C - Build 52 Full Physical Acceptance and Development Freeze

Decision ID: VELORA-M11C-B52-FULL-PHYSICAL-ACCEPTANCE
Date: 2026-12-28
Evidence: User-confirmed smartphone and tablet physical acceptance.

RELEASE CANDIDATE

- Application: VELORA.
- Package: com.example.velora.
- Version: 1.0.0+52.
- Accepted APK: Velora 1.0 - Build 52-20261228-204134-048.apk.
- APK SHA256: 2EBC0E19AB0EB717B641B47016CBFC619B047AEB9ABCF395CC173F00D2466B9F.
- Minimum SDK: 24. Target SDK: 36.
- Existing APK signer preserved.
- REAL Worker 78 previously verified at 100% production traffic.
- Worker version: 52766d78-6311-4eac-bd5a-58d8b6c48286.
- Deployment: bf5c38f2-293a-48f1-ac0c-a33e5770a852.
- Previous rollback references: Worker 77 and Build 51.

PHYSICAL ACCEPTANCE

- Smartphone: 34 passed, 0 failed, 0 pending.
- Tablet: 34 passed, 0 failed, 0 pending.
- Combined: 68 passed, 0 failed, 0 pending.
- Smartphone acceptance was individually reported.
- Tablet acceptance was confirmed collectively by the user.
- No physical defects were reported in these acceptance confirmations.
- These are user-confirmed physical results, not automated test counts.

ACCEPTED FUNCTIONALITY

- Application launch, authentication and workspace access.
- Dashboard, navigation, Inventory and registered Menu management.
- Automatic ingredient images and existing Edit Item controls.
- Optional Owner custom Menu photos and Staff read-only access.
- Menu preparation, Cook Now and Save Menu.
- Dataset import, receipt reconciliation and recovery.
- Smart Menu, ingredient matching and missing ingredient handling.
- Business Insights and Business AI functional behavior.
- English, Malay, Light Mode, Dark Mode and responsive Android layouts.

DATASET ACCEPTANCE

- Moka Cafe: 361/361 registration rows committed.
- 50 ingredients, 35 registered Menus, 276 historical sales.
- 157 ingredient links are nested Menu configuration records.
- No duplicate committed rows reported.
- Preserve the completed dataset and existing receipts.
- Do not repeat import or delete production data for acceptance.

DEVELOPMENT FREEZE

- LOCK all approved UI/UX, functionality, security and architecture.
- KEEP Build 52 as the accepted final release candidate.
- KEEP Groq-only AI, Firestore primary database and Worker REST API.
- KEEP existing SQLite recovery and limited offline behavior.
- KEEP automatic ingredient images and private custom Menu photos.
- CANCEL further unapproved feature development and redesign.
- KEEP automated production data cleanup cancelled.
- Confirmed defects require scoped approval, repair and verification.
- No APK rebuild is required solely for documentation updates.

REMAINING RELEASE WORK

- Quantitative live AI evaluation remains pending.
- Independent comparative reviewer evidence remains pending.
- Actual Firebase quota usage remains unverified.
- Final GitHub synchronization and commit-specific ZIP remain pending.
- Final release handover remains pending.
- Functional acceptance does not establish comparative AI accuracy,
  latency, token efficiency or production quota measurements.

This decision supersedes earlier pending tablet acceptance statements.
Historical acceptance records remain preserved.

**Architecture lock:** Preserve the qualified Flutter Android client,
Firebase Authentication, Firestore, Cloudflare Worker REST API, Groq,
Brevo, SQLite recovery and Shared Preferences architecture. Physical
acceptance covers supported smartphone and tablet behavior.
No architecture changes are introduced by M11C.
