# VELORA architecture

## Runtime and authority

Flutter/Dart runs on Android with Kotlin/Gradle integration. Firebase Auth supplies verified identities. Firestore is the canonical workspace and application database. Cloudflare Workers exposes the existing authenticated REST API, Groq is the sole active AI provider, and Brevo supports invitation email delivery.

Workspace authority binds the account, cafeId, active canonical membership, Owner link, role and membership generation. The resolver and Rules accept equal bounded integer generations or the legacy pair with both fields absent. Owner-only operations remain server-enforced. Canonical online verification is required after restart. Limited Offline Mode permits existing read-only behavior for an eligible in-memory session.

SQLite journals mutation identities and receipt recovery. An uncertain mutation is reconciled against its original receipt before another attempt. Shared Preferences stores local preferences. Android Keystore-backed encrypted storage and verified alias deletion remain in the native bridge. There is no active Flutter caller for the cache channel and persistent cold-start admission is disabled.

## Accounts, invitations and API boundaries

Firebase Auth handles email/password registration and sign-in. The Owner verification flow checks verified email before protected workspace routing. Canonical links connect account IDs through user_cafe_memberships to cafes and the workspace members subcollection. The cafe document identifies the Owner. Inventory documents belong to that cafe. Sales and registered menu identities are stored in its sales_events ledger, and menu requirements reference inventory item IDs. These are source-level relationships; verify database structures before using them in an ERD.

The existing invitation API creates, revokes, redeems and reconciles workspace_invitations records. Redemption verifies identity and writes the linked membership and mapping through the existing transaction. Brevo handles invitation email dispatch; delivery does not grant membership by itself. The Worker also serves scoped Menu, photo, sales, Business Insights and AI operations. SQLite recovery stays separate from Firestore business records and Shared Preferences.

