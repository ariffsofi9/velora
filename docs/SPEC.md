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
