# VELORA architecture

This document describes the current application design and the boundaries for planned extensions. The [specification](SPEC.md) defines product behavior, [project status](PROJECT_STATUS.md) records verified evidence, and the [roadmap](ROADMAP.md) sets sequencing.

## System and client

```mermaid
flowchart LR
  App["Shared Flutter app<br/>Android phone, tablet, Web"] --> Auth["Firebase Authentication"]
  App -->|"Scoped reads and SDK inventory transactions"| Data["Cloud Firestore"]
  App -->|"Protected REST with Firebase ID token"| Worker["Cloudflare Worker rest-api"]
  Worker --> Auth
  Worker --> Data
  Worker --> Admission["Admission Coordinator Durable Object"]
  Worker --> Brevo["Brevo transactional REST API"]
  Worker -.-> Groq["Planned Groq REST activation"]
  Pages["Planned Cloudflare Pages Free hosting"] -.-> App
```

`lib/main.dart` validates the Firebase startup profile before initialization. Normal REAL startup admits unflavored Android and the supported Web profile. The Spark TEST Web and staging application profiles are retired. REAL is the only supported Firebase project. Legacy emulator, staging, demo and AI defines fail closed, including explicitly supplied false values. Stateful widgets, streams and the `WorkspaceSession` notifier manage UI and session state. Auth screens hand off to `WorkspaceGate`, which resolves workspace membership and routes to setup or verified home. `HomePage` composes business-scoped repositories and services for dashboard, inventory, histories and settings. Screens and reusable widgets live in `lib/screens` and `lib/widgets`. Models, domain logic, repositories and services keep data and mutation behavior outside presentation.

Firebase Authentication manages individual accounts, email verification and password reset. On cold start the app resolves membership online. The verified user ID and canonical active membership determine business access. Validate the business, both membership links and Owner consistency, including membership generations where applicable. Client-provided IDs and profile roles carry no authority. The system fails closed when membership cannot be verified.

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
| `cafes/{cafeId}/saved_recipes/{recipeId}`, `cafes/{cafeId}/saved_recipe_requests/{requestHash}` | Shared Saved Recipes data and receipts defined in source. Production feature activation remains planned. |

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

The Worker serves Team Management through `/staff/list`, invitation issue, redeem, revoke and reconcile through `/staff/*`, and removal through `/staff/remove`. Google access comes from the private `VELORA_GOOGLE_TOKEN_SOURCE` binding. The admission coordinator uses a SQLite Durable Object for project, pre-authentication and per-account limits. Pre-authentication and aged attributed permits have different reclamation windows. Preserve tracked OAuth settlement, the namespace and migration tag. Business Setup creates workspaces through the REAL Worker and keeps pending creation state in its recovery journal. The shared domains under `functions/src/` support the Worker and offline tests. Firebase callable entrypoints have been retired. The Menu UI remains gated while its Worker routes are retained.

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

## Planned integrations

```mermaid
flowchart LR
  User["Verified Owner or Staff"] --> Ask["Flutter recipe request"]
  Ask --> API["Planned activation of protected AI routes"]
  API --> Scope["Validate membership and pick scoped inventory context"]
  Scope --> Provider["Groq REST"]
  Provider --> Validate["Validate suggestion and return to Flutter"]
  Validate --> Save["Optional explicit save to the business library"]
```

AI and Shared Saved Recipes have gated source paths. Production activation is planned. Use the [Saved Recipes contract](architecture/saved-recipes-contract.md) for roles, records, idempotency and lifecycle behavior.

Firebase Cloud Messaging and device-local notifications are planned for Smart Notifications. The repository includes local notification code, but end-to-end stock and membership delivery is unverified. Triggering push from direct Firestore mutations without Cloud Functions remains an open design decision. Cloudflare Pages Free is the planned HTTPS Web host.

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

