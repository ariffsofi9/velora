# VELORA architecture

This document describes the current application design and the boundaries for planned extensions. The [specification](SPEC.md) defines product behavior, [project status](PROJECT_STATUS.md) records verified evidence, and the [roadmap](ROADMAP.md) sets sequencing.

## Current approved baseline

| Field | Status |
| --- | --- |
| Application | VELORA |
| Accepted release | V22 |
| Android package | com.example.velora |
| Version | 1.0.0, build 22 |
| Source checkpoint | 80e7e7cbe3ee4b56ffe745d08aa37b80db7dd749 |
| Repository | ariffsofi9/velora |
| Branch | main |
| Source synchronization | V22 checkpoint verified |
| Physical Android acceptance | 6/6 passed |
| V22 regression tests | 271 passed |
| Protected checkpoint hashes | 923 verified |
| Global UI/UX | APPROVED AND LOCKED |
| Existing working functionality | LOCKED |
| Development | ON HOLD |
| Current activity | FYP report writing and V23-C source publication |

Accepted APK: VELORA-V22.apk

SHA-256:
F96FD9A7AA3CB63C87CE8D53F5C84C4D5A687FBA68E21D5A5DD08A0DF8E04D30

Android smartphones are the primary platform. Android tablets are an approved supported target with physical acceptance pending. iOS is cancelled. Web is excluded from FYP deliverables. Chrome is for internal development preview and testing only.

This baseline records the accepted application source checkpoint. The APK identity is taken from the existing record. APK bytes, signature and accepted build flags were not reverified.
Later documentation-only commits do not change the accepted APK.

## Mandatory documentation maintenance

The latest approved Master Plan and explicit Owner decisions define
the authorized project scope. This document records the current
technical architecture, approved decisions and verified progress.

Update this document with every approved plan change, implementation
batch, removal, acceptance decision and checkpoint.

Record ADD, MODIFY, MERGE, CANCEL, REMOVE, KEEP, LEGACY, LOCK,
VERIFY, PROGRESS and CHECKPOINT where applicable.

Distinguish planned changes from implemented and verified results.
Cancellation is not evidence of physical source removal.
Never describe an unverified feature as completed.

Preserve relevant historical contracts and identify conflicting
documentation explicitly. Do not restore superseded decisions.

## Approved module and functionality registry

| Module | Current approved scope | Status |
| --- | --- | --- |
| Authentication | Splash, login, signup, password reset, verification and onboarding | UI/UX locked |
| Business Setup | Business information, inventory preferences and workspace creation | UI/UX locked |
| Dashboard | Overview, inventory health, quick actions, activity and navigation | UI/UX locked |
| Inventory | Item list, search, filters, details, add/edit, photo catalog, stock adjustments and history | UI/UX and working functionality locked |
| Discover AI | Integrated generation results, loading, cache, errors and empty states | UI/UX locked; AI refinement pending |
| Restock Suggestions | Integrated collapsible compact cards | Locked |
| Recipe Details | Shared generated and saved recipe details, ingredients and instructions | Locked |
| Saved Recipes | Searchable compact list and existing save/delete workflow | Locked |
| Cook Now | Bottom sheet and existing stock deduction | Working functionality protected |
| Alerts | Approved notification bottom-sheet presentation | Locked; delivery verification remains separate |
| Team Management | Shared Owner/Staff directory, pending invitations and role-based actions | Locked |
| Staff Invitation | Existing invitation flow and V22 workspace identity presentation | Locked |
| Profile and Settings | Existing settings, appearance, language and profile workflows | Locked |

All approved responsive layouts, cinnamon branding, Light/Dark
Mode, English/Malay support, animations and working functionality
must be preserved.

## V15-V22 verified change history

| Version | Change | Result |
| --- | --- | --- |
| V15 | MODIFY Restock Suggestions cards | Compact cards and inventory thumbnails |
| V16 | MODIFY thumbnail containers and card colors | Theme-aware neutral borders |
| V17 | MODIFY shared Recipe Details and photo matching | Ingredient cards and shared photo catalog; presentation superseded by later refinements |
| V18 | MERGE Discover presentation and REMOVE redundant Available Ingredients presentation | Integrated collapsible Restock, minimal recipe tabs and improved empty state |
| V19 | MODIFY Team Management and Invite Staff | Compact role-based directory and invitation sheet |
| V20 | MODIFY recipe ingredient presentation | Compact cards, View All/Show Less and clearer stock wording |
| V21 | MODIFY saved recipe loading, Discover and Team presentation | Approved compact layout and empty states |
| V22 | MODIFY Business identity and Account role arrangement | Physical Android acceptance passed |

V15-V22 were synchronized in one consolidated source commit:
80e7e7cbe3ee4b56ffe745d08aa37b80db7dd749.

The checkpoint modified 18 existing files, including presentation
source and regression tests. No new repository files were introduced
by that checkpoint. The runtime cache was excluded.

## Scope reduction and removal registry

