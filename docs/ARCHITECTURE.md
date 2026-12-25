## Current checkpoint - V40 Smart Menu refinement

- V38 remains the physically accepted FULL LOCK baseline.
- V39 APK was built and its package, version, signature and SHA256 verified.
- Historical V39 activation reached 100%; its module baseline was reconciled before V40 upload.
- V39 physical acceptance is partial: 10/15 checks passed. The remaining five checks are not all confirmed defects.
- V40 is the production release candidate pending physical acceptance; V38 remains the accepted FULL LOCK baseline.
- MODIFY: Smart Menu accepts zero or more matched ingredients, with 1-10 required ingredients overall.
- REMOVE: Mandatory minimum of one matched inventory ingredient.
- REPLACE: Forced matching with explicit missing-ingredient results. No unrelated ingredient should be selected merely to satisfy validation.
- KEEP: Owner authorization, workspace isolation, strict units and quantities, receipt recovery, shared success quota, manual menu confirmation and unrelated FULL LOCK functionality.
- Verification: previous V40 batch passed 128 Flutter and 333 backend tests, with 989 protected files unchanged.
- Additional qualification: all-missing receipt settlement and repeated recovery passed without a second success-quota charge.
- MODIFY: Fresh authenticated terminal unavailable responses clear the local pending Smart Menu ticket without automatic redispatch.
- KEEP: Genuine pending responses retain their ticket and use authenticated receipt-only recovery.
- Verification: targeted Smart Menu tests cover terminal unavailable, all-missing receipt recovery and no duplicate dispatch. The existing editor lifecycle test additionally verifies that an empty ingredient configuration cannot mutate storage.
- KEEP: Existing unresolved ingredient save guard; no editor implementation redesign.
- Verification: the existing Owner Menu Editor widget lifecycle now covers all-missing AI results, displayed ingredient names and quantities, blocked incomplete saves, no automatic repeat request, and explicit rematch followed by the existing confirmed mutation lifecycle.
- Local V40 editor and terminal recovery qualification is complete for the tested scenarios. No additional production implementation changes were required.
- Cumulative qualification: 465 distinct passing tests; the existing editor lifecycle test was expanded and rerun, not counted twice.
- STATUS: V40 production release candidate verified; physical acceptance pending.
- Worker version: e82ef89d-76bf-4b41-8c29-074433587f9e.
- Previous Worker: 2fda16c1-219d-4a3d-b37f-af5cddd46644.
- Worker module SHA256: 04ACCAC7D7B78A4A118210888F15610B6195F4BB755A05E4A9A8238567EC7139.
- Production traffic: 100 percent verified.
- V39 baseline module reconciled before V40 upload.
- Uploaded and post-activation remote module hashes match the qualified V40 candidate.
- APK: VELORA-V40.apk; package com.example.velora; version 1.0.0+40; size 70.24 MB.
- APK SHA256: E496CCDCF0DB908B9A7A3E8975A6E4F750666AF00A13C036EEB49D2BAF3F39DB.
- APK signer SHA256: D34D110BA42EB61D5A3643A9E8A9AC49E148E0074AB13268401564498ABB403D.
- Existing Android Debug signing identity retained for FYP testing.
- APK identity, signature and armeabi-v7a, arm64-v8a and x86_64 ABIs verified during original build.
- Local qualification: 465 distinct passing tests retained.
- Protected source: 985 files verified unchanged.
- KEEP: Previous V38 and V39 APKs, existing UI/UX, security, Firebase data, quota and receipt history.
- Release recovery reused the qualified APK and uploaded Worker without rebuilding or uploading again.
- No direct Firebase mutation or cleanup performed.
- NEXT: V40 physical acceptance, application source synchronization and FULL LOCK.
- Pending production evidence: actual Groq ingredient accuracy, live pending recovery, missing-ingredient mapping on Android and final acceptance.
- Empty workspace behavior remains unchanged; expansion is not yet implemented.
- Historical pre-release checkpoint superseded by verified V40 release evidence. Firebase cleanup remains unperformed.
- Application source remains local until physical acceptance and FULL LOCK.
- Ingredient Cost and Profit Intelligence, Dataset Import, AI Model Training and final release remain subsequent milestones.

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

Historical checkpoint (superseded): V38 was FULL LOCKED when V39 local development began. See the current V40 checkpoint above.
## Approved scope and decisions

- Android smartphones and tablets; iOS cancelled, Web excluded from FYP, Chrome internal preview only.
- Firebase Auth and Firestore, Cloudflare Worker REST, Groq only, Brevo, Android SQLite recovery and Shared Preferences; Flutter/Dart/Kotlin/Gradle.
- Verified Owner and Staff share authorized workspace workflows; Owner manages membership and Menu mutations. Workspace identity is cafeId, not the business category.
- Inventory includes item management, stock movements, history, expiry tracking and alerts. Limited Offline Mode is read-only; SQLite is not a full database backup.
- Workspace Menu is integrated into Inventory: Create, Edit, Active/Inactive, Activate/Deactivate. Internal archive/restore operations and archived state retained. Dedicated Archive Page cancelled. Inactive menus excluded from preparation and active recommendations.
- Registered Menu uses linked ingredients, batch yield, stored catalog photoId, live readiness and maximum servings. Cook Now uses confirmed portions and atomic deduction; no automatic revenue. Record Sale does not deduct stock again.
- Shared Recipe Details, Groq generation, existing Smart Cache and photo catalog retained. Fixed 24-hour successful-generation allowance of 20 per workspace, separate provider safeguards; final integrated qualification remains pending.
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
