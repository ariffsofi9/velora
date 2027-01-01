# VELORA specification

## Active scope

- Android smartphones and tablets with English/Malay and Light/Dark Mode. Preserve approved navigation, branding, responsiveness and accessibility.
- Firebase sign-in and verified email. Canonical workspace membership and role checks apply to all protected workflows. Owner manages membership and Menu mutations. Staff retain authorized workspace workflows.
- Inventory item management, stock movements, stock history, expiry and alerts. Preserve ingredient-only image matching and the existing workbook consumers.
- Registered Menu with exact ingredient links, compatible units, yield, selling price and optional workspace-specific custom photo. Preserve existing English categories, separate Coffee, Tea and Matcha, automatic pagination, synchronized category navigation and full-catalog search.
- Menu readiness and Cook Now with supported conversions and atomic single deduction. Sales recording does not deduct stock again.
- Sales History, Sales Summary and Demand Forecast with exact MYR sen, historical dates, correction history and completeness validation. Historical registration never deducts present inventory. Forecasts are estimates and depend on sufficient observed data.
- Smart Menu Auto-Fill, unambiguous inventory matching and explicit Owner review of unresolved items. Business AI provides contextual preparation, stock and promotion advice through approved Option A.
- Groq only, validated cache reuse and 20 committed successful AI operations per workspace per fixed 24-hour window from first persisted success. Keep provider safeguards and original-ticket recovery.
- Limited Offline Mode is read-only. Canonical online verification is required after restart. SQLite remains dedicated to transaction and receipt recovery.

- Preserve existing Owner registration, email verification and account sign-in. Owners manage invitations and Staff redeem them through the verified account flow.
- Preserve the Dashboard overview, recent activity and available recommendations, and Profile/Account display-name, avatar and sign-out workflows.

## Actors and use cases

The Owner and authorized Staff are human actors. Firebase Auth, Firestore, the Worker, Brevo and Groq are external systems in the application context. Existing role checks apply at each operation.

| Actor and purpose | Preconditions and main flow | Alternative or result |
|---|---|---|
| Owner registers and sets up a workspace | Register with email/password, verify email, complete existing business setup and resolve canonical ownership. | Recheck verification or retry a failed authority check. Only verified active authority opens protected pages. |
| Owner invites and Staff joins | Owner creates an invitation. Staff signs in with verified identity and redeems the existing invitation. | Invalid, expired or unauthorized redemption grants no workspace access. Existing recovery reconciles uncertain outcomes. |
| Owner or Staff enters the workspace | Sign in and verify canonical membership. Dashboard loads the authorized overview and recent activity. | Unknown authority fails closed. Eligible temporary offline sessions show read-only data. |
| Authorized user manages stock | Use existing Inventory controls and review ingredient fields and quantity/unit. Submit the authorized mutation. | Validation or permission failure blocks commit. Resolve unknown outcomes with the original receipt. |
| Owner creates a registered Menu | Enter name, requirements, yield and price. Optionally use Smart Menu, review matched and unresolved ingredients, and explicitly Save Menu. | Invalid drafts remain uncommitted. Optional workspace photo may fall back to the placeholder. |
| Authorized user prepares or records sales | Check Menu readiness and confirm Cook Now portions for atomic deduction. Record a sale through its separate ledger flow. | Insufficient stock blocks preparation. Record Sale does not deduct again. Corrections preserve original events and use reversals. |
| Authorized user views Insights | Choose a month and review authorized sales history and summary. Forecast uses eligible observations and coverage checks. | Incomplete query coverage withholds totals and forecast. Insufficient observations withhold the forecast. |
| Owner opens Business AI | Check original-ticket recovery and a server-confirmed cache match before requesting qualified Groq advice using the existing workspace quota. | Show loading, insufficient evidence, provider and quota failures, or status-only recovery as appropriate. |
| Signed-in user manages account | Open Profile/Account for existing display name and avatar editing, preferences and sign-out. | Unauthorized changes are rejected. Sign-out ends protected workspace access. |

## Safety and qualification

Maintain Firestore as canonical storage, workspace isolation, existing Rules, atomic writes and audit history. Never replay an uncertain mutation. Preserve phone/tablet responsiveness and Firestore efficiency through bounded reads, reuse of valid evidence and suppression of confirmed redundant requests. Keep current stock, Menu identities and the historical admission guard intact during approved ledger maintenance. The 600-record target uses the revised unequal-month candidate and remains subject to exact plan approval and safety gates in [project status](PROJECT_STATUS.md).

Preserve the [permanent scope lock and decision registry](../AGENTS.md). Final verification requires authorized production evidence and manual Android acceptance where applicable. See the [six-phase roadmap](ROADMAP.md).