| Component | Decision | Implementation evidence |
| --- | --- | --- |
| Standalone Menu | CANCEL | Menu-specific files absent from supplied V22 source listing; complete dependency reconciliation pending |
| Batch Management | CANCEL | Legacy batch logic remains in source inventory |
| Automatic FEFO | CANCEL | Preserve ordinary expiry validation; complete cleanup pending |
| Standalone Restock page | MERGE | Restock integrated into Discover |
| Separate Generated/Saved Recipe Details | MERGE | Shared approved presentation; historical detail files remain |
| Saved Recipes grid and advanced filters | REMOVE from approved UI | Complete obsolete-code cleanup pending |
| Discover Available Ingredients strip | REMOVE from approved UI | Removed during V18 refinement |
| Standalone Cook Now presentation | MERGE | Approved bottom-sheet workflow |
| Notification Preferences page | CANCEL | Final source reconciliation pending |
| Redundant notification pages | CANCEL | Preserve approved Alerts presentation and required notification infrastructure |
| Gemini | CANCEL / INACTIVE | Not an approved provider |
| DeepSeek | CANCEL / INACTIVE | Groq-only routing supersedes the earlier fallback plan |
| Cross-provider fallback | CANCEL | The user reported recipe generation and fallback reliability problems. Canonical routing makes one Groq call on a normal admitted cache miss |
| Firebase Cloud Functions | REPLACE | Cloudflare Workers HTTPS REST preserves privileged operations within the Spark-only and no-billing constraints |
| Cloud Run | RETIRE | Historical candidate. Cloudflare is the selected host |
| Firebase Emulator workflow | RETIRE | Offline doubles, Node tests and Rules source contracts are the routine verification path |
| Demo profiles | RETIRE | Android uses the approved REAL Firebase profile |
| Inventory CSV export | REMOVE | Optional export retired in REAL-only cleanup commit `8b6b7d4` |
| Dedicated timers and cooking sessions | CANCEL | Cook Now uses one bottom sheet and existing stock and activity history |
| Dedicated Inventory Recovery UI | REMOVE | Commit `82ebe22b91caf8575b0a22387d5051e876a429d7` removed the manual sheet. Automatic recovery remains active |
| Legacy global inventory | REPLACE | Canonical cafe membership and workspace-scoped paths isolate independent businesses |
| iOS | CANCEL | Android is the approved mobile platform |
| Web deliverable | EXCLUDE | Chrome remains internal preview and testing only |
| Spark TEST and staging application profiles | RETIRED | REAL-only supported Firebase project |

No cancelled feature may be restored without explicit Owner approval.

## Approved AI architecture and unresolved functionality

The Worker routes generation to Groq only and configures model `openai/gpt-oss-20b`. V22 already selects expiry-aware inventory context, validates structured results against usable stock, keeps valid sibling recipes, and uses local recipe photo matching with a neutral fallback. Smart Cache can reuse eligible workspace-session results without a provider call, and workspace recipe history supports diversity. The separate counters track issued tickets, admitted provider slots and successful recipes. V22 caps issued tickets at 40 per user and 60 per workspace, and admitted slots and successful recipes at 20 per user and 30 per workspace each. A normal admitted cache miss uses one provider slot and can return up to three successful recipes. The day resets at 00:00 UTC / 08:00 MYT. An exact limit of 20 daily generations remains a V23 requirement.

The existing source inventory includes:

- functions/runtime/discover-provider-router.mjs
- functions/runtime/discover-groq-dependencies.mjs
- functions/https/ai-http.mjs
- functions/src/secure-groq-handler.js
- functions/src/ai-quota.js
- lib/services/secure_ai_service.dart
- lib/services/secure_ai_https_transport.dart
- lib/core/localization/recipe_title.dart
- lib/screens/suggestions/workspace_recipe_details.dart
- lib/screens/suggestions/logic_suggestions/cook_now_deduction_service.dart

These paths identify existing implementation components, not a
new architecture or certification of every runtime consumer.

Remaining approved requirements:

- Accurate and practical recipe generation.
- Natural dish names without forced translation.
- Preserve recognized names such as Nasi Lemak and Chicken Chop
  in both English and Malay.
- Prioritize usable near-expiry ingredients.
- Exclude expired ingredients from usable inventory context.
- Daily AI generation limit of 20 with exact remaining quota.
- Correct ingredient matching, recipe photos and cache behavior.
- Preserve existing Cook Now and stock deduction behavior.

The V23-B policy and local implementation are recorded below. Runtime acceptance remains pending.

Expiry-aware recipe selection must not restore Automatic FEFO
or Batch Management.

### V23-A source findings and decisions