Production maintenance uses its separately approved developer safeguards. Normal Owner and Staff authorization follows the [practical security policy](../AGENTS.md#practical-security-policy).

## Inventory, Menu and sales

Inventory tracks ingredients and stock events. Menu identities bind requirements, units, yield, prices, classification and optional private custom photos. The Global Image Catalog matches ingredients only. Menu photos use workspace-specific metadata and the existing placeholder when no valid image exists.

Menu browsing uses bounded automatic pagination and progressive category discovery. Preserve search across the catalog, synchronized category navigation and existing English category labels in both locales. Cook Now checks readiness and atomically deducts stock for confirmed preparation. Sales recording does not repeat that deduction.

Historical registration uses deterministic event identities, exact MYR sen and a historical admission guard. It writes ledger events without changing current stock. Correction keeps original records and uses linked reversals. The Sales API exposes record, correct and status. It has no hard-delete route.

`functions/https/sales-http.mjs` reads scoped months with cursor paging and lookahead. The current Sales bound is ten pages of 100 rows. Movement and recipe-stock receipt coverage are separate. The client withholds incomplete sales and forecasts. Unobserved days do not imply truncated query coverage. Forecasting uses the existing operating-day policy, completed observations and model selection. The Flutter service evaluates Moving Average and Linear Regression on the same chronological validation observations. It requires at least 14 observations and a latest point no more than seven days old and produces seven forecast days when eligible. It reports MAE and RMSE. MAPE is unavailable when an evaluated actual is zero.

## AI and compatibility

Local model and quota settings require separate deployed verification. The observed Worker version alone does not establish the live provider configuration or quota behavior.

`functions/src/secure-groq-handler.js` locally configures Groq `openai/gpt-oss-20b`. Smart Menu validates quantities and units and links only unambiguous compatible ingredients. Owner review precedes registration. Business AI uses the existing authorized monthly snapshot, complete coverage checks and atomic receipt settlement.

Smart Cache uses scoped, validated reuse. `functions/src/ai-quota.js` implements the local contract of 20 committed successes per workspace in a fixed 24-hour window beginning at first persisted success, with separate provider and issuance safeguards. Status-only recovery observes the original ticket. Explicit resumption of an eligible issued ticket follows the existing atomic admission contract.

The cancelled standalone page has no active route. Keep the shared thumbnail resolver at `lib/screens/suggestions/widgets_suggestions/discover_recipe_thumbnail.dart` for Insights, Menu details and saved-recipe consumers. Keep shared and retained-APK routes in `functions/https/ai-http.mjs` and the existing validators, cache and receipt code until consumer retirement is verified. Existing Inventory workbook consumers continue to use `lib/logic/dataset_workbook.dart`; they do not require restoring the cancelled dedicated import preview.

## Source-verified data dictionary for diagram drafting

These are logical document relationships. Firestore uses document paths and validated references. Cardinalities describe the stored model and its authorization rules.

| Entity or path | Verified identifiers, fields and relations |
|---|---|
| cafes/{cafeId} | Workspace ID is the document key. Canonical verification requires string ownerUid, active status and schemaVersion 1. The workspace has one canonical Owner. |
| user_cafe_memberships/{uid} and cafes/{cafeId}/members/{uid} | Link documents use string uid, cafeId and status and schemaVersion 1. Membership role is owner or staff. One account mapping points to its active workspace and one workspace can have many members. membershipGeneration is either absent on both legacy links or an equal bounded integer on both. |
| workspace_invitations/{invitationId} | One workspace can issue multiple invitations. The invitation ID identifies the existing create, redeem, revoke and reconciliation flow. Redemption creates or updates the paired canonical links within the authorized transaction. |
| cafes/{cafeId}/inventory/{itemId} and inventory_movements/{movementId} under the same cafe | Workspace inventory item IDs are referenced by movement records and Menu requirements. One item can have multiple movements and appear in multiple menus. See the inventory validators for permitted quantities, units and mutation-specific fields. |
| cafes/{cafeId}/sales_events/{eventId} | This collection stores both sale events and registered menu identity documents keyed as menu_{menuId}. Sale records reference menuId. Historical sale validators use businessDate as a date string and quantity, unitPriceSen and revenueSen as integers. Historical source and row identity bind deterministic duplicate checks. A correction references originalEventId and preserves the original sale. |
| cafes/{cafeId}/dataset_imports/historical-periods-v1 | Existing historical period admission guard for that workspace. Its storage path remains in use for the guard. |
| ai_usage_workspaces/{cafeId} and ai_generation_tickets/{key} | Workspace success usage and ticket state. Usage includes successWindowStartedAt and successWindowCount. Tickets bind authorized context and the existing receipt recovery lifecycle. |

Source anchors include [workspace Rules](firebase/workspace.firestore.rules), [sales validator](../functions/src/sales.js), [inventory creation](../functions/src/inventory-create.js), [invitations](../functions/src/workspace-invitations.js) and [AI quota](../functions/src/ai-quota.js). The table is a source-verified subset. Complete field optionality, retained compatibility variants, photo and receipt schema details and deployed record conformity require further verification before a complete ERD or Data Dictionary.

### Android SQLite

[AndroidSqliteJournalPlugin.kt](../android/app/src/main/kotlin/com/example/velora/AndroidSqliteJournalPlugin.kt) creates partition with scope TEXT primary key and positive revision INTEGER, and journal with scope, address and record as non-null TEXT. The journal primary key is (scope, address) and its scope references partition. One partition has multiple journal records. The opener initializes a new database and checks the expected schema version; no upgrade path is shown in that opener.

## Sequence and data-flow anchors

- Account -> Firebase Auth -> verified email -> canonical mapping, cafe and member checks -> authorized workspace session or fail-closed access screen.
- Owner -> authenticated invitation create -> validated invitation and receipt -> Brevo delivery. Staff -> verified sign-in and redeem -> atomic canonical membership update -> workspace verification.
- Inventory or Menu editor -> role and payload checks -> existing mutation coordinator -> atomic Firestore operation -> receipt or pending SQLite recovery. Menu registration links existing ingredients. Cook Now validates readiness and atomically records deduction and recovery evidence.
- Sale entry -> authorized Sales endpoint -> stable operation identity and atomic ledger write. Historical registration uses deterministic source identity and the period guard. Monthly Insights reads bounded sales, movement and receipt pages. Flutter checks coverage and computes the forecast from returned observations.
- Owner AI action -> authorized Worker ticket -> trusted inventory or business context -> Groq when dispatch is admitted -> server validation and atomic quota/result settlement -> Flutter review. An uncertain result uses original-ticket recovery. Eligible cache reuse stays scoped to validated inputs.

## Documentation policy

Follow the [current-state documentation and FYP policy](../AGENTS.md#current-state-documentation-and-fyp-accuracy).

P2.2 plan approval is recorded in [project status](PROJECT_STATUS.md). Production reduction remains blocked on maintenance method and safety gates.

Apply the [FYP-level practical security policy](../AGENTS.md#practical-security-policy). Reuse existing controls and verified evidence, and keep production maintenance checks proportionate to the approved operation.

P2.2 now has developer IAM permission evidence and a local typed restoration round trip. Live ledger verification and guarded batch execution remain pending. See [project status](PROJECT_STATUS.md).

P2.2 execution stopped at the live ledger count check before any mutation. See [project status](PROJECT_STATUS.md).

P2.2 read-only reconciliation confirmed missing sales identities and stopped the approved reduction. See Project Status for evidence.

Phase 3 is Final AI & Functional Lock: acceptance and lock of existing functionality only, with separate scope approval for confirmed defect repairs. Phase 4 remains existing UI/UX and branding refinement only.

The proposed 435-delete sales plan uses the verified 1,035-record snapshot. The prior 585-delete plan is non-executable against that state. Await explicit approval and fresh maintenance safeguards. See [project status](PROJECT_STATUS.md).

P2.2 is completed and production verified. The approved 435-delete plan retained 600 Moka Cafe simulated sales (310 November, 290 December). The superseded 585-delete plan remains historical. December Insights still reports incomplete sales coverage, and P2.3 remains pending. See [project status](PROJECT_STATUS.md).

P2.3 reproduced the deployed Worker 81 sales page cap and verified complete monthly totals with the existing local implementation. Production repair awaits qualified backend rollout approval. See [project status](PROJECT_STATUS.md).

P2.3A stopped before deployment because the available runtime tree includes a Business AI validator change outside the pagination rollout. See [project status](PROJECT_STATUS.md).

Worker 82 supersedes the earlier deployment guard checkpoint. It serves the approved monthly sales and Business AI snapshot capacity changes. Phase 2 is completed and documentation locked. The Owner confirmed 6/6 smartphone and 6/6 tablet checks for December 2026 Moka Cafe Business Insights on Build 57 with Worker 82. See [project status](PROJECT_STATUS.md).

Worker 82 retains the 50-menu Business AI snapshot capacity and existing REST response contract. December Insights compatibility was verified live and physically on Build 57. Live AI provider and output acceptance remain pending. The existing 20-success fixed 24-hour workspace quota starts at the first persisted success. Original committed ticket status recovery uses the existing receipt path and consumes no additional generation quota or provider dispatch.

The retained Worker 82 release bundle routes completions to Groq and specifies openai/gpt-oss-20b. Deployment evidence establishes the released configuration at promotion. Build 57 December Insights compatibility passed. Live Smart Menu and Business AI compatibility still requires the approved acceptance cases.

## P3.1 - Moka Cafe Sole AI Acceptance Workspace

<!-- VELORA-P31-MOKA-ONLY-20261229 -->

Latest approved checkpoint: 29 December 2026.

This checkpoint supersedes earlier P3.1 guidance requiring
VELORA Evaluation or a separate Evaluation Owner context.

- REPLACE: Use Moka Cafe for both Smart Menu and Business AI.
- REMOVE: Superseded Evaluation workspace acceptance requirement.
- KEEP: Existing Firebase Authentication, Owner authorization,
  workspace isolation, AI quota, Smart Cache and recovery.
- LOCK: Phase 1 and Phase 2 accepted functionality.
- Phase 3 is acceptance and lock only, not new development.
- Phase 4 remains deferred until final functional lock.

The user confirms Moka Cafe is the only existing workspace
and that in-app Owner access is available.

No production workspace deletion is authorized or implied.

Retained evidence:
- Build 57 APK.
- Worker 82 deployment.
- Groq openai/gpt-oss-20b release bundle.
- 645/645 local AI test passes.
- 12/12 December Business Intelligence physical checks.
- 50 ingredients, 35 menus and 157 menu-ingredient links.
- 600 locked simulated historical sales records.

Firestore Usage screenshot, December 29-30:
- Spark Plan, RM0/month.
- Approximately 13,000 reads.
- 36 writes and 435 deletes.
- Estimated remaining reads: approximately 37,000.
- Dashboard usage is not exact billed-operation accounting.

Existing approved-run evidence records zero fresh dispatches
and zero committed successes. The user recalls no additional
generation, but exact previous usage remains unconfirmed.

Maximum acceptance allowance remains four fresh dispatches
and four committed successes, shared across both devices
and both workflows, less confirmed prior usage.

The existing 20-success workspace quota is unchanged.

Manual acceptance requires confirmation of remaining
allowance, existing in-app quota and suitable inventory.
No repeated external authentication is required for
normal in-app usage.

No fresh AI generation is authorized by this documentation
command. Live readiness and physical AI acceptance remain
pending.
Architecture boundary:
This decision changes the acceptance workspace only.
No runtime architecture, provider, API, authentication,
database, cache or recovery implementation changes.

## P3.1B Option A contract

The refined client opts into contextual advice using an English or Malay selector on the existing promotion endpoint. The selector binds the original ticket to the requested locale. Legacy requests keep their fixed Prepare, Promote and Restock response, preserving Build 57 and retained schema 2 receipts. The Worker provides dated recorded sales, menu references, readiness, usable servings and qualified shortages to Groq. The generated situation, outlook, strategy, actions and rationale are bounded and reference validated menus. Canonical identities and quantities come from the trusted snapshot. Model prose is advisory and excludes numeric characters.

The coordinator uses the existing SQLite journal store for pending tickets and one latest completed result per locale under the existing project, account, workspace and membership namespace. The Worker compares the cached context digest against its trusted snapshot before ticket issuance. A match reuses the local result without provider dispatch or quota settlement. Original-ticket recovery uses the existing status path. The existing forecast stays isolated in Flutter and retains its statistical seven-day horizon. Monthly advice uses verified sales and inventory. Groq remains the sole provider, with no model training.

## Business AI deployment boundary

Cloudflare confirmed that Worker 82 serves 100 percent of traffic for the REAL API and targets `velora-73222`. The existing Groq secret binding is present. Production retains the legacy Business AI schema 2 contract. The contextual advice, localized cache reuse and existing SQLite ticket recovery described in P3.1B remain local pending rollout. The seven-day Forecast remains separate from the Worker.

P3.1C-R1 uses the existing Firebase email/password sign-in and Windows DPAPI session storage for local qualification. Application authentication and production architecture are unchanged. The refreshed session must pass the existing live Owner authorization checks.

P3.1C-R2 retains Firebase Authentication and DPAPI storage. The local helper now passes an explicit .NET null to the atomic file replacement and reports sanitized failure categories. Application authentication behavior is unchanged.

The existing quota endpoint reports workspace lock presence. It does not return ticket identity, the lock deadline or provider outcome. Original-ticket recovery uses the existing client journal and status path. The refined Worker and Android client remain local.

AI admission creates a two-minute lease bound to the original ticket and receipt fence. Successful settlement clears its lock. Original-ticket status observes existing results and leaves the lock untouched. REAL ticket issuance can reconcile an expired admission through its atomic recovery transition and then issue a ticket. This consumes issuance capacity, with provider dispatch and successful settlement remaining separate.

Worker 82 binds a schema 2 promotion ticket to the workspace, membership generation and month. The refined contract additionally binds the advice locale. The existing compatibility path preserves legacy tickets under their original payload binding. A legacy ticket cannot be used for locale-bound generation.

## Deployment-first Business AI recovery

The refined Worker uses the same production quota and recovery component as Worker 82. Issuance reconciles an expired admission after validating its ticket, receipt, fence and lease, then issues a locale-bound ticket without taking an admission lock. Live verification confirmed this transition. The legacy schema 2 status path remained compatible. A subsequent refined generation stopped after the admission and before provider dispatch. Worker 82 was restored without modifying the outstanding ticket or receipt.

The refined Business AI Worker verifies account authority, re-reads trusted context and commits the dispatch transition after admission. Provider request construction and network dispatch follow that transition. The retained HTTP 503 and admitted records bound the failure to this interval. A normal platform outcome confirms the Worker returned the HTTP response. Existing error mapping and telemetry do not expose the specific failing transaction or call.

The Business AI post-admission path reports either the trusted-context-read or dispatch-transaction stage with an allowlisted error category through the existing Worker logging sink. It rethrows the original error and retains existing HTTP mapping, authorization, transaction and recovery behavior.

Worker 84 confirmed that status-only observation and the existing issuance recovery handle the refined locale-bound admission. The next generation stopped during the post-admission trusted context read, before the dispatch transaction. The existing adapter translates multiple underlying read failures to unavailable, so the captured category does not provide a specific Firestore error.

The trusted Business AI context and Business Insights share bounded monthly sales pagination. Business AI adds active menu page queries and a linked ingredient batch in the same authorized snapshot. Insights instead reads movement and stock-receipt streams. Within generation the trusted context is read before and after admission, with a further check before settlement. A standalone read-only production replay reused the same context and REST adapters with rollback instead of the empty read-write commit used by the deployed path. It did not exercise cumulative Worker invocation limits.

The initial Business AI snapshot qualifies context before admission and supports issuance and cache matching. The second snapshot rechecks the facts before fenced dispatch. The final snapshot guards successful settlement against changes during provider work. The local Worker replay observed 13 Firestore RPCs per complete snapshot. Production-style snapshots finish with an empty commit. Existing read-only transaction completion uses rollback and the same RPC count. A possible consolidation keeps the second full read and compares it inside the existing dispatch read hook, using the dispatch transaction and its canonical authority checks instead of opening a separate authorized transaction.

The local Free Plan prototype reused the dispatch transaction and its validated Owner scope for the second Business AI context read. This removed six external calls without changing the prompt or removing factual checks, but it did not qualify and was restored. At the maximum workload the three context snapshots still required 51 sales, menu and linked-inventory data RPCs before authority and transaction overhead.

## Bounded Business AI Lifecycle

Opt-in issue stores promotionContextDigest on the existing ticket. Generate validates fresh context and commits admission and the fenced dispatch marker together before contacting Groq. Validated provider output is staged as pendingPromotionResult on the existing receipt. Settle revalidates facts inside the existing atomic success transaction, clears the staged field and publishes promotionResult. Changed facts end the operation with zero successful charges. Status only observes. The existing SQLite journal stores the continuation flag with the original ticket. Legacy receipt status retains the original payload binding and result shape. Worker 85 implements the bounded lifecycle on the existing promotion route with the same 18 bindings and runtime settings as Worker 82. The live attempt stored `invalid-output` on the completed receipt and cleared the workspace lock before settlement. Worker 82 was restored to production traffic. The local handler records one fixed output validation category through existing Groq telemetry for locale-bound Business AI. Categories cover the envelope, truncation, missing or invalid content, malformed JSON, invalid advice structure and unknown menu references. No response content or business facts are attached. Transport failure and settlement remain separate. The concise locale-bound prompt asks Groq for interpretation and practical advice from recorded sales and usable stock. Worker 86 emitted `schema-invalid` before staging, so settlement and cache reuse did not run. The local candidate requests a strict, closed six-property JSON object from GPT-OSS 20B for locale-bound advice. Groq constrains field names and types. VELORA still qualifies the response envelope, text, collection sizes, context and canonical references. Worker 87 recorded Groq HTTP 200 followed by VELORA `schema-invalid`. The receipt closed with no staged advice, and Worker 82 was restored. Existing trusted context supplies the menu names, recorded quantities and readiness attached to the advice. The client supplies its device-local cached context digest. The endpoint confirms a matching context, and the client displays its local result. A result obtained through REST alone does not populate either Android device's journal.

### Permanent FYP Completion Standard (2026-12-30)

VELORA prioritizes approved FYP requirements, functional reliability,
essential security, data integrity, usable AI, clean responsive UI,
demonstration readiness and maintainability. Accepted functionality
is locked. Further optimization requires a confirmed defect affecting
functionality, security, data integrity or FYP demonstration.
Avoid enterprise overengineering, repeated audits and feature expansion.
Existing essential safeguards remain mandatory.

### Practical Business AI validation qualification (2026-12-30)

Worker 87 accepted the strict Groq JSON Schema request but VELORA
rejected its response as schema-invalid. The historical rejecting
rule remains unknown. Worker 82 remains the retained production baseline.

The inspected validator rejected tabs and line breaks even in otherwise
usable advisory prose. The revised Business AI validator normalizes
these whitespace characters and trims surrounding whitespace before
applying the existing limits. Required properties are checked explicitly.

The six-field strict schema, public 220/160 character limits, one-to-three
action and reference bounds, numeric restrictions, remaining control
character restrictions and canonical reference validation are preserved.

Targeted mocked handler and native integration tests passed.
This is local qualification, not proof of historical root-cause repair.
No live provider dispatch, deployment, Firebase operation or APK rebuild
occurred. Build 58 physical acceptance remains pending.

The provider request path, bounded lifecycle, quota, Smart Cache,
original-ticket recovery and unrelated functionality are unchanged.
The previous live dispatch allowance remains exhausted.

Scoped source:
- functions/src/secure-groq-handler.js
- functions/test/secure-groq-handler.test.js

Remaining work: targeted rule-level diagnostic qualification if needed,
separately approved live qualification, physical acceptance,
functionality lock, final UI/UX, final APK and FYP handover.


### Permanent Balanced Security Standard

VELORA adopts practical FYP-level security. Preserve essential
authentication, authorization, workspace isolation, transaction
integrity, quota and recovery. Avoid unnecessary security layers,
redundant checks and restrictive validation that obstructs legitimate
access or normal processing. Simplification requires evidence and
must preserve essential safeguards.

### Business AI rule-level diagnostic qualification

The existing Business AI validator retains whitespace normalization,
strict JSON Schema, public text and collection bounds, numeric
restrictions and canonical menu-reference validation.

Generic schema rejection is refined into fixed internal categories:
schema-fields, schema-text-type, schema-text-empty, schema-text-length,
schema-text-numeric, schema-text-control, schema-actions and
schema-references. Existing menu-reference-invalid is preserved.

No raw provider response, private advice or credentials are added
to telemetry. Public client errors and validation semantics remain
unchanged. No additional network or database calls are introduced.

Targeted handler and mocked native Business AI regressions passed.
Worker 87 historical rejection remains unknown. Worker 82 remains
the retained production baseline. Live qualification is pending.
One approved fresh dispatch remains unused by this local batch.

Build 58 is preserved. No APK rebuild, ADB, production deployment,
live Firebase operation or Git push occurred.


### Business AI live validation boundary

Worker 88 matched the qualified release module. Its live request reached Groq and received HTTP 200. VELORA rejected the decoded actions field at `schema-actions`, which requires an array of one to three items. The rejection occurred before staging and the original receipt closed as `invalid-output`. Worker 82 was restored. The preserved client lifecycle checks a context-matching local cache and recovers a known ticket by status. This run produced no committed result to qualify either successful retrieval path.


### Business AI action normalization

Worker 88 failed the previous strict local action shape check. The existing Groq-only provider validator now wraps a single string, skips blank strings, normalizes tabs and line breaks, and returns the first three validated actions. Each retained item still passes text type, length, numerical and control-character checks. Objects are never converted into text and an empty result fails validation. The provider schema and Build 58 public action array are unchanged. Mocked issue, generate, settle and original-ticket status checks passed through the existing lifecycle. Production qualification remains pending. Under Stability-First, Smart Menu is completed and locked, dedicated cleanup is cancelled, and the cross-version quota display discrepancy is deferred.


### Business AI settlement and stock readiness

Worker 89 verified the Groq-only flow in production. The repaired validator delivered three actions through the existing bounded settlement. The receipt stored the result, same-ticket status returned an identical result, and Smart Cache returned a context match without issuing another ticket. The workspace success counter increased once and the lock cleared. Canonical readiness values were preserved in the response. The prose proposed a pastry combo without explicitly making it contingent on usable stock while all three canonical references were unready. This content acceptance failure led to Worker 82 rollback. The committed receipt was preserved. The later acceptance review removed the explicit readiness wording criterion. It maintained factual and inventory integrity checks. The provider receives daily quantities sold and qualified menu facts, with no customer counts to support the committed claim of steady customer flow. Worker 82 remains active. Device retrieval requires an existing context-matching local cache or a recoverable ticket on that device and compatible backend service. Stability-First keeps Smart Menu completed and locked, dedicated cleanup cancelled and the cross-version quota display discrepancy deferred.


### Business AI factual claims and proposed actions

Only the locale-bound Groq system prompt was refined. It directs Groq to use recorded quantities for sales descriptions, avoid unsupported customer claims, frame interpretations as possibilities and present future strategies and purchases as proposals. Purchase recommendations may name ingredients without implying a recorded shortage. The instructions to resolve shortages before selling unready menus and avoid expired stock remain. The request schema, normalization, permission checks and result lifecycle continue to use the existing implementation. The targeted mocked native request and recovery test passed. Live Groq behavior remains unverified for this prompt.


### Worker 90 production boundary

The deployed prompt distinguishes recorded facts from proposed strategies and purchases. The Groq response reached the existing Business AI validator, which rejects Unicode numeric characters in advisory text. It returned `schema-text-numeric`, before staging or settlement. The failed receipt closed as `invalid-output`, the lock cleared and the same workspace success window did not increment. The prior Worker 89 result was recovered during preflight and preserved. Groq remains the sole provider.


### Business AI numerical text compatibility

Worker 90 rejected advice under the former Unicode numeric-character check. The locale-bound validator now accepts numeric text within the existing string, length, control-character, action and canonical-reference constraints. The Groq prompt permits suggested figures and requires recorded figures for factual claims. Structured output, model configuration, normalization, settlement, cache and original-ticket recovery are unchanged. The Build 58 advice parser checks text type, nonblank content, length and action count, without a numeric-character filter. Targeted mocked settlement and recovery verified numeric strings in the existing response contract.


### Worker 91 numeric repair preflight

Worker 91 deployed the qualified removal of the blanket numeric-character filter and prompt prohibition. Groq remains the sole provider. The existing authenticated quota request succeeded. The prior Business AI ticket status request returned `invalid-argument` before issue, generation or settlement. Worker 82 was restored. This attempt did not exercise the numeric repair on live provider output or change the status, cache, quota or settlement architecture.


### Live qualification and active-ticket recovery

Successful retrieval of a terminal historical ticket is not required during qualification when retained lifecycle evidence establishes no unresolved generation. Existing backend authority, context, lock, quota and same-ticket recovery remain in place. Worker 91 issued an English ticket using the simplified procedure. A live Groq response reached the existing advisory text-length validator, which rejected it before staging. The failed receipt reached a terminal state and the workspace success window did not increment. No runtime source or architecture changed.


### Business AI response boundaries and compatibility

The Groq JSON Schema still requests six typed properties for predictable model output. The locale-bound parser accepts a whole JSON object wrapped by one JSON code fence and ignores unused provider properties. It preserves transport, refusal, termination, malformed JSON, secret disclosure and control-character protections. The overall budgets remain 2,048 completion tokens, 65,536 provider response bytes, 8,192 extracted content characters and 8,192 serialized result bytes. The serialized limit is checked before staging so an oversized result follows the existing invalid-output path. The Flutter client keeps its existing 65,536-byte HTTP response cap and the journal retains its existing platform budgets.

Advisory prose and action strings no longer have individual length caps. Missing or blank prose and empty action or reference lists are permitted when usable advice remains. The canonical result keeps established identity, month, locale, digest, provider and advice keys. String or list forms, whitespace and duplicate optional entries are normalized, with the existing presentation capacity of three distinct actions and three canonical menu rows. Explicit unresolved references remain controlled failures because the server cannot establish that related advice is independently accurate. No menu identity, sales quantity, readiness or prose is invented. Clear sections are rendered only when populated in the existing scrollable Flutter layout.

Existing receipts and cache entries use the same result shape and SQLite journal keys. Historical results within the prior contract remain readable. The revised Flutter decoder removes duplicate per-field restrictions and accepts partial content with intact identity and canonical row checks. Build 57's legacy contract is unchanged. The preserved Build 58 enforces its earlier text, populated-section and row requirements. A coordinated Worker deployment and updated qualified APK are required before live expanded responses are served to Android. No schema migration is required.


### Flexible Business AI coordinated release

Build 59 contains the revised Flutter response decoder and optional-section rendering. The matching local REAL Worker package replaces only the qualified Business AI handler in the retained Worker 91 package. Existing runtime and binding configuration match that package. The local bundle source map verifies the included handler. The previous 45/45 mocked checks support contract compatibility. Build 58 still enforces the earlier limits. Coordinate a client transition with Worker activation to avoid delivering expanded advice to older clients. Existing receipt, cache and journal formats are preserved. Live compatibility and native SQLite physical verification remain pending.


### Build 59 inactive candidate

Worker 92 contains the same module bytes as the qualified offline flexible-response bundle. Production binding metadata and runtime configuration matched Worker 82. Worker 92 remains inactive while the client transition is verified. Build 58's older decoder can reject expanded advice. The existing quota, Smart Cache, atomic settlement, and original-ticket recovery are unchanged. No architecture, runtime configuration or bindings were edited.


### Worker 92 provider boundary

Worker 92 served the qualified flexible-response bundle. Trusted context and ticket issue passed, but Groq returned HTTP 400 before usable output reached normalization. The existing failure path completed the receipt as `provider-rejected`, cleared the lock and preserved successful-generation quota. Same-ticket status returned `unavailable`. Worker 82 was restored. Runtime code and bindings were preserved.


### Provider HTTP error evidence

The REAL Business AI lifecycle uses the existing Groq dependency adapter. It posts the hard-coded GPT-OSS 20B model and closed six-field structured JSON schema. The response wrapper checks rate-limit headers on successes or HTTP 429, then returns the response. Transport telemetry records status and a coarse category. The shared request handler throws on HTTP 400 before accessing provider response content. The public result is HTTP 503 `unavailable` and the receipt category is `provider-rejected`. Error type, code, parameter, message and provider request identifier are not retained by that path. No application or backend changes were made during diagnosis. A Business AI-only, bounded and sanitized capture at that boundary is a proposal only and is not implemented.
### Business AI R3 offline release checkpoint

Checkpoint: 2026-12-30 03:36:05 +08:00.

- Local R3 candidate replaces strict provider JSON schema with JSON Object Mode for localized Business AI only.
- Existing Build 59 response contract and canonical menu references remain unchanged.
- Provider diagnostics use the existing observer with allowlisted fields, an 8192-byte body limit and a 150 ms read limit.
- No new dependencies, services, APIs or infrastructure.
- Production remains on the last verified Worker 82 baseline; R3 is not deployed.

### R3.4 - Business AI inactive release checkpoint

- Status: Executable prepared offline; candidate uploaded but inactive.
- Qualified tests: 37/37 reused without rerunning.
- Wrangler: 4.171.0.
- Local executable SHA256: 7195FEBAF3C779FAD71CFFB25434FE53E27CC348697C54BA35E7275A36755518.
- Candidate version: 545dd2f5-1e15-410c-a56c-32f4b34162f3.
- Rollback version: 730df096-a4c9-4ef9-b6db-f165c2a2da37.
- Worker 82 remained at 100 percent after upload.
- Remote candidate and rollback version identities verified.
- All 18 returned binding records and script runtime metadata match.
- Remote executable byte verification and fresh Firestore quota monitoring remain pending.
- No activation, live Groq dispatch or APK rebuild in this checkpoint.
- Builds 57-59 retained. Unrelated functionality remains locked.
- Original Worker 92 HTTP 400 cause remains unknown.
- Live qualification and physical acceptance remain pending.
- GitHub synchronization remains pending.

## R3.4O-R1 - Controlled Business AI activation

- Checkpoint UTC: 2026-12-29T20:06:59.4019188Z
- Historical status at activation: Worker 93 served 100% for controlled APK qualification. Superseded by the rollback and manual-generation checkpoint.
- MODIFY: Production Worker allocation from Worker 82 to Worker 93.
- Candidate: 545dd2f5-1e15-410c-a56c-32f4b34162f3
- KEEP: Worker 82 rollback baseline (730df096-a4c9-4ef9-b6db-f165c2a2da37).
- KEEP: Builds 57-59, existing architecture, security and unrelated functionality.
- Verification: Retained remote module integrity and 37/37 offline tests reused.
- Firestore monitoring: 42169 reads, 202 writes, 435 deletes.
- Estimated remaining headroom: 7831 reads, 19798 writes, 19565 deletes.
- Monitoring is delayed and does not establish exact remaining quota.
- No new upload, APK rebuild, source modification or direct Firestore operation.
- Zero Groq dispatches from activation command.
- Live qualification pending: maximum one controlled smartphone Business AI entry using Build 59.
- Tablet Business AI remains closed.
- Physical acceptance, live result, quota, receipt and cache verification remain pending.
- GitHub synchronization pending approval.
- Rollback: Restore Worker 82 at 100% if qualification fails.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-BusinessAI-R3-OfflineRelease-20261230-033605-395\apk-live-qualification

### Business AI entry and manual admission

The Business Insights widget no longer queues generation from tab selection or monthly data load completion. Tab entry invokes the existing coordinator in entry-only mode. An existing SQLite ticket has priority and uses its original status and settlement operations. When only a validated locale-scoped cache exists, the coordinator supplies its digest to the supported promotion cache check. A miss ends the entry check. An empty journal needs no promotion request.

Only Generate or Generate again can reach new admission. The coordinator retains its exclusivity guard, authority checks, context matching, journal claim before dispatch, original-ticket recovery and successful-result settlement. Groq remains the sole provider and the qualified prompt and flexible output handling remain in the Worker. The automatic-entry admission design is superseded. The existing Worker 93 live delivery failure remains unresolved and Worker 82 is the recorded rollback baseline. Android 1.0.0 Build 60 packages the manual client through the existing release configuration and production Dart definitions. No backend rollout was part of the build.

### Continuation cache check and Worker compatibility

Build 60 sends Business AI requests through BusinessInsightsTransport. It requests locale-bound result version 2 with continuation and persists issued tickets before generation. Worker 93 supports the issue, generate, settle and original-ticket status operations and flexible Groq advice. The retained Worker 82 legacy parser rejects adviceLocale. Its successful Insights data read or quota read cannot establish promotion compatibility.

The local continuation handler now returns cache-match or cache-miss when a qualified context digest is supplied. A stale digest previously fell through to fresh issuance on an unlocked workspace. The terminal cache response prevents ticket and issuance-counter writes. A manual tap can issue without the digest after a miss. Status recovery continues to use the original ticket without redispatch. Legacy promotion and the deployed versions are unaffected by the local repair.

### Corrected Worker release boundary

The corrected REAL `rest-api` package uses the retained Worker 93 inputs and runtime configuration with only the qualified promotion handler changed. A source-map comparison of both bundles verified that the handler is the sole changed input. Cache misses return without ticket issuance, and explicit Build 60 Generate retains the existing locale-bound continuation, flexible Groq advice, quota and receipt contract. Release preparation required no client or provider changes. The uploaded Worker 94 executable matches the offline module byte-for-byte. All 18 returned binding records and runtime metadata match Worker 93. See Project Status for version IDs and executable and manifest hashes.

### Controlled Worker 94 runtime checkpoint

The production allocation changed from Worker 82 to the verified corrected Worker 94 executable. The Build 60 client and response contract were preserved. Entry uses only cache or original-ticket checks. Existing telemetry is being captured for the controlled entry and later authorized tap. The captured smartphone entry invoked Insights reads and the quota endpoint. It did not reach promotion and the workspace issuance and attempt counters did not change. One Owner tap produced three successful promotion requests, one Groq dispatch and a completed success receipt. The same success window advanced once, the staged result and admission lock cleared, and the result reached Build 60. Worker 82 remains the rollback version.

Delivery and content quality are separate gates. The delivered text exhibited past action dates, December wording in the January 2027 outlook, a cumulative-sales comparison with per-record serving limits, potentially unsupported staffing and margin assumptions, and dense formatting with question-mark separators. The current code and provider contract were preserved.

### Provider-only planning context

The existing AI HTTP composition passes its trusted server clock into the promotion lifecycle. When the handler prepares the locale-bound Groq request, it adds `currentBusinessDate` in Malaysia time and `planningMonth` for the following calendar month. The existing `month` and `through` fields retain their reporting roles. The production snapshot still qualifies only the supported current business month. Planning values are sent only to Groq and are excluded from the existing trusted-context digest, public response and receipt.

The prompt explains that `recordedQuantity` is cumulative reported sales, `servings` is recipe batch yield, and `maximumServings` estimates usable-stock servings at the snapshot with a per-record cap. Authorization, admission, settlement, response normalization, cache matching and recovery retain the Worker 94 contract. Worker 94 remains the live baseline. The new prompt is locally qualified and its live quality remains pending. The Flutter false-pending defect is deferred, and Phase 4 owns Business AI presentation and Splash Screen redesign.

### Phase 4A presentation and cache probe behavior

Business Insights keeps the existing recommendation response and uses theme typography and spacing for paragraphs, separate action rows and sales evidence. The cache-only continuation request includes the cached digest. Transport treats that request as a read-only probe under Worker 94's contract. A refresh or retry may repeat the cache check. An uncertain fresh issue or dispatch retains its existing receipt recovery behavior.

Flutter Splash uses the dark design-system theme, and Android launch drawables and launch themes use the matching dark teal background. Welcome and the normal Android theme retain their existing styles. The splash animation, reduced-motion behavior, session restoration and routing contracts remain in place. No backend or provider changes were made in Phase 4A.

### Synchronization dependency boundary

The bounded promotion handler calls `stagePromotion` in the quota module. The trusted context flows from the AI HTTP adapter through the sales HTTP snapshot reader and Firestore store. The retained Worker 94 package establishes provenance for those backend dependencies. The scoped Flutter tests use the existing historical Suggestions widget fixture copied into the test tree. The publication review found mixed Forecast, Workspace Menu and dataset changes in the required paths. No runtime architecture changed during reconciliation.

### Consolidated source and dependency closure

The publishable snapshot includes the verified bounded promotion handler, quota and `stagePromotion` operation, trusted sales context reader and Firestore adapters. It also includes the previously qualified detailed Menu classification and Dataset Import retirement. Dashboard and Insights use the approved observed-operating-day Forecast sampling and retained history limit. The historical Suggestions widget remains a test-only fixture.

Android startup and Flutter workspace session source use the protected Build 56 pre-lease versions. Deferred workspace-cache and authority-lease trials remain outside the published source. Canonical online startup, existing SQLite receipt recovery and the production Build 60 and Worker 94 contracts are preserved.

### Build 61 release preparation

The matching release will use the retained REAL Worker configuration and existing Android production and signing configuration from an isolated checkout of the verified source baseline. Deferred workspace-cache and lease work remains outside the release snapshot.

### Matching Worker verification and Build 61 blocker

The verified Worker package preserves the Worker 94 runtime configuration and includes the two approved Business AI input changes. The pinned Android source fails resource linking: the launch layer list supplies a direct color literal where android:drawable requires a resource reference. No functional source was edited during release preparation.

### Corrected Android splash and verified Build 61

The base and v21 launch layer lists now use inline rectangle shapes with the existing #101C1D solid fill. Theme references and color-valued attributes stay the same. Neither XML file is a Worker input, so the verified executable and runtime configuration remain compatible.

### Build 61 startup diagnosis hold

Build 60 and Build 61 evidence preserves the Flutter engine, launcher activity, core Firebase initialization and session restoration source. Build 61 changed splash presentation and uses the published pre-lease native activity and workspace-session implementations. The startup comparison does not establish which boundary failed on the reported device. Identify native launch, first Flutter frame, Firebase initialization or session routing before a repair.

### Build 61 runtime diagnosis interrupted

ADB reached Android user 0 and resolved the installed app path. The device went offline before a cold launch, so no native, Flutter, initialization or session-routing boundary was observed.

### Build 62 visual lock and restoration hold

The Build 60 and Build 61 Flutter splash state lifecycle, session restoration, navigation gate and logo and wordmark animation are identical on source comparison. The changed wrapper selects light or dark presentation, and native launch resources provide the associated background. Restoring the five verified startup files therefore also restores the previous visual treatment. The current pinned splash has no separate three-dot indicator in the inspected widget. Its approved asset or source reference remains to be established.

### Build 62 dark teal diagnostic candidate

The splash uses the Build 60 widget and builder structure with a dark presentation subtree. The existing responsive layout and official brand assets are reused. Three dots fade in with the existing animation and have no timer, completion callback or routing responsibility. Existing native launch colors and the light status bar icon treatment match the dark presentation. Startup initialization and session routing are unchanged.

### Build 63 native launch isolation

Build 63 uses the exact Build 60 base and v21 launch drawables plus the day and night launch theme definitions. The existing manifest LaunchTheme and Flutter NormalTheme references are unchanged. No other version-specific launch override was present. Flutter splash, authentication and routing are unchanged. The Flutter application and engine libraries match Build 62 across all three packaged ABIs.

### Build 63 failure and Build 60 recovery gate

Build 60 packaged the native workspace-cache channel and Build 63 does not. The authority-lease and mutation-guard additions in the retained Build 60-era workspace session source are excluded from the publication baseline. No production Dart caller of the cache channel or offline lease was identified. Both source variants retain Flutter engine registration and the SQLite journal plugin. The packaged manifests differ only by version code and engine bytes match across the three ABIs. The startup dependency remains unconfirmed.

### Build 60 source provenance recovery

The standard Flutter Android plugin registrant is a generated Java source ignored by Git. The working Build 60 packages its class in DEX. The isolated direct Gradle flow for Builds 61?63 lacked the generated Java source and the resulting APKs lack the class definition. In Build 60 the registrant invokes Firebase Auth, Core and Firestore, lifecycle, image picker and SharedPreferences registrations. This missing integration can affect Firebase initialization before the first Flutter frame. Device causation remains pending. SQLite and canonical workspace startup remain in scope to preserve, and no deferred cache or lease dependency was established.

### Android isolated release plugin generation

Build 64 regenerates the standard Android GeneratedPluginRegistrant using the existing Flutter SDK and pinned dependency configuration. Java compilation and packaged DEX inspection verified registration for Firestore, Firebase Auth, Firebase Core, Android lifecycle, Image Picker and SharedPreferences. The generated file stays ignored by Git. The isolated release workflow must generate and verify it before Gradle and verify the class in DEX after Gradle.

The Flutter splash and startup routing remain unchanged, and the native launch resources remain the Build 63 isolation baseline. Canonical workspace verification and SQLite recovery remain intact. No manual plugin registration, native workspace cache or offline authority lease was added.

### Phase 4C Dashboard design checkpoint

Phase 4C changes Dashboard presentation and connects the Account avatar to the existing Home Account tab. Weekly presentation aggregates the existing daily sales rows into current and preceding seven-day periods. Monthly presentation uses the existing month-to-date total and prior snapshot when available. The Dashboard adds no reads for comparison and identifies unavailable prior coverage and partial current coverage. Financial calculations, Forecast models, recommendation selection, SQLite and startup/plugin registration are unchanged.


### Phase 4C.2 Menu categories and combined Build 65

Inventory Menu groups known classification IDs only in the presentation layer. Group labels feed the existing category sections and rail. Search accepts both previous classification labels and grouped labels. Other classifications already delivered to the view retain their labels. Service validation, Firestore classifications and menu relationships remain as before.


### Phase 4C.3 Insights and Build 66

The Insights view groups existing daily sales snapshots into Monday-start calendar weeks clipped to the selected month. The chart preserves zero, unavailable and unobserved values. Sales, reversal and Business AI callbacks keep their existing service and authorization contracts. Forecast presentation uses existing dated projections, menu photos when present in the snapshot and existing recorded demand history. Insights lacks the linked recipe and usable-stock inputs for stock-capacity or preparation estimates. The Dashboard keeps its existing stock-aware calculation and chart scaling.

### Add Menu Save and Build 66 reconciliation

In the isolated source, WorkspaceMenuCoordinator.mutate records the existing transport dispatch callback. A create failure before dispatch releases only its own journal claim after rechecking Owner authority. The editor retains the draft for a deliberate retry. A request that may have been dispatched still follows the original receipt recovery path. The local defect correction does not change the Worker contract, Firestore schemas, atomic writes, receipt identifiers or authorization. Build 66 predates the local correction. Firestore usage remains constrained based on the latest retained Owner report of approximately 49,000 of 50,000 daily reads. No fresh usage measurement was made. Live AI recommendation quality and cache reuse remain pending.

### Build 67 Save Menu release checkpoint

The reconciled WorkspaceMenuCoordinator repair releases the matching create claim when failure occurs before the existing HTTP dispatch boundary and Owner authority remains current. Once dispatch is possible, the same journal and receipt-only recovery apply. No backend or schema changes. The end-to-end offline Smart Menu fixture uses mocked HTTP and local journal state.

### Flutter Splash branding colour correction

SplashPage passes optional colours to the existing VeloraBrandSymbol and VeloraWordmark renderers. Source-in blending uses the existing PNG alpha masks. Shared callers still omit tint. Android native launch, global theme definitions and startup routing are unchanged.

### 2026-12-30 - Splash dual-tone correction

Splash opts into a ColorFilter.matrix on the existing dark symbol. Brown #BB9377 maps to #88D1D1; cream #E8D9C9 and alpha remain unchanged. Default symbol consumers retain their existing rendering.


### Build 69A Dashboard and Insights

Dashboard and Insights reuse weeklySalesRows and BusinessRevenueChart with compact and detailed heights. The renderer uses recorded daily revenue and preserves month clipping, calendar week boundaries, gaps, zeroes and negative totals. Current Dashboard snapshots and the Insights month selector retain their existing data wiring. Business AI presents existing records and advice with no backend or contract changes.


### Build 69B Menu Details and Add Menu

Menu Details renders ingredients in their existing order and conditionally displays verified cost rows without changing formulas. Add Menu eligibility reuses existing validators. The create coordinator and its pre-dispatch claim release and uncertain-dispatch receipt observation are unchanged.


### Build 69C and consolidated Android candidate

Sales records capture optional unitCostSen at the sale and retain it on reversal. The complete-period gross profit is unavailable when net quantities lack recorded cost. Imported historical rows explicitly carry null cost. Dashboard and Insights use the same grossProfitSen for the equivalent snapshot. Menu Details estimates still use existing purchase costs, quantities, compatible units and yield.


### Build 70A Dashboard refinement

Dashboard reuses BusinessRevenueChart in optional inline mode, with framed presentation kept as the default for Insights. Financial values use the same existing aggregates. The recommendation grid uses intrinsic content size and equal flex allocation in both columns. Recent Activity retains its original rendering and data wiring.

### Consolidated Build 70

The sticky Menu Details footer shows the existing estimated batch revenue for explicitly per-serving prices and a full-width preparation action. Quantity selection remains in the existing confirmation flow. The source has no supported menu description field. Costing requires verified purchase rates joined by ingredient identity and compatible units.


### Build 70 Dashboard physical feedback refinement

Recommended for You keeps the same evidence selection and routing. The display uses concise copy, existing card sizing, and local spacing. Recent Activity retains its existing widget and wiring.


### Build 71 Dashboard sizing and Android candidate

Recommended for You keeps the existing equal-height intrinsic grid, 12 dp padding, 8 dp gaps and current navigation. The earlier 205 dp phone measurement resulted from fallback-font wrapping in the widget fixture. No runtime sizing rule was added.

### Build 71 Owner physical UI/UX acceptance

The accepted Build 71 UI/UX baseline is locked. This checkpoint records Owner physical acceptance only. AI Generation Refinement is pending and existing runtime contracts remain in force.

### Forecast final refinement

businessDemandForecasts in lib/services/business_insights_service.dart supplies seven dated daily estimates and their total. Forecast presents the first day or that existing total. Observations count completed workspace operating days from each menu first recorded sale, including per-menu zeros on days with other workspace sales. The Insights snapshot lacks the linked recipe requirements and usable inventory used by Dashboard to calculate preparation and stock capacity. No service calls or algorithm changes.


### Build 72 Forecast and Dashboard outlines

DashboardContent.cardOutline uses #AEB7B7 in Light Mode and the existing neutral outline token in Dark Mode. The accepted Overview uses the inline chart with no nested border. The existing seven-day Forecast contract is preserved. Monthly Forecast is CANCELLED by Owner decision, superseding the prior deferral. Tomorrow and Weekly Forecast remain active. Monthly Sales remains active.


## Post-Build 72 Forecast presentation

The isolated release change in lib/screens/suggestions/business_insights_page.dart derives Forecast sorting, five-item pages and accordion state from the existing loaded forecasts. Sorting compares raw demand and retains the original order for ties. Period, sorting, page and month changes reset the selection. Period changes reuse the loaded data. Existing month navigation, recorded history, daily estimates, model selection, validation, MAPE and transport contracts remain intact. No request or listener was added.


## Business AI point formatting

The Business AI prompt requests bullet markers within existing string fields and one unnumbered action per existing actions entry. Markers survive whitespace normalization. The Flutter report renders points and numbers locally and accepts plain cached text. No response field, validation, data-loading or recovery change.

### Business AI flat layout R2 - 20261230-204725-527

- STATUS: Locally qualified; physical acceptance pending.
- MODIFY: Flat Business AI report, centered Total Sales,
  balanced 1dp dividers and aligned supporting sales data.
- REMOVE: Outer report card and redundant internal padding.
- REPLACE: Combined supporting sales text with separate
  menu-name and quantity widgets preserving existing values.
- TEST: Updated the existing presentation assertion to
  verify separate values, row alignment and flat report.
- PREVIOUS R1: 81 tests passed; one obsolete combined-text
  expectation failed. Source and documentation rolled back.
- R2 VERIFICATION: Scoped analysis and focused V47 Business
  AI widget qualification passed. Protected hashes matched.
- KEEP: Qualified bullet and number renderer, cached data,
  Forecast, backend, Groq prompt, security and all unrelated
  functionality.
- ADD / CANCEL / MERGE: No additional feature changes.
- SOURCE: lib\screens\suggestions\business_insights_page.dart
- TEST FILE: test\ai_insights_scoped_test.dart
- PRODUCTION: No production requests or Firestore operations.
- APK / GITHUB: Unchanged.
- RISKS: Physical layout and live AI output acceptance pending.
- ROLLBACK: C:\Users\23000\AppData\Local\Temp\VELORA-BusinessAI-Flat-R2-20261230-204725-527

### Build 73 - Consolidated offline APK - 20261230-205544-306

- STATUS: Locally packaged and verified; physical acceptance pending.
- MODIFY: Temporary Android build version only; restored after build.
- ADD: Build 73 APK in Downloads.
- KEEP: All qualified application source, backend, tests, assets,
  existing APKs, security and architecture.
- REMOVE / CANCEL / REPLACE / MERGE: None.
- INCLUDED: Build 72 Dashboard baseline, qualified Forecast compact
  refinement, Business AI point formatting and flat report R2.
- VERIFICATION: Existing qualified test evidence reused. No repeated
  regression suite. APK package, version, signature, archive and
  three compiled Flutter architectures verified.
- APK: C:\Users\23000\Downloads\Velora 1.0 - Build 73.apk
- PACKAGE: com.example.velora
- VERSION: 1.0.0
- VERSION CODE: 73
- SHA256: 1CAAF1C3BB8A2718C1B3A925C77B381E546B8899C862D9AC0C473BF4B83D5ABB
- SIZE: 72367373 bytes
- SIGNER: D34D110BA42EB61D5A3643A9E8A9AC49E148E0074AB13268401564498ABB403D
- SIGNING: Existing evaluation signer, not final production signing.
- FIREBASE / BACKEND: No production operations or deployment.
- GROQ: Locally qualified prompt remains pending Worker deployment
  and live output qualification.
- CHROME: Temporary preview deferred; network isolation not verified.
- GITHUB: No commit or push; source reconciliation remains pending.
- RISKS: Physical phone/tablet acceptance and live AI qualification
  remain pending. Final release not approved.
- ROLLBACK: C:\Users\23000\AppData\Local\Temp\VELORA-Build73-20261230-205544-306


## Post-Build 73 Menu initial loading

In lib/screens/inventory/inventory_page.dart, the former catalog scroll and search callbacks fetched subsequent pages after publishing the first page. The Menu loader now traverses the existing 10-record cursor chain sequentially and publishes only after the terminal cursor. Per-request authority checks and cross-page duplicate rejection remain. The retained tab state reuses the completed list, and the lazy grid remains. Backend contract, Ingredients loading and offline restrictions are unchanged.


## Add Item and Edit Item purchase-cost gate

inventory-create.js and inventory-update.js reject purchaseCost writes for non-Owners. A universal form requirement would conflict with existing Staff create and metadata-edit flows. Reviewing Menu costing also confirmed that the supported selling-price basis is per_serving, with missing basis treated as unavailable for revenue-based estimates.


## Owner-only ingredient purchase information

Add Item and Edit Item reuse the existing purchase-cost codec and secure request fields. Add preserves the entered quantity and unit before stock normalization. Edit validates saved purchase data and omits the cost field on unchanged metadata saves. The existing menu details and preparation readers request linked private costs for Owners. Costing, the per_serving price basis, backend and authorization contracts were held.


## Linked Menu costing verification

Linked Menu qualification used the existing readPurchaseCosts seam with a mutable fixture. Reopening obtained the updated rate and recomputed serving cost, batch cost and gross margin on the existing per_serving basis. No application code or backend contract changed.


## Menu Details and preparation quantity

inventory_page.dart owns the Menu Details serving selection and passes it to workspace_recipe_details.dart for review. The registered Menu review renders the selected quantity without a second stepper. Existing callers without a selection keep the legacy review control. Owner subset preparation retains its configured-yield rule. Existing stock and costing calculations are reused. The selector triggers no requests or mutations.


## Final UI/UX checkpoint and costing guidance

Menu costing keeps the existing Owner gate and shows informational guidance after loading when the estimate is unavailable. This checkpoint changes only the two localized strings. The proposed shortcut, additional navigation and missing-ingredient selector are cancelled. Costing and secure preparation contracts remain locked. Build 74 is on hold and physical acceptance is pending.


## Final Insights Sales presentation

The Insights Sales presentation opts into adaptive full-currency ticks on the existing shared chart. Dashboard and Forecast retain the existing chart defaults. Weekly aggregation, revenue comparison, ranking, permissions and transaction flows remain unchanged. The outlined card replaces the former cardless decision. Sell Menu and Activity History remain separate design directions. Build 74 is on hold.


## Sell Menu contract gate

Registered preparation and sales use separate transactions and recovery paths. Preparation receipts cover deductions and movement/activity records; recordSale creates an independent financial event using a submitted price. Existing reversals affect only the ledger. There is no durable linkage that identifies prepared servings already deducted for a later sale. Sale and deduction must share one atomic transaction and recoverable identity if an integrated path is approved.


## Dual Sell Menu financial snapshot gate

The dual design supersedes removal of standalone preparation. The existing sale event stores integer unitCostSen and checks grossProfitSen as quantity times unit profit in the sales handler, Insights reader and Flutter receipt validator. Existing Menu Costing rounds an aggregate batch cost once. The retained three-serving fixture rounds to 2 sen per batch and 1 sen per serving, which the ledger would multiply to 3 sen. Preserving both exact results requires explicit approval of the integrated financial snapshot contract. Ingredient purchase rates remain Owner-only, and sale and preparation currently have independent recovery records.


## Option B and financial visibility gate

Option B keeps batch estimates in Menu Costing and the current rounded per-serving ledger formula. Option A was not selected. The existing monthly endpoint authorizes active Staff and returns publicEvent records with unitCostSen and grossProfitSen, plus totals containing gross profit. Originating an integrated sale as Owner does not scope later reads to Owner. Private ingredient rates are Owner-only. Integrated sales require a safe projection policy for derived amounts and aggregate inference before implementation.


## Dual Sell Menu and financial visibility

The registered sale descriptor binds menu version and preparation plan to the existing sale operation identity. The existing recipe stock handler stages deductions in the sales transaction and records its existing stock receipt under the sale event identity. Existing sales status and SQLite recovery confirm the committed event. Owner status and history retain financial values. Verified Staff membership receives null protected receipt values and operational-only aggregates. Sales and Dashboard views also gate financial metrics by role and reuse existing authority invalidation. The typed ledger and Firestore collections remain unchanged.


## Activity integration contract gate

The inventory activity reader pages 20 records by createdAt. Sales history is an Insights business-month snapshot, with bounded reads and incomplete coverage withheld. A cross-month latest-five or chronological feed needs a bounded sales cursor and backend receipt projection. Integrated stock receipts use the sale event ID as their operation ID, but the activity reader does not expose that join. Existing ledger events do not persist the registered-sale mode separately.


## Chronological sales activity read

The read-only sales activity endpoint uses original createdAt timestamps and document identities in descending order, keeps nanosecond cursor precision, reads at most 21 sale or reversal rows, and batches receipt lookups for the returned sales. It scopes receipt identity by workspace, actor, generation and sale event ID. Staff financial values remain redacted. Business-month Insights continues separately.


## Unified activity Flutter checkpoint

The Flutter merge uses original timestamps and stable identities with independent continuation buffers. Receipt IDs are carried across pages, and stock entries are suppressed only after linked sale evidence is read. Queries are bounded. Unavailable sources fail the page so it can be retried. The sales index remains undeployed.


## Activity Details and reversal access

The chronological sales endpoint batch-reads existing reversal markers for Owners to project eligibility. Activity Details uses original recorded values and shares the existing financial-only confirmation and journal-backed coordinator. Unknown historic pricing basis and preparation metadata are not inferred.


## Global Teal theme checkpoint

The existing PNG carries the Dark symbol colours, so the Splash runtime Dark tint was removed. Geometry, dimensions and alpha remain as qualified. Existing theme, authentication, layout and animation structure is retained.


## Activity History qualification and Teal reconciliation

Open activity details now observe a scoped session invalidation signal and workspace replacement. The fix in workspace_session.dart and activity_page.dart leaves transaction and permission contracts intact. The chronological reader depends on recorded transaction timestamps. Monthly history remains available for coverage outside that contract.


## Initial monthly read reuse

The existing BusinessInsightsService owns a pending-future map keyed by month and authority revision for opted-in Dashboard and Insights initialization. Entries are removed on completion or error. Explicit reads bypass and detach the pending entry. No completed monthly data is cached by this change.


## Build 74 availability and compatibility gate

Worker 94 retains workspace menu and business-month Insights routes. Its verified executable lacks /sales/activity, registeredSale and Staff financial projections. The latest unified reader requires the sales route and fails the page when that dependency fails, affecting even existing inventory activity in Recent Activity and Activity History. Coordinated Worker and Activity index rollout or an approved compatibility repair is required.


## Build 74 coordinated release checkpoint

Worker 94 serves the existing Menu and monthly Insights contracts in the retained release evidence. The matching candidate adds the chronological /sales/activity contract, registeredSale, staffSalesSummary and the point-based Business AI prompt. Activity requires the sales_events COLLECTION composite index on type ASC and createdAt DESC. Remote index readiness is unverified.


## Build 74 rollout and APK checkpoint

Cloudflare rest-api Worker 95 serves 100% and matches the isolated Android release contracts for chronological Activity, registered sales, Staff financial projection, monthly Insights, Menu and the Business AI point prompt. Firebase velora-73222 has the READY sales_events COLLECTION composite index type ASC, createdAt DESC with the document ID tiebreaker. The existing inventory_movements index remains READY. Runtime and all 18 version bindings match Worker 94.

## Build 74 - Owner Acceptance and FULL LOCK

Decision date: 2026-12-31.

- STATUS: Build 74 is Owner-accepted and FULL LOCK.
- LOCK: All approved UI/UX, functionality, security,
  branding, localization and AI implementation.
- KEEP: Groq, Smart Menu, Recipe Suggestions, Business AI,
  Forecast, Smart Cache, validation, quota and recovery.
- DEFER: Final AI Generation Refinement is removed from
  the active roadmap by explicit Owner decision.
- CANCEL: Unnecessary APK rebuilds, repeated development,
  unrelated cleanup and redesign.
- KEEP: Dataset Import remains cancelled.
  Download Dataset remains active and locked.
- KEEP: Android smartphone and tablet scope.
  iOS remains cancelled.
- KEEP: Worker 95 production baseline.
- ADD: Accepted APK publication through GitHub Releases.
- MERGE: Remaining Android release administration into
  FYP handover.
- KEEP: Web deployment is for UAT only, subject to
  compatibility, security and Owner approval.
  Production Web remains outside original FYP scope.
- KEEP: Primary-only changes remain preserved separately.
  They are not represented as accepted Build 74 source.
- VERIFICATION: Owner acceptance is distinct from
  automated tests and live production qualification.
  Unverified requirements are not marked as passed.
- RISKS: Previous Firestore availability problems were
  suspected to involve quota; root cause was not confirmed.
- SOURCE: The isolated release snapshot is selected for
  publication. Complete independent source-to-APK
  provenance has not been established.
- GITHUB: Publication status must be verified separately.
- ROLLBACK: Preserve original workspaces, scoped backups,
  accepted APK and existing Worker rollback evidence.

### Accepted Android artifact

Package: com.example.velora
Version: 1.0.0
Version code: 74
File: Velora 1.0 - Build 74.apk
Bytes: 79007225
SHA256:
618749E8479609A7D57C722461150326A75AE3A5E6A36845DB8D88C4932907A6

Existing Android evaluation signing is retained.
This is not a claim of Play Store readiness.

### Backend baseline

Worker: 95
Version ID: 3cfd1031-2689-497e-a398-e1b5eb856754

### Active Master Plan

1. Android development and Owner acceptance:
   COMPLETED / FULL LOCK.
2. AI development:
   OWNER ACCEPTED / FULL LOCK.
3. GitHub synchronization and accepted APK release:
   CURRENT.
4. Web App deployment for UAT:
   PENDING compatibility and security qualification.
5. FYP handover:
   PENDING.

This checkpoint supersedes conflicting historical plans.
No new application development or production operation
is authorized by this documentation update.


## Add and Edit Item refinement checkpoint

The shared purchase component uses entered initial Add Item stock as the default purchase basis, retains the alternative basis action, and shows persisted Edit Item quantity and unit with collapsible editing. It validates the amount and quantity using existing codecs without changing the backend, costing contract, journal or receipt paths.


## Android-first Activity checkpoint and Web hold

Activity retains existing bounded cursors, single in-flight guard and authority invalidation. Scroll proximity initiates paging only in response to user movement. Existing automatic synchronization, event identity and Owner financial checks are unchanged. Filter views still share the combined cursor. Recorded names and historical roles are not provided by the existing Activity contract, so the sheet uses a localized team-member fallback without profile reads.


## Android Activity and simplified Add Item

The existing purchase payload and financial authorization are unchanged. Activity compact quantity presentation marks rounding with an approximation prefix. Combined Activity uses both cursors to suppress receipt-linked deductions. A raw Inventory-only read would bypass that grouping. Reopen without a query still needs a trustworthy Activity change signal so retained data stays fresh.


## Android Dashboard qualification checkpoint

Historical Dashboard reporting has its own future and retains the current month input for forecasts and recommendations. Worker 95 and forecast model are unchanged. Sales aggregation withholds unknown historical cost and profit. Shared quantity rendering is opt-in for compact surfaces so exact transaction confirmations remain unchanged.


## Registered-menu preparation and sales decision

Prepare Menu deducts ingredient stock without creating a sale. Sell Menu (Already Prepared) records the sale without deducting stock again. Sell Menu (Prepare & Sell) records both changes atomically. The existing transaction identity, recovery and audit contracts are retained. Earlier Cook Now descriptions refer to the superseded standalone naming or retained implementation.


## Dashboard, Insights and Item History refinement

Reporting selection uses a session-local notifier and clears when authority is suspended or invalidated. Forecast reads the current month independently of the historical Sales selection. The weekly chart shares an adaptive scale with a RM500 minimum step. Item History uses existing bounded continuations and retains exact transaction identity and authority fences.


## Forecast presentation and continuity checkpoint

Forecast Details uses the existing forecast projections and historical observations. It pages observed daily records five at a time locally and does not request another monthly snapshot on tab or page changes. Existing forecast calculation, eligibility, receipt boundaries and authorization are unchanged.

### Scope C Android checkpoint

The Team row overflow delegates to the existing guarded Remove Staff callback and receipt recovery. Inventory popup alignment preserves the archived check state, dataset action, permissions and platform-specific transport.

Both mocked Owner and Staff Inventory interaction tests passed, including equal popup row heights, aligned labels and a minimum 48 dp row. All seven protected source and test hashes in the combined prior checkpoint manifests matched. Pending checks cover Dashboard and Sales handoff, Forecast sheet and About dialog, and Item History visuals. Physical acceptance remains pending. Restore only the affected files from the verified VELORA-ScopeC-20270101-061204 temporary backup.

### E1 Business AI minimal presentation refinement

E1 is a presentation-only change. The existing recommendation request lifecycle, quota enforcement, cache, receipt recovery and workspace authority checks are unchanged. No database schema, API, dependency or provider change was introduced.

### E2-R2 Business AI presentation

E2-R2 preserves the existing Business Insights viewport and backend contracts. Changes are limited to report presentation and tab-specific toolbar visibility.

### E2-R3 Business AI centered viewport

E2-R3 uses a dedicated CustomScrollView and SliverFillRemaining for the authorized main Business AI tab. Existing report section, request lifecycle and backend are reused.

### E3C-R3 Edit Item refinement

Reuse IngredientPurchaseCostFields, AddItemDropdown and inventoryQuantityDisplay. Nullable selection uses a null-aware collection element. Existing unit validation remains mandatory. No database, API, dependency or architecture changes.


### E4G-R3 historical evidence refinement (local candidate)
MODIFY: Business AI trusted reader, handler, HTTP wiring, Flutter service and report page distinguish current ticket month from previous-month evidence. Current qualified flow remains preferred. ADD: mocked January rollover regression. KEEP: existing quota, Groq configuration, security, receipt recovery and accepted APK. Backend selected regression 20/20 and scoped Dart analysis passed; Flutter runtime, additional cache/incomplete coverage qualification, coordinated rollout and physical acceptance pending. Historical total sales shown only when matching sales summary is available. Extra bounded reads on fallback; production cost not measured. No production operations or GitHub publication. Rollback: C:\Users\23000\Documents\VELORA-Checkpoints\Business-AI-Refinement\E4G-R3-20270101-075724-771.


### E5C prompt wording (partial E5, local candidate)
MODIFY: Business AI advice prompt only in isolated Android/Web handler. Dates DD/MM/YYYY, natural quantities, plain punctuation and explicit distinction between observed sales, demand and stock estimates. KEEP: R3 evidence, lifecycle, quota, response schema, model, UI and accepted APK. Node syntax passed; mocked regression and output qualification pending E6. Weekly/Monthly contract and rolling evidence remain pending. No production operations or publication. Rollback: C:\Users\23000\Documents\VELORA-Checkpoints\Business-AI-Refinement\E5C-20270101-080409-535


### E5A backend period contract (partial candidate)
MODIFY: optional weekly/monthly period bound to promotion ticket and cache digest; target dates and staged validation. Existing no-period contract and E5C prompt retained. No UI activation or rolling evidence changes. Syntax only; regression pending. No production operations. Rollback: C:\Users\23000\Documents\VELORA-Checkpoints\Business-AI-Refinement\E5A-20270101-080835-839


### E5BD approved simplification
CANCEL: new rolling historical aggregation; KEEP: E4 qualified monthly evidence and fallback, existing quota and shared pending slot. MODIFY: Business AI client weekly/monthly horizon, separate period cache and original ticket period recovery, dynamic outlook heading. Static qualification only; period-specific runtime, UI acceptance and coordinated rollout pending.

### E6D consolidated adaptive implementation

Android and Web use the bounded parent width in landscape for Dashboard content, Activity, Team roster and invitation page, Notifications, Insights, recipe details, Item Details, stock history and Settings. Inventory loading and Ingredients use the existing page parent constraints. Menu catalog and Menu Details use the shared adaptive wrapper. Inventory headers follow the catalog inset. Existing portrait caps, editor widths, action footers, form, modal and navigation constraints, grids, and state ownership are retained. Platform-specific source is preserved.

Scoped Dart analysis passed in both isolated sources. E6E responsive, orientation-state, affected regression and branding checks remain pending. Reuse the 32 prior checks where applicable. Four Chrome runtime scenarios are deferred and unverified. E6F candidate awaits Owner visual acceptance. Build 74 and Worker 95 remain retained.

### E6F approved VELORA icon integration

The Owner visually accepted the 1254 x 1254 RGBA master, SHA256 C2FA934FAF2C3B148F9B9208F079C5C0938C288722DDA4D7C4E97A704E1F2B36. Both Flutter symbol variants use the exact master. Android density icons, adaptive foreground and its dark teal backdrop, and Web favicon, Apple touch, regular and maskable icons were updated. Flutter logo placement, wordmarks, functional icons, native launch themes and E6D source are retained. No new logo placements were added.

Raster dimensions, opacity checks, file hashes and static resource references passed. Integrated visual and responsive checks, affected functionality and AI qualification, and all four deferred Chrome scenarios remain pending under E6E. Keep applicable evidence from the prior 32 passed checks. Build 74 and Worker 95 remain retained. Use the E6F applied manifest and pre-change backups for scoped rollback.

### E6E consolidated local qualification

- PASS, scoped regression: 61 initial passes. Three failing Business AI scenarios passed after correcting the mocked weekly response and localized heading in test/ai_insights_scoped_test.dart in both isolated sources. Eight shared width, orientation-state and Flutter brand checks passed across phone/tablet, English/Malay and Light/Dark. Eight Dashboard and navigation layout checks and three mocked Inventory/Menu catalog and mutation checks passed. Retain the 32 prior checks where applicable.
- PASS, scoped branding: approved assets and references remained intact. Android adaptive and PWA static mask safe-zone checks passed. DEFERRED: physical launcher and integrated visual acceptance.
- FAIL, legacy Dashboard screenshot fixture: expected greeting 16 dp, actual 13 dp. The compact typography predates E6D. Current Dashboard responsive tests passed. The legacy screenshot baseline remains unresolved.
- BLOCKED, Chrome: timed out while loading the suite. All four scenarios remain unverified. The temporary fixture was removed after stopping the dedicated runner.
- NOT RUN: exhaustive per-screen orientation/state and grid geometry checks, remaining unproven local AI combinations, and production or physical acceptance. Mocked checks do not establish live Groq quality or quota enforcement.

Build 74 remains at its approved SHA256. Worker 95 and production data were untouched. E7 remains gated. E6E evidence and verified fixture and documentation backups are in VELORA-E6E-20270101-121428-400. Restore only manifest-listed files and confirm their pre-change hashes.

### E6E-R1 outstanding qualification

PASS: 4 Dashboard geometry scenarios verify equal three-column inventory cards and the 2x2 recommendation grid in portrait and landscape, with the same scroll state object retained. Two Menu catalog orientation scenarios passed category navigation, viewport growth and controller retention. Eight Owner invitation form cases and two Activity filter/details cases passed. Two Monthly Business AI phone/tablet scenarios passed in English/Malay across rotation, with inclusive target dates, retained result and no duplicate dispatch. Three in-memory shared quota and recovery checks passed. Retain the 83 E6E passes and 32 earlier results where applicable, without counting overlap as unique cumulative tests.

FAIL: the legacy Dashboard screenshot greeting assertions now match the retained compact 13 dp regular-weight style. The next assertion expects the inventory total inside the Business Overview card, although the retained pre-E6D layout places inventory in a sibling row. Further screenshot assertions were not reached. No production UI was changed.

DEFERRED and unverified: all four Chrome scenarios move to a separate Web acceptance checkpoint. Preserve the 110-second timeout logs. Chrome was not rerun and is not an independent Android release gate. NOT RUN: exhaustive active-surface geometry, exact Inventory header/body alignment, full form/dialog/sheet sizing and remaining state matrix. Physical launcher, smartphone/tablet acceptance and controlled live Groq remain pending. E7 stays gated.

Evidence and verified rollback files are in VELORA-E6E-R1-20270101-122237-348. Restore only affected files from the applied manifest after checking current and backup hashes.

### AI reliability gate before production rollout

Complete outstanding local Smart Menu and Business AI checks first, then qualify real Groq response quality before deploying a Worker. Use the current local Worker source with existing injected transport and synthetic workspace fixtures. Live provider execution needs separate approval, an explicit dispatch ceiling and a Groq-only network allowlist. Leave production Firestore, authentication, quota and Worker 95 untouched. Keep synthetic error injection for slow or failed requests, concurrency, quota limits and recovery. Freeze AI source only after confirmed high-severity defects are resolved and targeted evidence passes.

R1 added 22 offline backend checks: three shared-quota/recovery checks used in-memory storage, ten matching/lifecycle/failure checks, four timeout/expiry/transport checks, and five mixed-boundary/provider-failure checks. The mixed fixture settled exactly 20 alternating Smart Menu and Business AI successes, rejected attempt 21 for both, and kept replay from charging again. Evidence covers fixture behaviour only. Actual English/Malay quality, end-to-end device recovery and remaining active-surface checks are open. No live Groq request or deployment occurred. See the R1 evidence directory and live-feasibility.txt.

Plan one coordinated production Worker deployment only after local and bounded pre-deployment Groq qualification. Require minimal production smoke testing and smartphone/tablet physical acceptance before final AI lock. The four Chrome cases remain unverified and deferred to the Web checkpoint.

### E7A offline qualification and scoped AI rollback

PASS: the corrected legacy Dashboard screenshot ran through every assertion. Two phone/tablet catalog header-alignment checks passed in landscape, including retained Ingredients search and Menu selection. Eleven mocked Edit Item, Settings and Activity form/sheet checks passed. These are representative widget checks. Physical acceptance and exhaustive per-surface responsive coverage remain pending. Chrome remains deferred and unverified.

PASS: the network-denied isolation batch verified same-name Smart Menu ingredient and unit separation, workspace switching, pending-ticket rejection and independent charges. Business AI used separate synthetic stock and sales, read-only foreign cache misses and separate horizon cache keys. Application route checks used synthetic identity and Firestore fixtures. The provider adapter refused non-Groq destinations and redirects, enforced a six-attempt ceiling in the mocked gate, and stopped after uncertainty. Live E7A dispatched 0 of 6 authorized requests. The complete live path remains unexecuted and no local provider credential was available in the checked process or user environment. Real output quality remains unverified.

Rollback evidence is under VELORA-E7A-20270101-123102-295/ai-baselines. The manifest identifies exact paths and SHA256 for the archived 57-file Worker 95 package, executable and offline map, accepted Build 74 APK, 10 earliest retained pre-edit AI files, and 75 current candidate Worker and Android/Web client files. The report backup begins at E1-20270101-071112-149. Earliest available backend and service backups are file-specific checkpoints. Use the coherent Worker 95 package and Build 74 as the deployed fallback pair. Do not mix historical ticket or period contracts without qualification.

Worker 95 version 3cfd1031-2689-497e-a398-e1b5eb856754 and accepted Build 74 remain retained. Candidate differences from the archived Worker are secure-groq-handler.js, ai-http.mjs, sales-http.mjs and wrangler.jsonc. Changed JavaScript parsed and dependency imports resolved offline with synthetic Cloudflare base classes. Binding and workerd runtime compatibility remain pending. Preserve both baselines and obtain approval before any file-scoped restore. Verify current, backup and post-restore hashes, then requalify client/Worker compatibility, quota and receipts. Preserve existing business data and recovery journals.

No deployment, live Groq, production Firestore, APK build or Git publication occurred. E7 rollout remains gated on local closure and approved provider-only live acceptance, followed by separately approved rollout, production smoke testing and physical Android acceptance.



### E7A-R1 execution checkpoint

Blocked before dispatch. The execution shell and its Node child did not inherit the Groq qualification credential from the Owner's VS Code terminal. Zero of six authorized attempts were used. All six live scenarios remain unexecuted. The retained provider gate tests use a mocked upstream. The integrated live path still requires execution in a credential-bearing process after qualification guards pass. Verified all 146 rollback hashes and all 75 current candidate source hashes. Build 74 matched its accepted hash. Worker 95, production data and deployment gates remain in place.


### E7A-R3 AI locale and workspace context

Smart Menu sends the existing English/Malay selection on new requests and retains the original ticket locale during recovery. Locale-less requests retain their legacy ticket digest. Existing catalog aliases, compatible unit conversion and Owner confirmation remain in force. Smart Menu has no separate recommendation cache. Business AI uses neutral workspace wording and incorporates supported businessType from the existing authorized cafes document, with neutral guidance for missing or unrecognized types. Its cache digest binds supplied type. Legacy staged results retain their original digest compatibility. No new data field or extra workspace read was added.

Offline: 15/15 existing Flutter transport checks, 3/3 focused backend lifecycle and quota checks, and all six synthetic scenarios in one integrated application test passed. The runner uses synthetic Firestore and identity, the production request handlers and provider adapter, and one ordered provider attempt per scenario. Actual language and recommendation quality, rollout compatibility and physical acceptance remain pending. No live dispatch occurred. The retained production pair is Worker 95 and Build 74.

Evidence and file-specific rollback hashes are under VELORA-E7A-R3-context-20270101-125217. Restore only approved affected files using scoped-rollback.csv. Revalidate the client and Worker together before any release. Keep the prior 146 rollback files.


### E7A-R4 qualification transport diagnosis

R3 captured global fetch after the integrated fixture installed its deny stub. The stub rejected locally and the application mapped the error to unavailable/503. No upstream HTTP status was received. Preserve the original ledger at 1/6 and do not retry scenario 1. The retained JSONL contains correct UTF-8 Cafe with acute accent (43-61-66-C3-A9); the reported garbling is downstream display or decoding.

R4 retains the provider fetch before the deny stub and routes it only through the existing exact-endpoint adapter. Integrated offline verification passed all six mock scenarios, including header binding and UTF-8 assertions. The separate Owner runner requires approval and starts at scenario 2 with five attempts remaining. Evidence and verified documentation backups are under VELORA-E7A-R3-context-20270101-125217/R4. No live request, release source change or deployment occurred.


### E7A-R5 PowerShell runner qualification

R4 reused its directory variable as the CSV row iterator. PowerShell retained the row object after the loop and converted it to a malformed drive path for the fixture hash. R5 separates the row, scalar path and directory, and retains the original approved fixture SHA256. No AI application source changed.

Windows PowerShell 5.1 ran the full R5 workflow against separate copied ledgers and a synthetic upstream. Success exercised scenarios 2 through 6 with five simulated outbound calls. Synthetic ECONNRESET stopped at scenario 2 with one simulated call and nonzero child exit. Both produced reports and cleared the synthetic credential and temporary fixture. Replay was rejected. The original ledger remains 1/6 charged to the qualification budget, with zero real attempts during R5. Resume requires explicit approval. Use the R5 docs-applied manifest for documentation rollback. Worker 95 and Build 74 remain retained.


### E7B Business AI output compatibility

R5 ledger remains 3/6 attempts used. Malay Smart Menu was accepted. English Weekly Business AI reached Groq HTTP 200, then failed local validation at schema-text-type and returned HTTP 409. The exact rejected field and provider value were not retained. No live retry occurred.

The provider prompt now requests flat string lists for the four narrative sections, with a string accepted for a single point. The backend accepts either form and normalizes ordered points to the existing bullet-delimited string schema. Nested and non-text entries are rejected. Actions and canonical menu references retain their existing public contract, and action entries are type-checked even after the three retained actions. Flutter, Groq model and settings, Smart Menu, quota, settlement, cache and original-ticket recovery remain in place.

Offline verification passed 31 targeted backend checks, four integrated mocked Weekly and Monthly English/Malay scenarios, and three Flutter delivery and recovery checks. Actual Groq output quality remains pending. Three authorized attempts remain unused. Completing the five unqualified scenarios needs two more attempts if both stopped scenarios are reauthorized. A continuation must preserve both ledgers and use a reviewed source-bound runner with explicit approval.

Evidence and file-specific backups are in VELORA-E7B-20270101-131140-796. Worker 95 and accepted Build 74 remain the fallback pair. Restore only manifest-listed files after approval and verify pre/post hashes.


### E7B final live continuation preparation

The original ledgers remain at three attempts, and the Malay Smart Menu PASS is retained. The Owner authorized five further attempts, with a cumulative ceiling of eight. Proceed in order: English Weekly Business AI, Malay Weekly Business AI, English Monthly Business AI, Malay Monthly Business AI, then English Smart Menu.

The E7B-bound Owner runner passed Windows PowerShell 5.1 mocked continuation, uncertainty and replay checks. Mock success followed the required order and ended at simulated counter eight. Mock connection loss stopped on the first continuation attempt at simulated counter four. Mock results are not live evidence. The real run requires per-response Owner quality acceptance. The runner records available sanitized rejection diagnostics, with field paths and value types omitted from claims when unavailable.

Evidence and documentation backups are in VELORA-E7B-20270101-131140-796/final. Use Run-E7B-Final.ps1 with ResumeApproved in the Owner terminal. Zero live calls occurred during preparation. Final AI source lock remains pending acceptance of all six scenarios. Worker 95 and Build 74 remain the rollback pair. Deployment requires separate approval.


### E7B-Q Business AI language and grounding

All six live scenarios received Owner acceptance and the cumulative ledger is exhausted at 8/8. Preserve technical settlement and recovery evidence. Independent review found English prose for both locale-ms Business AI results and unsupported future stock-coverage or steady-demand claims. The locale and horizon metadata were correct. Structural validation checks normalized types, references and dates; it does not establish language or factual meaning.

The Business AI prompt explicitly selects Bahasa Melayu or English for every narrative section and action while preserving canonical menu names. It separates dated historical observations, current usable stock and batch readiness from unknown future demand and stock coverage. Recommendations use the horizon for practical monitoring and decisions. Provider settings, flexible normalization, response schema, Smart Menu, quota, period caches, settlement and recovery are unchanged. Previously committed advice remains recoverable.

Four mocked locale/horizon cases passed in each isolated source with network disabled. Scope covers prompt and technical response contracts. Actual provider adherence remains pending, and no live attempt remains. Minimum targeted retest requires explicit approval for two fresh attempts, Malay Weekly with sparse evidence and Malay Monthly with present stock but unknown future demand. Add English coverage only if separately authorized. Keep final quality lock and production rollout pending.

Evidence, protected hash results and scoped rollback manifests are in VELORA-E7B-Q-20270101-131914-367. Worker 95 and Build 74 remain the fallback pair. No live request, production operation, deployment, build or Git publication occurred.


### E7B-Q final targeted continuation

Prior 8/8 live evidence and all six Owner-accepted technical results are retained. Two additional attempts are approved with a cumulative ceiling of ten. The E7B-Q-bound runner executes Malay Weekly with sparse recorded sales, then Malay Monthly with current usable stock and unknown demand, with Owner quality acceptance after each result. Windows PowerShell 5.1 mock success reached simulated attempt ten in the correct order. Mock connection loss stopped after simulated attempt nine. This batch used zero live dispatches.

The advice digest identifies evidence and period, without a prompt revision. Existing matching cached advice can satisfy both entry and normal Generate paths without a fresh dispatch under unchanged evidence. Previously committed results and original receipts remain recoverable. This checkpoint changes no cache behavior and does not bypass production cache. Targeted qualification starts with fresh synthetic workspaces.

Use Run-E7B-Q-Final.ps1 in the final evidence directory under VELORA-E7B-Q-20270101-131914-367. Final AI source lock and deployment remain pending both live quality passes. Worker 95 and Build 74 remain retained.


### E7B closure Business AI completeness and cache revision

The final Malay Weekly and Monthly attempts received Groq HTTP 200, completed the runner and retained the Owner acceptances. The settled results had only Business Situation populated. The raw provider bodies were not retained. The earlier prompt allowed omissions and normalization converted omitted or blank fields to empty values. Validation accepted any usable section, so incomplete advice could settle and count as a success. The independent completeness review failed. Cumulative attempts are 10/10 exhausted.

Fresh advice now requires prose in all four narrative fields, at least one usable action, and a canonical menu reference when trusted menus are supplied. The prompt requires all sections and asks for an explanation of uncertainty where evidence is sparse. Existing language guidance, string and flat-list normalization, overall response limit, schema and canonical fields are retained. This structural check does not prove semantic accuracy or language quality.

Fresh cache comparisons bind the prompt revision, so legacy matching evidence returns a cache miss without quota or ticket writes. Old staged receipts can still settle under their original validated digest, with existing evidence and horizon checks. Previously committed receipts remain recoverable. No production cache deletion or migration occurred.

Per isolated source, 38 focused backend tests passed. Four additional synthetic HTTP lifecycle scenarios passed. No live Groq requests occurred. Final quality and source lock remain pending explicit live approval for the corrected contract. Verify English and Malay across Weekly and Monthly, including uncertainty and all required sections. No extra authorization is implied.

Evidence and scoped rollback manifests are in VELORA-E7B-CLOSURE-20270101-132518-207. Preserve prior ledgers, records, Worker 95, Build 74 and all 146 rollback files. No deployment, APK build or Git publication occurred.


### E7B closure final live preparation

Retain all ten prior attempts, technical results, acceptances and independent output-quality findings. The Owner authorized four new attempts with cumulative ceiling 14. The source-bound runner orders Malay Weekly, Malay Monthly, English Weekly and English Monthly. It requires complete normalized advice, canonical references, successful settlement and status recovery with one successful charge, and explicit Owner quality acceptance before advancing.

Windows PowerShell 5.1 mocked success followed the required order and reached simulated counter 14. Mock uncertain transport and incomplete output each stopped after the first simulated attempt at counter 11. Closure source, cache revision and recovery contracts were preserved. No actual Groq request occurred. The source-bound Owner runner and preflight logs are in VELORA-E7B-CLOSURE-20270101-132518-207/final.

Final AI source lock remains pending all four live technical and quality passes and evidence reconciliation. Keep Worker 95 and Build 74 for rollback. No Worker deployment, APK build or production validation is authorized by this checkpoint.


### E7B-RCA Business AI generation diagnosis

The ledger is 11/14 used. Attempt 11 was the Malay Weekly beverage fixture. Groq returned HTTP 200; the application returned HTTP 409 after schema-text-empty. The code reaching that category requires a stop finish reason, usable message content, valid JSON, and boundary validation. At least one required narrative field lacked letters after normalization. The log identifies neither the field nor whether it was absent, null, blank, or reduced to non-prose. Actions and references validation were not established by this rejection. No truncation finish reason or JSON parse failure occurred. Exact raw output and token usage were not retained.

The earlier run with complete English prose and the current run use the same GPT-OSS 20B model, JSON object mode, temperature 0.2, low reasoning, hidden reasoning output via include_reasoning false, and 2048 completion-token maximum. Locale ms and the weekly horizon reached the provider. JSON object mode cannot enforce the required schema. Prompt accumulation and output language are plausible contributors, but no controlled comparison proves why the provider stopped with incomplete prose. The prompt is longer than the earlier prompt and describes the contract and evidence rules repeatedly. Recommend a separately approved prompt-only simplification using one locale instruction, one output contract and clear sections for evidence, uncertainty, readiness and canonical references. Keep the strict validator, settings and recovery unchanged.

The metadata-only diagnostic under VELORA-E7B-CLOSURE-20270101-132518-207/final/rca passed 3/3 local checks. It can identify expected field presence, types and usable text shape, finish reason and available token counts from a bounded response clone without retaining raw text. No live integration ran. Any further attempt or prompt change requires approval. Production source, Worker 95, Build 74 and rollback artifacts are preserved.

### E7B-RCA-LIVE diagnostic readiness

The source-bound Owner-terminal runner is locally verified with mocked complete, incomplete and uncertain responses. Each run recorded one simulated dispatch. Only the Malay Weekly Beverage Shop and Teh Ais fixture is authorized for the live diagnostic. The actual cumulative ledger remains 11/14 pending Owner execution, with a ceiling of 12/14 for this batch. Provider metadata is captured from a cloned response and retained separately from application validation and settlement evidence. Production AI source and release artifacts are unchanged. A successful diagnostic still requires Owner quality acceptance and does not establish that intermittent omissions are resolved. See the RCA runner and diagnostic documentation rollback manifest in the retained E7B-CLOSURE checkpoint.

### E7-FINAL qualification readiness

The retained Malay Weekly diagnostic completed at attempt 12 with Groq HTTP 200 and explicit Owner PASS. The previous empty-section rejection and existing quality caveats remain part of the evidence. Final AI source lock is pending. The manifest-bound continuation passed mocked success in the approved Malay Monthly, English Weekly and English Monthly order through simulated attempt 15. The incomplete-response and uncertain-transport preflights each stopped after the first simulated attempt. Owner quality acceptance is required after each live result. The actual ledger remains 12/14 under the previous ceiling and 12/15 under the revised E7-FINAL authorization. No production AI source or release artifacts changed. Preserve Worker 95 and Build 74. Deployment requires separate approval after live quality acceptance and scoped source lock.

### E7-FINAL Strict Structured Outputs correction

Actual attempt 13 used Groq HTTP 200 and finished normally with 113 completion tokens. Its JSON contained only situation. The provider omitted outlook, strategy, reason, actions and references. VELORA rejected it as schema-text-empty and HTTP 409. Business AI now requests Groq Strict Structured Outputs on the existing model with six required string arrays and additionalProperties false. Existing application checks still enforce meaningful prose, actions and canonical references. Language, facts, horizon and practical relevance require actual response review. The strict-advice-v2 cache identity applies to fresh probes. Existing committed receipts remain recoverable, and staged results using complete-advice-v1 or the existing unversioned digest can settle under the existing evidence checks.

Both isolated application workspaces passed 57 focused offline checks each. The owner-terminal runner passed a four-scenario mocked success path and stopped after one simulated dispatch for incomplete and uncertain paths. No live attempts were made during correction. The actual ledger stays at 13/15. Four new live attempts are proposed under a cumulative ceiling of 17 and require explicit Owner approval. Retain Worker 95 and Build 74. Final AI source lock and deployment remain pending. Scoped backups, hashes and logs are in the retained E7B-CLOSURE final/strict evidence directory.

### E7-FINAL live qualification authorization

The Owner authorized four Strict Structured Outputs qualification attempts against the verified source, starting at 13 consumed with a cumulative ceiling of 17. The approved order is Malay Weekly Beverage Shop, Malay Monthly Bakery, English Weekly Restaurant and English Monthly Food Stall. Each actual result requires technical verification and explicit Owner quality acceptance before advancing. The continuation had no live ledger at handoff. Final source lock, milestone closure and production deployment readiness remain pending actual results.

### E7-FINAL Business AI factual grounding and action quality

Attempts 14 and 15 returned the six Strict Mode fields and received Owner PASS. Independent review recorded an incorrect sales date and a single array element bundling 100 repetitive actions. Attempt 16 returned provider HTTP 400 and application HTTP 503. The reported provider category was invalid_request_error / json_validate_failed. The retained metadata did not capture the cause of the provider-side validation failure. The cumulative live ledger remains 16/17.

Business AI now asks for interpretation without restating exact sales dates or totals. The existing trusted context still supplies sales, stock capacity and planning periods. The Flutter report continues to render canonical dates and supporting sales data. The backend rejects recognizable explicit calendar dates in generated prose, bundled numbered or bulleted actions and more than three distinct actions. It normalizes duplicates and retains strict schema, canonical reference and completeness checks. Fresh cache identity is grounded-advice-v3. Compatible staged and committed results retain existing settlement and recovery under the existing evidence checks.

The prior handler accepted all six synthetic regression inputs. The corrected Android and Web isolated sources passed 64 focused checks each. Actual provider compatibility, language and factual quality remain pending. Proposed retest is four corrected-source scenarios with a ceiling of 20 subject to explicit Owner approval. Worker 95 and Build 74 remain the release fallback. No live request, deployment, APK build or Git publication occurred. See the retained E7B-CLOSURE final/quality source manifest, qualification plan, test logs and scoped rollback files.

### E7-FINAL grounded live qualification authorization

The Owner authorized four grounded-advice-v3 attempts, starting at 16 consumed and ending at a maximum of 20. The source-bound runner passed mocked success and stopped on incomplete, uncertain and provider-rejected responses. Its replay guard denied a second invocation without changing the ledger. Provider rejection capture records only allowlisted type and code. The runner checks the six required provider fields, settlement and same-ticket recovery before separate independent reviewer and Owner acceptance prompts. No grounded live attempt had started at handoff. Final AI source lock and deployment readiness remain pending all four actual results, independent quality review and Owner acceptance.

### E7-FINAL Groq model suitability and provider compatibility blocker

Attempt 17 on grounded-advice-v3 used the synthetic Malay Weekly Beverage Shop fixture. Groq returned HTTP 400 with invalid_request_error and json_validate_failed. VELORA returned HTTP 503 unavailable and the runner stopped. Attempt 16 had the same reported provider classification. Attempts 14 and 15 passed the technical path and received Owner PASS, with independent quality failures retained. Across attempts 14 through 17, two passed technically and zero met independent quality acceptance. The ledger is 17/20. Three attempts remain unused and live qualification is paused.

The reviewed Business AI request uses GPT-OSS 20B with Groq Strict Structured Outputs, six required string arrays, additionalProperties false, low reasoning effort, temperature 0.2, reasoning excluded from the response and a 2048 completion-token budget. Groq documents this model and schema shape. No documented incompatibility was identified. The retained rejection lacks a provider parameter, request ID and failed-content shape, so the underlying cause is unresolved.

The recommended next candidate, pending separate approval, is GPT-OSS 120B for Business AI only with the same strict schema and request settings. Its production availability, documented higher general and multilingual benchmark scores and common request interface justify a controlled comparison. Malaysian Malay suitability, strict-output reliability and VELORA latency still require qualification. Listed uncached input and output prices are USD 0.33 and 0.71 per million tokens versus 0.17 and 0.36 for 20B. Review retained allowlisted provider diagnostics for a parameter or request ID if available. Preserve grounded-advice-v3, Smart Menu, existing safeguards, Worker 95 and Build 74. No model, prompt, application source or production change was made.

### E7-FINAL Business AI output-only restoration

The GPT-OSS 120B proposal is cancelled. The isolated candidates keep Groq GPT-OSS 20B and restore JSON Object Mode for Business AI using the earlier working request mechanism. Attempt 12 established successful transport and settlement in that mode. The earlier incomplete output and the Strict Mode HTTP 400s remain historical evidence. The precise cause of the HTTP 400s is unresolved. No model parameter, Smart Menu, Flutter response contract or UI change was made.

The concise prompt requests the six existing fields and clean, individual recommendations. Application completeness, dated-claim, action bundle, distinct action count and canonical reference checks remain active. Trusted context, quota and recovery remain in force. Fresh cache identity is output-only-v4. Grounded-advice-v3 and previously compatible staged tickets retain settlement eligibility under existing evidence checks. Both isolated sources passed 65 focused offline checks each. The actual ledger remains 17/20. No live request was made. Start any separately approved qualification with one synthetic Malay Weekly comparison. Stop on rejection, uncertainty or quality failure. Four locale and horizon combinations are required for full new-source coverage, so three remaining attempts cannot establish all four. Source lock and deployment remain pending.

### E7-FINAL restored output live authorization

The Owner authorized four output-only-v4 requests, from 17 consumed through a cumulative ceiling of 21. Use the source-bound Owner-terminal runner in final/output-only. The mocked four-scenario sequence reached attempts 18 through 21. Incomplete output, uncertain transport and provider rejection each stopped at simulated attempt 18. Replay was denied without ledger modification. Reuse the 65/65 offline checks per isolated workspace. Actual results, independent review and Owner acceptance remain pending. Preserve all existing ledgers and release artifacts. Final source lock and deployment readiness remain pending.

### E7-FINAL scoped calendar-date correction

Attempt 18 reached Groq HTTP 200 and VELORA rejected it with schema-text-calendar-date and HTTP 409. The sanitized ledger preserves the trusted dates and rejection category. The rejected wording was not retained, so its factual accuracy remains unknown. The prior validator rejected every matching calendar date. An offline fixture reproduced rejection of valid recorded and planning dates. The revised rule accepts recognized dates matching recorded sales or, outside the situation section, the application-defined planning window. Dates outside trusted context still fail. The provider request and prompt are unchanged, so output-only-v4 cache identity and existing settlement and recovery remain in place. The focused checks passed 17/17 per isolated workspace. The ledger remains 18/21. Live qualification and source lock remain pending separate approval. See final/output-only/date-correction for tests and rollback.

### E7-FINAL calendar-corrected live qualification authorization

The Owner authorized four controlled requests on the calendar-date-corrected output-only-v4 source, starting at 18 consumed with a cumulative ceiling of 22. The source-bound Owner-terminal runner passed the four-scenario mocked sequence and stopped after one simulated dispatch for incomplete, uncertain and provider-rejected paths. Replay was denied without ledger modification. Reuse the 65/65 prior and 17/17 focused offline checks per isolated workspace. The actual continuation has not started. Final source lock, milestone closure and production deployment readiness require four successful technical results, independent reviews and Owner acceptances.

### E7-FINAL Business AI reference normalization

Attempt 19 returned Groq HTTP 200 and VELORA HTTP 409 menu-reference-invalid. The sanitized ledger retained one string reference but no raw value. The former comparison required an exact case-sensitive token from the active workspace. A synthetic B1 variation reproduced the rejection. The validator now applies Unicode compatibility normalization and lowercasing before lookup and deduplicates by the resolved canonical token. Canonical references, sales and readiness are still sourced only from trusted workspace context. Unknown, ambiguous combined and foreign path references fail. Date grounding, response completeness, individual action safeguards, size limits, quota, cache identity, settlement and recovery are retained. No prompt or model change. The ledger remains 19/22 and live qualification is paused. Source and documentation rollback manifests and offline logs are in date-correction/reference-correction.

### E7-FINAL current qualification

Business AI uses GPT-OSS 20B in JSON Object Mode with trusted workspace sales and planning context and canonical menu resolution. The latest focused offline checks passed 41/41 per isolated application workspace. The Owner-terminal continuation passed the mocked sequence and early-stop and replay checks. The actual ledger remains 19/22. Authorized live scenarios are Malay Weekly Teh Ais, Malay Monthly Roti Gandum and English Weekly Chicken Rice. Each requires independent review and explicit Owner acceptance. English Monthly requires separate approval. Final source lock and deployment remain pending.

### E7-RECOVERY current Business AI status

Attempt 20 returned Groq HTTP 200 and a normal stop with only the situation field. VELORA rejected the incomplete response with HTTP 409 and schema-text-empty. The ledger remains 20/22. The existing candidate preserves trusted workspace evidence, the approved report presentation and completeness checks. Worker 95 already uses GPT-OSS 20B with JSON Object Mode, but its validator permits materially incomplete advice in some cases. Restoring that validation would fail the current completeness requirement. No source change is supported by the retained evidence. The focused missing-outlook regression passed in both isolated workspaces. Live qualification, final source lock and deployment remain pending.

### E7-RECOVERY-R1 Business AI output instruction

The Business AI prompt now tells GPT-OSS 20B to complete all six fields in one JSON object before finishing and preserves flat string arrays. Trusted evidence, locale, planning horizons, validators and generation settings are unchanged. Fresh cache identity is complete-output-v5. Eligible output-only-v4 staged results retain settlement under the existing evidence checks and committed results remain recoverable. Focused network-denied verification passed 20/20 per isolated workspace. Actual Groq compliance remains unverified. The live ledger remains 20/22. No production operations occurred. Logs and scoped rollback manifests are in recovery-r1.

### E7-RECOVERY-R2 qualification readiness

The complete-output-v5 source is qualified offline. The source-bound Owner-terminal runner passed the mocked Malay Weekly and Malay Monthly sequence, early-stop checks and replay protection. The actual ledger remains 20/22. Only Malay Weekly Teh Ais and Malay Monthly Roti Gandum are authorized. Both require independent review and explicit Owner acceptance. Live qualification and deployment remain pending.

### E7-RECOVERY-R3 action normalization

Attempt 21 returned Groq HTTP 200 with all six fields and one action string. VELORA returned HTTP 409 schema-actions. The retained shape places the rejection at the internal action marker check, but the raw action text is unavailable. The validator now separates explicitly marked action lines before flattening whitespace. Existing action cleanup, deduplication and limits remain. Ambiguous inline lists, incomplete advice, unsupported dates and invalid workspace references still fail. The prompt, provider settings, report presentation, cache and recovery are unchanged. Focused tests passed in both isolated workspaces. Attempt 22 remains reserved. See recovery-r3 for offline logs and scoped rollback.

### E7 final Business AI contract

Business AI prioritizes recorded sales and uses trusted menu and usable stock context. VELORA supplies canonical facts and reporting dates, while Groq generates complete interpretation and practical actions. The fresh cache revision is evidence-interpretation-v6. Compatible prior staged tickets retain settlement and committed results remain recoverable. Focused network-denied checks passed in both isolated workspaces. Attempt 22 returned Groq HTTP 200 and application HTTP 409 schema-text-empty. The live budget is exhausted at 22/22. Actual provider output reliability and release remain pending.

### E7 evidence-interpretation-v6 live qualification

The earlier 22/22 ledger is retained. The Owner authorized up to four further synthetic Groq requests under a cumulative ceiling of 26. The source-bound continuation passed the four-scenario mocked sequence and stopped after the first simulated attempt for incomplete output, provider rejection and uncertain transport. Actual live execution and per-result independent review and Owner acceptance remain pending.

### E7-V7 - Structured Business AI prompt (2027-01-01 15:50:37)

- Business AI uses a focused F&B advisory prompt with an explicit six-field JSON output template.
- Recorded sales remain the primary evidence, supported by registered menus and usable inventory.
- Weekly and Monthly define the planning horizon. User-initiated generation remains available subject to existing eligibility, cache and shared quota controls.
- Groq model configuration, factual safeguards, output validation, security, UI/UX and unrelated functionality remain unchanged.
- Fresh Business AI cache revision: structured-advice-v7. Previous compatible staged tickets and committed-result recovery remain supported.
- Local focused qualification: Android 68 passed; Web 68 passed, using network-denied mocked tests.
- Actual Groq generation reliability remains unverified. Live qualification and production rollout remain on hold.
- No production operations, new APK or GitHub publication performed.

## E7-V8 Business AI prompt recovery

- Restored the retained Attempt 12 Business AI prompt baseline with scoped role-neutral, Malaysian Malay and stock interpretation wording.
- Preserved current response validation, canonical references, date validation, authorization, quota and recovery.
- Added a new prompt revision while retaining previous staged-ticket settlement compatibility.
- Offline qualification completed for both isolated source roots.
- Live output qualification remains pending. Production deployment and APK generation remain on hold.
- No production Firestore operations or live Groq requests were performed in this batch.

<!-- E7-V8 FINAL OFFLINE CHECKPOINT -->

### Business AI prompt and recovery contract

The qualified prompt revision is baseline-recovery-v8.
Existing Groq integration, response validation,
canonical references, date checks, cache, quota and
ticket recovery remain unchanged.

The isolated qualification runner preserves the same
historical Malay Weekly Beverage Shop scenario.
The Flutter Business AI interface retains Owner gating.
Backend role confirmation remains pending review.

### E8 Staff AI access

Active Staff and Owners can use Smart Menu and Weekly or Monthly Business AI in their workspace. They share the existing daily quota of 20 successful generations. Tickets and receipts remain bound to the original actor, workspace and membership generation. Legacy Owner-only endpoints and unrelated permissions remain in force. The Business AI report hides the financial total from Staff.

Applied to the isolated Android and Web sources. Local verification used mocked Flutter clients and network-denied backend fixtures. The Flutter transport suite and targeted Staff and Owner Insights checks passed. Both backend fixtures verified Staff Business AI settlement and original-ticket recovery. Production deployment and physical acceptance remain pending. Attempt 25 remains locked. Scoped backup and verification records are in the retained E8 candidate checkpoint.

### E9-R1 Business AI qualification status

Attempt 25 consumed one Groq request. Groq returned HTTP 200 in 500.6556 ms with finish reason stop and only the situation field. Outlook, strategy, reason, actions and references were absent. VELORA returned HTTP 409 schema-text-empty. The response was valid JSON but materially incomplete. The ledger remains at 25 consumed. E8 and V8 retain their local qualification. V8 failed this live scenario and E9 remains incomplete. Production deployment and the final APK remain on hold. Further live requests require explicit approval. Existing ledgers and application source remain unchanged.

### E9-R2 isolated Business AI qualification candidate

An offline-only GPT-OSS 120B candidate requests Strict Structured Outputs with six required string arrays and additionalProperties false. The active Business AI model remains GPT-OSS 20B in JSON Object Mode. The V8 prompt and validator, Smart Menu and other generation settings are unchanged. The isolated candidate passed 34 network-denied focused checks per workspace. Previous 20B Strict Mode requests returned HTTP 400 json_validate_failed. The precise cause remains unresolved.

Public Groq documentation reviewed 2027-01-01 documents 120B Strict Mode and the retained parameters. See https://console.groq.com/docs/structured-outputs, https://console.groq.com/docs/reasoning and https://console.groq.com/docs/api-reference. Actual acceptance and output quality remain unverified. Attempt 25 remains consumed. Attempt 26 is unreserved and requires separate approval. Candidate hashes, exact synthetic fixture and test evidence are retained in attempt25-v8/e9-r2.

### E9-R3 Attempt 26 readiness

The isolated GPT-OSS 120B Strict Structured Outputs candidate retains its 34 focused offline passes per workspace. The single-dispatch runner passed guard-only verification against the candidate, active source, exact Attempt 25 synthetic fixture and retained ledgers. Attempt 26 is unreserved and unconsumed. Secure interactive Owner-terminal execution is pending. Provider acceptance, application validation, semantic review, Owner acceptance, permanent source application and production deployment remain pending. The active Business AI model is unchanged.

### E9-R4 Business AI candidate acceptance

Attempt 26 consumed one request on the isolated GPT-OSS 120B strict-schema candidate. The ledger records Groq HTTP 200, 1342.09 ms at the transport boundary, finish reason stop, prompt 966, completion 462, total 1428 and reasoning 71 tokens. All six fields were present. V8 accepted the result, synthetic settlement charged once and same-ticket status recovery succeeded. The recorded REVIEW PASS and Owner PASS are retained. The supplied terminal summary reports exit 0 and 1347.3271 ms. A separate terminal transcript was not located. The fixture asserts stock integrity. It does not separately assert all sales records were unchanged.

The independent assessment records three caveats. The low-sales characterization lacks a benchmark. The five-unit/ten-serving rule is a proposed operating heuristic. The half-price offer is an experiment with unverified profitability. Confirm Owner disposition of the benchmark claim before a final model lock and acknowledge the limits of the proposed actions. Malay Monthly, English Weekly and English Monthly still require live review. The proposed inputs are retained in e9-r4. The qualified candidate remains isolated. Active V8, E8, Worker 95 and Build 74 remain in place. No new attempts are authorized by this checkpoint. Future application requires approval, exact scoped backups, three-root source reconciliation and protected-hash verification. Deployment remains separately gated.

### E9-R5 remaining Business AI acceptance

The Owner accepts Attempt 26 as a technical PASS with limitations. The low-sales characterization lacks a benchmark and is not a verified fact. The ten-serving preparation rule is an operating heuristic. The half-price promotion is an experiment with unverified profitability. Original REVIEW PASS and Owner PASS markers remain. Future scenarios retain full factual review requirements.

The isolated 120B candidate is unchanged. The consolidated Owner-terminal runner is verified for conditional Attempts 27 Malay Monthly, 28 English Weekly and 29 English Monthly. One network-contained mocked integrity check passed, including complete synthetic sales, menu, inventory and unrelated-record comparison, quota accounting and status-only recovery. Replay was denied. No new live attempt is reserved or consumed. Separate independent review and Owner acceptance are required after each successful result. Permanent model application and production release remain pending.

### E9-R5A live acceptance reconciliation

Attempts 27–29 each consumed one Groq request on the isolated GPT-OSS 120B strict-output candidate. All returned HTTP 200 with finish reason stop, six required fields and V8 validator acceptance. Each ledger records one synthetic quota charge, unchanged sales, inventory, menus and unrelated records, and status-only recovery without another dispatch. The supplied consolidated terminal result was one integrated PASS. Attempt 30 did not run.

Original REVIEW PASS and Owner PASS markers remain. Attempt 26 retains its Owner-approved limitations. Subsequent independent review passed Attempt 27 with minor Malaysian Malay wording observations and Attempt 28 with one ambiguous comparison. Attempt 29 failed semantic review. Its reason asserts stock sufficiency for the full monthly period despite current capacity evidence only and an outlook that correctly says future stock is unknown. The strict schema and V8 validator verify response structure and specific integrity rules. They do not validate cross-section factual consistency. The prompt already prohibits this conclusion.

Technical coverage is complete across both languages and horizons. Keep final semantic acceptance, permanent model lock and production release on hold. Owner risk disposition does not correct the factual claim. No source, candidate, prompt, schema or validator changes were made. No further live requests are authorized by this checkpoint. Reconciled hashes and scoped document rollback are retained in e9-r5a.

### E9-R5B semantic safeguard feasibility

A reliable minimal safeguard is not feasible within the approved constraints. Business AI validates structured advice before staging, with trusted historical sales, current capacity, readiness and planning dates. It has no future inventory coverage or sales benchmark. The six-field response carries free-form bilingual prose without a typed claim, time scope or modality. A small deterministic rule would miss paraphrases or reject legitimate negated, conditional and uncertainty-aware advice. Attempt 29 remains a material semantic failure. Attempts 26–28 retain their recorded dispositions. Preserve the isolated candidate and keep final semantic acceptance, permanent source application and production release on hold pending Owner decision. No safeguard, source change, executable test or live request was made.

### E9-R5C Owner risk disposition and release acceptance

The Owner accepts the documented residual semantic risk of Business AI as advisory decision support under revised release criteria. The four synthetic language and horizon scenarios passed technically. Attempt 26 retains its approved limitations. Attempts 27 and 28 retain semantic PASS with minor wording observations. Attempt 29 remains technical PASS and material semantic FAIL for unsupported future stock sufficiency and the historical-sales/current-capacity conclusion. Original review and Owner markers remain part of the record. The revised criteria supersede unconditional semantic PASS across all four fixtures. They retain the provider structure, V8 validation, language and horizon support, canonical workspace and menu references, quota, recovery, security and data integrity requirements. The documented factual defect has not been repaired.

AI experimentation is closed. No more model comparisons, prompt experiments, semantic safeguard work or experimental live requests. Attempt 30 is unreserved and unconsumed. The qualified Business AI candidate remains isolated on Groq GPT-OSS 120B with temperature 0.2, low reasoning, reasoning excluded, 2048 completion tokens and the strict business_advice schema with six required string arrays. Smart Menu remains on 20B. Active V8, E8, Build 74 and Worker 95 remain in place.

E9-R6 requires separate approval. Reconcile functions/src/secure-groq-handler.js and functions/test/secure-groq-handler.test.js against each source root, preserving E8 and unrelated primary edits. Verify scoped backups, exact model and schema changes, protected hashes and focused post-application integrity before synchronizing documentation. Production rollout, controlled smoke verification and physical acceptance remain separately gated.

### E9-R6 source application blocked at primary reconciliation

The primary main checkout lacks the qualified V8 Business AI request and validation baseline and the qualified E8 authorization prerequisites. Its older Business AI handler lacks the V8 prompt-revision and flat-array normalization paths. Applying the isolated 120B request delta alone would not preserve the verified V8 and E8 contracts. No application or candidate files were applied to primary, Android or Web. The qualified 120B candidate remains isolated and final source lock remains pending. Attempt 29 retains technical PASS and material semantic FAIL with Owner-approved residual risk. AI experimentation remains closed. Resolve the primary V8/E8 prerequisite scope under separate approval before resuming source application. Production rollout and physical acceptance remain separately gated.

### E9-R6A primary integration dependency remains blocked

The approved V8, E8 and final Business AI source application was withheld across all roots. Primary functions/https/sales-http.mjs lacks the qualified readBusinessMonth historical evidence and workspace business-type contract used by the retained AI route and handler. That dependency is outside the listed reconciliation files. The primary Weekly/Monthly client paths also predate the qualified release workspace. Importing only the E8 authorization changes would leave Staff unable to send the required period-bound request. No partial application or source rollback occurred. The 120B candidate remains isolated and final source lock is pending. Preserve the Owner-accepted residual risk and the Attempt 29 material semantic FAIL. Separate approval is required to reconcile the missing dependency and verify the period-bound client flow before applying the candidate.

### E9-R6B authoritative source assessment

The qualified Android source is the authoritative AI reference. Primary integration remains blocked at the shared Insights boundary. Primary readMonthly sends the unfiltered sales summary and uses a two-argument publicEvent serializer. The qualified Staff Insights route redacts financial data using role-aware summary projection and a three-argument publicEvent. Applying the AI evidence and Staff entry changes alone would leave that shared response unredacted. Applying the qualified shared implementation requires reconciling the Sales endpoint and serializer used outside AI. The qualified Insights layout also relies on AdaptivePageWidth, absent from the primary shared layout module. No partial application occurred. The 120B candidate remains isolated and final source lock is pending. Retain the Owner-accepted residual risk and the Attempt 29 material semantic FAIL. Approve the shared Insights privacy and layout scope explicitly before resuming application.

### E9-R6C approved release-source reconciliation

The qualified Android implementation was used as the reconciliation baseline. Primary now includes the scoped shared Insights layout, Staff Sales financial projection and role-aware serialization, period-bound Business AI client and trusted historical evidence, V8 normalization, E8 membership access and shared quota, and existing atomic Prepare & Sell transaction support. Preserved the primary pre-dispatch Save Menu recovery and local authority-lease code. Business AI uses GPT-OSS 120B Strict Structured Outputs on all three source roots. Smart Menu remains on GPT-OSS 20B. The V8 prompt and validator remain locked.

Staged focused analysis passed. Ten focused mocked checks passed in the final reconciled combination, including Staff Business AI settlement, financial field exclusion and same-ticket recovery. Focused mocked verification also passed for the Staff financial projection with atomic sale, January historical fallback, canonical sale evidence and receipt recovery, four bilingual period cases, provider HTTP 400 without successful quota charge and unchanged Smart Menu request. Source-level AI configuration is locally verified. Attempt 29 remains technical PASS and material semantic FAIL under the Owner-approved residual risk disposition. Production rollout, smoke verification and physical acceptance remain pending. Scope, protected hashes and rollback are retained in e9-r6c.

### E10 deployment gate

Deployment stopped before upload. The qualified Android handler and all 42 E9-R6C applied hashes matched at preflight. Build 74 and the retained Worker 95 executable matched their recorded hashes. Exact Build 74 client compatibility is still unverified. The qualified Staff promotion route requires an explicit Weekly or Monthly period, and the retained older backend contract does not establish the accepted APK request shape. No exact evaluation workspace, Owner and Staff accounts, or bounded smoke request budget was approved for this checkpoint. Remote baseline, binding and index verification, release packaging and production smoke remain pending. No upload, deployment, application-data operation or Groq dispatch occurred. The Owner-approved residual semantic limitation remains recorded. See e10/docs-applied.csv for scoped documentation rollback.


### E10-R1 coordinated release preparation

The selected Android client carries the explicit Weekly or Monthly period in promotion requests and continuation records. The matching Worker preserves E8 authority and financial privacy, V8 validation, shared quota, settlement, cache and same-ticket recovery. The retained Build 74 records do not prove its request shape. Both required sales_events and inventory_movements indexes are READY in velora-73222.


### E10-R2 Build 75 acceptance diagnosis

Worker 95 rejects the explicit Business AI period and Smart Menu locale as extra fields before domain authority and dispatch. The prepared handler accepts the tested fields at its parser boundary. Legacy periodless Business AI reaches the prepared parser authority boundary, but Staff still requires explicit period and locale at the HTTP guard. Legacy Smart Menu parses without locale. Inventory create and reconcile use the unchanged inventory HTTP route and transport with original identity and read-only receipt lookup.


### E10-R2 sales synchronization supplement

BusinessInsightsPage reloads after local receipt handling and on month changes or manual refresh. Dashboard refreshes from its local Home notifier on tab return. WorkspaceSession.reportingMonth shares selection within the active session. BusinessInsightsService shares overlapping initial reads by month and authority revision. The authorized Worker POST /business-insights/read serves role-filtered monthly data. Standalone sales and financial reversals write protected sales_events. Inventory and activity listeners do not cover every sales path. Proposed separately gated change: write an opaque per-workspace sales revision in the atomic transaction for a new sale, Prepare & Sell or reversal. Grant verified active members read-only access to that one signal. Keep financial data behind existing Worker authorization. Open one session-bound listener, coalesce month refreshes through the existing endpoint and revalidate on reconnect. Cancel on authority change or disposal. No app source, Rules or backend change in this checkpoint.


### E10-R3 AI activation gate

The locked E9-R6C package accepts explicit Business AI period and Smart Menu locale in the reproduced parser cases. Legacy parsing does not establish full Build 74 compatibility. Staff Business AI requires the explicit period and locale contract. Preserve worker-side authority, financial privacy, shared quota, atomic settlement and original-ticket recovery.


### E10-R4 final authorization preparation

Retained parser evidence confirms Build 75 period/locale compatibility with the candidate, while Worker 95 rejects those fields. Legacy parsing does not establish full Build 74 compatibility. The Evaluation preflight requires exact identities before reads. AI authority reads the actor mapping, workspace and member documents, and on Staff authorization also the Owner mapping and member. Business AI trusted evidence may perform historical and inventory reads. A fixed Worker call limit cannot establish a Firestore cost ceiling.


### E10-R4A Evaluation identity and evidence

The proposed read-only authority and counter pass has a maximum of nine direct document lookups: one workspace, two UID mappings, two member records, three AI usage counters and one selected menu record. This administrative subset uses no query or retry and does not test authenticated application authorization. Inventory and sales evidence are a separate conditional phase. Match current identities and bound all additional operations before dispatch.


### E10-R4B permanent Moka Cafe protection

The retained P2.2 reduction plan, guarded script and post-execution ledger paths agree on one Moka Cafe workspace identity. Proposed administrative subset uses up to 19 exact lookups: five authority records, three usage records, one registered menu and ten linked inventory records. It excludes outstanding receipts, current sales and Nasi Lemak evidence. No query, retry or authenticated Worker call in that subset.


### E10-R4C bounded Owner preflight

Moka Cafe remains under full data lock. E10-R4C used three administrative batchGet calls for sixteen named documents, with zero index queries, writes or retries. Existing Owner mapping, active Owner role and membership generation 0 passed. Spaghetti Bolognese is active, and all ten linked inventory records are present, active and positive in quantity. This check does not establish recipe readiness or current Nasi Lemak ingredient eligibility. The workspace quota snapshot showed 20 successful-generation slots, 16 provider-attempt slots and no active Owner or workspace lock. Retain December 2026 as the proposed historical reference. Staff availability and runtime acceptance, current reporting evidence, exact smoke read/write and retry ceilings, and Build 75/Build 74 device transition remain open. An Owner Monthly substitute requires approval and defers Staff acceptance. No activation, live dispatch, ticket issuance, production write or Mineral Water journal access occurred. Attempt 30 remains unused.


### E10-R4D Owner-only smoke readiness

Owner-only initial Moka Cafe smoke is approved in scope: unsaved Nasi Lemak Smart Menu, Owner Weekly Business AI and Owner Monthly Business AI. Staff live acceptance is deferred until before final release; Staff functionality, authorization and privacy stay locked. Owner confirmed Build 75 on the smartphone. Remaining Build 74 clients and legacy impact disposition are unresolved. December 2026 is the approved historical reference subject to existing trusted coverage. E10-R4C quota and inventory are point-in-time evidence. The existing adapter budgets transaction time and up to three attempts per transaction. AI query result bounds and 15 client request slots do not enforce a cumulative Firestore billed read/write budget. Source checks found Smart Menu inventory limit 101, Business AI sales page exposure 10 by 101 rows per evidence read, menu cap six queries of 11 with earlier completeness stops, at most 200 linked inventory keys per evidence read, staged receipt writes and quota/ticket/receipt transitions. These are component bounds, not an approved smoke ceiling. E10-R5 remains blocked pending an enforceable operation budget and legacy-client disposition. Preserve locked AI, the original Mineral Water journal and Attempt 30. No deployment, production operations or source changes.


### E10-R4E Option A exposure assessment

Option A preserves the existing Firestore adapter and prepared Worker. For the selected 15-call Owner-only plan and up to three transaction attempts, the conservative logical exposure is 1,140 document lookups or returned rows for Smart Menu, 30,792 for each Business AI scenario, and 30 for two quota calls (62,754 total with 777 query RPCs). Using the same narrow branches, up to 41 committed lifecycle document writes including expired AI lock recovery, or 123 document write submissions with retry multiplication. These are overestimates for the specified paths, not Firestore billing limits. Existing query row limits do not establish index entries scanned. Option A readiness remains blocked on validated index exposure and available headroom, and Owner disposition of unknown remaining Build 74 clients. No Worker upload or smoke occurred. Moka Cafe stays fully protected, with no business-data mutations, Staff acceptance deferred, original Mineral Water journal preserved and Attempt 30 unused.


### AI output restoration and stability checkpoint

AI stability investigation reused the confirmed Build 75 to Worker 95 period and locale request mismatch. The prepared Worker accepts both updated request shapes at parsing. No additional runtime regression was isolated. No rollback or runtime edit was applied. Focused mocked Flutter checks passed for Find Match draft delivery and Weekly and Monthly report display. The Android ai_insights_scoped_test.dart fixture now exercises Monthly delivery on the Malay tablet. Backend replay did not pass in full. Stale fixtures assert legacy Owner-only Smart Menu eligibility and obsolete Business AI provider and prompt expectations. Replaying the retained candidate fixture reached the locked provider contract but stopped on a prompt-text assertion. Automatic approval review rejected a further temporary fixture correction. Preserve the original backend fixtures pending separate scope approval. Production activation remains blocked on current backend qualification, Firestore exposure and legacy Build 74 transition. Worker 95 and accepted APK fallbacks remain retained. No production operations, build, deployment or live provider calls. Attempt 30 and the Mineral Water journal remain untouched.


### Focused backend fixture reconciliation

The prior backend fixture replay blocker is closed. Only isolated Android test files secure-groq-handler.test.js and shared-application.test.mjs changed. Smart Menu verifies Staff own-ticket access and cross-actor and foreign workspace rejection. Business AI asserts the locked GPT-OSS 120B strict six-array request, approved prompt and Weekly/Monthly boundary dates. Seven affected network-denied backend tests passed, covering generation, historical fallback, settlement, original-ticket recovery, duplicate dispatch and quota prevention, outsider denial and rejection of stale staged evidence. Three prior mocked client checks reused. Runtime source, Worker inputs and artifacts unchanged. Production activation and physical acceptance remain pending. Moka Cafe and original Mineral Water journal remain protected. No production operations or builds.


### Build 74 AI restoration decision

Owner physically demonstrated working Build 74 Smart Menu Find Match and Business AI output. Build 74 restoration supersedes further Build 75 AI refinement as the active priority. Retained publication 96a3c43ffa66916d2bd8122fc3896747cfe09880 ties an approved isolated snapshot and matching APK hash to the release checkpoint without exact source-to-APK derivation. Worker 95 rejects explicit Weekly/Monthly periods and Smart Menu locale. Its periodless Business AI contract uses Next Month Outlook, not selectable 7/30-day horizons. Worker 95 also enforces Owner-only Smart Menu trusted inventory access and legacy promotion authorization on the checked routes. A client-only rollback would lose current capabilities or present unsupported controls. Stop before application changes pending Owner choice. Keep existing approved UI, E8 Staff permissions, locks, quotas, caches, ticket recovery, Moka Cafe and the Mineral Water journal. Reuse twelve parser cases, seven backend fixture passes and three mocked Flutter output passes. No additional tests, builds, deployment, live AI or production application-data operations.


### Build 74 AI restoration with Staff access

Build 74-compatible Owner and Staff AI source restoration is locally qualified. Fresh Find Match omits locale and retains matching and original-ticket recovery. Fresh Business AI uses locale-bound version 2 continuation without a period and displays Next Month Outlook. Weekly/Monthly selection is deferred and its active controls are removed. Existing period-bound tickets retain their original request and cache identity. The Worker allows periodless version 2 continuation for authorized Staff and retains the guard on other legacy shapes. Models, prompts, validators, quota, journal and settlement are unchanged. Six mocked backend checks passed including Owner/Staff delivery, actor-bound recovery, quota and protected workspace records. Three final Monthly widget cases and the scoped Find Match case passed. Minimum rollout requires one matching Worker rollout and one new signed Android APK, both separately authorized. Worker 95 cannot provide restored Staff AI. Build 75 and the prepared E10-R1 Worker bundle predate this checkpoint and are retained. No production operations, deployment, bundle generation, live Groq or APK build. Moka Cafe, original Mineral Water journal and Attempt 30 remain protected.


### B78-R12 Save recovery qualification

B78-R12 verified the retained Save recovery without runtime changes. In the reconnect fixture, a guarded expect inside the asynchronous synthetic HTTP callback collided with WidgetTester.pump. The transport mapped it to unavailable before the mock receipt was returned. The fixture now uses the same exact receipt-envelope assertion synchronously and settles the Add Item exit animation before asserting the pending note disappears. Normal and immediate checks passed 5/5, delayed checks 2/2, and reconnect plus earlier-pending transport checks 3/3. Both forms observed acknowledgements after authority restoration with one original mutation. Earlier pending coverage verifies the existing transport hold, including blocked overlapping edits. No additional replay, confirmation service, or timeout change. Trial runtime edits were rolled back to the backed-up baseline, and only the two test fixtures changed. Build 77 remains accepted. No production operations, Groq calls, deployment, APK build or Git publication. Scoped backups and evidence are in %TEMP%/VELORA-B78-R12.


### B78-R13 synchronization gate

B78-R13 stopped at the approved cross-device contract gate. The existing inventory stream, workspace authority listener, on-demand quota reads and role-filtered Worker monthly reads remain in place. Initial monthly reads may share an in-flight request by month and authority revision. Standalone sales and reversals write protected sales_events and do not reliably produce an authorized inventory or activity signal. Menu identity also lives in sales_events. Extending current listeners or deriving sales changes from stock would miss financial-only operations. Request approval for the previously proposed opaque workspace change signal, atomically updated by confirmed Worker operations, with exact-document read access for verified active workspace members. Reuse existing authorized reads and coalesce affected visible refreshes. No runtime change, tests, added listeners, production reads or writes, Worker operations or APK generation. B78-R12 evidence and accepted Build 77 retained. Compact Menu Details remains deferred.


### B78-R13A workspace revision signal

B78-R13A partially implemented and offline-qualified the Worker revision signal and Rules source. One exact workspace document cafes/{cafeId}/sync/revisions contains only opaque sales and menu revisions. Confirmed sale, integrated Prepare and Sell, reversal, registered menu mutations and thumbnail changes update the relevant revision inside the existing transaction. Read access uses the verified active membership predicate, with listing and client writes denied. Six targeted offline checks passed, including the Rules source check. The mocked sale path submitted five revision reads and four revision write attempts, yielding three committed revision updates; no revision update on replay or receipt lookup. Prepare-only still follows inventory. Client listener and silent Dashboard, Sales, Forecast, Menu and Activity refresh are outstanding, with zero new listeners or refresh requests. Trial client changes were rolled back. No rollout or physical acceptance is claimed. Keep B78-R12, Business AI, Build 77 and all existing business data protected. No production operations or builds.


### B78-R13B client synchronization qualification

B78-R13B implemented one exact-workspace revision subscription in Home, with server-confirmed snapshot filtering, authority fencing, serialized cancellation and no polling. Separate sales and menu invalidations drive existing authorized Dashboard, Activity, Menu and Sales/Forecast refresh paths. Off-tab revision events are deferred. Menu Details reuses confirmed menu and stock state and Owner-only costing. The Business AI panel and generation helpers retain their logic. Ten affected mocked widget tests passed and scoped Dart analysis was clean. Two Forecast fixtures held the first request open, verified no concurrent extra request or loading panel, preserved selected month and scroll offset, then verified one coalesced follow-up. Each refresh issued one current-month query and one additional prior-month request only when the existing Forecast contract required it. The cached loopback Firestore emulator passed eight Rules access assertions with synthetic Owner and Staff identities, including stale generation rejection. The R13A backend, Rules and six prior checks were preserved. Physical cross-device operation, integrated Flutter listener counts and billed Firestore overhead remain unverified. Build 77 and B78-R12 Save recovery matched retained hashes. No production operations, deployment, Groq, rebuild or Git publication.


### B78-R13C integrated qualification

Offline synchronization remains open. A network-denied Home widget fixture for synthetic Owner and Staff sessions observed initial subscription, cached snapshot filtering, coalesced sales invalidation, separate menu invalidation, cancellation on authority suspension and re-subscription on authority restoration. Both fixtures failed to observe the expected Dashboard sales invalidation after the first post-restoration snapshot. The evidence does not yet distinguish a test scheduling issue from a runtime reconnect defect. The temporary fixture and logs are retained in %TEMP%\VELORA-B78-R13C. No runtime source was modified. The 24 earlier checks remain retained. Mutation-to-device refresh, final listener disposal, foreground and workspace transition coverage, and production billing remain unverified. Build 77 is retained. No production Firestore access, deployment, Groq request or build was performed.

### B78-R13D silent synchronization

B78-R13D traced the first confirmed reconnect snapshot through Home and Dashboard scheduling. The earlier assertion did not drain the stream and zero-delay flush in the zones that scheduled them. Home now shares its existing workspace authority check, retains a current listener, and uses one dirty-data scheduling path. Both synthetic roles passed subscription, cached metadata filtering, coalescing, revision isolation, reconnect and disposal checks. The fixture observed two starts and two stops per role, including reattach. Scoped analysis passed and 24 earlier checks were reused within their original scope. Integrated Worker-to-device endpoint counts and physical delivery remain unverified. No production operations, deployment or build occurred.

### B78-R14 compact Menu Details

B78-R14 applies the compact registered Menu Details design using the existing menu, ingredient and costing data. The centered header, 40 dp ingredient preview, Menu Overview, aligned Owner costing columns, flat serving controls and balanced Prepare and Sell buttons follow the approved reference. Existing missing-cost guidance, readiness, action callbacks and authority remain in force. Three focused offline widget tests passed, covering English/light phone, Malay/dark tablet, landscape at 1.5x text scale, costing, serving controls and existing preparation/sale behavior. Scoped analysis passed. Physical acceptance is pending. Build 77 was retained. No production operations, deployment or APK build occurred.

### B78-R15 startup and workspace recovery

B78-R15 reproduced the cached-view banner during an unresolved server recheck. A mismatched cached authority snapshot now fences access immediately, displays verification while the existing bounded resolver checks server authority, and shows the cached-view warning on confirmed unavailability. A successful verified result resumes the existing workspace and synchronization lifecycle. Quota exhaustion is separate from network and membership failures. Menu verification feedback avoids the unavailable label during this pending phase. No cold offline authority is granted. Six focused offline tests and scoped analysis passed. The reported device incident and full production recovery remain physically unverified. No production operations, deployments or builds occurred.

### B78-R16A Save Menu compatibility gate

B78-R16A stopped at the compatibility approval gate. Add and Edit Menu require at least one linked ingredient at submission, and the client serializer and Worker both reject empty requirements. The retained Build 77 list decoder matches the inspected source and rejects an entire menu response page containing an empty requirement list. Unresolved ingredient drafts have no safe representation in the existing linked-item contract. An empty-list change requires coordinated client and Worker compatibility and explicit readiness, preparation, financial and AI-context safeguards. Three existing offline Worker tests passed for authorization and link validation, bounded listing and malformed records, and lost-commit recovery. No runtime or test source changed. Build 77 matched its archived APK hash. B78-R16B visual work remains deferred.

### Final B78-R16A Save Menu

The final B78-R16A decision supersedes the earlier empty-ingredient compatibility checkpoint. Registered Add and Edit Menu require 1–10 valid linked ingredients and share the same button and submission checks. A photo, successful Find Match and complete costing are optional. Explicit draft exclusions remain supported. Unresolved links continue to block saving. The edit-only validation bypass is removed. The existing Worker and persisted contract, authority, duplicate prevention and receipt confirmation are preserved. Three focused offline widget tests passed, including manual create after failed Find Match, edit with multiple linked ingredients, invalid fields, repeated taps, confirmation recovery and Owner/Staff boundaries. Scoped analysis passed. Build 77 matched its retained hash. Zero-ingredient saving, compatibility mechanisms for that proposal and a manual Check Save Status button are cancelled. Persistent unlinked ingredients and B78-R16B layout refinement remain deferred. No production operations, deployments or builds occurred.

### B78-R16B Add and Edit Menu editor

B78-R16B locally qualified the full-screen Add and Edit Menu editor with the existing centered item header, compact photo section, paired price/yield fields, aligned ingredient rows, draft-only removal and confirmed Clear All. Local inventory autocomplete links real items, filters existing links and holds Save while unmatched text remains. Authorized Owner costing reuses the existing calculator and per-editor purchase-rate reads. Quantity and price edits recalculate locally. Missing costing stays unavailable and does not block a valid save. R16A submission and Find Match logic are preserved, and the 1–10 linked-ingredient contract is unchanged. Three focused offline widget tests passed, including confirmed persistence, permission boundaries, local search and costing, English/light and Malay/dark layouts, tablet and phone landscape, and simulated keyboard insets at 1.5x. Scoped analysis and diff checks passed. Build 77 matched its retained hash. Physical acceptance is pending. No production operations, deployments or builds occurred.

### B78-R17 Build 78 release preparation

Build 78 is locally qualified, signed and exported to C:\Users\23000/Downloads/Velora 1.0 - Build 78.apk. Package com.example.velora, version 1.0.0+78, 81955837 bytes, SHA-256 68C186B8A237BBC150D273FF7B5CF2C301F7EE99893A9171D4BA9FFE54E10475, evaluation signer SHA-256 d34d110ba42eb61d5a3643a9e8a9ac49e148e0074ab13268401564498abb403d. All four Build 77 release definitions were preserved. The offline Worker-to-client replay found that Dashboard data cleared by authority suspension was not restored when server revisions stayed unchanged. Home now marks Dashboard sales and menu reads stale on suspension for authorized visible refresh after reattach. Six focused Flutter checks passed across Owner and Staff, including same-revision recovery, workspace switching and disposal. The synthetic Worker observed two revision reads and two committed writes for menu creation and a sale, with no revision change on Prepare-only. The first pre-repair Gradle output was not exported. The corrected APK passed integrity, native ABI and plugin registration verification. The locally packaged Worker and Rules remain inactive. Build 77 compatibility was checked against the retained decoder and additive Worker and Rules diff. Deployment identity, production behavior and physical acceptance are pending. See %TEMP%/VELORA-B78-R17/backend-rollout.md for artifact hashes, rollout and rollback controls and mocked overhead. No production operations, uploads, deployments or Git publication occurred.

### B78-R18A backend activation gate

B78-R18A stopped at the strict AI protection gate before either backend deployment. Cloudflare read-only deployment metadata confirmed rest-api version 3cfd1031-2689-497e-a398-e1b5eb856754 at 100 percent in deployment c828649d-e2e3-4616-84e8-39dfd1a80d7a. The version-bound retained Worker 95 executable matched its previously verified hash. Business AI on that executable uses GPT-OSS 20B with JSON Object Mode. The qualified R17 Worker uses GPT-OSS 120B with strict JSON Schema for that branch. R17 source-level compatibility evidence for the additive synchronization delta does not clear this production gate. Build 77, Build 78 and the prepared backend artifact hashes matched. Rules identity capture and rollout were halted. The active Worker remains in place, with no rollback required. No production document operations, AI tests, Groq requests, AI changes, business mutations, deployments or APK builds occurred. Physical acceptance remains pending. Evidence and documentation rollback are in %TEMP%/VELORA-B78-R18A.

### B78-R19 Recent Activity recovery

B78-R19 reproduced the Recent Activity error with a synthetic temporary server failure. The prior card surfaced the first failure and required manual Retry. The repaired preview waits during workspace verification, permits one typed temporary retry per load, retries only the failed leg of the unified feed, and coalesces overlapping refresh notifications. It retains rows during silent refresh only within the same authority episode. Manual Retry, scope fencing and Limited Offline Mode remain in place. Sixteen focused offline activity tests passed, including delayed verification, offline behavior, Owner and Staff refresh, quota and permission rejection without automatic retry, and cross-workspace isolation. Scoped analysis passed. The cause of the device incident and physical acceptance remain unverified. Build 77 and Build 78 matched archived hashes. B78-R18A-R1 remains on hold. No AI work, production operations, deployment or APK build occurred.

### B78-R20 Business Overview sizing

B78-R20 reduced only the vertical sizing of Dashboard Business Overview. At 1.2x, the English Light phone card measured 430 to 347 dp (19.3% shorter, 361 dp wide) and the Malay Dark tablet card measured 408 to 325 dp (20.3% shorter, 992 dp wide). The plot measured 128 to 88 dp with its numeric scale, tick labels and selection unchanged. The Dashboard-only chart sizing measures label height to prevent overlap and preserves 48 dp controls. Two focused offline fixtures passed, including rotated layout and retained chart selection. Scoped analysis and diff checks passed. Recent Activity, Sales and Insights chart defaults, AI and backend functionality remain locked. Physical visual acceptance is pending. No production operations, deployments or APK builds occurred.

## Build 79 release checkpoint

Flutter and Dart provide the Android application. Firebase Authentication
and Firestore provide authenticated workspace access and primary data.
Cloudflare Workers provide authorized REST operations. Groq remains the
sole AI provider. SQLite supports transaction recovery and Shared
Preferences supports existing application preferences.

The prepared workspace revision synchronization contract is locally
qualified but production activation remains on hold. Existing production
AI and backend configuration remain unchanged.

## Build 79 source publication

The repository retains the prepared workspace revision
synchronization implementation. Its production activation
remains on hold.

The active production Worker 95 uses openai/gpt-oss-20b
with JSON Object Mode for Business AI. The prepared backend
candidate differs, using openai/gpt-oss-120b with strict
JSON Schema. Publishing this candidate does not activate it.
Production AI remains unchanged.