The cache belongs to the verified session. Protected mutations require online authority. Android stores durable recovery in SQLite, and Web stores it in origin-scoped IndexedDB. Inventory and workspace-creation journals survive restart where supported. Recovery checks original evidence after verified resume or reconnect without automatically replaying an uncertain mutation. Signed-out or invalid sessions lose access to cached business data.

## Configuration and development tools

Public client configuration includes `VELORA_FIREBASE_PROJECT`, `VELORA_PUBLIC_ORIGIN`, `VELORA_FIRESTORE_INVENTORY` and `VELORA_PROFILE_AVATAR_UPLOAD`. Keep all four canonical release flags in the README. The approved local Web profile uses the explicit localhost opt-in for `http://localhost:58561`. Keep production frontend origin policy separate from local acceptance configuration.

- `BREVO_API_KEY` is a Worker Secret. `BREVO_SENDER_EMAIL` and `BREVO_SENDER_NAME` are server-side sender settings.
- The planned Groq API key (`GROQ_API_KEY` in requirements) is read by the existing gated adapter as `VELORA_GROQ_API_KEY`. Resolve the exact operational binding name before activation and keep the value in Worker Secrets.
- Provider secrets and Google service credentials belong server-side. The user configures them manually.

For local verification, use strict Flutter Analyze, offline Flutter test doubles, the default Node regression and targeted offline Worker and HTTP tests. Emulator launchers and direct client workspace bootstrap tools belong to historical qualification. The static recipe presentation and explicit offline recipe test doubles do not select a provider.

## Future repository layout (proposal, not current paths)

This is the agreed target for the [repository maintenance milestones](ROADMAP.md#agreed-repository-maintenance-plan). Existing source paths and entrypoints remain authoritative until a batch is approved and verified.

| Area | Future organization |
| --- | --- |
| Flutter | Keep `lib/main.dart`. Use `lib/app/` for bootstrap and navigation and `lib/features/` for Auth, Workspace, Dashboard, Inventory and Stock, Team and Staff invitations, Suggestions and Saved Recipes, Notifications, and Settings. Keep shared theme, Firebase startup and recovery infrastructure in `lib/core/`. Favor flat feature folders until a split helps navigation. |
| Backend | Group domains and their HTTP handlers by workspace, inventory, staff, menu and recipes under `functions/features/`. Keep Worker entrypoints and configs under `functions/runtime/`, shared adapters under `functions/backend/`, and preserve the retained release tooling and runtime contracts. |
| Tests | Mirror feature ownership under `test/` and `functions/test/`. Keep shared helpers and fixtures recognizable and distinguish offline contract tests from browser, device and historical emulator qualification. |
| Assets | Keep shipped images under `assets/images/` and approved design references outside the bundle, such as under `docs/design/`. Preserve launcher inputs and platform icons. |
| Docs and tools | Keep canonical paths stable. Keep Firebase runbooks in `docs/firebase/` and design contracts in `docs/architecture/`. Group `tool/` scripts by purpose when their consumers can move with them. |

The IndexedDB engine under `lib/journal_qualification/` serves live inventory and Staff invitation journals. Its neighboring qualification app has a Gradle target. Worker tests also import identity fixtures and load runtime dependencies from `functions/feasibility/shared-backend/`. Preserve these consumers until an approved move updates their references. Keep platform project structure, Worker routes and bindings, Durable Object namespace and migration tag, Firestore schemas and Rules, journal database names and keys, MethodChannels, provider integrations, and inventory REST rollback contracts stable.

## Maintenance boundaries

The current Flutter structure uses screens and widgets for presentation,
logic for shared business rules, models for data shapes, repositories for
data access, and services for integrations.

Shared recipe parsing lives in `lib/logic/recipe_parser.dart`.
Presentation code may depend on shared logic; shared logic should not
depend on feature UI folders.

The `functions/` directory is retained for the active Worker backend
and shared domain modules. Its historical name does not mean Firebase
Cloud Functions is required.

Use [MAINTENANCE.md](MAINTENANCE.md) for practical debugging, testing
and release instructions. Do not reorganize working modules solely
because a file is large.