- **KEEP / LOCK** — The canonical request runs through `lib/services/secure_ai_service.dart`, `lib/services/secure_ai_https_transport.dart`, `functions/runtime/worker-entry.mjs`, `functions/runtime/discover-provider-router.mjs`, `functions/https/ai-http.mjs` and `functions/src/secure-groq-handler.js`. Worker wiring selects Groq alone. Older provider tags support stored data and compatibility tests. Keep canonical authority, bounded requests, no automatic provider retry and independent valid-sibling selection.
- **MODIFY / REPLACE, pending** — The current prompt already asks for established menu names. Request payloads lack a recipe locale, and `lib/core/localization/recipe_title.dart` rewrites the Banana Bread/Roti Pisang pair according to locale. Pass a bounded locale through the existing request and ticket/recovery contract, preserve established titles and localize prose. Include locale in compatible reuse and recovery identity. Review `lib/screens/suggestions/widgets_suggestions/secure_ai_suggestions.dart` for candidate and preview scope and preserve legacy titles in storage. No general runtime naming cause was established.
- **MODIFY, proposed** — `functions/src/recipe-validation.js` enforces ingredient IDs, exact stock units after normalization, precision and maximum stock. `functions/src/recipe-missing-ingredients.js` permits up to two explicitly unavailable ingredients. Title-to-ingredient consistency and declared yield are prompt-only. The prompt allows small batches while `lib/screens/suggestions/workspace_recipe_details.dart` scales the ingredient list from a base of one. Define the base quantity contract before changes to validation or deduction. Keep legacy viewing and existing Cook Now safety gates.
- **KEEP / DEFER** — Eligible stock is positive, active and unexpired in the Malaysia business day. The handler sends up to 20 items ordered by expiry and ranks valid results by earliest ingredient expiry. Broad inventory can be excluded by the 20-item context cap or rejected above the 100-document capacity. Assess coverage with offline fixtures before adjusting selection. Automatic FEFO and Batch Management remain cancelled.
- **DEFER** — Daily accounting separates issue, admission and success. The quota endpoint can report positive recipe balance while denying issuance after the provider-slot cap. Decide whether 20 counts provider attempts, completed requests or recipes, whether it applies to each user or workspace, and how failures, partials, cache hits and day rollover affect the display. Keep transactional admission and receipt recovery.
- **MODIFY, proposed** — The cache in `lib/screens/suggestions/widgets_suggestions/secure_ai_suggestions.dart` can reuse older candidates for 12 hours after title, count and stock checks. The persistent preview has no stored timestamp and neither reuse path keys by locale. `functions/src/recipe-history.js` gives recent-title filtering a 24-hour window. Case and punctuation normalization cannot establish equivalence across translations, reordered words or synonyms. Audit existing exact aliases in `assets/recipe_catalog/recipes.json` and the shared resolver in `lib/screens/suggestions/widgets_suggestions/discover_recipe_thumbnail.dart` before extending identity matching. Keep neutral photo fallback.
- **CANCEL** — Cross-provider generation and fallback remain cancelled. **REMOVE / MERGE** — No code removal or module merge is part of V23-A.

Source inspection establishes the local contract. Worker deployment, actual provider output and accepted APK behavior require separate verification.

### V23-B approved repair and cutover

- **MODIFY / REPLACE** ? `lib/services/secure_ai_service.dart`, `lib/services/secure_ai_https_transport.dart`, `lib/screens/suggestions/widgets_suggestions/secure_ai_suggestions.dart`, `lib/core/localization/recipe_title.dart` and `functions/src/secure-groq-handler.js` bind English or Malay through the existing request, ticket hash, receipt and cache. The former display rewrite is replaced with the stored title. Legacy requests without locale keep their original digest and response shape. A mismatched locale cannot recover an uncertain result. The existing catalog labels localize verified inventory items and preserve custom inventory names.
- **MODIFY** ? The Groq prompt requires one serving or one individual beverage and a validated `baseServings: 1` marker for localized requests. The marker is consumed at the provider boundary, keeping stored recipe and deduction schemas stable. Strict quantity and ID validation, valid siblings and missing-ingredient restrictions are preserved. The marker is a structural check. Culinary accuracy and proportionality remain acceptance checks. Legacy saved quantities are preserved as recorded.
- **REPLACE** ? `functions/src/ai-quota.js`, `functions/https/ai-http.mjs` and `functions/src/secure-groq-handler.js` switch the canonical Worker from V22 recipe and user caps to an atomic 20-attempt shared workspace counter. Malaysia midnight resets the budget. Existing locks, receipts and issuance abuse limits remain. Eligibility is checked before admission and again before provider dispatch. Failure or uncertainty after admission still spends the attempt. A receipt can settle after midnight without charging the new day.
- **DEFER** ? Legacy UTC-day totals do not identify the exact overlap with a Malaysia day. On first use the local Worker carries the previous UTC bucket when its total bounds the overlap. If a current-day UTC bucket can have overwritten early Malaysia-day activity, the Worker closes admissions for that Malaysia day. If exact first-day availability is required, establish a verified deployment cutover with no overlapping V22 admissions or reconcile trusted admission receipts first. Deploy the compatible Worker before releasing a client that sends locale. Rolling back a deployed quota writer during the same day requires counter reconciliation to avoid reopening spent capacity. No live action was executed.
- **MODIFY / KEEP** ? The Discover cache scopes candidates by locale and authority and rejects stale persistent previews. Known equivalent catalog pairs participate in duplicate detection. Cache hits consume zero provider attempts. The existing photo resolver, assets and neutral fallback are retained. Approved recipe UI, inventory mutation paths, SQLite recovery and authentication stay locked.
- **ADD / REMOVE / MERGE / CANCEL** ? Offline cases were added inside existing tests. No files, routes, dependencies, infrastructure or assets were added or removed, and no modules were merged. Historical provider parsing is retained. Cross-provider generation, Batch Management and automatic FEFO remain cancelled. Scoped implementation reuses existing functions, widgets, services and tests. Any future authorized recipe image additions should use the current catalog folder and short lowercase snake_case filenames. Image downloads require separate approval.

### V23-D production guard

Cloudflare readback showed `rest-api` at 100% on version `1c72699d-347b-4e7b-85ce-eb83314f1596`, deployment `b8e9dfd0-b2ad-4eb2-a6b2-8ee21721fcfc`. **DEFER** activation. The V23 writer increments `malaysiaAttempts` while legacy admission reads `admitted`. A code-only rollback can reopen spent capacity. Legacy UTC buckets overlap the Malaysia day and may force conservative reduction or closure at cutover. Any such restriction requires approval. The V22 locale-less request shape and ticket digest remain supported in source. Physical acceptance is pending. **KEEP / LOCK** production Worker, configuration, Firestore, Durable Objects, receipts and APK.

### V23-D1 rollback compatibility

