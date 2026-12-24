## V39 - Unified Workspace Menu decision

APPROVED CURRENT SCOPE

- REMOVE standalone Saved Recipes UI and Save Recipe action.
- REPLACE Save Recipe with Owner-only Add to Menu.
- CANCEL Saved Recipe matching as Smart Menu prerequisite.
- REMOVE unused findActiveMenuRecipe foundation.
- KEEP Workspace Menu as the registered business menu store.
- KEEP manual menu creation and Groq Smart Menu Find Match.
- KEEP generated recipe details and instructions.
- KEEP shared Cook Now, quota, Smart Cache and recovery.
- KEEP existing Smart Menu provider and quota foundations.
- ADD AI suggestion transfer into the existing Menu Editor.
- Owner must review ingredients, quantities and selling price.
- No automatic save, stock deduction or additional AI call
  when transferring an existing suggestion.
- Preserve existing menu references and historical receipts.
- No Firebase data deletion or production deployment approved.
- Retire remaining Saved Recipes source only after confirming
  that no required consumers remain.
- Supersedes earlier Saved Recipe-first matching decisions.

STATUS: Local V39 Smart Menu backend lifecycle and HTTP route implemented; targeted lifecycle, quota, provider and application tests passed on the local repository. Not deployed. GitHub application source and accepted APK remain V38. Standalone Saved Recipes UI removal, Add to Menu and Smart Menu client integration remain pending.
Documentation policy: reconcile existing sections after verified changes; documentation-only commits may be pushed automatically. Application source requires physical acceptance before synchronization.

## Approved V39 Smart Menu Setup

- MODIFY: Find Match uses Groq ingredient suggestions for the selected menu; Saved Recipe-first matching is superseded.
- KEEP: Existing catalog photo matching and manual setup.
- ADD: Ingredient-only AI fallback for a specific menu name.
- KEEP: Exact inventory IDs, units, positive quantities,
  supported precision and existing workspace isolation.
- REUSE: Existing AI transport, authorization, quota,
  provider configuration and receipt recovery.
- QUOTA: Saved Recipe reuse consumes no generation quota.
  Successful Groq setup shares the existing workspace
  limit of 20 successful generations per fixed 24-hour window.
- MODIFY: Menu registration is independent of current stock
  readiness. Existing inventory references must remain valid.
- KEEP: Cook Now requires sufficient eligible stock and
  preserves atomic stock deduction and recovery.
- AI: Suggest ingredients and quantities per serving.
  Missing ingredients must be explicitly identified.
  Never invent inventory IDs or silently omit essential items.
- DETERMINISTIC: Saved Recipe matching, exact ID mapping,
  unit validation, quantity validation and readiness.
- REVIEW: Owner must review suggestions and confirm Save Menu.
  No automatic inventory creation, menu save, price change
  or stock deduction.
- CANCEL: Instructions generation and storage for registered
  Workspace Menu. Generated and Saved Recipe instructions stay.
- LOCK: All unrelated approved UI/UX and functionality.
- KEEP: Existing Groq-only architecture.
- No new provider, dependency, page or infrastructure approved.

### Implementation checkpoint

- APPROVED: Smart Menu Setup design and business rules.
- IMPLEMENTED LOCALLY: Previous V39 menu presentation,
  catalog name auto-fill and registered Menu tab removal.
- PENDING: Saved Recipe matching integration, ingredient-only
  Groq fallback, shared quota completion and recovery,
  common Inventory header and dedicated regression tests.
- PENDING: Ingredient Cost, Menu Costing, Dataset Import,
  forecasting training and Profit Optimization.
- No production deployment, Firebase mutation or APK rebuild.

## Approved Business-Centric AI Master Plan

### Product direction

- REPLACE: Recipe-centric primary direction with
  business-centric inventory and decision support.
- ADD: Ingredient Cost, Menu Costing, Profit Optimization,
  AI Model Training and Evaluation.
- KEEP: Existing recipe generation, Saved Recipes, inventory,
  sales, Business Insights, alerts and Cook Now.
- LOCK: All unrelated approved UI/UX and functionality.

### Workspace Menu scope

- CANCEL: Cooking Instructions for registered Workspace Menu.
- CANCEL: Proposed Menu Instructions editor, optional backend
  field, persistence contract and AI instruction generation.
- REMOVE: Registered Menu preparation tabs; implemented locally.
- KEEP: Instructions for AI Generated Recipe and Saved Recipes.
- MODIFY: Smart Menu Setup focuses on ingredient matching,
  suggested quantities and exact inventory units per serving.
- KEEP: Owner review, manual price input, serving yield,
  catalog photo selection and stock deduction.
