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