**DEFER** unchanged legacy rollback. The V22 source applies a 30-attempt workspace cap and resets the UTC bucket at 08:00 Malaysia time. Mirroring 20 V23 attempts into that bucket still lets legacy admission accept attempt 21 and reopen capacity at 08:00 inside the same Malaysia day. Reactivating V23 preserves its own exhausted balance but cannot undo legacy admissions. `functions/test/ai-quota.test.js` exercises this sequence against the retained legacy admission mode, whose cap and day logic were checked against the V22 source. No deployed module parity is inferred.

**KEEP / LOCK** the original quota writer, tickets, leases and receipts. A separately approved rollback candidate must keep the Malaysia-day guard and compatible ticket and receipt handling while reverting only the intended Worker behavior. Qualify that candidate and approve any conservative opening-day restriction before deployment.

### V23-D2 local rollback candidate

**ADD (external artifact) / KEEP / LOCK** ? Extract `functions`, `docs/firebase` and `firebase.json` with `git archive --format=zip 851b4c219a60481eaa13b2239888b6977613ad62`. Apply `candidate.patch` from the V23-D2 backup directory. Its SHA-256 is `5c4a5e6b174f4dba6f5e9cd6697fbe89481ec382267f9573936551a48c7e490d`. The only candidate source change is `functions/src/secure-groq-handler.js`. It restores V22 yield wording for requests without locale. Locale-bound requests retain one serving, language binding and response validation. The quota writer, collections, ticket digests, leases, receipts, Groq routing, Saved Recipes and Cook Now paths are shared with canonical V23. Canonical repository source and the D1 counterexample are preserved.

Build from the external candidate root using cached Wrangler 4.173.1 with `deploy --config functions/runtime/wrangler.jsonc --env real --dry-run --outdir <external-dir>`. Bundle SHA-256 is `c37e311cde76c44e66581ba840e8efa8ebd1d4e417a4420859fdcf81f2c3eb08`. The external manifests identify inputs and output hashes.

**DEFER** production. Resolve the seven shared integration failures reproduced on both versions. Before canonical activation, separately authorize availability of the reviewed candidate on the existing Worker, verify its version, settings, bindings and approved artifact identity, then confirm a traffic switch keeps the same Firestore and Durable Object state. Account for current-day admissions and in-flight leases and receipts. Obtain approval for any conservative opening-day restriction. Use only the qualified candidate for rollback and recheck receipts and remaining quota after any switch.

### V23-D3 integration reconciliation

**MODIFY / REPLACE** test expectations in `functions/test/shared-application.test.mjs`. Result lookup, unverified Owner generation, Groq 429 and expired admission recovery now assert `malaysiaAttempts` instead of the legacy `admitted` field. The Chrome quota read checks Malaysia midnight. The last-admission and daily-limit tests seed the shared workspace Malaysia-day counter instead of per-user UTC usage. Existing response, authorization, read-only, recovery and request-budget assertions are preserved. **KEEP / LOCK** production source and the D1 legacy rollback counterexample.

**ADD** refreshed external test patch, input manifest and Wrangler 4.173.1 dry-run bundle. Reproduce from `851b4c219a60481eaa13b2239888b6977613ad62` with the D2 `candidate.patch` and D3 `test-fixtures.patch`. The latter includes the preserved D1 counterexample. The runtime module SHA-256 remains `c37e311cde76c44e66581ba840e8efa8ebd1d4e417a4420859fdcf81f2c3eb08`. The candidate reverts only locale-less yield wording. It shares canonical quota, receipt, authorization, stock validation and locale-bound generation code, so it cannot recover from regressions in those shared paths. It is a prompt-only rollback candidate.

**DEFER** production qualification, artifact availability on the existing Worker, validation of shared live state and approval of any opening-day reduction. No repository file or dependency was added or removed. No provider was restored and no modules were merged.

### V23-E publication and artifact preservation

The exact publication scope is `functions/test/ai-quota.test.js`, `functions/test/shared-application.test.mjs`, `AGENTS.md`, `README.md`, `docs/ARCHITECTURE.md`, `docs/PROJECT_STATUS.md`, `docs/ROADMAP.md` and `docs/SPEC.md`. Canonical production source is unchanged.

The verified durable candidate backup is `C:/Users/23000/AppData/Local/VELORA/Backups/v23e-a436f7ab-304d-4a0b-adf7-106efe4cb095`. Reproduce from `851b4c219a60481eaa13b2239888b6977613ad62` using `candidate.patch`, `test-fixtures.patch` and Wrangler 4.173.1 as described above. SHA-256 values are `5c4a5e6b174f4dba6f5e9cd6697fbe89481ec382267f9573936551a48c7e490d` for the candidate patch, `a0fc5d4141a5d55b78ed17b1faa71b814d679899fd4cbaa5d8ef26fbc8d067c1` for the test patch and `c37e311cde76c44e66581ba840e8efa8ebd1d4e417a4420859fdcf81f2c3eb08` for the Worker module. The candidate reverts only locale-less yield wording. Shared quota, authorization, ticket, lease and receipt defects require a different recovery path.

### V23-F production candidate gate

**KEEP / LOCK** Cloudflare reports `rest-api` in `real`, deployment `b8e9dfd0-b2ad-4eb2-a6b2-8ee21721fcfc`, at 100% on version `1c72699d-347b-4e7b-85ce-eb83314f1596`. Compatibility date is 2026-06-11 with nodejs_compat and enable_request_signal. The existing ADMISSION namespace is `d9cf367bf271497789142a2e80f22801`. The Google token-source service, Firebase project, Groq secret binding and Discover, Saved Recipes and Cook Now gates were confirmed by metadata readback. Candidate and test patches and the bundled module match the V23-E durable backup manifest.