- REASON: Registered menus prioritize operational costing
  and inventory consumption over cooking guidance.
- No Instructions schema migration is authorized.

### AI and deterministic processing

- AI: Groq contextual recipe and menu recommendations,
  promotion suggestions and business decision support.
- PREDICTIVE MODEL: Moving Average baseline and trainable
  Linear Regression using chronological historical sales.
- EVALUATION: MAE, RMSE and applicable MAPE.
- DETERMINISTIC: Ingredient mapping, stock arithmetic,
  costing, revenue, margins, expiry alerts, catalog auto-fill,
  import validation and stock deduction.
- Smart Restock combines forecast demand with deterministic
  stock and replenishment calculations.
- Groq context grounding is not model fine-tuning.
- No Groq fine-tuning or additional AI provider approved.

### Costing and profitability

- ADD: Ingredient purchase cost and unit-cost calculation.
- ADD: Menu ingredient cost per serving and batch.
- ADD: Estimated ingredient-based contribution and margin.
- ADD: AI recommendations using verified business metrics.
- Missing cost must remain unknown, not zero.
- Ingredient-based margin must not be described as net profit.
- Historical costing and price snapshots require contract
  inspection before implementation.
- Owner confirmation remains required for business mutations.

### Active roadmap

1. Complete V39 Workspace Menu presentation and smart setup.
2. Implement Ingredient Cost and Menu Costing.
3. Prepare Moka Cafe Dataset with cost and sales context.
4. Perform workspace reset only after deletion approval.
5. Implement approved Dataset Import.
6. Train and evaluate demand forecasting models.
7. Integrate profit-oriented menu, promotion, pricing
   and restock recommendations.
8. Refine existing Dashboard and Discover presentation.
9. Complete regression, cleanup, physical acceptance,
   documentation, GitHub synchronization and final release.

### Current checkpoint

- V38: Physically accepted, FULL LOCK, GitHub synchronized.
- V39 presentation: Implemented locally; 60 tests passed.
- V39 pending: Common page header, smart ingredient setup
  and dedicated new-feature tests.
- Registered Menu Instructions implementation cancelled
  before any verified implementation.
- Costing, profit optimization and model training approved
  but not yet implemented or evaluated.
- Moka Cafe synthetic dataset must be clearly labelled.
- Synthetic evaluation does not establish real-world accuracy.
- Production deployment and V39 APK remain on hold.

<!-- VELORA-V38-ACCEPTED BEGIN -->
## V38 accepted checkpoint

V38 retains the existing Flutter architecture and Business Insights feature gate. The complete release configuration activates BusinessInsightsService, WorkspaceMenuCoordinator and Sales integration. No application source changes were required for V38 recovery.

Production Worker: 02778d8a-1b3b-40f7-abfe-ab3326fe88b7
Verified remote module SHA256: 8A8790854FAEBC76F12C7ACBF8D152D2EAF5F4BDA215715D50F7A885B9A63A2E

Firestore remains primary. SQLite transaction recovery and read-only Limited Offline Mode are preserved. Groq remains the sole approved AI provider.

<!-- VELORA-V38-ACCEPTED END -->

# VELORA architecture
## Current checkpoint — 25 December 2026

V36 is physically accepted and locked. V37 development is active; no V37 APK or production acceptance is established. Local changes await GitHub synchronization. The latest explicit decisions supersede historical records. See [PROGRESS.md](../PROGRESS.md) for evidence and [TASKS.md](../TASKS.md) for remaining work.
## Approved scope and decisions

- Android smartphones and tablets; iOS cancelled, Web excluded from FYP, Chrome internal preview only.
- Firebase Auth and Firestore, Cloudflare Worker REST, Groq only, Brevo, Android SQLite recovery and Shared Preferences; Flutter/Dart/Kotlin/Gradle.
- Verified Owner and Staff share authorized workspace workflows; Owner manages membership and Menu mutations. Workspace identity is cafeId, not the business category.
- Inventory includes item management, stock movements, history, expiry tracking and alerts. Limited Offline Mode is read-only; SQLite is not a full database backup.
- Workspace Menu is integrated into Inventory: Create, Edit, Active/Inactive, Activate/Deactivate. Internal archive/restore operations and archived state retained. Dedicated Archive Page cancelled. Inactive menus excluded from preparation and active recommendations.
- Registered Menu uses linked ingredients, batch yield, stored catalog photoId, live readiness and maximum servings. Cook Now uses confirmed portions and atomic deduction; no automatic revenue. Record Sale does not deduct stock again.
- Shared Recipe Details, Saved Recipes, Groq generation, existing Smart Cache and photo catalog retained. Fixed 24-hour successful-generation allowance of 20 per workspace, separate provider safeguards; final integrated qualification remains pending.
- Business Insights V36 locked; deterministic seven-day demand forecasting implemented locally with Moving Average, Linear Regression, chronological evaluation, MAE/RMSE/applicable MAPE and insufficient-data handling.
- Business-First Discover AI: Prepare, Promote, Restock and existing Explore New Recipes; trusted business context and integrated presentation pending. Near-expiry prioritization cancelled as strategy; source/production removal pending. Keep expiry safety and expired ingredient exclusion.
- Dataset Import approved by project owner, not supervisor approval: Excel/CSV inventory and Menu, proposed standard template, validation, preview, duplicate detection and confirmation. Manual Add Item/Menu retained. Exact permissions, formats and persistence require design qualification. No live population authorized.
- Custom Gallery upload approved but blocked by secure shared storage. No local path or public URL workaround.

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