Keep normal application security proportionate under the [practical security policy](../AGENTS.md#practical-security-policy). Developer maintenance safeguards apply only to maintenance.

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

Phase 3 accepts existing AI workflows only. Smart Menu and Business AI checks both use Moka Cafe, with one English and one Malay generation per workflow across both devices, subject to verified preflight. Verify existing ingredient catalog matching and fallback, optional workspace-specific Menu photos and placeholders. Automatic registered Menu image matching remains cancelled.

Use the shared four-case acceptance ceiling across both devices and subtract confirmed earlier use. Current usable quota and dated Firestore headroom remain preflight items. See [project status](PROJECT_STATUS.md#essential-ai-preflight).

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
Bounded manual acceptance cases:
1. Smart Menu, English, Moka Cafe.
2. Smart Menu, Malay, Moka Cafe.
3. Business AI, English, Moka Cafe.
4. Business AI, Malay, Moka Cafe.

Use unsaved Menu drafts. Verify ingredients, matching,
quantity, unit, yield, missing items and readiness.

Business AI uses December 2026 sales and stock context:
290 sales records, 1,945 units and RM27,618.40
simulated revenue across the existing 35-menu workspace.

Reuse available results for second-device presentation.
Verify existing ingredient images and legitimate fallbacks.
Do not save menus, create ingredients or deduct stock.

A suitable original committed ticket may be checked once
through the approved status-only recovery path.
No additional dispatch or quota consumption is permitted
for that recovery check.

Stop on uncertain generation outcomes. Do not blindly retry.

## P3.1B Option A

Show the current business situation, qualitative next-month outlook, recommended strategy, suggested actions and reason. Display recorded units with their reporting period from verified sales evidence. Promotions are Owner-controlled proposals. Expired inventory contributes zero usable stock. Preserve authorized workspace isolation, English and Malay, Light and Dark Mode, the existing recovery action and quota display. Keep the seven-day Demand Forecast, models, metrics, coverage and presentation fully locked.

## Business AI release qualification

The refined automatic-entry and context-cache behavior is locally verified and awaits deployment. Live qualification uses the existing Moka Cafe Owner session and permits at most one fresh Groq dispatch and one successful charge after ticket and cache checks. Monthly guidance remains qualitative and the existing seven-day Forecast remains locked. A qualified backend is required before creating the new Android APK.

P3.1C-R1 retains the Business AI qualitative outlook and the fully locked seven-day Forecast. Dedicated Dataset Import is cancelled and existing committed data is preserved. Standalone Recipe Suggestions and iOS are cancelled. Web is excluded from FYP scope, with Chrome available for internal preview only.

P3.1C-R2 retains account matching, verified email, token issuer, audience and expiry checks. Live canonical Moka Cafe Owner authorization is required before rollout.

A workspace quota balance does not resolve a stored workspace lock. Preserve original-ticket recovery and verify the existing operation before a fresh dispatch. Existing qualitative outlook and the seven-day Forecast full lock continue to apply.

For an expired admitted AI operation, the original-ticket status action may report the outcome unavailable. The existing REAL issuance flow performs the authorized recovery transition. Preserve the original receipt and quota counters under the existing lifecycle. Never treat an expired lock as permission to dispatch a new generation.

A replacement ticket must retain the exact payload contract under which it was issued. Worker 82 legacy schema 2 tickets remain compatible for legacy recovery. Refined Business AI advice requires the locale-bound contract and its qualified context and cache checks.

### Business AI admission and qualification

Keep locale-bound refined issuance and legacy schema 2 status compatibility. When the generation outcome is uncertain, verify the original ticket and receipt before considering a retry. A failure before the recorded provider dispatch does not count as a successful generation. The seven-day Forecast is fully locked and the following-month Business AI outlook remains qualitative.

Preserve the committed dispatch marker as the boundary before provider transport. A 503 with records still admitted requires reconciliation and targeted diagnosis before another generation. Absence of a Worker provider event is not standalone provider usage evidence.

Business AI diagnostics report only the failing context or dispatch operation and a safe error category. Existing response, quota and status-only recovery contracts remain in force.

A diagnostic alert during the post-admission trusted context read preserves the original response and lifecycle. A 503 leaves the original operation subject to status and supported recovery checks. Do not assume an underlying Firestore failure category from the generic unavailable response.

Preserve the qualified month and linked inventory context. Standalone context qualification is separate from live generation acceptance. Do not widen query limits, deadlines or retry budgets on the basis of the generic unavailable result.

Retain eligibility checks before admission, a trusted context comparison before dispatch, and a trusted context comparison before successful settlement. Any consolidation must preserve complete qualified facts, canonical authority, the dispatch fence, and atomic quota and receipt behavior.

Free Plan Business AI qualification requires at most 40 external calls per invocation at supported workloads. Preserve complete coverage up to 1,000 monthly sales, 50 active menus and 200 linked ingredients, canonical Owner authorization and all three context guarantees. The failed prototype does not qualify for release.

### Bounded Business AI Qualification

The updated client automatically continues settlement using the original locale-bound ticket. The server verifies the associated Owner, workspace, payload, fence, lease and fresh business facts before committing the staged result. Status recovery never dispatches Groq. Preserve the supported capacity, 20-success quota, qualitative monthly advice and seven-day Forecast. Build 58 uses the bounded continuation. The bounded promotion contract preserves status for previous tickets and requires an upgrade for fresh requests using the legacy contract. Invalid provider output ends the admission without publishing advice or charging a success. Preserve HTTP 409 `failed-precondition` and receipt outcome `invalid-output`. The diagnostic reports a fixed category through the existing telemetry and keeps the established validation and settlement rules. `schema-invalid` identifies rejection of decoded advice by the schema validator. It does not identify an individual field or validation rule. The locale-bound prompt asks for practical Owner actions and a qualitative next-month plan. The local request uses `response_format.type: json_schema` with `strict: true` for the six required provider fields. The backend retains existing text and collection bounds, distinct canonical references and server-supplied facts. The public recommendation schema remains unchanged. Worker 87 confirmed provider acceptance. Successful result delivery still requires VELORA validation and settlement. Physical result reuse requires the matching result or original ticket in the device-local journal. An authenticated REST result alone does not establish smartphone or tablet cache availability.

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


### Business AI qualification checkpoint

Production evidence for Worker 88 confirms enforcement of the one-to-three-action array rule. The failed result was neither staged nor published. Existing structured output, context, quota, Smart Cache and original-ticket requirements remain in force. Backend functionality acceptance requires usable settled advice and zero additional dispatches or charges during reuse. Build 58 physical acceptance requires a verified non-generating retrieval path and Owner confirmation.


### Business AI actions acceptance

The provider validator accepts a single action string or an array, ignores blank string entries, normalizes whitespace and returns the first three validated actions as an array. At least one action is required, each action is limited to 160 characters, and existing text, factual and canonical-reference validation applies. Groq is the sole provider. Local delivery checks passed through settlement and original-ticket retrieval. Production qualification remains pending. Under Stability-First, Smart Menu is completed and locked, dedicated cleanup is cancelled, and the cross-version quota display discrepancy is deferred.


### Business AI final live acceptance

The existing one-to-three-action response contract passed live settlement and delivery on Worker 89. It also passed Smart Cache matching, exactly one successful quota charge and same-result recovery from the original ticket. Promotion recommendations may omit explicit stock-readiness wording. They must remain factually grounded and must not recommend selling unavailable or expired stock. The committed result failed factual reassessment because it claimed steady customer flow without customer counts. Worker 82 remains active. Build 58 physical acceptance remains pending and requires a verified non-generating retrieval path. Stability-First keeps Smart Menu completed and locked, Groq as sole provider, dedicated cleanup cancelled and the cross-version quota display discrepancy deferred.


### Business AI factual and advisory acceptance

Use recorded quantities to describe sales activity. Keep recorded sales and inventory statements accurate. Claims about customer counts, visits or customer behavior require supporting data. Reasonable interpretations may be expressed as possibilities. Accept creative promotions, proposed purchases and future strategies without requiring an existing recorded shortage. Distinguish proposed purchases from confirmed shortages and require evidence for reported shortages. Assess whether the advice is usable and grounded without requiring perfect wording. Existing stock safety, including avoiding sales of unavailable or expired stock, and canonical menu references remain required. A promotion need not include an explicit stock-readiness phrase. The local prompt refinement is qualified by mocked verification. Production acceptance remains pending.


### Practical live acceptance | Worker 90 checkpoint

Accept useful, understandable and contextual strategies, promotions, proposed purchases and qualitative next-month planning. Allow reasonable interpretations framed as possibilities. A proposal need not match a recorded shortage, prove a future outcome or repeat stock-readiness wording. Accurate recorded sales and inventory claims, stock safety, canonical references and existing backend validation still apply. Worker 90 exercised the revised prompt but the existing numeric-character validation rejected the returned advice before delivery. Worker 82 was restored. Production content acceptance and Build 58 physical acceptance remain pending.


### Business AI numerical advisory text

Permanently allow numerical content in Business AI advisory strings, including quantities, durations, dates, percentages, proposed discounts and numbered actions. Clearly distinguish suggested figures from claims about actual business figures. Actual sales and inventory claims still require supporting records. Existing character limits, control-character protection, action normalization, canonical references and stock safety remain required. The prior blanket numeric-character rejection is removed. Local settlement and recovery compatibility passed. Production qualification remains pending.


### Numeric repair live qualification checkpoint

Business AI continues to allow legitimate numeric advisory text under the revised local validator. Existing factual accuracy, stock safety and public response requirements apply. Worker 91 did not reach generation because prior-ticket status preflight returned `invalid-argument`. No new result was delivered. Worker 82 remains active after rollback. Production and physical acceptance are pending.


### Business AI historical-ticket preflight

Successful retrieval of known terminal historical tickets is optional when retained evidence establishes there is no unresolved generation. Current authority, context, quota and lock checks still apply, and unresolved or current tickets still use existing recovery. Worker 91 passed the simplified preflight but the returned advice failed existing text-length validation before settlement. The practical acceptance criteria, including allowance for legitimate numeric suggestions, remain in force. Production and physical acceptance are pending.


### Flexible Business AI advice contract

Accept useful complete advisory text without per-field character maxima. Normalize whole fenced JSON, format whitespace, action and reference string or list forms, blank entries and duplicates. Ignore unused provider properties. Permit optional prose, actions or menu evidence to be empty when useful advisory prose or actions remain. Retain the existing presentation capacity of three distinct actions and three canonical menu rows. Explicit references must resolve to trusted workspace menus. Preserve exact result identity, stock safety, ordinary numerical advice, factual accuracy, controlled invalid-output handling and overall size protections. Flutter hides empty sections and renders available text without truncation. Build 58 retains the old contract, so the expanded backend requires a coordinated qualified APK release. Production and device acceptance remain pending.


### Build 59 release compatibility

Build 59 is the local Android release candidate implementing the flexible Business AI response contract. Its package is `com.example.velora`, version `1.0.0`, code `59`, with the same verified signer and ABIs as Builds 57 and 58. The revised REAL Worker is prepared locally. For production, coordinate the updated client and Worker because Build 58 retains limits that can reject expanded advice. Existing receipt, cache and recovery requirements remain in force. Neither live production nor physical acceptance has been completed.


### Build 59 candidate and activation requirement

Worker 92 matches the qualified offline flexible-response bundle and remains inactive. Build 59 is the qualified local Android client for the expanded contract. Activation requires a verified Build 59 transition that keeps older Business AI clients outside the incompatible response path. Preserve existing quota, settlement, cache and original-ticket recovery. Physical acceptance requires a verified non-generating device path and explicit Owner confirmation.


### Build 59 final live qualification checkpoint

Build 59 remains locally qualified. Worker 92 passed authenticated preflight and ticket issue. Groq returned HTTP 400 before usable output reached normalization or settlement. The existing receipt completed as `provider-rejected` with zero successful charges. Worker 82 was restored. The flexible response contract and practical acceptance requirements remain in force. Physical acceptance and device retrieval remain pending.


### Business AI provider-error diagnosis checkpoint

Worker 92's Groq HTTP 400 produced the existing controlled public error and terminal `provider-rejected` receipt. The provider reason was not retained. Offline comparison found no change to the strict structured schema or generation settings, and no root cause has been confirmed. Proposed sanitized diagnostics are not implemented. The flexible advice contract, essential protections, Build 59 compatibility and physical acceptance gates remain in force.
### Business AI R3 offline release checkpoint

Checkpoint: 2026-12-30 03:36:05 +08:00.

- Business AI recommendations must be generated by Groq, not predefined strategy rules.
- Flexible localized advice may omit unsupported optional sections and include legitimate numeric proposals.
- Factual claims must be grounded in recorded data; future proposals must not be presented as guaranteed outcomes.
- Unknown menu references, unusable advice and unsafe or malformed output remain rejected.
- Existing Build 59 response contract, security and quota behavior are preserved.
- These R3 changes are locally qualified, not yet verified in production.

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

### Active Business AI generation requirement

Opening Business AI or completing an Insights load must never start a fresh Groq generation. The Owner may select Generate recommendation or Generate again. The control is disabled during the operation and when the displayed quota is exhausted. A context-matched Groq recommendation may be reused. An unresolved ticket takes priority and uses the existing status and settlement flow. Safe manual retry follows a terminal outcome. Preserve English and Malay controls, Light and Dark Mode, and the existing recommendation layout.

Groq remains the sole source of new advice on recorded sales, menu performance, usable stock, opportunities, strategy, actions and next-month planning. Preserve canonical menu facts, flexible validated responses, workspace isolation, quota and SQLite recovery. The previous automatic-entry requirement is superseded. Local qualification is complete. Build 60 is the signed offline Android candidate. Controlled live qualification and physical acceptance remain pending. The historical Worker 93 failure is unresolved. See Project Status.

### Business AI cache-only contract

A locale-bound continuation issue request with an existing context digest may return a cache match, a cache miss or insufficient data. It must not issue a ticket or increment issuance quota. Only the existing manual path may request fresh issuance without a digest. Keep the original-ticket recovery and successful-result quota rules. Build 60 requires a compatible Worker for this request path. The local handler correction is verified offline and awaits separate rollout approval.

### Corrected Worker compatibility checkpoint

The offline candidate preserves Build 60's promotion request and response contract. A stale digest returns cache-miss without issuing a ticket or incrementing issuance quota. Build 60 and its UI remain locked. A transport failure during a cache-only check can still present a false pending-ticket state in Build 60 and requires separately approved Flutter repair. The corrected contract is present in verified inactive Worker 94. Live Business AI delivery and smartphone and tablet acceptance remain pending.

### Active qualification limit

Worker 94 is active for the controlled Build 60 qualification. One Owner smartphone may enter Business AI for the cache and original-ticket preflight. The controlled smartphone passed the Owner-entry, quota and original-operation checks. The time-bounded manual clearance was consumed with exactly one Groq dispatch and one successful charge, confirmed by the settled receipt and quota ledger. Cache reuse must preserve the remaining quota. An unresolved or failed attempt must not be automatically retried.

Unresolved acceptance findings from the delivered recommendation include past action dates (December 15 and 25?27), December wording in the January 2027 outlook, conflation of cumulative sales with a per-record serving limit, potentially unsupported staffing and margin assumptions, and literal question marks and dense action formatting. These are quality findings under review.

### Business AI recommendation quality contract

Use the trusted Malaysia business date for forward actions and the next calendar month for the outlook. Use the reporting month and cutoff for recorded observations. Interpret period sales totals, configured batch yield and snapshot stock-based serving limits on their own terms. Do not use a comparison of these figures as evidence of a shortage, staffing constraint or margin. Groq supplies professional English or Malay recommendations, grounded observations, practical proposals and plain punctuation in the existing flexible result format.

Worker 94 and Build 60 remain the successful live delivery baseline. The refined provider request passed targeted offline verification. Live content quality and cache reuse remain pending. Keep the Flutter false-pending repair deferred and defer Business AI presentation and Splash Screen redesign to Phase 4.

### Phase 4A local presentation contract

Show Business AI advice with clear section spacing, distinct action entries and readable sales separators using the existing design system. Preserve advice wording and meaningful punctuation. Flutter and Android launch use the existing dark teal palette. Preserve startup and recovery behavior. A failed cache-only request must give a retryable unavailable state. An unresolved ticket continues through original-ticket recovery.

Phase 4A passed targeted offline checks. Build 60 and Worker 94 retain their earlier live acceptance evidence. Owner physical acceptance of the revised UI, live quality, live cache reuse and final release remain pending.

### Source publication boundary

Required dependencies must retain the verified Business AI request, settlement, Smart Cache and recovery contracts. Synchronization does not approve changes to locked Forecast behavior, Workspace Menu classification, dataset endpoints or deferred offline leases. The checked working tree has mixed required files, so publication stopped before staging. Existing local verification and pending acceptance status remain in force.

### Source baseline reconciliation

Retain the qualified observed-operating-day Forecast, detailed Menu classification, Dataset Import retirement, bounded Business AI and Phase 4A presentation and recovery behavior. Keep canonical online startup, verified email, workspace isolation and existing SQLite receipts. The persistent workspace-cache and offline-lease trials remain deferred. Worker 94 and Build 60 remain the successful live references. Phase 4A is locally verified and awaits Owner physical acceptance.

### Build 61 release preparation

Verify the matching Worker bundle against the approved source and retained REAL configuration. Verify Build 61 as a signed production release for `com.example.velora`, version `1.0.0`, build `61`, including signing continuity and SHA-256. This documentation checkpoint records requirements and does not establish artifact or physical acceptance.

### Matching Worker verification and Build 61 blocker

The matching Worker must retain the qualified REAL configuration and verified module provenance. Build 61 release acceptance requires Android resource linking, signed APK metadata, certificate continuity and SHA-256. Resource linking failed at the pinned baseline, so APK acceptance is blocked.

### Corrected Android splash and verified Build 61

Android launch uses an inline solid rectangle retaining #101C1D. Build 61 passed native linking and signed APK verification for com.example.velora, 1.0.0, build 61. Device acceptance remains pending.

### Build 61 startup diagnosis hold

A startup repair must preserve native-to-Flutter handoff, Firebase initialization, canonical session restoration and current routing. Build 61 blank startup is reported and its failing boundary remains unconfirmed. Build 62 and physical acceptance are pending.

### Build 61 runtime diagnosis interrupted

Confirm the installed Build 61 version and capture the failing startup under a stable authorized connection. A device listing or package path does not establish the failing startup boundary.

### Build 62 visual lock and restoration hold

Build 62 must retain the approved dark teal splash with centered official logo and wordmark and the approved subtle three-dot animation. Keep that visual treatment independent of startup initialization and verified session routing. The earlier light-splash candidate is ineligible for release.

### Build 62 dark teal diagnostic candidate

The reconstructed splash uses a solid dark teal background, centered official logo and wordmark, and a subtle three-dot reveal within the existing animation. Loading visuals do not change startup timing or routing. Build 62 release metadata and signing passed offline verification. Physical acceptance remains required.

### Build 63 native launch isolation

During Build 63 isolation, the native launch appearance may match Build 60. The Flutter dark teal splash with centered logo, wordmark and three-dot animation remains the unchanged Build 62 implementation. The result is an isolation candidate with physical acceptance pending.

### Build 63 failure and Build 60 recovery gate

Startup recovery preserves canonical online startup, existing SQLite recovery, approved Business AI and the dark teal Flutter splash. Build 60 is the working physical reference. Build 64 requires an evidence-supported correction or an approved complete-baseline recovery. Deferred workspace cache and offline authorization cannot be reintroduced through an automatic rollback.

### Build 60 source provenance recovery

Android release preparation must include the existing generated Flutter plugin registrant and verify its packaged class before physical startup testing. Preserve canonical initialization, startup routing and SQLite receipts. No deferred workspace cache or authority lease is authorized by the packaging finding.

### Build 64 startup release gate

An isolated Android release must use the existing Flutter tooling with the locked offline dependencies to generate standard plugin registration, compile the native registrant and verify its DEX class before export. Preserve canonical startup, official dark teal Flutter splash, authorization and existing SQLite receipts. Build 64 passed the packaging checks and still requires Owner physical startup acceptance. No deferred workspace cache, offline authority lease or additional inventory guard was restored.

### Phase 4C Dashboard design checkpoint

Dashboard uses a compact teal app bar, authenticated greeting and workspace heading, compact one-line overview and scoped period totals, flat inventory metrics, Tomorrow's Demand, four equal-width recommendation tiles and existing flat recent activity. Missing data stays unavailable and profit remains unavailable without sufficient costing. Preserve startup, Forecast precision and algorithms, actions, navigation, locale, theme and responsive behavior. Phase 4C physical acceptance remains pending.


### Phase 4C.2 Menu categories and combined Build 65

Present Coffee, Tea & Matcha, Other Drinks, Meals and Bakery for the approved sets of existing classification IDs. Retain other classifications presented to the view and preserve existing record classification, menu and image sizes, sidebar dimensions, two-column layout, scrolling, search and actions. Localized headings use English and Malay. Combined Android acceptance includes startup, Dashboard and Menu on the Owner's devices.


### Phase 4C.3 Insights and Build 66

The selected month controls the Sales summary, weekly revenue, Menu Performance and history. Weekly bars preserve exact recorded revenue on selection and do not treat unobserved days as zero. Forecast shows the actual target date and rounds expected quantities only for display. Keep the existing detail and recorded history data. Business AI continues to require a manual Generate tap for fresh advice and keeps quota, cache, receipt recovery, optional sections and Groq-only generation. No new data query, service or destination is required for this presentation.

### Add Menu Save and Build 66 reconciliation

Save Menu must retain a valid draft after a confirmed pre-dispatch failure and allow an explicit retry. If dispatch might have occurred, keep the existing original-receipt recovery and never infer persistence from navigation or a retry. Preserve legitimate form, ingredient, cost, workspace and Owner gates. Build 66 is locally qualified, signed and exported. Owner physical acceptance is pending. The Menu Details ZUS-inspired refinement and main-ingredient hero simplification are deferred. Firestore usage remains constrained based on the latest retained Owner report of approximately 49,000 of 50,000 daily reads. No fresh usage measurement was made. Live AI recommendation quality and cache reuse remain pending.

### Build 67 Save Menu release checkpoint

The approved Save Menu acceptance case requires a matched ingredient and reviewed quantity and unit, a single deliberate create, and a confirmed persistence receipt before success is shown. A pre-dispatch failure preserves the draft and permits explicit retry under existing authority rules. Build 67 is locally qualified and awaits Owner physical acceptance. Menu Details and main-ingredient hero refinement remain deferred.

### Flutter Splash branding colour correction

The Flutter Splash logo uses AppDarkColors.primary (#88D1D1) and the wordmark uses AppDarkColors.text (#EAF4F4). Keep their original masks, size, layout, animations and timing. Preserve shared branding outside Splash and the native Android launch configuration.

### 2026-12-30 - Splash dual-tone correction

Splash symbol retains two tones: theme teal #88D1D1 and original cream #E8D9C9. Preserve original geometry, size, position, transparency, wordmark, background, loading animation and startup functionality.


### Build 69A Dashboard and Insights

Monthly Sales uses calendar weeks clipped to the displayed month, adaptive RM scaling and a bounded selected-bar date and exact amount tooltip. Dashboard uses the existing current-month snapshot and Insights uses its month selector. The unified Business AI report preserves validated content, supporting sales and manual actions. Show financial values only where supported. Dataset Import remains removed and cancelled. Download Dataset and its existing permissions remain active.


### Build 69B Menu Details and Add Menu

Menu Details initially shows up to three ordered ingredients and allows expansion to the complete list. Preserve quantities, availability, verified batch revenue, price and preparation. Add Menu places Add Ingredient above the rows and provides a reason while Save is disabled. Keep persisting only through the existing guarded create and receipt lifecycle. Download Dataset remains active and Dataset Import remains cancelled.


### Build 69C and consolidated Android candidate

Invite Staff uses the existing teal primary action with unchanged authority and invitation flow. Historical gross profit requires recorded per-sale unit cost for remaining net sales. Preserve missing-cost states and matching reversal amounts without backfill. Dataset Import remains cancelled and Download Dataset stays active.


### Build 70A Dashboard refinement

Dashboard uses soft neutral one-dp card outlines in Light Mode and theme-adaptive outlines in Dark Mode. Business Overview contains a single outline, centered equal-width metric cells, a hyphen for missing financial values and the inline exact weekly tooltip chart. Recommendation cards form a two-by-two grid with a common content-driven height. Preserve all current actions and calculations.

### Consolidated Build 70

Use a circular Menu Details hero, a three-ingredient preview with full-list access, a flat Menu Overview and expandable available Owner costing. Omit menu descriptions until a supported field exists. Registered preparation quantity stays in the existing review. Preserve stock checks and receipt-confirmed mutations, and display historical Sales cost as unavailable when required records are missing. Show a hyphen for missing Insights financial metrics and a formatted zero for actual zero. Defer quantity relocation and AI generation refinement until separate authorization.


### Build 70 Dashboard physical feedback refinement

Keep Recommended for You as four equally sized cards in a responsive 2 by 2 grid with concise localized copy, 12 dp padding and 8 dp gaps. Keep computed values and semantic conditions intact. Use tomorrow only for the existing next-business-date target. Recent Activity remains locked.


### Build 71 Dashboard sizing and Android candidate

Dashboard recommendation cards take the height needed by the tallest card at the current width and text scale. Keep 12 dp internal padding, 8 dp grid gaps and the 12 dp View Forecast gap. Use the packaged font when measuring layout. Menu descriptions, quantity relocation and AI generation refinements remain deferred.

### Build 71 Owner physical UI/UX acceptance

Build 71 is the locked physical UI/UX baseline for the nine Owner-submitted checks. Preserve the accepted phone and tablet presentation. Menu descriptions and bottom quantity relocation remain deferred.

### Forecast final refinement

Show Tomorrow or Weekly using actual forecast dates and rounded display quantities only. Synchronize menu row labels and retain precise daily details, recorded history and the methodology limitation. Historical month selection retains its existing eligibility rules. Monthly requires a verified future monthly calculation contract. Preserve existing unavailable preparation and stock states by omitting unsupported fields.


### Build 72 Forecast and Dashboard outlines

Monthly Forecast is CANCELLED by Owner decision, superseding the prior deferral. Tomorrow and Weekly Forecast remain active. Monthly Sales remains active. Dashboard uses a 1 dp medium neutral-grey outline on existing cards without a nested chart border. Preserve the accepted geometry and theme-adaptive dark outline.


## Post-Build 72 Forecast presentation

Forecast uses the existing Tomorrow and Weekly selector, a compact horizontal overview with an approximately 48 dp image, and an outlined list of at most five menus per page. Keep every eligible menu accessible through local paging and sort by highest demand, lowest demand or name. Keep all menu rows collapsed initially and at most one expanded. Ground explanations and preparation guidance in the existing estimates. Tomorrow shows the next-day estimate and Weekly shows seven daily estimates. Preserve separately labelled recorded history. Forecast Performance starts collapsed, shows model and validation count with MAE and RMSE, and handles unavailable metrics explicitly. MAPE remains in the calculation and contract and is removed from the UI. Preserve English/Malay, Light/Dark Mode and adaptive layouts.


## Business AI point formatting

Business AI uses concise, evidence-grounded points in Current Business Situation, Next Month Outlook, Recommended Strategy and Reason. Suggested Actions are numbered on display. Support English and Malay, preserve report sections and response fields, and keep existing cached advice readable.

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

Inventory Menu must load all authorized pages and publish the complete menu count together. Do not expose a partial catalog or count on failure. Retry restarts the existing bounded cursor chain. Ordinary scrolling, tab reuse, category navigation and search do not request further catalog pages. Preserve lazy grid rendering, menu order, existing action refreshes and workspace restrictions. Initial entry may make more bounded requests than an earlier visit that stopped after page one.


## Add Item and Edit Item purchase-cost gate

Proposed mandatory purchase-cost entry is pending authorization scope. The active contract permits only Owner purchase-cost writes. Keep existing Staff create and metadata-edit access, read-only Edit Item stock, and independent Stock In and Stock Out.


## Owner-only ingredient purchase information

Owner secure saves require a valid purchase price, quantity and compatible unit. Add defaults purchase quantity and unit to entered stock and allows an explicit override. Edit never derives cost quantity from remaining stock. Explicit valid zero remains distinct from missing. Staff forms omit cost. Missing or incompatible legacy rates remain unavailable for costing and do not block unrelated operations.


## Linked Menu costing verification

Subsequent Owner Menu Details opens must use the current linked purchase rates. Missing rates remain unavailable. Preserve existing serving and batch estimates and the existing per_serving price basis.


## Menu Details and preparation quantity

Registered Menu Details keeps the 104 dp circular photo, centers price and basis, shows up to three ingredients initially and uses the existing View All behavior. The sticky footer displays selected servings and estimated batch revenue. Show Owner costing as flat estimates with missing values as dashes. Stock deductions require secure confirmation. Preserve the existing subset rules and supported per_serving basis.


## Final UI/UX checkpoint and costing guidance

For incomplete Owner costing show ?Complete ingredient purchase information in Edit Item to view menu costing.? Malay: ?Lengkapkan maklumat pembelian bahan dalam Edit Item untuk melihat kos menu.? Hide the guidance when costing is complete. Keep missing-value dashes, integrated quantity selection and secure preparation. Additional costing actions and navigation are cancelled. Build 74 is on hold and physical acceptance is pending.


## Final Insights Sales presentation

Use one outlined Financial Overview and Monthly Sales card with 16 dp padding and a 1 dp #AEB7B7 Light border or the existing Dark outline. Center total sales and three equal metric columns. Show a compact dated revenue-change row, unabridged RM ticks and a flat ranked Menu Performance list. Preserve exact chart data and existing sales actions. Keep Sell Menu and Activity History pending separate implementation and Build 74 on hold.


## Sell Menu contract gate

The active contract separates registered preparation and sales. Existing ledger-only sales and historical sales remain without ingredient deductions. Reversal retains the original event and does not restore inventory. New atomic Sell Menu semantics require explicit approval.


## Dual Sell Menu financial snapshot gate

Active operations remain preparation with ingredient deductions and ledger-only sale recording. The pending dual workflow uses an explicit declaration for Already prepared and one atomic transaction for Prepare & sell. Financial-only reversal is retained. No prepared-stock balance, inventory restoration or new collection is approved. Exact batch costing and existing sales receipt validation require a compatibility decision.


## Option B and financial visibility gate

Option B accepts 2 sen Menu Costing and 3 sen ledger cost in the retained three-serving example. Missing costs remain unavailable. Keep the explicit Already prepared declaration, proposed atomic Prepare & sell, and existing ledger-only reversal. No prepared-stock tracking is approved. Owner-only derived financial visibility must cover shared sales history and aggregate views.


## Dual Sell Menu and financial visibility

Require explicit Already prepared or Prepare & sell selection at the existing 1?20 serving quantity. Already prepared is a declaration and does not deduct stock or assume historical cost. Prepare & sell is available on the existing production recipe-deduction configuration and uses one transaction. Option B rounds per serving for the ledger and retains full-batch Menu Costing. Option A is not selected. Keep standalone preparation, financial-only reversal, Staff operational access and Owner-only derived financial data. No prepared-stock tracking or new collection.


## Activity integration contract gate

Keep existing inventory and sales access pending equivalent replacement coverage. Group deductions only through verified receipts. Missing historical sale mode, price basis and preparation metadata remain unavailable. Preserve Owner financial visibility and Staff operational access.


## Chronological sales activity read

Use a 1 to 20 row chronological sales page with a timestamp and document identity cursor. Maintain the original monthly ledger and historical access. Draw deduction details only from verified receipts and leave unclassified sales unclassified.


## Unified activity Flutter checkpoint

Use recorded transaction timestamps, independent source cursors and bound reads. Unified history filters are All, Sales and Inventory. Group by verified receipt identity and retain unknown historical classification. Existing Record Sale, monthly Sales History and Reverse Sale remain available.


## Activity Details and reversal access

Show original transaction details and Owner-only financial fields. Use existing reversal confirmation, duplicate protection and recoverable receipts. Keep compatibility entry points for unavailable chronological history and original recovery. The activity index and coordinated client and Worker rollout are pending.


## Global Teal theme checkpoint

Approved Light branding uses primary #146B70 and secondary symbol #88D1D1. Dark keeps cream #E8D9C9, teal #88D1D1 and the existing #FAF7F2 wordmark. Preserve original logo geometry, dimensions, transparency, typography, layout and animation.


## Activity History qualification and Teal reconciliation

Activity Details hide protected data and reversal controls when the originating authority is invalidated or replaced. Preserve chronological grouping and monthly history compatibility for records without usable transaction timestamps or recovery coverage. Keep financial-only reversal and standalone Record Sale.


## Initial monthly read reuse

Initial monthly reads may be shared only while in flight and only within the current service and authority revision. Preserve current mutation refresh and external freshness mechanisms. Navigation-return refresh and inventory subscription consolidation remain outside this scoped change.


## Build 74 availability and compatibility gate

Build 74 must preserve all qualified functionality. Menu and Insights retain actual loading, incomplete and error states. The last verified Worker does not support unified Activity, integrated registered sales or current protected Staff responses. Keep existing evaluation signing, package identity and old APKs. Preview is cancelled.


## Build 74 coordinated release checkpoint

Keep complete initial Menu loading, local browsing, stale-workspace rejection, recoverable failed-page Retry, shared concurrent initial monthly requests and incomplete-coverage withholding. Five prior offline Menu and Insights checks remain valid local evidence. Preserve Staff financial redaction and receipt-based recovery. Require a ready Activity index and matching Worker before Build 74 packaging.


## Build 74 rollout and APK checkpoint

Build 74 local qualification reuses the 35-menu, Retry, stale-workspace, concurrent request sharing and localized Insights evidence. Worker 95 contract and deployment metadata are verified. Live Menu, Insights, Activity and role-specific behavior remain pending. Preserve compatibility entry points and cancelled scope decisions.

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

Keep original purchase basis and units, Owner-only access, existing stock and margin semantics, and receipt-only recovery for uncertain mutations. Initial stock is the default Add Item purchase basis. Keep alternate purchase basis accessible and collapse valid persisted Edit Item basis by default.


## Android-first Activity checkpoint and Web hold

Normal Activity continuation is driven by scrolling and uses existing bounded cursors. A failed page retains existing rows and offers explicit Retry. Preserve automatic synchronization, exact stored quantities, historical audit records and financial authority. No new cache, query contract, migration or profile requests are authorized by this checkpoint.


## Android Activity and simplified Add Item

Add Item purchase price is the total for the quantity and unit entered. No separate Add purchase basis fields. Edit Item retains the recorded basis and Owner-only correction. Compact rounded Activity quantities show approximation and preserve exact source values.


## Android Dashboard qualification checkpoint

Dashboard defaults to the current month with historical selection and forbids future dates. Keep revenue zero only for a complete empty month and preserve unavailable financial values. Use a maximum of three Recent Activity rows and grouped history unchanged. Compact quantities are display-only and mark approximation when rounded.


## Registered-menu preparation and sales decision

For registered menus, Prepare Menu deducts stock without a sale, Sell Menu (Already Prepared) records a sale without a further deduction, and Sell Menu (Prepare & Sell) atomically deducts stock and records the sale. Preserve recovery and audit records. Earlier standalone Cook Now requirements are superseded.


## Dashboard, Insights and Item History refinement

Sales History supersedes a separate View All design with five-record pages over the existing loaded month. Best-selling and Slow-moving previews each show at most three eligible rows with existing photo and fallback behavior. Item History has All, Stock In and Stock Out. Initial stock retains the recorded internal type and appears as Stock In with registration context.


## Forecast presentation and continuity checkpoint

Forecast uses the current reporting period independently of Sales, existing Tomorrow and Weekly predictions, and exact authorized historical observations including observed zeroes. Details shows Overview, Sales Data and Performance with five local observations per page. Inline menu forecast expansion is superseded by the reusable Details sheet.

### Scope C Android checkpoint

Team verified-member rows use a shared centered role column, compact spacing, and a 48 dp Owner-only Staff action. Archived Menus and Download Dataset share leading alignment. Existing action eligibility, confirmation, recovery and transport remain in force.

Both mocked Owner and Staff Inventory interaction tests passed, including equal popup row heights, aligned labels and a minimum 48 dp row. All seven protected source and test hashes in the combined prior checkpoint manifests matched. Pending checks cover Dashboard and Sales handoff, Forecast sheet and About dialog, and Item History visuals. Physical acceptance remains pending. Restore only the affected files from the verified VELORA-ScopeC-20270101-061204 temporary backup.

### E1 Business AI minimal presentation refinement

Business AI uses Generate recommendation for initial and repeat generation. Pending operations retain their existing Check recommendation status action. Recommendation heading-to-content spacing is 4 dp. Existing analysis sections and functionality are preserved. Remaining approved presentation and period refinements are not yet implemented.

### E2-R2 Business AI presentation

Business AI displays centered total sales and recorded period, DD/MM/YYYY dates, compact analysis sections and a consistent generation label. Existing recovery and pull-to-refresh remain available.

### E2-R3 Business AI centered viewport

Business AI empty/loading content is centered within remaining viewport space without fixed screen heights. Results remain scrollable. Existing authority and request guards remain.

### E3C-R3 Edit Item refinement

Missing purchase quantity and unit must not appear as saved defaults. Existing saved purchase information remains exact. Compact stock presentation does not modify stored quantities. Existing purchase validation and compatible unit restrictions remain unchanged.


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

### Business AI qualification requirements

Business AI must retain complete validated responses,
natural selected-language advice, canonical menu
references, grounded reporting dates, workspace
isolation, successful-generation quota enforcement
and same-ticket recovery.

Existing authorization remains unchanged.
Offline qualification does not establish live
provider output reliability or additional role access.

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

Proposed smoke only: one Owner Smart Menu, one Owner Weekly Business AI, one Staff Monthly Business AI. Maximum three provider dispatches. Verify identity, authority, financial privacy, unchanged business data and one charge per success with original-ticket status-only recovery. Stop on unexpected dispatch, invalid response, authority failure, duplicate charge, unexpected mutation, uncertain settlement or failed recovery. Exact Evaluation identities, evidence coverage and total document-read budget remain approval gates.


### E10-R2 Build 75 acceptance diagnosis

Business AI visual controls use a 38 dp button and 38 by 104 dp dropdown, both with 8 dp radii and 8 dp horizontal separation. Generate remains left, with a padded touch target, and the period selector remains right. Generation, selection, pending and quota flows retain their contracts. Inventory confirmation pending keeps Save disabled while the original outcome is uncertain. No duplicate mutation dispatch or successful confirmation before acknowledgement.


### E10-R2 sales synchronization supplement

Real-time Sales synchronization remains pending. Any approved implementation must refresh the existing chart and Dashboard through authorized month reads, preserve the selected reporting period and Staff financial redaction, and avoid polling or reads in Limited Offline Mode. Item History displays Stock In for initial stock while retaining its internal initialStock classification.


### E10-R3 AI activation gate

Proposed production smoke is limited to Owner Smart Menu, Owner Weekly Business AI and Staff Monthly Business AI, with at most three provider dispatches, a single original-ticket status-only check per scenario and no business-data mutations. Cache hits count as cache hits. Exact workspace-specific Firestore read and write ceilings remain pending. Stop on invalid output, authorization failure, Staff financial exposure, unexpected mutation, duplicate charge, timeout or uncertain settlement.


### E10-R4 final authorization preparation

Proposed smoke sequence: Owner Smart Menu, Owner Weekly Business AI, Staff Monthly Business AI. Maximum three provider dispatches, 15 authenticated AI calls and one same-ticket status-only lookup per scenario. Cache hits do not justify forced generation. No pending-ticket resume, automatic provider retry or business data mutation. Exact Firestore read, write and retry exposure remains a release gate.


### E10-R4A Evaluation identity and evidence

Proposed Evaluation smoke uses Owner Smart Menu with the Nasi Lemak draft, Owner Weekly Business AI and Staff Monthly Business AI. A historically registered Chicken Toast record is a candidate subject to current exact-ID verification and sales evidence. Preserve canonical ingredient matching and do not register the draft or mutate inventory. Budget remains 15 proposed AI calls, three dispatches, one same-ticket status-only recovery per scenario, with Firestore ceilings pending current evidence.


### E10-R4B permanent Moka Cafe protection

Future smoke is advisory only: Owner Smart Menu on an unsaved Nasi Lemak draft, Owner Weekly Business AI and Staff Monthly Business AI in permanent Moka Cafe. No menu save, ingredient creation or business-data mutations. Maximum 15 authenticated AI calls, three provider dispatches, one original-ticket status-only lookup per scenario, seven minutes after preflight. Only separately authorized AI lifecycle writes may occur.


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

Add and Edit Menu require one to ten valid linked ingredients.
Menu photos, successful Find Match and completed costing are optional.
Recent Activity retries a confirmed temporary failure once.
Business Overview uses compact vertical sizing while retaining its
existing calculations, labels and interactions.
All approved AI behavior and access controls remain locked.

## Build 79 source publication

The qualified Android snapshot preserves existing AI behavior,
Save recovery, menu editing, costing, Recent Activity recovery
and compact Business Overview presentation.
Prepared cross-device revision synchronization is locally
qualified but not production-activated.