**DEFER** inactive upload. The current environment exposed no verified, authorized read-only path for private Firestore quota counters, tickets or receipts and no safe readback of per-object admission state. The Malaysia day overlaps two UTC buckets, so opening-day spend and active leases remain unbounded. Cloudflare documents version upload separately from deployment. Recheck metadata and qualify the existing namespace binding before an authorized upload. Before any subsequent activation, account for both UTC overlaps, preserve ticket and receipt recovery, and approve any conservative quota restriction. The prompt-only candidate cannot repair shared quota or recovery paths.

### V23-F1 live state access and cutover

**KEEP / LOCK** ? Existing client Firestore Rules default-deny unmatched quota, ticket and receipt collections. The Worker Google token source serves its existing service binding. Tracked acquisition starts and acknowledges ledger work. It is outside operator read-only scope. The quota domain read is workspace-scoped and status is bound to the original actor, ticket and digest. The deployed HTTP ingress uses admission bookkeeping. These endpoints cannot supply a production-wide cutover snapshot and were left untouched.

The Cloudflare object-list API returned one entry in a one-row, paginated metadata query. No object identifiers or storage rows were returned to the report. The private Durable Object drain status reads state, but no authorized operator caller was identified. The change method writes drain state and rejects new real reservations, claims and attribution while holder settlement remains possible. The constructor can perform schema initialization. No private RPC, arbitrary SQL or export was invoked.

**DEFER** ? On 2026-12-21 MYT the business window was 2026-12-20 16:00 through 2026-12-21 16:00 UTC. It overlaps two legacy UTC buckets. Exact spend, Malaysia fields, ticket counts, leases, receipt states and permit occupancy remain unknown. Obtain a redacted, time-bounded extract through a separately authorized read-only operator path. A snapshot can race new admissions. Before cutover, qualify and authorize an admission barrier, confirm all legacy dispatch and settlement is accounted for, and retain original recovery evidence. A midnight cutover reduces overlap only if the old path stays quiescent through the switch. The private drain is project-wide and could affect unrelated protected requests if exposed or invoked. No public operator route or production parity was established.

The conservative transition can reduce or close opening-day availability and requires separate approval. It cannot replace an overlap guard while the legacy writer continues to admit. The rollback candidate only changes locale-less yield wording and cannot recover shared quota, authorization or receipt defects. Unchanged V22 rollback remains unsafe.

### V23-F3 admission barrier qualification

**KEEP / LOCK** ? `functions/runtime/admission-coordinator.mjs` exposes private `admissionDrainStatus` and generation-checked `updateAdmissionDrain` methods. State persists under `admission-drain-v1` in the shared Durable Object. Reserve, claim, attribution and tracked OAuth start are gated. Attributed holders can continue and settle where their existing dependencies permit. A closed gate can block a holder's later OAuth acquisition. The status method reports generation and gate state. It does not enumerate permits. Lost acknowledgements can hold slots and reserve-time expiry handling is not proof of quiescence. Restart was verified locally. Version-switch persistence requires the exact same namespace and object identity and versions that honor the gate. Old in-flight holders can outlive a traffic switch.

**DEFER** production. No supported authenticated operator caller was found. The existing local test confirms that `/admission/drain` and `/admission/prepare-pre-auth-recovery` return 404. The shared policy gates new protected POSTs before authentication, covering AI issue, generate, quota, status and history, Inventory REST and reconcile, Cook Now recipe stock-out, Saved Recipes, Business Setup and Staff management and invitations. Firebase sign-in and direct SDK operations do not use this ingress, though their protected Worker follow-up can be interrupted. New HTTP receipt lookups are gated; already-authorized work can settle when its dependencies remain available.

The V23-F2 manual evidence establishes a historical point-in-time view. A conditional future procedure requires an approved operator mechanism and project-wide impact window, confirmation that both versions use the same barrier and state, fencing of old arrivals, holder and receipt reconciliation, fresh read-only evidence after closure, and a generation-checked reopening after verified traffic convergence. Midnight or expired locks alone cannot prove safety. Preserve the prompt-only candidate and obtain separate approval for any quota reduction or closure. Unchanged V22 rollback is unsafe.

### V23-G evidence reconciliation

The unchanged V23-F production deployment, V23-F1 access limitations, V23-F2 manual Firestore snapshot and V23-F3 local barrier qualification are historical evidence. V23-G documentation publication was verified at `0c3b5bafdc65d65d50f48ca5785cde5c3b9f20d5`. An AI-only admission barrier feasibility review is **PROPOSED** to assess whether legacy admission can be fenced without interrupting locked non-AI paths. Implementation, operator access changes, production controls and traffic changes require separate approval. No exact opening-day balance, complete settlement or production quiescence has been established. **KEEP / LOCK** the accepted V22 APK, V23 candidate artifacts, approved UI/UX and unrelated functionality. **DEFER** production cutover and final release.

### V23-H AI-only admission barrier feasibility

**KEEP / LOCK** existing quota and recovery. `functions/https/ai-http.mjs:19` composes the quota engine. `functions/src/ai-quota.js:150` issues tickets. At line 192, admit validates membership, ticket, digest, expiry and available quota before atomically charging the workspace, setting its lease and creating a receipt. `functions/src/secure-groq-handler.js:579` calls admission, then uses the fenced dispatch and completion paths. Status routes to read-only, actor-bound recovery through `ai-quota.js:428`.