## V39 - Menu presentation recovery

- APPROVED: Scoped Workspace Menu presentation and smart setup.
- MODIFY: Segmented tabs, Active/Inactive contrast, compact menu
  metadata, serving labels and menu action hierarchy.
- ADD: Verified catalog-title auto-fill for empty menu names.
- KEEP: Existing non-empty menu names, manual editing, menu
  lifecycle, authorization, inventory and Cook Now functionality.
- VERIFIED: Scoped analysis and existing targeted regression tests.
- PENDING: Common page header placement, dedicated new-feature
  tests and smart ingredient setup.
- CANCELLED: Optional registered Menu instructions contract.
- HOLD: Backend deployment, V39 APK and physical acceptance.
- BASELINE: Accepted V38 commit c191a0a9667da0c9fa6dc15dc63c53b3d55858b2.

### V39 - Registered Menu Instructions removal

- REMOVE: Ingredients/Instructions tab presentation from
  registered Menu Preparation.
- MODIFY: Registered Menu Preparation always displays
  ingredient content directly.
- CANCEL: Registered Menu Instructions editor, storage,
  schema and AI instruction generation.
- KEEP: Shared Instructions implementation for generated
  and saved recipes.
- KEEP: Existing readiness, serving calculation, inventory
  validation, Cook Now and stock deduction.
- VERIFIED: Scoped analysis and existing Cook Now tests.
- PENDING: Dedicated presentation tests, common page header
  and smart ingredient setup.
- No backend deployment, Firebase mutation or APK rebuild.

### V39 - Saved Recipe matching foundation

- ADD: Read-only exact-title matching in the existing
  WorkspaceSavedRecipeRepository.
- KEEP: Active recipe filtering, workspace authority,
  pagination and existing session validation.
- Matching ignores case and repeated whitespace.
- Multiple matches or incomplete search coverage are
  reported as unresolved, not silently selected.
- No AI provider call, quota consumption or mutation.
- Repository analysis and existing repository regression
  passed locally.
- PENDING: Dedicated matching tests, Menu Editor wiring,
  Groq fallback, shared quota recovery and physical acceptance.
- No backend deployment or APK rebuild.

### V39 - Smart Menu shared quota foundation

- ADD: Owner-only smart-menu ticket purpose.
- REUSE: Existing workspace attempt budget, fixed 24-hour
  success window, authority, fence and receipt infrastructure.
- MERGE: Promotion and Smart Menu atomic result settlement
  through one internal implementation.
- KEEP: Existing Promotion API, receipt field and recipe
  generation behavior.
- ADD: Separate Smart Menu receipt result and status recovery.
- KEEP: Invalid output does not consume successful quota.
- KEEP: Successful replay does not charge a second time.
- Local quota qualification and Groq regression passed.
- PENDING: Trusted inventory validation, targeted Groq
  generation, HTTP/client integration and Menu Editor wiring.
- No live provider call, Firebase mutation, deployment or APK.

### V39 - Smart Menu Groq provider foundation

- ADD: Target-menu ingredient-only Groq generation.
- REUSE: Existing structured provider request, timeout,
  bounded response and secret protection.
- MERGE: Promotion and Smart Menu transport implementation
  while preserving separate prompts and result validators.
- KEEP: Exact inventory identity, unit and quantity validation.
- Smart Menu configuration does not require sufficient stock.
- Missing ingredients remain explicit names without invented IDs.
- No instructions, automatic menu save or stock deduction.
- Provider tests and existing Groq regression passed locally.
- PENDING: Authoritative active-inventory adapter, ticket lifecycle,
  HTTP/client wiring, Saved Recipe integration and physical acceptance.
- No live provider request, Firebase mutation, deployment or APK.