**DEFER** existing controls. `functions/runtime/worker-entry.mjs:130` uses VELORA_DISCOVER_AI to compose the AI routes. Disabling it removes status, quota and history with generation through `functions/backend/application.mjs:206`. It does not order the switch against an old request's admission commit. The private project drain in `functions/runtime/admission-coordinator.mjs:98`, shared ingress in `functions/backend/http-policy.mjs:125` and tracked OAuth gate in `functions/backend/durable-oauth.mjs:75` affect unrelated protected operations. Existing per-workspace leases are operation fences, not a project closure switch. Legacy, V23 and the prompt-only rollback candidate currently share no AI-specific control.

**PROPOSED** ? Read one approved, versioned server-only admission control record in the same Firestore transaction as the new-admission decision in `functions/src/ai-quota.js`. Keep the duplicate path observational, and preserve dispatch, settlement and recovery for previously committed charges. Apply the check to the legacy-compatible bridge, canonical Worker and regenerated rollback candidate. Keep issue, quota, status, history and client cache behavior available. Any optional issuance rejection must preserve existing manual recovery semantics. An authorized generation-checked operator write and post-close readback require separate approval. No record, endpoint or permission was added.

First qualify and install a compatible bridge under separate approval, prove unchecked legacy writers and transactions are gone, then close. A transaction that commits before closure is in flight; a later admission must observe closure or retry and reject. Verify fresh quota and receipt evidence after closure, reconcile both UTC overlaps, and retain original recovery and lease evidence. Verify route isolation and closure across midnight, switch only between gate-aware versions, and reopen with a generation check after convergence. Keep production unchanged until these prerequisites and any opening-day restriction are approved. The current candidate only reverts locale-less yield wording and cannot recover shared quota, authorization or receipt defects.

### V23-I transactional AI admission control

**ADD / MODIFY** ? `functions/src/ai-quota.js` checks the server-only Firestore document `ai_admission_control/current` in the same transaction and batched authority read as new admission. Schema 1 uses a nonnegative safe-integer `generation` and boolean `closed`. Closed returns the existing workspace-busy response before charging. Missing, malformed, unsupported or unreadable state fails closed for new admission. Existing production remains unchanged until an authorized initialization and activation. The trusted library setter accepts null expected generation for initial creation, compares the current generation on changes, and preserves the generation for a same-state request. The existing Rules catch-all denies client access. No route or production operator identity was added.

`functions/https/ai-http.mjs` enables enforcement for REAL Workers. Existing duplicate observation, dispatch, settlement, receipt lookup, quota reads and eligible cache reuse retain their paths. The bounded legacy bridge reuses V22 quota semantics and locale-less yield wording within current Worker composition. The canonical and prompt-only rollback builds retain V23 quota. All three share the gate contract. Neither the unchecked legacy Worker nor the bridge can be used to roll back after V23 quota activation. The prompt-only rollback candidate cannot recover shared quota, authorization or receipt defects.

**KEEP / LOCK** shared ingress, OAuth, Flutter, data and unrelated workflows. **DEFER** operator activation. Separately authorize a trusted operator procedure, initialize the record before deploying gate-aware code, verify the bridge and exclude unchecked executions, then close by generation. Collect fresh quota and receipt evidence while closed, account for in-flight work and both UTC buckets and obtain approval for any conservative opening-day restriction. Verify canonical and candidate version identity and shared state, switch traffic, verify convergence and reopen by generation. No production action occurred.

The external workspace `C:/Users/23000/AppData/Local/VELORA/Backups/velora-v23i-02e66bd3-476b-4140-a618-38f4cff2a338` includes reproducible source patches against `0c3b5bafdc65d65d50f48ca5785cde5c3b9f20d5`, verified input and output manifests, and Wrangler 4.173.1 dry-run bundles. Worker module hashes are `9fdad053cbb7a4a0a981fc9d0a949d18895adffc104f39652e403919162370be` (canonical), `595d79345e633e792c8fbf5c5cf11386b30ec21a6baff3aad4c02f18ac153eda` (bridge) and `b8417c66ba8f3f4161c050a8c8d2a70d9da0e993e824cfebbc756eae4dac632b` (rollback).

### V23-J operator gate

**KEEP / LOCK** the existing production deployment. Cloudflare readback showed `rest-api` in `real` at 100% on version `1c72699d-347b-4e7b-85ce-eb83314f1596`, deployment `b8e9dfd0-b2ad-4eb2-a6b2-8ee21721fcfc` created 2026-12-16T08:39:52.292587Z. Compatibility settings, the existing AdmissionCoordinator namespace, Google token-source service, Firebase project, Groq secret binding presence and Discover, Saved Recipes and Cook Now feature gates matched the expected target. The three V23-I module hashes and archived input manifests passed verification.

**DEFER** production mutation. `functions/src/ai-quota.js:147` implements a trusted library setter. No supported authorized production caller was identified. Firebase Console read access does not prove generation-checked write authority. The control record state and generation remain unknown. No bridge or candidate was uploaded, no traffic was switched and no fresh quota or receipt snapshot was requested. First qualify an approved existing trusted execution and readback path bound to the production project and verified operator. Then resume initialization, convergence, closure, exact quota reconciliation and activation gates in order. No unrelated settings or recovery paths changed.

### V23-K trusted local operator qualification

**KEEP / LOCK** ? `functions/src/ai-quota.js` provides `adminQuotaStore` and the generation-checked setter for `ai_admission_control/current`. An external credential-free fixture exercised native transaction adapter semantics, generation-null initialization, closure, reopening, stale rejection, same-state idempotency, readback and malformed/unsupported-state rejection. The fixture made no network requests and accepted no production parameters.

**DEFER** production. No configured Google Application Default Credentials or verified Firestore server-write operator identity was found. Supported Firestore Admin dependencies were unavailable from the workspace. Firebase Console visibility and Cloudflare metadata access do not establish that authority. The existing production deployment remains `b8e9dfd0-b2ad-4eb2-a6b2-8ee21721fcfc` at 100 percent on version `1c72699d-347b-4e7b-85ce-eb83314f1596`. Control state and generation remain unverified. Require a verified existing IAM-backed execution path for the default Firestore database in `velora-73222` and complete approved cutover instructions before any initialization, upload or activation.

### V23 simplified AI finalization

**CANCEL / DEFER** Google Cloud CLI installation, ADC setup and additional Firestore SDK tooling. Defer complex cutover and retain the existing Groq, Cloudflare, Firebase and Flutter architecture. Keep the V23-I transactional admission checks, verified bridge and rollback artifacts and all production safety gates. Local 20-attempt shared workspace quota and Malaysia midnight reset remain verified contracts. Production activation and APK work remain pending backend compatibility.

**MODIFY / KEEP** ? `lib/screens/suggestions/widgets_suggestions/discover_recipe_thumbnail.dart` recognizes paired straight and curly single quotes around an exact catalog title, in addition to existing double quotes. `test/discover_recipe_thumbnail_test.dart` checks Malaysian and international catalog matches and confirms that an unlisted dish keeps its neutral fallback. Assets, aliases, credits, ambiguity rejection and layouts remain unchanged.

Source and mocked tests support locale binding, one-serving declarations, structured ingredient validation, expiry ordering, duplicate protection and cache reuse. Natural English/Malay prose, authentic naming in live results, culinary accuracy, one-serving proportions and practical cooking steps require future live acceptance. No backend repair or prompt change was necessary for the confirmed photo defect.

### V23 final documentation checkpoint

**REPLACE / CANCEL** the previous V23-L tooling approval. Retain it only as superseded history. Google Cloud CLI installation, Google ADC setup and additional Firestore SDK operator tooling were neither installed nor used during simplified finalization and are excluded from approved requirements. **DEFER** complex production cutover. **KEEP / LOCK** existing Groq, Cloudflare Workers, Firebase, Flutter, transactional security, recovery and approved UI/UX. Resolve confirmed defects within existing source and infrastructure. New technology or infrastructure requires explicit approval.

### Scoped final architecture and cleanup

**REMOVE** `lib/widgets/dashboard/dashboard_style.dart`. Its sole declaration, `DashboardStyle`, had no tracked imports, exports, parts or symbol consumers. Dashboard continues to use `dashboard_content.dart`, `dashboard_header.dart`, `inventory_health_card.dart` and the existing theme tokens. No route, layout or runtime implementation was replaced.

**KEEP / LOCK** `lib/logic/inventory_batch_policy.dart` for `inventory_quantity_codec.dart` and tests. Retain `lib/logic/inventory_batch_mutations.dart` for its offline test consumer. `lib/services/firebase_secure_ai_transport.dart` remains an injected adapter exercised by its contract tests. The disabled `cook_now_deduction_service.dart` remains referenced by Recipe Details state and containment tests. The Android SQLite plugin remains registered by MainActivity. `lib/services/indexed_db_journal_engine.dart` remains shared by Web inventory and invitation journals and recovery tests. Historical provider tags remain required by saved recipe, history and receipt parsers, while the live router stays Groq-only.

**KEEP** verified image catalogs, dynamic asset paths, branding and fallbacks. Retain Android Google Services and desugaring and the nested Worker feasibility dependencies used for offline qualification. `docs/FIREBASE_STAGING.md` remains historical evidence. `VELORA_PROGRESS.md` was already absent. Existing Menu, Batch Management, FEFO, CSV, redundant notification pages, dedicated cooking sessions and retired recipe UI cancellations remain in force. Historical fixture and compatibility paths have no newly authorized runtime role.

**CANCEL / DEFER** Google Cloud CLI installation, ADC setup and additional Firestore SDK operator tooling remain canceled. Defer production AI acceptance, compatibility retirement that would remove required consumers, and final release. **MODIFY** six existing documents. No new files, dependencies, routes or abstractions were added or merged.

### Final system verification

**KEEP / FULL LOCK** approved UI/UX, functionality and architecture. Source readback confirmed the Android SQLite journal registration and no-backup database path, Web recovery consumer imports, inventory quantity policy compatibility, tracked Firestore Rules, canonical Groq model and Malaysia-day quota. Existing protected REST, workspace identity and recovery contracts were exercised using local fixtures. No source, test, configuration, asset or golden changed. Conditional screenshot capture stayed disabled. Production AI, deployed quota and device recovery acceptance require separate evidence.

### Production AI compatibility checkpoint

**KEEP / FULL LOCK**. Cloudflare metadata again showed `rest-api` in `real` at 100% on version `1c72699d-347b-4e7b-85ce-eb83314f1596`, deployment `b8e9dfd0-b2ad-4eb2-a6b2-8ee21721fcfc` created 2026-12-16T08:39:52.292587Z. Compatibility date 2026-06-11, nodejs_compat, enable_request_signal, Firebase velora-73222, the AdmissionCoordinator namespace and Google token source matched prior readback. Discover v1, Saved Recipes v1, Cook Now production and Groq secret binding presence were observed. Version metadata had no source tag, message or comparable module hash.

**DEFER / BLOCKED** V23 APK readiness. In the historical V22 source at `80e7e7c`, `functions/src/secure-groq-handler.js` rejects unexpected locale fields and permits practical batch yield wording. V23 HTTPS sends locale and the local handler validates localized one-serving declarations. The legacy per-UTC-day workspace cap and the canonical shared 20 attempts per Malaysia day are different contracts. The unchanged active version is not a verified V23 artifact. Binding presence establishes configuration, not runtime locale, schema, provider, quota, recovery, Saved Recipes or Cook Now behavior. Smart Cache and catalog matching remain locally verified. No application endpoints, control state or production records were accessed.

## Legacy source and documentation reconciliation

The following paths remain in the supplied V22 source inventory.
Their active consumers and removal safety have not been fully audited:

- lib/logic/inventory_batch_mutations.dart
- lib/logic/inventory_batch_policy.dart
- lib/screens/suggestions/recipe_detail_page.dart
- lib/screens/suggestions/recipe_detail_dialogs.dart
- lib/screens/suggestions/recipe_detail_hero.dart
- lib/screens/suggestions/recipe_detail_ingredients.dart
- lib/screens/suggestions/recipe_detail_sections.dart
- lib/screens/suggestions/recipe_detail_state.dart
- lib/services/firebase_secure_ai_transport.dart
- lib/services/ai1_mock_recipe_client.dart
- lib/services/fake_recipe_client.dart
- functions/ai1/
- functions/feasibility/shared-backend/

Some historical modules may still support active contracts, tests,
fallbacks or shared runtime infrastructure. Do not delete them
based on filenames alone.

The current approved provider decision is Groq only. Older provider plans are historical evidence.

Historical roadmap, specification and status documents must be
checked against this approved baseline before being used as current
implementation evidence.

## Development status

V22 remains frozen under FULL LOCK. Prioritize production completion, final APK, physical acceptance and handover before resuming FYP Report Writing. The report remains open. V23-A records source evidence. V23-B records local implementation and the remaining runtime acceptance gates. See the [roadmap](ROADMAP.md).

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
| `cafes/{cafeId}/saved_recipes/{recipeId}`, `cafes/{cafeId}/saved_recipe_requests/{requestHash}` | Shared Saved Recipes data and request receipts. The V22 client workflow is implemented; final production contract verification remains pending. |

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

The Worker serves Team Management through `/staff/list`, invitation issue, redeem, revoke and reconcile through `/staff/*`, and removal through `/staff/remove`. Google access comes from the private `VELORA_GOOGLE_TOKEN_SOURCE` binding. The admission coordinator uses a SQLite Durable Object for project, pre-authentication and per-account limits. Pre-authentication and aged attributed permits have different reclamation windows. Preserve tracked OAuth settlement, the namespace and migration tag. Business Setup creates workspaces through the REAL Worker and keeps pending creation state in its recovery journal. The shared domains under `functions/src/` support the Worker and offline tests. Firebase callable entrypoints have been retired. Standalone Menu is cancelled. Menu-specific HTTP and domain files are absent from the V22 source inventory. Residual route references and shared consumers require final reconciliation before complete removal can be certified.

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

## AI, Saved Recipes and remaining integrations

```mermaid
flowchart LR
  User["Verified Owner or Staff"] --> Ask["Flutter recipe request"]
  Ask --> API["Protected AI routes"]
  API --> Scope["Validate membership and pick scoped inventory context"]
  Scope --> Provider["Groq REST"]
  Provider --> Validate["Validate suggestion and return to Flutter"]
  Validate --> Save["Optional explicit save to the business library"]
```

Discover AI and Shared Saved Recipes have implemented client workflows and protected backend source paths. Groq is the sole approved provider. Final live AI correctness, quota enforcement and production integration acceptance remain pending. Use the [Saved Recipes contract](architecture/saved-recipes-contract.md) for roles, records, idempotency and lifecycle behavior.

Foreground Alerts derive stock and expiry notices from scoped inventory. Background push delivery remains unverified.

Cook Now deducts through the Worker’s protected recipe stock-out route when the Android client enables production qualification, the SDK server preflight and durable journal are available, and the Worker enables the matching route. The tracked Worker configuration specifies production; the README's four-flag Android build command omits the independent client qualification define. This source configuration does not establish the accepted APK flags or deployed Worker settings.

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

## Historical repository layout proposal (ON HOLD; not current paths)

This historical proposal is retained for reference only. Repository restructuring is on hold and is not authorized by this document. Existing source paths and entrypoints remain authoritative.

| Area | Future organization |
| --- | --- |
| Flutter | Keep `lib/main.dart`. Use `lib/app/` for bootstrap and navigation and `lib/features/` for Auth, Workspace, Dashboard, Inventory and Stock, Team and Staff invitations, Suggestions and Saved Recipes, Notifications, and Settings. Keep shared theme, Firebase startup and recovery infrastructure in `lib/core/`. Favor flat feature folders until a split helps navigation. |
| Backend | Group domains and their HTTP handlers by workspace, inventory, staff and recipes under `functions/features/`. Keep Worker entrypoints and configs under `functions/runtime/`, shared adapters under `functions/backend/`, and preserve the retained release tooling and runtime contracts. |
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
