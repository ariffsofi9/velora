# VELORA architecture

This document describes the current application design and the boundaries for planned extensions. The [specification](SPEC.md) defines product behavior, [project status](PROJECT_STATUS.md) records verified evidence, and the [roadmap](ROADMAP.md) sets sequencing.

## Current approved architecture

On 23 December 2026, the project owner confirmed that V31 passed physical Android acceptance. V31 is the latest accepted APK baseline (version `1.0.0+31`). The Team Management alignment is **COMPLETED, PHYSICALLY ACCEPTED, APPROVED and FULL LOCK**. V30 is the previous accepted APK, with **13/13 owner-reported physical checks passed**, including smartphone and tablet layout, Cook Now and Owner/Staff permissions. All existing non-AI modules are **COMPLETED, APPROVED and FULL LOCK**, including their UI/UX, functionality, architecture, security and permissions.

| Layer | Production responsibility and source |
| --- | --- |
| Flutter / Dart | UI, theme, localization and role-based route gates in `lib/screens`, `lib/widgets` and `lib/core`. `lib/screens/auth/workspace_gate.dart` gates verified sessions and `lib/services/workspace_resolver.dart` resolves canonical membership. |
| Firebase Spark | Firebase Auth owns individual account identity and email verification. Cloud Firestore is authoritative for workspace data. `docs/firebase/workspace.firestore.rules` is the canonical Rules source. `lib/repositories/firestore_inventory_mutations.dart` applies authorized ordinary inventory transactions through the SDK. |
| Cloudflare Workers | Existing `rest-api` Worker in `functions/runtime/worker-entry.mjs` and `functions/backend/application.mjs` handles privileged REST routes. Firebase access and the admission Durable Object use existing bindings. Current V66 carries 18 bindings. `functions/backend/firebase-identity.mjs` requires verified identity and protected domains recheck canonical membership. |
| Groq and Brevo | Groq `openai/gpt-oss-20b` is the sole active generator, routed through `functions/runtime/discover-groq-dependencies.mjs`. Brevo sends Staff invitation and membership email through the existing Worker flow. Firebase Auth sends verification email. |
| Device persistence | `android/app/src/main/kotlin/com/example/velora/AndroidSqliteJournalPlugin.kt` and `lib/services/android_sqlite_journal_engine.dart` hold operation recovery records in the app's no-backup SQLite store. `lib/services/platform_journal_store.dart` preserves journal scope and concurrency. Shared Preferences holds local settings and eligible Discover previews through `lib/services/secure_ai_service.dart`. |

### Data and recovery contracts

- `user_cafe_memberships/{uid}`, `cafes/{cafeId}/members/{uid}` and the cafe owner link jointly establish authorization. Active schema-valid roles and membership generations must agree. `users/{uid}` contains profile metadata. Each authorized business owns independent workspace data including inventory, stock movement and activity history, recipes and mutation receipts.
- `functions/src/secure-groq-handler.js` and `functions/src/recipe-validation.js` qualify natural dish identity, structured quantities, stock availability and expiry. The server keeps bound tickets and requests, recipe history and quota in workspace scope. `functions/src/ai-quota.js` accounts for **20 persisted successful generations per fixed 24-hour workspace window**. Failed or empty outputs, eligible Smart Cache reuse and receipt reads do not spend success quota. Provider-attempt protections remain separate.
- Qualified Cook Now uses the existing journaled REST transport in `lib/services/workspace_inventory_https_transport.dart` and the atomic Worker route in `functions/src/inventory-stock.js`. The receipt, stock, movement and activity writes share the transaction. Unknown outcomes require original-receipt observation. Limited Offline Mode uses previously confirmed workspace data read-only. SQLite is not the business database. Physical inspection of interrupted local journals remains unverified.
- Historical compatibility remains scoped. `functions/src/recipe-validation.js` and the Saved Recipes paths retain legacy recipe decoding. `functions/src/ai-quota.js` retains older receipt and usage interpretation where supported. `lib/services/indexed_db_journal_engine.dart` supports retained internal Web paths. Fake service and test fixtures remain offline consumers. Absence from approved release scope does not establish that a component is safe to remove.
- Backend architecture evolved from Firebase callable/emulator feasibility to Workers with Firebase Spark and existing secured Google access. Production Cloud Functions, Firebase Emulators, Google Cloud CLI/ADC additions and multi-provider routes remain excluded. V66 diversity activation preserves existing security and quota bindings. Returning to earlier backend versions requires the documented receipt-compatibility review.

### Major decision registry

| Phase | Decision | Previous ? current and reason | Evidence and boundary |
| --- | --- | --- | --- |
| V22 | LOCK / REMOVE | Approved workspace UI and transactions locked. The dedicated Inventory Recovery UI was removed in favor of lifecycle reconciliation. | V22 checkpoint and commit `82ebe22b91caf8575b0a22387d5051e876a429d7`. Keep SQLite and receipt recovery. |
| V23?V26 | MODIFY / CANCEL | Natural bilingual names, exact units and one serving replaced ad hoc names and quantity handling. Single-recipe UI replaced the 1/2/3 selector. Groq-only replaced provider expansion. | `functions/src/recipe-validation.js`, `lib/screens/suggestions/widgets_suggestions/secure_ai_suggestions.dart`. Earlier candidate approvals were scoped. |
| V27 | REPLACE / KEEP | Mandatory Owner verification replaced the Owner exemption. Fixed 24-hour successful-generation accounting replaced both older UTC and Malaysia-day policies. Preserve a separate provider-attempt cap. | Published Rules, paired live Owner 200/401 and non-member 403, integrated Worker and quota checkpoints below. |
| V28?V30 | ADD / MODIFY / LOCK | Diversity and recipe selection refinements and V30 client acceptance preserve Cook Now, strict validation, neutral photo fallback and locked UI. | Recorded V66 deployment and 471 prior backend checks. V30 13/13 operator-reported. Rotated-stock receipt recovery can be unavailable under legacy rollback. |
| FC03-R3 | DEFER / KEEP | Testing-data removal prepared against qualified baseline. Preserve all mechanisms, 317 retained documents and protected accounts. | Evidence-backed baseline and verified FC03-R4 closure. See [Project Status](PROJECT_STATUS.md#current-verified-checkpoint). |
| Final demos | KEEP | The release owner accepted Moka Cafe and Wood & Fire Restaurant, each with 50 inventory ingredients. | FC03-R4 and Restaurant Demo evidence below. |
| Verified Members alignment | MODIFY / KEEP | Replaced the omitted trailing child with an empty slot using the existing minimum touch target width. The shared row flex aligns both role labels to the same leading edge. | `lib/screens/team/team_management_page.dart` only. Existing action eligibility and callbacks are preserved. The project owner confirmed physical acceptance on V31. |
| V31 APK | ACCEPT / LOCK | Build 31 replaces V30 as the accepted APK baseline. Verified Members alignment is complete and FULL LOCK. V30 remains the previous accepted APK. | 271/271 targeted tests, technical APK verification and owner-reported physical acceptance are separate records. [V31 evidence](PROJECT_STATUS.md#v31-team-management-apk). |
| Supervisor consultation, 23 December 2026 | CANCEL / KEEP | Replace near-expiry priority as a future strategy with inventory-based recommendations emphasizing freshness, suitability and business relevance. | Source and production removal pending. Existing expiry safety, runtime and persistence contracts remain in force. |
| Finalization, 23 December 2026 | DEFER | Remove Final Architecture & Obsolete Cleanup and standalone Final Security & Regression Verification from immediate execution. | Both remain incomplete. FC03-R4 is completed and targeted AI verification remains required. |

### Approved AI direction - 23 December 2026

AI enhancement is the sole remaining feature-development focus. The supervisor directed VELORA to go beyond inventory management by helping F&B businesses use available ingredients to produce commercially relevant food products and pursue profitability. Keep inventory-based recipe generation, with future emphasis on ingredient freshness, suitability and business relevance.

**CANCEL** near-expiry ingredient prioritization as a future recommendation strategy. This supersedes the earlier preference for suitable near-expiry stock. Removal from source and production is pending. Preserve inventory expiry tracking, expiry alerts, stock management and existing safety validation, including exclusion of expired ingredients.

Implementation awaits the project owner's complete supervisor feedback list and explicit approval. The direction authorizes no additional features, database fields, APIs, pricing models or architecture changes. Keep Groq as the sole AI provider, production Worker V66, Firestore, Firebase Authentication, SQLite recovery, Smart Cache, fixed 24-hour successful-generation quota enforcement and existing security contracts.

Preserve the accepted Moka Cafe and Wood & Fire Restaurant demo setups, with 50 verified inventory ingredients per workspace (100 total) and owner-reported Staff and demo acceptance. `C:/Users/23000/Downloads/VELORA-V31.apk` (version `1.0.0+31`) has SHA-256 `B993101732541B206D113D1E649201ABAF117C26B30F56E747AB15DB7E4E7D5F`.

The superseded architecture baseline and dated records below remain historical evidence.

## Historical V22 architecture baseline (superseded as current)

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

## Historical V23 AI architecture and unresolved functionality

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

### Existing runtime IAM evidence

The user confirmed Project Owner access and that the existing backend service account holds enabled Velora Auth Lookup and Velora Firestore Runtime roles. Reported runtime permissions are `datastore.databases.get`, `datastore.entities.create`, `datastore.entities.get`, `datastore.entities.list` and `datastore.entities.update`. These support the runtime data plane. The generation-checked `setAdmissionControl` at `functions/src/ai-quota.js:147` is still a server-library method with no authorized production caller or committed-state readback interface identified. The existing Worker authentication and token-source bindings were left untouched. No transaction was attempted.

### V22 final release candidate decision

**KEEP / LOCK** accepted V22 APK, existing production architecture and V23 source. V22 provenance is the historical build record and associated V22 source checkpoint `80e7e7cbe3ee4b56ffe745d08aa37b80db7dd749`. Current main `16eca1eb77f38a768b3ca42739c61ac815ccb5c5` contains later V23 work. The APK digest matches the recorded export. It does not independently encode the Git commit or prove embedded flags. **DEFER** V23 production deployment. **CANCEL** the proposed private administrative interface and additional operator mechanism. Preserve existing security and transactional controls. V22 release compatibility requires acceptance against the existing production backend, with no V23 quotas or test results attributed to V22.

### AI and Cook Now acceptance repair

Recipe Details and the Cook Now sheet now apply the same exact unit normalization as Discover. Previously Details used strict storage-unit precision, and the sheet used the deduction transport availability to decide whether normalization was allowed. Ingredient readiness and deduction authorization are separate. Only the readiness calls in `lib/screens/suggestions/workspace_recipe_details.dart` changed. The quantity codec, confirmation guards, SDK preflight, transaction, receipts and SQLite journal remain locked.

Offline plans verified Flour 100 g against 2 kg leaves 1.9 kg and the Salad quantities leave Tomato 0.95 kg, Cucumber 0 pcs and Chilli 374 g. No accurate Banana Pancake or Tomato Cucumber Salad image was identified in the existing catalog. Retain neutral fallback. Naming, culinary accuracy and bilingual live output require an actual response for diagnosis. Preserve the Groq prompt, stock and expiry checks, partial results and V22-compatible contracts.

The archived V22 command does not record `VELORA_COOK_NOW_QUALIFICATION=production`. Missing qualification reproduces the reported unavailable state even with sufficient stock. The APK's actual embedded flag and physical failure cause remain unverified. Require a V22-compatible release source, the existing REAL Firebase and origin configuration, direct Firestore, Android production qualification, durable journal, server preflight, authorized workspace and matching Worker route. Current main contains V23 locale and quota changes and is unsuitable as the V22 release baseline without a separately approved backport.

### V22 Cook Now backport qualification

**KEEP / LOCK** main, V22 APK and existing V22 contracts. The external two-file patch applies cleanly to `80e7e7cbe3ee4b56ffe745d08aa37b80db7dd749` and reproduces the reviewed readiness and quantity regression files. No V23 locale or quota implementation is included. The installed app remains unchanged. Cloudflare metadata confirmed `rest-api` version `1c72699d-347b-4e7b-85ce-eb83314f1596` at 100 percent and `VELORA_COOK_NOW_QUALIFICATION=production`. The Android build must independently enable the same mode and satisfy durable journal, SDK preflight and workspace authorization. **DEFER** build and live qualification. Metadata verifies configuration, with route behavior and physical deduction still pending.

### Qualified V22-based Android release candidate

Build 23 used isolated V22 source `80e7e7cbe3ee4b56ffe745d08aa37b80db7dd749` plus the verified Cook Now backport. It retains V22 locale and quota contracts. The release invocation set `VELORA_FIREBASE_PROJECT=velora-73222`, `VELORA_PUBLIC_ORIGIN=https://rest-api.velora-smart-inventory.workers.dev`, `VELORA_FIRESTORE_INVENTORY=true`, `VELORA_PROFILE_AVATAR_UPLOAD=true` and `VELORA_COOK_NOW_QUALIFICATION=production`. Prior Worker metadata confirms production qualification. Authorized live deduction and journal recovery remain unverified.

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

The Worker serves Team Management through `/staff/list`, invitation issue, redeem, revoke and reconcile through `/staff/*`, and removal through `/staff/remove`. Google access comes from the private `VELORA_GOOGLE_TOKEN_SOURCE` binding. The admission coordinator uses a SQLite Durable Object for project, pre-authentication and per-account limits. Pre-authentication and aged attributed permits have different reclamation windows. Preserve tracked OAuth settlement, the namespace and migration tag. Business Setup creates workspaces through the REAL Worker and keeps pending creation state in its recovery journal. The shared domains under `functions/src/` support the Worker and offline tests. Firebase callable entrypoints have been retired. Standalone Menu is cancelled. Menu-specific HTTP and domain files are absent from the V22 source inventory. Historical Menu path strings remain in rejection coverage.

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


## V24 Controlled Recovery Checkpoint

- Date: 2026-12-22
- STATUS: Recovery APK built; physical acceptance pending.
- Source baseline: 80e7e7cbe3ee4b56ffe745d08aa37b80db7dd749.
- KEEP: Verified Cook Now quantity/readiness backport.
- RESTORE: Exact V22 recipe catalog in isolated source only.
- Catalog Git blob: ce8f09429a89a11f55e4082aa9625fb3427ca579.
- KEEP: REAL Firebase, existing REST contract and dependencies.
- BUILD: Clean release, version 1.0.0+24.
- Cook Now qualification: production.
- LOCK: All unrelated UI/UX, functionality and architecture.
- V23 startup root cause remains unverified.
- V23 production deployment remains deferred.
- V24 is a recovery candidate, not a final accepted release.
- Previous regression evidence retained; tests not rerun.
- APK package and signature verified.
- APK SHA256: ACEE97358DD22D065ADB1C27F54A3A051B3C10047C104C980DFAA3B3AE4B2492
- Pending smartphone/tablet acceptance and live Cook Now verification.
- Workflow: PowerShell builds and GitHub synchronization.
- No ADB, Codex, new dependencies or production deployment.
- Planned FYP demo: Cafe and Restaurant workspaces, each with one Owner and one Staff.
- User creates demo accounts; ingredient dataset preparation pending.
- Existing test workspace cleanup requires separate approval and backup.
- No Firebase cleanup or account creation performed.
- GitHub commit/push requires separate approval.
- Rollback: Preserve V22 and V23 APKs and documentation backups.

## V24-compatible consolidated AI and Cook Now repair

Discover sends `maxRecipes=1` over the existing V22 REST contract. The previous 1/2/3 selector, its label and options 2 and 3 are superseded by **Generate Recipe / Jana Resipi**. Single generation is locked for the final FYP release. Preserve legacy client compatibility where required. The isolated V24-compatible implementation passed offline verification and awaits deployment and inclusion in a new APK. Strict validation runs after exact compatible-unit normalization and unique pantry alias resolution on fresh Groq output. The focused Char Kuey Teow rule validates flat rice noodle identity and rejects yellow-noodle ingredients or steps. Title photos require ingredient evidence for that dish. Saved summaries lack those ingredient fields and use the neutral fallback until details can verify them. Cook Now rechecks the preview against the current workspace and item versions. It encodes each required quantity in a compatible base unit and sends the exact per-serving requirement, serving count and idempotency key. Server preflight and Firebase token acquisition precede SQLite journal preparation and the dispatch marker. The Worker rechecks workspace authorization, IDs, versions, expiry and stock. One Firestore transaction writes inventory, movements, activity and the bound receipt. A verified acknowledgement settles the journal. Missing or invalid acknowledgement after dispatch stays unresolved and recovery checks the original receipt. Recognized server rejections are distinct from pre-dispatch failure and uncertain receipt outcomes. User-reported V24 Owner physical Cook Now verification **PASSED (4/4)**. Confirmation, success feedback, accurate single stock deduction and Item History passed. The earlier failure remains undiagnosed. Intermittency is suspected and unconfirmed. No source repair was performed during diagnosis. The user also confirmed a successful live V24 Cook Now deduction using a Staff account. Exact Staff deduction quantity and Item History verification remain pending confirmation, along with final release acceptance. The user approved locking Cook Now and Stock Deduction UI/UX and functionality, including the existing authorization, quantity conversion, atomic mutations, stock validation, SQLite recovery, receipt handling and duplicate protection. Reopen development only for a confirmed defect with authorized repair. The existing authorization, atomic transaction, SQLite recovery and duplicate protections remain in force.

The isolated repair uses commit `80e7e7cbe3ee4b56ffe745d08aa37b80db7dd749`, the verified Cook Now backport and the exact V22 catalog. Existing recipe photos remain available for verified matches. Banana Pancake and Tomato Cucumber Salad retain the neutral fallback. The legacy backend source allows 30 workspace and 20 user attempts per UTC day. The shared workspace target of 20 requires separately qualified production changes. No release build or deployment was executed.

### Complete inventory-aware recipe generation

The Groq validator, Flutter response and cache parser, and Saved Recipes parser enforce the current fields. Saved recipe identity and receipts bind the canonical content digest. Proposed minimum: add a versioned role for each matched or missing required row and a separate list of up to three informational optional items. Keep current v1 canonical identities and receipt replay for legacy payloads, and qualify generation, cache, save, and readback compatibility before accepting the extended format.

### Final AI verification follow-up

V24 uses the legacy Workspace limit of 30 and user limit of 20 against UTC-day counters, with separate ticket, admission and successful-result accounting. The intended Workspace-only counter admits one generation attempt per request, up to 20, and resets at Malaysia midnight (16:00 UTC). The existing gate-aware candidate is the minimal transition path. Qualify legacy-client quota readback, the admission barrier and drain, Malaysia-day continuity, unchanged cache/recovery costs and quota-compatible rollback before cutover.

### Versioned recipe compatibility result

AI schemaVersion 2 and Saved Recipes schemaVersion 1 are response labels, with strict request allowlists and no format selection. Persisting a classified recipe in place causes the legacy Worker to reject get, list and receipt reconciliation. A compatible design needs explicit format selection on existing endpoints, a legacy response projection, and persistence that preserves the canonical content and receipt replay under rollback.

### Current classified recipe and quota decision

The existing AI generate/status routes recognize the classified Accept value and default to the original wire shape. Classification travels beside required rows and AI receipts bind it separately from the legacy history digest. Saved Recipes persists classification and classified replay evidence separately in its existing request collection in the same transaction as the legacy-compatible record and receipt. Legacy IDs, canonical content and receipt bindings are unchanged. The original Worker can get, list, archive and replay the legacy projection. New classified writes and their extended receipt evidence require the extended Worker. Flutter retains classifications in cached results and displays them in the existing Recipe Details page. No quota writer, counter or reset code was changed.

The current V24 release retains the existing 30-workspace and 20-user legacy UTC-day quota and its authorization, atomic counters, tickets, leases, receipts and recovery. Shared workspace 20 and the Malaysia-midnight reset are deferred and excluded from current release acceptance. Additional quota infrastructure is canceled. Historical V23 quota targets and cutover evidence remain historical.

### Lightweight final cleanup reconciliation

The current checkout has no Firebase callable deployment entry point, Cloud Run deployment manifest or production Menu route. Rejection coverage in `functions/test/shared-application.test.mjs` still exercises the cancelled Menu paths. Historical callable and Cloud Run notes describe earlier work.

| Retained paths | Consumer and risk of removal |
| --- | --- |
| `functions/ai1/`, `lib/services/ai1_mock_recipe_client.dart`, `lib/screens/suggestions/widgets_suggestions/ai1_mock_recipe_content.dart`, `lib/services/firebase_secure_ai_transport.dart` | Offline provider, transport, isolation and presentation fixtures still import them. Removing them breaks existing verification. The REAL Worker remains Groq-only. |
| `lib/screens/suggestions/widgets_suggestions/recipe_suggestions_content.dart`, `lib/models/saved_recipe.dart`, `lib/models/recipe_history.dart` | Active Discover presentation and legacy stored-provider parsing. Removing old labels from parsers could reject historical records. |
| `lib/services/firebase_startup_config.dart`, `lib/services/android_pilot_policy.dart`, `firebase.json`, `docs/firebase/workspace.firestore.rules` | Fail-closed guards for retired profiles and active REAL configuration and Rules. |
| `functions/runtime/wrangler.jsonc`, `functions/runtime/google-token-source.wrangler.jsonc`, `functions/backend/brevo-invitation-dispatch.mjs` | Existing Worker bindings, private token source and Staff email delivery. |
| `lib/services/android_sqlite_journal_engine.dart`, `lib/services/indexed_db_journal_engine.dart`, `lib/services/offline_verified_workspace_inventory.dart`, `android/app/src/main/kotlin/com/example/velora/AndroidSqliteJournalPlugin.kt` | Android recovery, shared Chrome/development journal consumers, verified read-only inventory and the native journal bridge. |
| `assets/recipe_catalog/`, `assets/inventory_catalog/`, `pubspec.yaml`, `pubspec.lock`, `functions/package.json`, `functions/feasibility/shared-backend/runtime/package.json` | Existing catalogs, shared runtime dependencies and the Worker verification toolchain. The approved V24 patch relies on the preserved recipe catalog and compatibility contract. |

### Recipe names and photo aliases

The V24 resolver matched titles directly. V25 added an ingredient and instruction gate for Char Kuey Teow. The isolated repair keeps verified flat rice noodle identity and rejects a conflicting yellow-noodle ingredient without relying on instruction wording. Existing catalog entries carry narrow bilingual dish aliases. Chicken Fried Noodles, Mee Goreng Ayam and Mi Goreng Ayam resolve to the existing Mee Goreng reference. Known flat rice noodle variants cannot use that photo. Saved summaries without the required Char Kuey Teow ingredient evidence keep the neutral fallback until details are opened.

### Discover Restock header spacing

The existing Discover ExpansionTile retains its badge, chevron, dividers and animation. A minimum tap height and adaptive column replace the default two-line tile spacing. The header uses 12 dp vertical padding and 4 dp between the title row and subtitle. Expanded cards retain their padding and presentation.

## V26 PREVIEW

V26 source is `C:/Users/23000/AppData/Local/Temp/velora-v26-preview-7b1f999e-5bf5-4b89-be61-7abebd6e0eea`. All 29 patch paths matched the reviewed source after newline normalization. The approved patch SHA-256 is `FDF1F9A655DCCDED92D2FC06795FE186619D5E57D41A441916F168970CEEA688`. The APK catalog matched the isolated file and included the Mee Goreng Ayam and Chicken Fried Noodles aliases. The isolated client includes the compact Restock header, and the paired Worker source supplies authentic Malaysian Groq naming. V26 uses the same package, SDK configuration and v2 signer as accepted V24. Backend qualification remains pending.


## V26 isolated AI follow-up

The follow-up updates the isolated V26 source and the consolidated patch at `C:/Users/23000/AppData/Local/Temp/velora-final-ai-99f8a680-f700-457e-940d-af5433410bed/v24-final-ai-classified.patch`. SHA-256 `9F4A190D0BBD929438CA6DB46C389D2ED4C0C4D173164768FCCF956E301058E3`. Applying the consolidated patch once to the verified V24 source reproduced all 30 reviewed paths after newline normalization. The original V26 preview patch remains available in `C:/Users/23000/AppData/Local/Temp/velora-final-ai-99f8a680-f700-457e-940d-af5433410bed/v26-retention-rollback` with scoped source and documentation copies and a SHA-256 manifest.

Discover merges new unique results into the workspace preview and uses the existing eight-entry candidate bound. Cached candidates can still rotate after stock revalidation without provider calls. Each retained recipe keeps the ticket and provider used for saving, and existing disk recovery continues to store the latest eligible response. Generation keeps its one-recipe request, in-flight guard and receipt handling. Client completion checks the captured workspace authority revision before publishing. The Worker preserves the existing 422 and 424 JSON bodies and adds an allowlisted response header on settled classified failures to distinguish recipe validation rejection and Groq rate limiting. Quota admission and settlement are preserved.

Saved Recipes uses its existing detail read only for photo candidates that need ingredient evidence. Live inventory names and structured missing ingredients supply evidence to the shared resolver. Fallback applies when identity is unresolved or contradicts the dish. The bundled catalog and authentic Malaysian naming prompt are preserved. The deployed prompt and production retry sequence remain unverified.


## Final source integration gate

The approved patch was replayed once on the verified V24 source. All 30 paths matched the latest isolated V26 source after newline normalization. A scoped three-way review used the pre-integration main files, the V24 base and the approved V26 files. The original bytes, SHA-256 manifest and merge review are in `C:/Users/23000/AppData/Local/Temp/velora-final-ai-99f8a680-f700-457e-940d-af5433410bed/main-integration-16eca1e`.

Main's REAL composition in `functions/https/ai-http.mjs` enables both `workspaceAttemptQuota` and `enforceAdmissionControl`. Its `functions/src/secure-groq-handler.js` and `functions/src/ai-quota.js` use the shared 20-attempt Malaysia-day contract, transactional gate and matching settlement and receipt logic. The approved V26 patch builds on the verified legacy UTC quota contract and does not modify `functions/src/ai-quota.js`. Preserving the main composition in a merge would retain the deferred quota cutover. Replacing it with the isolated composition would alter main's protected admission and recovery behavior. The Cook Now overlap also needs to preserve main's existing exact-unit readiness backport, which sets `allowUnitNormalization: true` in the compact ingredient preview, and its existing regression fixture. Source integration stopped before tracked source edits.

### Conditional Worker deployment and rollback procedure

Wait for an approved quota contract, compatible source reconciliation and production approval. Use repository-local Wrangler 4.100.0 with `functions/runtime/wrangler.jsonc`, environment `real` and Worker `rest-api`. After reconciliation, run the focused legacy and classified AI and Saved Recipes contracts, retained Smart Cache checks, quota and receipt checks and Cook Now transaction guards. Run the dry run below and record the module SHA-256 and binding names. Refresh live deployment and version metadata through the approved operator and identify the exact pre-deploy version, binding parity and compatible rollback version before uploading. The recorded prior version `1c72699d-347b-4e7b-85ce-eb83314f1596` is historical evidence pending fresh readback.

```powershell
$wrangler = 'functions/feasibility/shared-backend/runtime/node_modules/wrangler/bin/wrangler.js'
$config = 'functions/runtime/wrangler.jsonc'
$bundle = Join-Path $env:TEMP 'velora-qualified-real-worker'
node $wrangler deploy --config $config --env real --dry-run --outdir $bundle
node $wrangler deployments list --config $config --env real
node $wrangler versions list --config $config --env real
```

After explicit approval and qualification, upload once using `node $wrangler versions upload --config $config --env real --keep-vars`. Verify the uploaded version ID, approved module identity, bindings and preserved configuration. Activate the verified version with `node $wrangler versions deploy "<candidate-version-id>@100%" --config $config --env real`. Read back the deployment and use only the separately authorized acceptance scope. If a confirmed regression requires rollback, use `node $wrangler rollback "<qualified-rollback-version-id>" --config $config --env real` after verifying the target against the current data and receipt contract. Verify it has 100 percent of traffic and preserve all pending operation identities. Worker rollback leaves Firestore data and receipts in place. The legacy projection can remain readable even when an older Worker cannot serve classified writes or their extended receipt evidence. If quota accounting or receipt compatibility is unresolved, stop before promotion or rollback. [Wrangler Worker commands](https://developers.cloudflare.com/workers/wrangler/commands/workers/) ? [Worker rollback limits](https://developers.cloudflare.com/workers/versions-and-deployments/rollbacks/)


## Final quota reconciliation and local integration

Final release keeps exactly 20 generation attempts shared by Owner and Staff per workspace per Malaysia calendar day. This supersedes the earlier deferral and legacy UTC quota decision. Owner and Staff account deletion and automatic workspace deletion are excluded. Existing Remove Staff Access is retained. The eight-recipe session bound remains provisional pending user confirmation.

The integrated repair at main working tree baseline `16eca1e` keeps the existing quota engine and REAL transactional admission configuration. Format negotiation uses the existing Accept header. Locale remains in the existing request binding. Receipt summaries retain the original selection day and legacy result digest and bind optional classification independently. Older clients receive the legacy projection. Classified recovery rejects a mismatched classification digest without changing the canonical legacy receipt. Saved Recipes retains legacy record identity and keeps extended write evidence in the existing request store. The existing Cook Now unit readiness backport and regression fixture are preserved.

The provisional display bound reuses the existing eight-candidate capacity. Display state is workspace and locale scoped. Candidates also bind business type and authority revision, expire for cache reuse after 12 hours and revalidate current stock. Session invalidation clears the in-memory read cache. The existing disk policy stores the latest eligible response per cache identity. Recommend confirming the existing shared candidate/display bound, without introducing a separate retention setting or persistent history.

The preceding conditional deployment and rollback procedure remains applicable with the release quota decision resolved. Wrangler 4.100.0 REAL dry run passed. Module SHA-256 `426A92AAFB22332178E8E0FF81DB37420DDF1DE2FD473649984054D9A5F2AA09`. Cloudflare metadata and production Firestore were not read in this batch. Before upload, use authorized read-only evidence to verify the active Worker and required bindings, valid `ai_admission_control/current` state, overlapping UTC and Malaysia-day counters, and outstanding tickets, leases and receipts. Verify a supported admission barrier and drain if the active writer uses a different quota contract. The historical legacy UTC Worker is not a safe rollback after shared quota traffic. Qualify a rollback version that retains both shared accounting and classified receipt reconciliation. Approval is required before any upload, activation or rollback. Local rollback copies and exact path hashes are in `C:/Users/23000/AppData/Local/Temp/velora-final-ai-99f8a680-f700-457e-940d-af5433410bed/main-integration-16eca1e/shared-quota-integration`.


## Final catalog expansion and production qualification

Discover retains eight unique recipes per workspace session and requests one recipe per generation. The shared quota remains 20 attempts per workspace per Malaysia calendar day. Owner and Staff account deletion, workspace deactivation and automatic workspace deletion are excluded. Remove Staff Access remains approved.

The 38 original recipe catalog entries and 175 ingredient photos are preserved. Eight inventory flags now reference new 320 by 320 WebP images. Eighteen new recipe entries use source aspect ratio and a maximum dimension of 840 px. Exact title matching and guarded Char Kuey Teow identity are unchanged. Credits and derivative licenses are recorded in the existing bundled attribution files.

Cloudflare readback on 22 December 2026 confirmed rest-api deployment b8e9dfd0-b2ad-4eb2-a6b2-8ee21721fcfc at 100 percent on version 1c72699d-347b-4e7b-85ce-eb83314f1596. Deployed content showed legacy UTC and successful-quota markers. The shared Malaysia counter, transactional Firestore admission-control path and classified receipt markers were absent. Version readback confirmed the ADMISSION Durable Object, Google Token Source service, Firebase project velora-73222, Groq and Brevo secret bindings, Discover and Saved Recipes v1 flags and Cook Now production qualification. Historical Gemini and DeepSeek secret binding names were present. Binding names alone do not establish routing.

Promotion remains blocked. The Cloudflare connection could not read Firestore admission-control state, overlapping UTC and Malaysia-day counters, or outstanding tickets, leases and receipts. No shared-quota and classified-receipt-compatible rollback version was qualified. The active legacy UTC Worker is unsafe to roll back to after shared-quota traffic. Use the existing conditional procedure after authorized Firestore readback, a supported barrier and drain, rollback qualification and explicit approval.

Catalog rollback uses the hash-verified copies of the four catalog/attribution files and six documents in `C:/Users/23000/AppData/Local/Temp/velora-final-ai-99f8a680-f700-457e-940d-af5433410bed/main-integration-16eca1e/shared-quota-integration/catalog-expansion/before`. Restore those prior bytes and remove only the 26 new images identified by path and hash in `catalog-additions.json`. Keep the prior integrated repair and prior photos.


## Remaining problem resolution

Eight unique recipes per workspace session, one recipe per request, shared 20-attempt Malaysia-day quota, Smart Cache, Cook Now, Stock Deduction, SQLite recovery and all existing UI and authorization remain locked. Account deletion, workspace deactivation and automatic workspace deletion remain excluded.

Both demo plans now have verified ingredient and recipe photo coverage of 50/50 each. The Restaurant Nasi Lemak row keeps its original verified photo. The workspaces share 19 ingredient photos and nine recipe photos. Café uses 35 prior recipe photos and Restaurant uses 25. The 38 additions have verified Commons credits and licenses; 21 target substitutions are listed in the specification. Existing matching logic and canonical catalog rows are preserved. The photo credits record re-encoding and explicit isolation of the iced matcha subject.

The last verified production readback remains the release evidence. Active rest-api version 1c72699d-347b-4e7b-85ce-eb83314f1596 uses the legacy quota contract. The established manual Firebase Console operator can collect read-only state, as in the earlier recorded inspection. The connected Cloudflare tooling does not provide that Firestore readback. The deployed legacy Worker does not honor the local transactional AI gate. There is no established production caller for the generation-checked setter or an approved AI-only barrier for that legacy version. The shared drain would also affect non-AI requests. No verified deployed rollback target preserves both shared quota and classified receipt recovery. The legacy UTC Worker is unsafe to roll back to after shared-quota traffic.

The minimum operator handoff is a timestamped, redacted Firebase Console read for the default velora-73222 database. Include ai_admission_control/current existence, schema, generation and closed state; the affected ai_usage_workspaces and ai_usage_users counters and locks for both UTC dates intersecting the target Malaysia day; Malaysia-day counters if present; and outstanding ai_generation_tickets and ai_generation_requests states with expiry, lease, settlement outcome and receipt availability. Pseudonymize identifiers consistently. A snapshot alone does not establish quiescence. Before requesting promotion, identify an existing authorized barrier and drain that the active legacy writer actually honors, and a separately verified rollback Worker version that preserves quota accounting and classified receipts.

The scoped backup is `C:/Users/23000/AppData/Local/Temp/velora-final-ai-99f8a680-f700-457e-940d-af5433410bed/main-integration-16eca1e/shared-quota-integration/catalog-expansion/remaining-resolution`. Restore the prior catalog, attribution and six documentation files from `before` after matching `before-sha256.json`. Remove only the 38 added image paths in `result.json` after checking the recorded hashes. Preserve the earlier catalog expansion, all application changes and existing APKs.


## Final production cutover handoff

Production cutover remains blocked. The currently verified legacy Worker does not enforce the transactional AI gate. Cloudflare supports a path-specific Access policy in principle, but the current API reports Access is not enabled and the connection lacks organization read scope. No authorized AI-only barrier, verifiable drain or compatible production rollback is available in the approved configuration.

Development remains frozen. Preserve the completed demo catalogs, eight-result retention, the one-recipe request, the shared Malaysia-day quota, SQLite recovery and all other approved functionality. Account deletion, workspace deactivation and automatic workspace deletion remain excluded. GitHub synchronization stays on hold until the final APK passes physical smartphone and tablet acceptance.

### Control and rollback decision

An approved edge-level Access denial on the exact existing production paths `/ai/issue` and `/ai/generate` is the smallest plausible future maintenance option. It could leave `/ai/status`, `/ai/quota`, `/recipes/history`, Staff, inventory, Saved Recipes and Cook Now available. It would temporarily block duplicate calls made through the generate URL too. It cannot cancel requests already admitted or accepted at ingress. This option requires a separate scope decision to enable and configure Access if the operator confirms it is unavailable, verify effective policy and permissions, and prove coverage for all ingress and alternate paths. No Zero Trust application, policy or role change was made. The organization and application reads were HTTP 403. The application response explicitly reported `access.api.error.not_enabled`. Do not infer broader organization state from the organization permission error. [Cloudflare path-specific Access](https://developers.cloudflare.com/workers/configuration/cloudflare-access/)

The private Durable Object drain affects shared protected ingress and OAuth and has no authorized production caller established. The Discover feature flag removes recovery/read routes as well as generation and does not prove that the legacy execution fleet has drained. Disabling the hostname, applying whole-Worker Access, or interrupting project IAM affects unrelated functionality. The locally verified legacy bridge requires unchecked writers to exit and a trusted generation-checked operator; neither production prerequisite has been established. The documented bridge keeps legacy accounting. It is not a post-promotion rollback.

The archived V23-I prompt-only rollback module matches SHA-256 `B8417C66BA8F3F4161C050A8C8D2A70D9DA0E993E824CFEBBC756EAE4DAC632B`. It has the Malaysia quota and transactional gate but lacks both V26 classified AI receipt support and classified Saved Recipes sidecars. The integrated candidate includes those contracts and passed its earlier REAL dry run at module SHA-256 `426A92AAFB22332178E8E0FF81DB37420DDF1DE2FD473649984054D9A5F2AA09`. A candidate dry run does not establish an independent known-good rollback. Re-uploading the identical module would not recover a code regression. No approved artifact currently qualifies as a distinct production rollback for the integrated release. Qualify an existing approved version only if it preserves the same shared quota and gate, both legacy and classified AI receipt recovery, classified Saved Recipes receipts and sidecars, authorization, bindings and pending Cook Now recovery. Cloudflare traffic rollback leaves Firestore state in place. [Cloudflare rollback behavior and limits](https://developers.cloudflare.com/workers/versions-and-deployments/rollbacks/)

### Read-only Firebase Console handoff

The authorized operator can collect the evidence below in Firebase Console. Open project `velora-73222`, then Firestore Database > Data, and select the `(default)` database. Use the document path selector and Query builder only. Read the baseline now if useful, then repeat under a separately approved and verified fence. Record the UTC and MYT capture start and end, operator role, target deployment/version and whether the fence has converged. Do not expose raw account identifiers, store names, ticket IDs, fences, digests, receipt payloads, Auth tokens or provider credentials. Use stable pseudonyms for cafe, user and request identity across all tables, and record a presence marker for confidential fields. Report missing documents or fields explicitly, and distinguish them from zero and null.

| Read-only target | Minimum evidence |
| --- | --- |
| `ai_admission_control/current` | Existence and the exact type and value of `schemaVersion`, `generation` and `closed`. Schema 1 requires a nonnegative integer generation and a Boolean closed value. Legacy ignores this record. |
| `ai_usage_workspaces/{cafeId}` | For all potentially active workspaces, preserve the stored `day`, `issued`, `admitted`, `successful` if present, `malaysiaDay` and `malaysiaAttempts` if present, and `lock` presence or null. If a lock exists, capture its pseudonymized `ticketId`, numeric `until` and whether `fence` exists. |
| `ai_usage_users/{uid}` | For actors in those windows or linked to unresolved tickets, capture `day`, `issued`, `admitted` and `successful` if present. Join to affected workspaces using the same pseudonyms, without disclosing a UID. |
| `ai_generation_tickets/{ticketId}` | In Query builder, run `issuedAt >= startMs` and `issuedAt < endMs` for the two UTC days that intersect the selected MYT day. Separately query `expiresAt > asOfMs` and `state == admitted`, `state == dispatched` and `state == quarantined` as individual queries so older unresolved records are included. Report `state`, `issuedAt`, `expiresAt`, `retainUntil` and pseudonymized `cafeId` and `uid`. Record whether a bound `payloadDigest` exists, without sharing it. |
| `ai_generation_requests/{ticketId}` | Run the same two-day numeric window on `admittedAt`. Separately query `leaseUntil > asOfMs` and `state == admitted`, `state == dispatched` and `state == quarantined` as individual queries. Read the same-ID receipt for every lock and unresolved ticket, including older records. Capture `state`, `admittedAt`, `leaseUntil`, `retainUntil`, `updatedAt`, `outcome` and `providerCalls` when present. Report whether `resultSummary` exists and its count, provider and selection day when present. Report digest and classification evidence as present or absent. Record missing pairs as unresolved. |

For the intended Malaysia date D, the MYT window is 00:00 at D through before 00:00 the next day. In UTC that is 16:00 on the preceding date through before 16:00 on D. Inspect both complete UTC days that intersect it and keep the exact MYT subwindow for interpretation. Use numeric Unix milliseconds for ticket and receipt filters, and integer day buckets for usage counters. `day = floor(epochMs / 86400000)` and `malaysiaDay = floor((epochMs + 28800000) / 86400000)`. Each usage document holds its current bucket, not a daily ledger. A stored UTC bucket that has advanced is no evidence that the prior bucket was empty. Never sum Owner and Staff records as additional spend on top of workspace spend or fabricate missing counters. Report query filters, limits, page counts and truncation. Page to completion or mark coverage incomplete. If an index or permission error appears, report it and do not change indexes or access in this review. Console screenshots are observational and do not establish an atomic snapshot. [Firebase Console read-only query instructions](https://firebase.google.com/docs/firestore/using-console)

### Cleanup and recovery boundaries

Cleanup does not solve the cutover. Local fake fixtures and independently proven isolated demo documents or test accounts are cleanup candidates only under a separate manifest, authorization and backup. Production test workspace deletion still changes production and must account for owners, staff, invitations and historical references. Preserve the control document, all quota usage records including those associated with test workspaces in the affected history, ticket and receipt pairs, active or expired locks until normal reconciliation, recipe history, Saved Recipes classification data and recovery records, membership and inventory audit trails, and all SQLite journals. Do not use an empty test workspace, an expired lock or a nominal retention timestamp as evidence for deletion or resetting quota. Quarantined or uncertain outcomes remain receipt-only. An independently approved retention workflow can later assess expired, terminal pairs without touching unresolved or orphaned evidence.

### One conditional maintenance sequence

1. Stop at the current gate. Obtain explicit approval for the smallest verified path-scoped edge configuration if it requires a scope exception. Name the authorized Cloudflare and Firebase operators. Confirm full edge coverage for the two generation paths, including endpoint aliases, previews and any alternate ingress. Confirm a compatible rollback version exists and is recoverable with current bindings. Verify the integrated bundle and current production deployment from approved metadata. Perform the read-only baseline before choosing a window. If the transactional control record is missing, malformed, or requires a state change, require an existing authorized generation-checked operator procedure under separate approval. Console edits are outside this runbook.
2. With separate cutover authorization, establish the verified external AI fence before Malaysia midnight. Verify convergence and deny new issue and generate requests at every relevant ingress using policy and safe no-provider checks. Verify status, quota, history and unrelated routes remain usable. Do not use a live AI generation as a fence probe. Track pre-fence holders and transactions through settlement or formally account for unresolved receipts without replay. Require authorized evidence that earlier legacy executions can no longer admit work. Wait for full deployed edge convergence, not a fixed arbitrary sleep.
3. Capture fresh operator evidence while the fence remains active. Reconcile both intersecting UTC buckets and selected Malaysia-day activity, outstanding tickets, locks and receipts. A passed lease deadline by itself is insufficient. Any unaccounted-for admission, pending legacy dispatch, mismatch, truncated query, or inability to prove quiescence stops the cutover. Prefer the first clean Malaysia day after a verified pre-midnight drain. If the approved source computes a conservative opening-day cap from incomplete UTC history, preserve it and keep AI closed unless an approved release decision accepts the restriction. Never reset or backfill counters manually.
4. Keep the external fence in place while promoting only the approved Worker and verifying 100 percent convergence, version and bindings. Use only independently authorized non-mutating checks for status, quota, and unaffected route behavior. Ensure a valid admission-control state and no unchecked legacy writers. If non-AI writes can create newer classified Saved Recipes receipts during this stage, treat the older Worker as unsafe for fallback unless compatibility is already proven. Lift the external fence only after recorded drain, reconciliation, compatible rollback and explicit operator approval. Use the separately approved narrow live acceptance scope afterward.
5. If a check fails, keep the verified AI fence and preserve all evidence and local journals. After any shared-quota or classified write, roll back only to the independently qualified, same-contract version under explicit approval and verify 100 percent readback before reopening. If none is available, keep AI fenced under the approved incident procedure. Reinstating the legacy Worker is only a pre-transition abort option when operators can positively establish no incompatible writes and no later-epoch exposure. Never replay unresolved operations, reset counters or erase receipts.


## Final controlled cutover qualification

Production remains blocked. The prior Access application read returned HTTP 403 with access.api.error.not_enabled; the organization read was scope-denied. The current billing/subscription read also returned HTTP 403 and requires Billing Read or equivalent dashboard access. Neither an eligible active account plan nor a qualified production fence is established. No compatible production rollback version has been identified.

Final AI acceptance requires prioritizing relevant near-expiry ingredients when they fit the dish and sufficient usable stock exists. Do not require every near-expiry item to appear in a recipe. Preserve authentic dish identity, realistic quantities and culinary accuracy. Expired ingredients are ineligible.

### Account, cost and temporary fence

The Cloudflare owner should open the correct account dashboard and inspect Zero Trust, plan and billing status without completing enrollment, saving a policy or changing the billing method. Confirm whether an organization is already active, whether the Free plan is offered, whether the dashboard asks for a payment method, and whether the proposed self-hosted public hostname and path entries are available for the existing workers.dev endpoint. Record only capabilities and plan terms. Cloudflare advertises a $0 Free tier for up to 50 users and $7 USD per user/month for published pay-as-you-go pricing. Its onboarding guide says payment details are requested even on Free. VELORA's subscription and actual charges are unverified. The deny-only fence needs no application-user sign-ins or service tokens. Verify account seat usage, log availability and any billing terms before approval. Stop if the dashboard requires a paid plan, a billing change outside the approved scope or a new domain. [Pricing](https://www.cloudflare.com/plans/zero-trust-services/) ? [Zero Trust onboarding](https://developers.cloudflare.com/cloudflare-one/setup/)

Name an account owner or delegated operator who can create a temporary Access application, manage its policy, review evidence and remove it. The account API accepts Access: Apps and Policies Read for application inspection and Access: Apps and Policies Write for the application and policy workflow. Use narrower resource permissions where Cloudflare supports them after creation. Organization read and Billing Read are separate. The existing connection's read failures do not establish what a named dashboard operator may do. Worker deployment and Firebase Console read permissions are separate. Do not grant roles in this qualification.

After separate approval, the smallest supported configuration in principle is a dedicated self-hosted Access application with these two hostname/path destinations, or two dedicated applications if the UI requires a separate entry per destination. Use the exact host and path entries `rest-api.velora-smart-inventory.workers.dev/ai/issue` and `rest-api.velora-smart-inventory.workers.dev/ai/generate`. Use `Block` with `Include: Everyone` and verify effective denial, with no Allow, public-path override, Bypass or Service Auth match. Bypass and Service Auth take precedence over Block. Review more-specific path policies and normalization against the Worker route table. Avoid a hostname-only or `/ai/*` policy.

The prior Worker readback found the public workers.dev hostname, disabled previews and no alternate public route or incoming Worker service binding in the inspected deployment. That is the last verified inventory, not proof of future coverage. Before activation recheck custom domains, routes, deployment and preview URLs, aliases and any direct Worker-to-Worker or internal caller. An HTTP Access fence does not by itself prove denial for internal invocations. If any path to the legacy writer escapes the fence or cannot be exhaustively accounted for, stop. The narrow fence should leave Firebase Auth, AI status and quota, recipe history, receipt observation, Saved Recipes, inventory, Cook Now and Staff routes available. Generation-endpoint retries and its preflights are intentionally paused; a client that only retries through generate must wait and must not replay an uncertain request.

Record the pre-existing applications, reviewed destination and effective policy, and the IDs of only the temporary entries if later approved. Verify with unsigned or deliberately invalid requests that cannot pass Worker auth, plus edge decision and Worker request evidence where available. An app 401 or 403 alone is insufficient evidence of edge denial. Check intended unaffected routes with authorized read-only probes and verify that pre-fence executions settle. Never test the barrier by sending valid issue or generate requests. After approved reopening, remove only these dedicated temporary Access application entries and any dedicated unshared policy created for them. Verify restored routing and unaffected access, and retain the before/after record. Keep Access organization or plan removal separate. [Worker Access destinations](https://developers.cloudflare.com/workers/configuration/cloudflare-access/) ? [Path precedence](https://developers.cloudflare.com/cloudflare-one/access-controls/policies/app-paths/) ? [Policy precedence](https://developers.cloudflare.com/cloudflare-one/faq/policies-faq/) ? [Access roles](https://developers.cloudflare.com/cloudflare-one/roles-permissions/)

### Minimum Firebase Console evidence

Use the existing [schema and filters](#read-only-firebase-console-handoff). The baseline is useful now. The drain readback must be fresh and taken after verified closure.

1. An authorized operator opens Firebase Console, project `velora-73222` > Firestore Database > Data > `(default)`. Use Edit path and Query builder only. Record capture start and end in UTC and MYT, active Worker version, and the fence status or the fact this is a baseline.
2. Choose the target Malaysia date D. Calculate the two UTC day buckets that intersect it. The bounded Malaysia window spans 16:00 UTC on D minus one day to before 16:00 UTC on D. For the two complete UTC buckets, set numeric `startMs` at 00:00 UTC on D minus one and `endMs` at 00:00 UTC on D plus one. Set numeric `asOfMs` to the capture start. Filter with `>= startMs` and `< endMs`. Record the numeric boundaries. For example, if D is 23 December 2026 MYT, the two full UTC buckets run from 22 December 00:00 UTC to before 24 December 00:00 UTC. The exact MYT day runs from 22 December 16:00 UTC to before 23 December 16:00 UTC.
3. Open `ai_admission_control/current`. Report missing or present, plus `schemaVersion`, `generation` and Boolean `closed`. Open `ai_usage_workspaces` and collect affected workspace records for both overlapping UTC buckets and any workspace with an unresolved ticket or lock. Report `day`, `issued`, `admitted`, `successful` if present, `malaysiaDay` and `malaysiaAttempts` if present. Report a null lock or the lock's request pseudonym, numeric `until` and fence presence. Use `ai_usage_users` only for actors linked to those records when needed to reconcile legacy admissions. Each usage document has its stored current bucket only. Use surviving receipts and authorized prior evidence to distinguish missing history from zero spend.
4. Query `ai_generation_tickets` on numeric `issuedAt` in the two-bucket window. Separately check `expiresAt > asOfMs` and one equality query each for `state == admitted`, `dispatched` and `quarantined`. Query `ai_generation_requests` on numeric `admittedAt` in the same window, then separately on `leaseUntil > asOfMs` and the same three state equalities. Pair by document ID in the Console, even if the matching document is older. Report counts and exception rows only, using consistent workspace, actor and request pseudonyms. For exceptions include ticket/receipt state, numeric expiry or lease, receipt outcome and result/classification evidence presence. Omit raw IDs, auth material, fences, digests, addresses and full results. Record missing pairs and unknown outcomes. Preserve all records.
5. Record filters, visible row counts and whether each query was fully paged. Report denied access, missing state, any pagination or index blocker as incomplete. Do not create an index or edit a record for this handoff. Repeat the same evidence collection after the edge fence has converged and pre-fence work is accounted for. Readback by itself cannot prove quiescence. [Firebase Console query instructions](https://firebase.google.com/docs/firestore/using-console)

### Rollback qualification and maintenance sequence

The prior legacy production version and V23-I rollback artifact remain ineligible after shared-quota or classified writes. The only locally verified integrated bundle is the deployment candidate, not an independent code rollback. The minimum qualification path is to identify a separately retained immutable Worker version from approved source with the same gate, Malaysia quota, authorization and classified AI and Saved Recipes receipt support. Match source and bundle digest, binding identity and currently deployable version. Reuse the existing offline fixture evidence only when it matches that exact artifact. If a distinct eligible candidate exists, qualify only uncovered bidirectional cases: candidate-to-rollback and rollback-to-candidate reads for legacy and classified AI results, Saved Recipes sidecars and replay, open and closed gate behavior, quota continuity across MYT and UTC rollover, unresolved request handling, and Cook Now receipts. Pin the tested version and its hash. An identical copy can help recover a deployment-routing issue and cannot undo a code defect. No distinct approved artifact has been demonstrated. If no such version can be produced within frozen scope, keep production deferred and obtain a separate decision about rollback scope. Do not solve the gap by reverting to UTC quotas. [Cloudflare rollback limits](https://developers.cloudflare.com/workers/versions-and-deployments/rollbacks/)

1. Review account/plan eligibility and name authorized Access, Worker and Firebase operators. Capture a read-only baseline. Require approved narrow Access configuration, complete ingress coverage, valid admission-control state and a qualified rollback version before scheduling. If control is missing or malformed, obtain a separately approved existing trusted generation-checked operator procedure or stop.
2. Under separate approval, apply only the two-path denial before the selected Malaysia midnight and verify effective policy across every ingress, while read-only status and all unrelated routes remain available. Account for pre-fence executions with authoritative evidence and keep original receipt recovery available. If the evidence cannot prove legacy admissions and in-flight dispatch have drained, retain the fence and stop.
3. Repeat the read-only Firebase checks under the converged fence. Reconcile both UTC windows, Malaysia-day counters, locks and receipt pairs. Prefer a clean Malaysia day after the fenced drain. Preserve conservative quota handling for missing legacy overlap records. Do not use expired leases, missing records or quiet operator activity as a drain or capacity proof.
4. Once separately authorized, promote the approved version with the fence still applied. Confirm 100 percent convergence, bundle identity, expected bindings, admission-control state, quota readback, receipt recovery and unaffected routes. No live provider call or production mutation is part of these qualification checks. Remove only the temporary path fence when the evidence is complete and the operator approves reopening. Run separate approved AI and physical acceptance afterward, including the near-expiry criteria below.
5. If requirements fail after promotion, retain or re-establish the verified narrow fence and preserve all receipts and journals. Roll back only to the pinned same-contract version after verifying compatibility with the latest data and obtaining explicit approval. Confirm full traffic readback and quota/receipt behavior before reopening. Reverting to the legacy version is only a pre-transition abort option with positive proof that no incompatible state was written. No deployment action is approved by this document.

For final acceptance, use designated data with a relevant unexpired near-expiry item, an irrelevant unexpired near-expiry item, and an expired item. Confirm the relevant item can be prioritized when it fits, the unrelated item need not be included, and the expired item is excluded. Check plausible portions and dish identity in the resulting recipe. This is acceptance evidence for existing behavior, not a deterministic expected recipe or new ranking rule.


## Final architecture simplification and deployment resolution

Cloudflare Zero Trust, Access policies and additional operator infrastructure are canceled. Their earlier procedures are historical. Keep the existing Cloudflare Workers, Firebase Spark and Groq architecture without paid services or additional security layers.

Preserve all approved UI/UX and functionality, all 277 catalog images and both demo datasets. Keep Firebase Authentication, Firestore authorization, Owner/Staff permissions, workspace isolation, API key protection, shared 20-attempt Malaysia-day quota, atomic stock deduction and SQLite recovery. Single-recipe generation, eight-result retention and release exclusions remain locked.

The verified legacy Worker `1c72699d-347b-4e7b-85ce-eb83314f1596` uses UTC quota accounting and ignores the transactional admission gate. The integrated release still requires fresh control and quota readback, a proven legacy drain, and a rollback version compatible with shared quota and classified receipts.

The simplest existing control to qualify is the `VELORA_DISCOVER_AI` flag for a short AI-wide maintenance pause. This also suspends AI status, quota and history routes and requires separate approval for that outage. It does not prove a drain or provide a compatible rollback.

### Conditional maintenance sequence

1. Obtain the [existing operator's read-only Firebase Console baseline](#minimum-firebase-console-evidence). Verify the control record, Malaysia-day and overlapping UTC counters, and outstanding tickets, locks, leases and receipts. If the control record is missing, malformed or closed and no trusted generation-checked operator procedure is authorized, stop. Do not hand-edit the record. Pin a rollback version that retains shared accounting and classified AI and Saved Recipes recovery before any incompatible writes.
2. With separate approval, deploy a settings-only version of the current legacy Worker with the existing Discover flag disabled. The Worker composes Discover only at `VELORA_DISCOVER_AI=v1`. Keep the same endpoint and other bindings. Verify 100 percent convergence, absence of AI admissions at every ingress, and continuing authentication, Staff, inventory, Saved Recipes and Cook Now. Pre-pause handlers can still settle. Use original receipt, lock and lease evidence to prove they are gone or accounted for. A settings readback, expired lease or quiet app alone is insufficient. [Cloudflare Worker settings](https://developers.cloudflare.com/workers/configuration/environment-variables/) ? [Deployment versions](https://developers.cloudflare.com/workers/versions-and-deployments/)
3. Re-read quota and receipt evidence with Discover paused. Prefer the first Malaysia midnight after a proven legacy drain. If the UTC history is incomplete and the approved engine conservatively closes the opening day, preserve that behavior. Never reset or mirror counters to force a balance. After qualification and separate deployment approval, promote the verified integrated version at 100 percent with the approved settings. Verify version, bindings, quota and receipt compatibility before separately authorized acceptance.
4. Before incompatible writes, an abort can restore the prior known legacy version and flag only if evidence establishes that no incompatible state was written. After shared-quota or classified writes, use only a same-contract qualified rollback. The V23-I prompt-only backup lacks classified receipt handling. Pausing Discover on the same-contract Worker is incident containment, not a code rollback, and also pauses AI receipt observation. Preserve Firestore state, original receipts and client journals. [Cloudflare rollback limits](https://developers.cloudflare.com/workers/versions-and-deployments/rollbacks/)

### Simplification recommendations

| Component | Release recommendation and risk |
| --- | --- |
| Legacy bridge, counter mirroring and parallel rollout artifacts | Keep historical evidence and remove these from the active procedure. They add deployments and version skew. Mirroring cannot guarantee the Malaysia-day cap under the unchanged UTC writer. |
| Private project drain in `functions/runtime/admission-coordinator.mjs` and shared gates in `functions/backend/http-policy.mjs` and `functions/backend/durable-oauth.mjs` | Leave private drain invocation out of the runbook. No authorized caller is established and it can affect unrelated protected requests. Preserve active shared admission and OAuth safeguards. Dormant-code removal would require a separate dependency and recovery review. |
| `functions/runtime/wrangler.jsonc`, `functions/runtime/worker-entry.mjs` and `functions/backend/application.mjs` | Reuse the existing Discover flag for the proposed pause. It is a coarse control and AI recovery/status will be unavailable during the outage. The flag does not guarantee that old handlers have finished. |
| `functions/https/ai-http.mjs`, `functions/src/ai-quota.js`, `functions/src/secure-groq-handler.js` and `functions/src/saved-recipe-service.js` | Keep transactional admission, quota and fenced/classified receipt logic. Removing them to simplify deployment would weaken concurrency, workspace isolation or replay integrity. |

### Cleanup and stop point

Cleanup stays outside cutover. Only independently identified disposable fixtures with no live dependencies are candidates for a separate approved, backed-up deletion manifest. Preserve production usage records, admission control, tickets, locks, leases, receipts, classified Saved Recipes evidence, recipe history, membership and stock audit data, and SQLite recovery journals. Test workspace labels and expired leases are insufficient evidence for deletion. Cleanup cannot prove a drain or qualify rollback.

The immediate action is the authorized operator's timestamped redacted Firebase Console baseline. Then decide whether to approve a short pause that includes AI recovery endpoints. The maintenance plan remains blocked until drain evidence, valid shared-quota state and a compatible rollback are established. Keep production deferred if approved artifacts cannot supply that rollback.


## Consolidated Firebase evidence and deployment preparation

Keep the shared 20-attempt Malaysia-day quota, trusted admission and receipt recovery, workspace authorization, inventory security and Cook Now. FULL LOCK remains in effect for source, UI/UX, functionality and all 277 catalog images. Zero Trust, Access policies and additional operator infrastructure remain canceled. The legacy bridge, counter mirroring and private drain invocation stay retired from the active procedure.

### Manual Firebase baseline and limitations

User-reported manual Console evidence. Five workspace quota documents and seven user quota documents were inspected. Workspace and user admitted/issued totals each equal 26/26 across stored records. These are separate views over historical buckets, not a current daily allowance and not additive.

| Stored workspace UTC day | Admitted | Issued |
| --- | ---: | ---: |
| 20801 | 2 | 2 |
| 20800 | 1 | 1 |
| 20808 | 14 | 14 |
| 20793 | 7 | 7 |
| 20792 | 2 | 2 |

All seven user locks and three workspace locks were null. Two historical workspace locks showed numeric until values 1797180468112 and 1796542115150. Related request candidates matched visible ticket, workspace and fence prefixes and had matching lease timestamps. Their visible state was quarantined and outcome unknown. Full identifier equality was not independently verified. Preserve both locks and receipt evidence; no settlement or replay authorization follows from these observations.

The unexpired-ticket and live-lease queries returned zero results in the manual inspection. Exact query timestamps were not retained, so their results are neither fresh drain evidence nor proof that all accepted executions had finished. The operator did not locate the ai_admission_control collection. This is a user-supplied observation, not independent proof of document absence. No Firebase records were modified or deleted.

Production remains blocked. The manual readback did not locate ai_admission_control. The integrated REAL Worker fails closed for new admissions if its control record is absent. The trusted generation-checked setter exists locally, but no authorized production caller has been established. The existing Discover flag can pause AI after separate approval. A verified legacy drain and independent rollback compatible with shared quota and classified receipts are still required.

### Minimum deployment sequence and recovery

1. Ask the existing Console operator to open the exact ai_admission_control/current path in the default velora-73222 database and report found, missing or permission-denied, along with capture time. If found, record schemaVersion, generation and closed. Confirm exact ticket, workspace and fence equality privately for the two historical lock and receipt pairs; report only match, mismatch or unavailable, and keep their original states. Reuse the supplied inventory of records. Do not request another broad historical audit.
2. Stop if control is missing, malformed, inaccessible or closed without an existing authorized reopening procedure. functions/https/ai-http.mjs enables enforcement for REAL. In functions/src/ai-quota.js the missing control makes the new admission transaction return unavailable before quota charge, lease creation or dispatch; a valid closed control rejects new admission as workspace-busy. Issue is a separate path and may still create a ticket. Duplicate observation can recognize an existing receipt without acquiring a fresh dispatch capability. setAdmissionControl is a trusted server-library function with generation checks, not a deployed operator route. Startup and request code do not provision the document. Do not create or edit the document in Console.
3. Pin an independently qualified rollback version before any shared-quota or classified write. It must preserve the same Malaysia-day accounting and gate, legacy and classified AI receipt recovery, classified Saved Recipes replay and pending Cook Now recovery. The archived V23-I rollback lacks the classified contract, and the active UTC Worker is unsafe after incompatible writes. The verified integrated module is the candidate, not an independent rollback. No eligible version has been identified in the existing approved evidence. If there is no eligible version, keep production deferred.
4. Once control and rollback are qualified, request approval for a short AI-wide pause. The existing legacy Worker composes Discover only when VELORA_DISCOVER_AI is v1. An approved settings-only pause also suspends AI status, quota and history. Verify version convergence, that new legacy admissions have stopped on all ingress, and that Staff, Firebase Auth, inventory, Saved Recipes and Cook Now remain available. An already accepted legacy execution can continue after the settings change. Establish terminal accounting for pre-pause work, preserve unknown outcomes for original-receipt recovery, and never infer drain from expiry alone.
5. Obtain only the fresh post-pause evidence needed for cutover: timestamped unexpired-ticket and lease filters, any admitted, dispatched or quarantined exceptions, matching lock/receipt state, and the affected UTC and MYT quota overlap. Retain query bounds, counts and coverage; use stable pseudonyms and share no raw identifiers or secrets. Confirm there are no unaccounted-for legacy admissions or dispatches. Prefer a clean Malaysia midnight after verified closure; retain conservative quota behavior if overlap history is incomplete. If all gates and deployment approval pass, promote the integrated Worker at 100 percent without a mixed quota-writer rollout and verify version, bindings, quota and receipt behavior before separately approved acceptance.
6. If checks fail, keep Discover paused and preserve original receipts and SQLite journals. Restoring the legacy version is a pre-transition abort only when evidence proves no incompatible writes. After shared-quota or classified writes, use only the pinned same-contract version with separate approval. Pausing Discover is containment, not code rollback; AI receipt routes remain unavailable until the approved reopening. Never clear a lock, reset counters, delete receipts or replay an unknown operation to force cutover.


## Final AI admission control simplification review

PROPOSED, pending source approval. Remove the release Worker dependency on the separate ai_admission_control/current document and retire its unused generation-checked setter. Use the existing Discover feature flag for an explicitly approved AI-wide maintenance pause. Keep transactional quota, identity, workspace isolation, locks, dispatch fences, duplicate protection and receipt replay. This proposal supersedes the initializer recommendation only if approved and implemented. Current source still fails closed when the control document is missing. No Firebase edit or operator mechanism is needed for the proposed change.

Keep 20 attempts per workspace per Malaysia calendar day, all 277 catalog images, approved UI/UX, near-expiry and single-generation behavior, stock deduction and SQLite recovery. Zero Trust, Access, new infrastructure and paid services remain excluded.

### Design decision

The control document supplies a transactionally ordered pause for new admissions while status, quota, history and existing receipt observation continue. It is useful if the release requires an immediate AI-only write fence with those routes continuously available. It adds a mandatory Firestore dependency and an operator requirement. No supported production setter caller is known, and the active legacy Worker does not honor the document. The normal shared quota and concurrency safeguards use the workspace usage document, the ticket, the lease/fence and the receipt. They do not require a separate maintenance-control record. For this release, accept the narrower operational capability of the existing flag only if a temporary AI-wide outage is explicitly approved. A flag change creates no transaction boundary for old handlers, and it temporarily removes AI status, quota and history as well as generation. Old executions still need positive drain evidence. The flag is useful for maintenance and incident containment while receipts remain durable.

### Exact proposed source and verification scope

| Path | Proposed change |
| --- | --- |
| `functions/src/ai-quota.js` | Remove the control path constant, its parser and unused trusted setter, the enforcement option and the control read/check in admission. Remove the retired symbols from exports. Preserve the same transaction, canonical authority and request digest validation, expiry, lock/fence, counter, ticket and receipt reads and writes, and original replay and recovery behavior. |
| `functions/https/ai-http.mjs` | Remove only the REAL control-enforcement option from createAiQuota. Retain workspaceAttemptQuota, recoverOnIssue and requirePayloadDigest. |
| `functions/test/ai-quota.test.js` | Replace tests of the retired gate and setter with a shared-quota regression that proves eligible admission, concurrent rejection and replay without a control document. Keep existing Malaysia midnight, overlap, duplicate, lock and receipt assertions. |
| `functions/test/shared-application.test.mjs` | Remove synthetic control seeding and replace the gate-only closure fixture with an existing Worker composition regression for Discover disabled and unrelated protected routes available. Keep existing legacy and classified AI and Saved Recipes receipt assertions. |

Leave `functions/runtime/worker-entry.mjs`, Worker settings, Firestore Rules, receipt schemas, provider and Flutter source unchanged. Existing data, including any control record found later, stays untouched. No additional initialization, migration API or paid tooling is required by the proposed source change. Before calling it qualified, run the targeted quota, receipt and flag checks and the existing REAL Worker dry run.

### Deployment and rollback gate

First approve the four-path change. Before deployment approval, pin an independent approved rollback that can read and settle both legacy and classified AI and Saved Recipes receipts, preserve the shared counter and recover Cook Now operations. There is no such qualified version in current evidence. The archived V23-I rollback lacks the classified contracts. A copy of the candidate cannot undo a code regression. The current gate-aware module cannot serve as a functioning AI fallback if the control document remains absent. No legacy UTC rollback is allowed after shared-quota or incompatible classified writes.

If the rollback and the outage are separately approved, use a settings-only Discover pause on legacy, verify complete traffic convergence and drain already accepted work, then obtain only fresh overlap and unresolved-lock/receipt evidence. Preserve the conservative opening-day quota if old overlap data is incomplete. Promote the simplified candidate at 100 percent only after the gates pass, then verify bindings, quota and original receipt readback before separate live acceptance. If a post-promotion check fails, pause Discover for containment and use only the qualified same-contract rollback with explicit approval. Preserve original operation identities and all data. No manual resets, receipt deletion or uncertain request replay. If a compatible rollback or verifiable legacy drain cannot be established, defer production.


## Implemented AI admission control simplification

- REMOVE the mandatory ai_admission_control/current read, the transactional maintenance check and the unused generation-checked setter. The REAL Worker no longer requires document initialization.
- REPLACE that maintenance mechanism with the existing VELORA_DISCOVER_AI flag. A separately approved pause also suspends AI status, quota and history. It does not drain previously accepted requests.
- KEEP 20 shared attempts per workspace per Malaysia calendar day, canonical identity and authority, ticket and payload binding, atomic admission, workspace leases, dispatch fences, duplicate prevention and original-receipt recovery.
- LOCK the existing UI/UX, 277 catalog images, dependencies, Saved Recipes, Cool Now, stock deduction, SQLite recovery and accepted APKs. Keep Zero Trust, Access and additional operator infrastructure canceled.

Scope was functions/src/ai-quota.js, functions/https/ai-http.mjs, functions/test/ai-quota.test.js and functions/test/shared-application.test.mjs.

OFFLINE PASS. Consumer trace found only the approved runtime and test consumers. Fifty-eight targeted Node tests passed. REAL fake-runtime tests admitted and recovered an AI result without the control document. During the Discover pause, issue, generate, status, quota and history returned 404 without provider or data calls, and the Staff route remained usable. Workspace concurrency charged only once and duplicate receipt observation made no additional writes. Wrangler 4.100.0 REAL dry run passed. Module SHA-256 `29B03B7A9374D062D0773D3C9B0DD8719131FD09F39C2B29C5EEAE8A966031F5`. No Worker upload or production mutation occurred.

The earlier requirement to initialize or reopen the Firestore control document is superseded for this candidate. Remaining gates are explicit approval for a temporary AI-wide outage, fresh scoped post-pause proof of a legacy drain and quota/receipt reconciliation, and an independently qualified rollback compatible with shared quota and classified AI and Saved Recipes receipts. The UTC Worker and archived pre-classification candidate remain unsafe after incompatible writes. A same-code copy or a paused version provides no independent code rollback. Keep original receipts and SQLite evidence, and do not replay unresolved operations. Use the documented maintenance sequence with the initialization prerequisite removed. Final physical APK acceptance and GitHub synchronization remain pending.

For local rollback, restore only the four scoped files and any documentation changes from `C:/Users/23000/AppData/Local/Temp/velora-final-ai-99f8a680-f700-457e-940d-af5433410bed/main-integration-16eca1e/shared-quota-integration/catalog-expansion/remaining-resolution/admission-simplification/before` after checking `before-sha256.json`. That restores the existing integrated worktree, including its old mandatory gate. It does not qualify the restored source for production rollback. In a future cutover, keep Discover paused upon failure and restore production traffic only to a separately verified compatible version.


## Approved production deployment stop point

Production deployment was approved subject to prerequisites. Execution stopped before Discover maintenance because no independently retained rollback was qualified for shared Malaysia-day quota and classified AI and Saved Recipes receipts. The current reviewed candidate remains offline-qualified. GitHub synchronization remains on hold through final APK physical acceptance.

Cloudflare readback at 2026-12-22 08:26:26 UTC confirmed rest-api deployment b8e9dfd0-b2ad-4eb2-a6b2-8ee21721fcfc at 100 percent on version 1c72699d-347b-4e7b-85ce-eb83314f1596 (version 55). Discover and Saved Recipes remain v1, Cook Now remains production, and the Firebase project remains velora-73222. The Durable Object, Google token-source service, and Groq and Brevo binding names were confirmed. The latest 15 versions listed in the readback were version 55 and earlier. No newly deployed compatible rollback was identified. This was control-plane evidence. No application route was called.

### Rollback qualification outcome

| Retained artifact | Result |
| --- | --- |
| Active legacy version 1c72699d-347b-4e7b-85ce-eb83314f1596 | Ineligible after shared-quota or classified writes. |
| Archived V23-I rollback bundle | SHA-256 B8417C66BA8F3F4161C050A8C8D2A70D9DA0E993E824CFEBBC756EAE4DAC632B matched. It has Malaysia quota but lacks classified AI and Saved Recipes receipt support. |
| Prior integrated dry-run bundle | SHA-256 426A92AAFB22332178E8E0FF81DB37420DDF1DE2FD473649984054D9A5F2AA09 matched. It includes shared quota and classified recovery but enables the mandatory production admission-control document check. The manual operator did not find the control collection, no authorized setter exists, and this bundle has no qualified deployed rollback version. |
| Approved simplified bundle | SHA-256 29B03B7A9374D062D0773D3C9B0DD8719131FD09F39C2B29C5EEAE8A966031F5 matched. Reused 58 focused Node passes and REAL dry-run evidence. This is the candidate, not an independent rollback. |

Identify and provide the version ID or immutable source and bundle provenance of an independent approved rollback with shared quota, classified AI and Saved Recipes receipts, and viable live configuration. If none exists, defer production. Once it is qualified, follow the approved existing Discover-flag maintenance sequence. Prove convergence and drain, collect fresh quota and receipt reconciliation, preserve quarantined records, then promote and verify before reopening Discover. No maintenance, upload, deployment, live generation or Firebase mutation occurred in this batch. V27 production build remains on hold pending backend qualification. The V22 download discrepancy remains unresolved.


## Final deployment forward recovery review

PROPOSED, pending explicit approval. Replace the independent compatible rollback prerequisite with controlled forward recovery. Keep the simplified Worker, shared Malaysia-day quota and classified receipt contracts. After incompatible writes, never restore the legacy UTC producer. This changes the recovery decision only. It does not approve a production action or relax the legacy-drain gate.

The existing Discover flag contains new AI traffic after settings convergence. It also suspends AI status, quota and recipe history. Already accepted requests still need to settle. The flag cannot contain shared authentication, Worker startup, routing, inventory, Cook Now or other non-AI defects. A configuration-only fault can be recovered by restoring known-good settings on the same compatible Worker when that path is available. A code fault needs a focused compatible correction and a new deployment. There is no immediate code rollback or guaranteed restoration time for shared-route faults after incompatible writes. Proceed only if the release owner accepts that outage risk and a named operator can deliver, verify and deploy an authorized fix. Otherwise defer.

The approved bundle hash is `29B03B7A9374D062D0773D3C9B0DD8719131FD09F39C2B29C5EEAE8A966031F5`. The locally retained, read-only snapshot `C:/Users/23000/AppData/Local/Temp/velora-final-ai-99f8a680-f700-457e-940d-af5433410bed/main-integration-16eca1e/shared-quota-integration/catalog-expansion/remaining-resolution/admission-simplification/forward-recovery-candidate-29b03b7a9374.zip` has SHA-256 `2662D912BC46AD3630C7A2876639ABD740774AA544171AC26E6141BC0A79E376`. It contains the bundle, source map, 48 repository modules matched to the bundle's embedded sources after newline normalization, the production configuration and existing Wrangler dependency manifests. Its manifest records the prior production readback. The ZIP is hash-pinned local evidence, not a deployed version or a storage immutability guarantee. The last verified production Worker was `1c72699d-347b-4e7b-85ce-eb83314f1596` under deployment `b8e9dfd0-b2ad-4eb2-a6b2-8ee21721fcfc` at 100 percent. No new live readback was needed for this review.

### Conditional forward-recovery cutover

1. Obtain explicit acceptance of forward recovery and the non-AI outage risk. Name the Cloudflare and Firebase Console operators and the maintainer authorized to deliver a narrowly scoped compatible fix. Pin the candidate snapshot, baseline deployment and existing bindings. Confirm the operator can apply the existing Discover setting and produce authoritative drain evidence. No Firestore control document initialization is needed.
2. On the legacy Worker, apply the approved Discover maintenance pause. Verify 100 percent convergence and that new AI requests cannot reach the legacy writer. Account for accepted executions against tickets, locks, leases and receipts. Obtain fresh timestamped, redacted evidence and reconcile the overlapping UTC and Malaysia-day quota fields. Preserve historical quarantined and unknown outcomes and original SQLite records. An expired lease or empty query alone does not prove drain. Stop if convergence or reconciliation is incomplete.
3. Promote the verified integrated Worker at 100 percent with Discover still paused. Preserve production bindings and verify startup, authentication and read-only behavior of unaffected routes before opening Discover. Classified Saved Recipes writes can occur while AI is paused; the pause alone is not proof that legacy rollback remains safe. A pre-transition abort to legacy is allowed only with positive evidence that no shared-quota or incompatible classified writes occurred.
4. After the paused candidate passes readback, enable Discover using the existing production flag. Confirm convergence, shared quota readback and supported receipt observation without a live Groq call. Reuse offline classified generation evidence. Any later live and physical acceptance remains separately scoped.
5. For an AI failure, pause Discover and verify convergence. Keep original quota counters, classified recipes, tickets, receipts, journals and audits. Fix only the confirmed defect in the retained compatible implementation under an approved repair. Run targeted verification and the existing dry run. Deploy the corrected compatible Worker while paused, verify version, bindings, quota, receipt recovery and unrelated routes, then reopen under approval. If shared-route failures cannot be resolved by restoring known-good settings on the compatible Worker, maintain an incident hold and prioritize an authorized compatible fix. Do not restore the legacy version or use data resets as recovery.


## Approved controlled forward recovery deployment hold

The release owner approved controlled forward recovery in place of the independent rollback prerequisite and accepted the temporary AI outage and shared-route repair delay risk. Conditional production deployment is approved. Never restore the legacy UTC Worker after incompatible writes.

Execution stopped before the Discover maintenance flag change. The supplied deployment operator and repair maintainer values are placeholders. The actual authorized roles were not identified. The named operator must also confirm access to authoritative evidence for the legacy drain and quota and receipt reconciliation. Do not initiate the outage while those prerequisites are unresolved.

The retained source snapshot still matches SHA-256 2662D912BC46AD3630C7A2876639ABD740774AA544171AC26E6141BC0A79E376. The approved module still matches SHA-256 29B03B7A9374D062D0773D3C9B0DD8719131FD09F39C2B29C5EEAE8A966031F5. Reused 58 focused test passes and the prior REAL dry run. No tests were rerun. The last verified production readback remains version 1c72699d-347b-4e7b-85ce-eb83314f1596 at 100 percent with Discover enabled. No new readback, maintenance change, Worker upload, deployment or Firebase mutation was made in this batch.

Supply the actual authorized deployment operator and repair maintainer names and identify who can provide the fresh read-only Firebase and legacy drain evidence. Once prerequisites are established, follow the approved forward-recovery sequence. Pause legacy Discover, verify convergence and drain, reconcile quota and receipts, deploy paused, verify unaffected routes, then restore Discover. Keep all original receipts, historical quarantine and recovery journals. V27 production APK readiness remains on hold until deployed Worker verification. No GitHub synchronization or APK build occurred.


## Named operator and free-tier deployment preflight

ARIFF SOFIYULLAH BIN AZIZAN is the sole deployment operator, repair maintainer and Firebase evidence operator. Controlled forward recovery and the temporary Discover outage are approved. Independent rollback is no longer a prerequisite. Stay within existing free-tier services and existing credentials. No paid service, new account, upgrade or operator infrastructure is authorized.

Wrangler 4.100.0 reported an authenticated session and Worker and Worker Scripts write scopes. Cloudflare read-only metadata confirmed rest-api deployment b8e9dfd0-b2ad-4e2b-a6b2-8ee21721fcfc at 100 percent on version 1c72699d-347b-4e7b-85ce-eb83314f1596, with Discover v1. Persisted invocation logs were enabled with sampling configured at 1. A bounded, non-persisting observability query for rest-api was accepted. This proves query access and configuration, not complete execution accounting or drain. No Firestore read connector is available in this session. The earlier manual Console evidence supports prior developer read access but lacks current timestamped drain and reconciliation evidence.

Production remains on hold before the settings change until the named developer confirms that their authorized Firebase Console session is available for a coordinated fresh readback. Do not start an outage without that handoff. No further maintenance or forward-recovery approval is required. If existing access requires payment or a plan upgrade, stop. Preserve the historical quarantined requests.

### Missing evidence only

Confirm that the existing Firebase Console account can open `velora-73222` > Firestore Database > Data > `(default)` and that the operator is available for the maintenance readback. The retired admission-control document does not need inspection or creation. Reuse the historical counts as baseline context.

After Discover pause convergence, record the closure and capture timestamps in UTC and MYT. For `ai_generation_tickets` use numeric `expiresAt > asOfMs`, plus separate equality queries for `admitted`, `dispatched` and `quarantined`. For `ai_generation_requests` use numeric `leaseUntil > asOfMs` and the same three state queries. For the two UTC days overlapping the cutover MYT day, bound recent receipts with `admittedAt >= startMs` and `admittedAt < endMs`, and inspect only the corresponding `ai_usage_workspaces` day/counter fields and locks. Read `ai_usage_users` only for affected actors if needed to reconcile legacy counters. Privately pair every unresolved lock, ticket and receipt using full identifiers, including the two historical quarantined candidates. Share query bounds and counts, pagination coverage and pseudonymized exceptions with lease time, state and outcome. Do not share raw identifiers, fences, tokens, digests or receipt payloads. See the [existing Console filter details](#minimum-firebase-console-evidence).

Use existing Cloudflare invocation evidence across the pre-pause and convergence interval to account for accepted legacy executions alongside Firestore receipts. Verify route and deployment identity and check for incomplete, sampled, truncated or uncorrelatable evidence. Zero current requests or expired leases alone do not prove a drain. If the operator cannot establish that no legacy execution can still admit work or account for unresolved evidence safely, stop before promotion. Keep all quarantined records. No maintenance, upload, deployment, provider calls or Firebase mutations occurred in this review.

V27 production APK readiness stays on hold through deployed Worker verification. The approved snapshot, 58 focused passes and REAL dry-run evidence were reused without reruns. GitHub synchronization remains on hold through physical APK acceptance.


## Production cutover maintenance checkpoint

Production `rest-api` is paused for Discover under deployment `f8a5f568-0069-4f0f-aae0-afdee19adfd0`, created 2026-12-22 08:48:33 UTC (16:48:33 MYT). The Cloudflare control plane reported 100 percent traffic on paused legacy version `6a88143b-c1e8-4f79-927b-feefc356c623`. Existing Wrangler authorization applied the same `VELORA_DISCOVER_AI` binding as a temporary secret-text override with value `off`. The other 17 bindings and runtime configuration matched the previous version. The original legacy version `1c72699d-347b-4e7b-85ce-eb83314f1596` is retained. No paid capability was enabled.

The production AI issue, generate, status, quota and recipe history probes returned 404 during maintenance. Unsigned Staff list, Cook Now and Saved Recipes probes returned 401. These verify the maintenance and authentication gates on the tested ingress. Authenticated functional verification remains pending. The bounded Cloudflare query on the primary ingress returned only the paused 404 issue and generate probes in its cutover interval. Cloudflare telemetry and historical Firebase aggregates leave drain and quota reconciliation unresolved.

The authorized operator confirmed Firestore Console access. Fresh timestamped readback is pending for tickets, leases, active receipt states, overlapping workspace quota, and the two historical quarantined locks. Preserve the historical records. See the minimum Firebase Console evidence in docs/ARCHITECTURE.md. Keep Discover paused and the compatible candidate unpromoted until drain and quota reconciliation are established. The 58 focused tests, REAL dry run, approved bundle SHA-256 `29B03B7A9374D062D0773D3C9B0DD8719131FD09F39C2B29C5EEAE8A966031F5` and retained snapshot remain the release evidence. No candidate upload, Firebase mutation, Groq call or GitHub synchronization occurred in this checkpoint.

After the evidence gate passes, deploy the compatible Worker with Discover paused. Verify traffic convergence, bindings, authenticated protected routes and contract evidence before reopening. For a subsequent AI fault, pause Discover and preserve all quota, classified recipes, receipts and recovery records. Deploy a verified compatible correction while paused and reopen after verification. Shared-route faults require compatible configuration recovery or a corrective deployment. Never restore the legacy UTC contract after incompatible writes. V27 APK readiness remains on hold. Preserve V23?V26 APKs and the unresolved V22 location discrepancy.


## Consolidated Firebase cutover evidence

Operator-reported Console inspection covered all five workspace usage documents. Each showed schemaVersion 1 and neither Malaysia-day field was visible.

| Workspace | Stored UTC day | Admitted | Issued | Successful reported | Lock |
| --- | ---: | ---: | ---: | ---: | --- |
| W1 | 20801 | 2 | 2 | ? | Null |
| W2 | 20800 | 1 | 1 | ? | Expired, until 1797180468112 |
| W3 | 20808 | 14 | 14 | 10 | Null |
| W4 | 20793 | 7 | 7 | ? | Expired, until 1796542115150 |
| W5 | 20792 | 2 | 2 | ? | Null |

The stored totals are 26 admitted and 26 issued across multiple UTC days. The earlier seven user documents showed the same aggregate totals and null user locks. The two historical candidate receipts are quarantined with unknown outcomes and matching visible prefixes and lease times. Full identifier matching and capture time remain unverified. Preserve both records. Earlier zero-result expiry queries lack a capture timestamp. The retired admission-control document needs no further check or initialization.

Keep Discover paused and promotion on hold. Reuse the workspace inspection and prior authentication-gate and invocation evidence. Obtain only the following missing readback from Firestore Database > Data > (default) in velora-73222:

1. Record one UTC/MYT capture time and its epoch milliseconds. In ai_generation_tickets query numeric expiresAt greater than capture time and report counts by state, including issued. In ai_generation_requests query numeric leaseUntil greater than capture time, and separately query state equal to admitted and dispatched to catch expired unresolved work. Report counts, pagination coverage and pseudonymized exceptions. Privately verify the full ticket, workspace and fence matches for the two historical quarantined candidates and report match or mismatch only. If a query or identifier cannot be verified, record that limitation.
2. In ai_generation_requests read numeric admittedAt from 1797811200000 inclusive to 1797984000000 exclusive, covering UTC buckets 20808 and 20809. Include any admissions at or after pause time 1797929313030, including later admissions if the capture is outside that window. Summarize by affected workspace and UTC bucket, and separately count the Malaysia-day slice from 1797868800000 inclusive to 1797955200000 exclusive. Include states and outcomes for unresolved exceptions. Compare receipts representing actual admissions with the stored counters where comparable and explain missing history. Only inspect individual workspace or user records if a new affected workspace, unexpected later write or mismatch requires follow-up. Keep raw identifiers and payloads private.

For W3, if the supplied day-20808 document is still applicable and the candidate opens in Malaysia day 20809, existing source carries the 14 legacy admissions into that day's budget and reports six attempts remaining. The receipt slice is evidence for reconciliation. It does not override the conservative source calculation. For a legacy document whose UTC day equals the current Malaysia day, the existing source closes capacity for that day. Apply the rule to the actual opening time and evidence. No counter edits or resets are authorized.

The compatible Worker remains unpromoted and V27 readiness remains on hold. Once drain and quota reconciliation pass, follow the approved paused promotion, protected-route verification and reopening sequence. After incompatible writes, use controlled forward recovery and preserve all historical records. Keep the free-tier restriction, FULL LOCK, V23?V26 APK preservation and the unresolved V22 location discrepancy.


## Timestamped Firebase cutover reconciliation

The authorized operator reported a Firebase Console capture at 2026-12-22 18:04:40 MYT, epoch 1797933880625 (10:04:40.625 UTC). Reported counts were zero unexpired tickets, zero unexpired leases, zero admitted requests, zero dispatched requests and zero post-maintenance admissions. There were 14 visible receipts across UTC buckets 20808 and 20809, with 13 in the precise Malaysia-day window. W3 showed UTC day 20808, 14 admitted, 14 issued, 10 successful and no lock. The two historical quarantined candidates have matching visible prefixes and lease timestamps with unknown outcomes. Full identifier equality remains unverified. The earlier inspection across five workspace documents and seven user documents remains historical context.

Independent checks confirmed the epoch conversion and current candidate quota logic. A bounded Cloudflare invocation read from 1797927513030 through the capture returned one event on each of the primary issue and generate paths, both HTTP 404 on paused legacy version 6a88143b-c1e8-4f79-927b-feefc356c623. This corroborates the maintenance probes for the checked ingress and interval. Firestore counts and receipt identity were operator-reported. No direct Firestore read was performed.

Three parts of the same operator evidence check remain. Confirm that the reported zero expiry results used numeric expiresAt and leaseUntil greater than 1797933880625, and that admitted and dispatched were separate unbounded state queries in ai_generation_requests. Confirm that numeric admittedAt covered [1797811200000, 1797984000000), with a Malaysia-day slice [1797868800000, 1797955200000), and that the post-maintenance check covered [1797929313030, 1797933880625] with no truncation or omitted pages. Report the receipt counts by pseudonymized cafeId and UTC day, including the Malaysia-day subset. Compare the two historical locks privately with their receipt and ticket records using the full ticketId, workspace identity, fence and lease timestamp. Return match or mismatch per lock and flag any unexpected active work. Do not send identifiers or payloads. Reuse the reported results wherever the filters and complete result coverage can be confirmed.

Count similarity alone cannot assign the 14 receipts to W3 and UTC day 20808. If that attribution is confirmed, the subset of 13 can coexist with the 14-count legacy bucket. The existing conservative carryover uses the stored legacy admitted count if that is the previous UTC bucket for the actual Malaysia opening day. For W3 during Malaysia day 20809 this would leave six of 20 attempts. A same-number legacy day without Malaysia counters closes capacity for that day. Apply the rule against the opening time and confirmed records. Do not edit or reset quota.

Promotion remains blocked on the evidence confirmation above. Keep Discover paused, preserve all records, and recheck pause convergence at promotion. Use controlled forward recovery after incompatible writes. No promotion, production data mutation, paid services, APK build or GitHub synchronization occurred. V27 remains on hold.


## W3 settlement and legacy drain follow-up

The authorized Firebase operator confirmed full ticket IDs, workspace identities, lock and request fences, and lease timestamps match for W2 and W4. Both associated requests and tickets are quarantined and expired. This resolves the historical association check on operator evidence. Preserve the records and their original outcomes.

The operator attributed 14 visible receipts to W3, 13 within the Malaysia-day window, and reported nine successful receipts. W3's legacy UTC bucket 20808 contains 14 admitted, 14 issued, 10 successful and a null lock. The 14 admitted and 14 visible receipts agree in total. Confirm per-UTC-day attribution before treating the receipt count as a bucket match. The Malaysia-day slice and legacy UTC bucket have different boundaries. In Malaysia day 20809 the unchanged candidate conservatively carries the stored 14 admissions and leaves six of 20 attempts when that W3 record applies.

Source review found that legacy successful usage sums persisted recipe results, not receipt documents marked success. functions/src/ai-quota.js permits settlement of up to three results for a completed success or quarantined partial-unknown receipt. functions/src/secure-groq-handler.js passes the persisted summary count into settlement and writes resultSummary in the transaction. Nine success receipts can therefore produce a successful counter of ten, but the actual cause is unverified. The minimum readback is the aggregate resultSummary.count for W3 receipts admitted in UTC bucket 20808, with separate success and partial-unknown totals and counts of missing summaries. Confirm the number of W3 receipts in each overlapping UTC bucket and the Malaysia-day subset. Share aggregates only. No counter edits are authorized.

Cloudflare independently confirmed the same maintenance deployment f8a5f568-0069-4f0f-aae0-afdee19adfd0 at 100 percent on paused legacy version 6a88143b-c1e8-4f79-927b-feefc356c623. The bounded primary-ingress invocation read returned zero issue and generate events from the operator capture epoch 1797933880625 through 1797935113748. This corroborates maintenance continuity on the inspected ingress. The operator-reported zero outstanding and post-maintenance counts are reused. Exact Firestore filter and pagination confirmation has not yet been supplied. Confirm the previous numeric expiry, state and receipt filters and complete result coverage from existing query views if available. See the preceding reconciliation checkpoint for exact bounds.

Promotion and V27 readiness remain on hold pending that Console confirmation and W3 settlement reconciliation. Keep Discover paused. Once the evidence passes, use the approved paused promotion and verification sequence, with controlled forward recovery after incompatible writes. No promotion, reopening, Firebase mutation, source change, billing change, APK build or GitHub synchronization occurred.


## Final W3 receipt reconciliation and promotion gate

The operator reported these findings from existing Firebase Console screenshots. W3 has 14 visible receipts in UTC day 20808 and zero in 20809. Thirteen fall in Malaysia day 20809. All 14 show one provider call. Nine success receipts contain ten persisted recipes, one with resultSummary.count of two and eight with a count of one. Five invalid-output receipts have no resultSummary and there are zero partial-unknown receipts. This reconciles the reported W3 legacy counters of 14 admitted and 10 successful. The 14 issued counter is the separate legacy ticket count. W2 and W4 historical quarantine matching is complete on operator evidence. Preserve all records.

These are operator-reported screenshot findings. The screenshots themselves were not supplied for independent inspection in this handoff. The separate drain counts remain operator-reported. Reuse the independently verified Cloudflare maintenance deployment and bounded invocation telemetry already recorded. Its last verified paused legacy version was 6a88143b-c1e8-4f79-927b-feefc356c623 at 100 percent and the telemetry window after the Console capture through epoch 1797935113748 had zero issue or generate events on the inspected primary ingress.

The only outstanding Console evidence is operator confirmation of the exact filters and complete result coverage for the already reported queries. Confirm numeric expiresAt and leaseUntil greater than 1797933880625, separate admitted and dispatched state queries without an expiry restriction, the numeric admittedAt receipt window [1797811200000, 1797984000000), the Malaysia-day subset [1797868800000, 1797955200000), and post-pause coverage from 1797929313030 through 1797933880625. Confirm that all results were covered with no omitted pages or truncation. Reuse existing query views and screenshots where possible. No additional receipt or historical lock investigation is needed. If any query coverage is incomplete, identify only that gap.

Promotion remains on hold pending this evidence. Keep Discover paused and recheck maintenance convergence before the approved paused promotion sequence. Apply the existing shared 20-attempt Malaysia-day rule at the actual opening time. Preserve controlled forward recovery, security, SQLite recovery, source, assets and FULL LOCK. No production, billing, APK or GitHub action occurred. V27 remains on hold.


## Final release execution handoff

The release remains at the paused production evidence gate. Reuse the reconciled W3 quota, matched W2 and W4 quarantine, 58 focused test passes, REAL dry run and previous Cloudflare maintenance readback. The current session has no authorized direct Firestore query path. The remaining operator action is a single confirmation of the exact filters and complete result coverage in the preceding checkpoint. No counters, receipts or historical locks need another audit.

After the evidence gate passes, recheck Cloudflare maintenance convergence, promote the hash-pinned compatible Worker while paused, and verify production version, bindings, authentication, workspace isolation, unaffected routes, shared quota and receipt recovery. Verify the classified single-recipe contract, naming, classification, photo matching, Smart Cache and eight-recipe retention with existing offline evidence and supported non-consuming production checks. Record any behavior requiring separate live or physical acceptance. Restore Discover only after the required checks pass. After incompatible writes, contain AI failures with the Discover flag and deploy a verified compatible correction while preserving all recovery records.

V27 build requires production qualification and explicit build authorization. Preserve previous APKs, including the open V22 location discrepancy. Once authorized, verify package, version, signature and SHA-256. GitHub synchronization remains on hold until smartphone and tablet acceptance and final APK approval. This checkpoint made documentation updates only.


## Minimal release drain evidence decision

Keep completed W3 quota reconciliation, W2 and W4 historical quarantine matching, the retained bundle, 58 focused passes, REAL dry run and prior Cloudflare evidence. Retire repeat workspace and user counter inspection, historical lock matching, the broad overlapping receipt read and separate ticket expiry review for the same continuous maintenance window. Prior Firestore drain counts remain operator-reported with unconfirmed query coverage.

Do not waive the drain gate entirely. Controlled forward recovery addresses defects after promotion and cannot undo a late legacy write against the previous quota and receipt contract. Cloudflare convergence and bounded logs support maintenance but do not account for every accepted invocation's final state. Ticket and lease expiry by themselves do not prove durable settlement.

For the same uninterrupted pause, obtain one read-only drain confirmation in velora-73222, default Firestore, ai_generation_requests. Confirm complete results for separate state equality queries for admitted and dispatched without expiry filters, and a numeric admittedAt lower bound of 1797929313030 inclusive with coverage through the capture. Record the capture time, counts, and whether the result sets were complete. Reuse existing Console results if they document those bounds and coverage. If a result is nonzero, reconcile only that exception. Recheck maintenance convergence before promotion. If pause continuity cannot be confirmed, reassess the affected cutover interval.

If the targeted drain readback passes, promote the verified compatible Worker while Discover is paused, verify traffic, bindings, protected routes, quota and receipt recovery, then reopen. After incompatible writes, preserve all data and use compatible forward recovery. Keep Discover paused while the drain gate remains unresolved. V27 and GitHub remain on hold under the existing release and physical acceptance requirements. Only documentation changed in this review.


## Compatible Worker promoted with Discover paused

The operator confirmed three separately executed read-only Firestore queries in ai_generation_requests. The exact string filters were state equal to admitted and state equal to dispatched. The numeric filter was admittedAt greater than or equal to 1797929313030. Each used limit 100 without other conditions and returned zero matches with no pagination. The screenshots were captured on 22 December 2026 after the earlier 18:04:40 MYT readback. The exact time was not recorded. This is operator evidence, distinct from the earlier timestamp and the independent Cloudflare checks. Reused reconciled W3 usage and W2 and W4 quarantine evidence without another Firebase audit.

Cloudflare independently showed continuous maintenance on the prior paused legacy version at 10:33:58 UTC. A bounded primary-ingress telemetry query from the earlier Firebase capture through 10:34:11 UTC returned zero issue and generate invocations. The retained archive matched SHA-256 2662D912BC46AD3630C7A2876639ABD740774AA544171AC26E6141BC0A79E376 and the exact uploaded module matched SHA-256 29B03B7A9374D062D0773D3C9B0DD8719131FD09F39C2B29C5EEAE8A966031F5. Reused the 58 focused passes and REAL dry run.

Existing Wrangler tooling uploaded and deployed compatible rest-api version 46b9f762-b168-494b-af74-3d1a772e4c3a. Independent readback confirmed 100 percent traffic on deployment aa73d7ec-54bc-4237-9047-21ee1e0cc42e, created 2026-12-22 10:35:33.721689 UTC. The existing Discover flag was verified off. The other 17 bindings and runtime settings matched the paused legacy version. Unsigned issue, generate, status, quota and recipe history returned 404. Unsigned Staff list, Cook Now stock-out, Saved Recipes list and Saved Recipes reconcile returned 401. These establish route gates. Authenticated acceptance, live shared-quota and receipt observation, and targeted AI behavior remain pending.

Keep Discover paused until authenticated protected-route checks pass and the existing release checks can proceed. Then verify the enabled compatible configuration and quota and recovery readback without consuming live provider quota as part of deployment verification. Preserve all data. Use controlled forward recovery, including the retained paused compatible version for containment where applicable and a verified compatible correction for defects. Never restore the legacy UTC contract after incompatible writes. V27 build is explicitly authorized after successful production qualification and has not started. GitHub remains on hold until physical smartphone and tablet acceptance and final APK approval. No Firebase mutation, Groq call, billing change, APK build or GitHub operation occurred during this checkpoint.


## Discover reopened on the compatible Worker

The operator reported six authenticated V26 checks passed for Owner, Staff, workspace, inventory, Team Management and Saved Recipes. Reopened Discover using the same hash-verified bundle and VELORA_DISCOVER_AI v1. The other 17 bindings and runtime configuration matched the paused compatible version. Cloudflare confirmed 100 percent traffic on rest-api version dbbfa7fb-841e-4235-b06f-cc41f41a914e under deployment fb3af81d-cb9d-43f7-86f5-b85103a3792c, created 2026-12-22 10:39:57.060365 UTC.

Unsigned issue, generate and quota returned 401. The first status and history probes returned 404 shortly after promotion and subsequent classified-header probes returned 401. These observations confirm the later unauthenticated gate on the checked ingress. They do not verify an authenticated receipt or quota payload. Existing focused tests and the REAL dry run were reused.

The operator's V26 screenshot description includes a cached recipe and an unknown request outcome. Existing client code restores cached recipes separately from handling an unknown outcome. The screenshot alone cannot tie the message to a historical receipt or demonstrate an active issue. No generation, ticket issue or retry was made with credentials in this batch. Await same-workspace V26 read-only quota and UI observation and original receipt status if available. Do not replay the original request. Targeted live recipe acceptance remains pending.

V27 build is approved after production qualification and has not started. Keep prior APKs, source, assets, locked functionality and all recovery records. The paused compatible version 46b9f762-b168-494b-af74-3d1a772e4c3a is the known containment version for this release. Use it to close Discover if an AI defect requires containment and use a verified compatible correction for recovery. Do not restore the legacy UTC writer after incompatible writes. No Firebase edits, quota resets, live Groq calls, billing changes, APK build or GitHub operations occurred. GitHub remains on hold through physical acceptance and final APK approval.


## Discover validation and successful-generation quota repair

Cloudflare production invocation evidence on enabled version dbbfa7fb-841e-4235-b06f-cc41f41a914e confirmed two HTTP 422 generation failures after the provider response reached recipe validation. The rejection categories were ingredient-classification and recipe-recommendation, each followed by no-valid-recipes and data-loss. A separate HTTP 200 reported provider-empty and does not demonstrate a generated recipe. Raw provider payloads were not inspected. The provider prompt example omitted classification and locale-required baseServings. The repair includes the exact variant fields, requires explicit arrays and a concise recommendation, and normalizes recommendation line breaks before strict validation. Ingredient, stock, expiry, classification and dish checks remain enforced.

The existing workspace usage document now stores malaysiaSuccessful separately from malaysiaAttempts. The same authorized snapshot transaction commits the recipe history, receipt result summary and successful-generation increment. A persisted nonempty result counts once per generation. Failed or empty results, status recovery and cache reuse do not increment it. The user-visible limit is 20 successful generations per workspace per Malaysia day. Owner and Staff share the same workspace value. Existing 20 provider-attempt ceiling, issuance limits, lock, receipt and dispatch safeguards are retained. The provider safeguard can stop issuing even with positive visible successful quota. No production counters were rewritten. For old-format usage in the same window the code retains conservative carryover. Schedule activation at Malaysia midnight after pausing and draining the preceding writer to avoid presenting historical attempts as successes on the first live day. No quota reset or migration is required.

The integrated Flutter transport keeps the original bound ticket eligible for status-only recovery beyond its former client cutoff, leaving expiry decisions to the server. It does not redispatch generation. Existing V26 still uses its installed client recovery behavior. Historical unknown state has not been linked to a particular receipt. Repaired runtime success, shared quota and receipt recovery still require production qualification. Preserve Smart Cache, eight-recipe retention, photo catalogs, Cook Now, Stock Deduction, SQLite recovery and all unrelated locked behavior.

Changed existing source in functions/src/ai-quota.js, functions/src/secure-groq-handler.js, functions/src/recipe-validation.js and lib/services/secure_ai_https_transport.dart, plus focused assertions in functions/test/ai-quota.test.js, functions/test/shared-application.test.mjs and functions/test/secure-groq-handler.test.js. The three Node suites passed 355 tests and the focused classified recovery rerun passed. The two focused Flutter AI transport and service suites passed all 137 tests, including the existing 181-second no-replay cooldown test. The existing REAL dry run completed with bundle SHA-256 8D229E65BA03A45E40CFB669AE90B44B9B3F14CDFF490AE8A68159903E9BE33D. No Worker was uploaded or deployed in this repair checkpoint. Obtain production change approval after reporting readiness, then pause with the retained compatible paused Worker, verify drain, promote the repaired bundle paused, verify and reopen under controlled forward recovery. V27 still follows production acceptance. No Firebase mutation, live Groq call, quota reset, APK build, billing change or GitHub synchronization occurred.


## Malaysia-midnight cutover feedback gate

The operator approved a controlled cutover for 23 December 2026 at Malaysia midnight and requires clear feedback distinguishing workspace provider-attempt exhaustion from successful-generation quota exhaustion. Source inspection found that the hash-verified candidate returns workspace-busy when the provider-attempt cap is exhausted with successful allowance remaining. Flutter uses its existing workspace-busy feedback for that reason. This differs from its quota message but describes temporary workspace contention, not exhaustion of the daily provider-attempt allowance. The existing provider-rate-limited message covers a provider rejection, not this local safeguard.

The feedback prerequisite did not pass. Retain the approved bundle and 492 passing targeted tests as evidence for that candidate. A focused correction can use the existing error response and feedback path, but it requires a new bundle hash and targeted verification before promotion. No production pause, upload, promotion, reopening, quota mutation or V27 build occurred. The existing compatible production version remains the last verified release. Preserve FULL LOCK, all records and GitHub hold pending physical acceptance.


## Final feedback repair and staged midnight cutover

MODIFY the existing quota domain, HTTP error adapter, Flutter AI transport, service and Discover feedback. The daily provider-attempt cap now uses provider-attempts-exhausted in the existing x-velora-ai-failure header on issue and generate. KEEP the HTTP 429 workspace-busy JSON body for V26 compatibility. Updated clients distinguish this daily safeguard from successful-generation quota exhaustion, temporary contention and provider rate limiting. The English and Bahasa Melayu messages use the existing feedback location. No endpoint, file, dependency, service or asset was added.

KEEP Groq-only single-recipe generation, natural naming, classified ingredients, readiness, the shared 20 successful generations per Malaysia day, separate attempt safeguards, receipt recovery, Smart Cache and eight unique recipes per workspace session. KEEP all existing recipe photos, catalog entries, matching and fallback UI. CANCEL further photo expansion and the universal 100 percent recipe-image release requirement. The completed demo catalog coverage remains recorded. Incomplete image coverage for other recipes is an accepted FYP2 limitation and does not block release. Preserve FULL LOCK, Cook Now, stock deduction, authorization, SQLite recovery and existing records.

Source checkpoint is main at 16eca1eb77f38a768b3ca42739c61ac815ccb5c5 plus the retained integrated working-tree changes and this scoped feedback repair. Reuse the 492 earlier targeted passes. The new focused checks passed 10 Node and 5 Flutter tests. The replacement REAL dry-run bundle SHA-256 is 28FD8ECC167C57AF7352ADA033E367289FE8457944D5F43257F8CB744D493875. The verified module was staged as inactive version 192dce47-8818-493f-a39c-d5b0633877c6 with Discover off. Independent Cloudflare readback matched the other 17 bindings and runtime settings. Enabled version dbbfa7fb-841e-4235-b06f-cc41f41a914e remains at 100 percent on deployment fb3af81d-cb9d-43f7-86f5-b85103a3792c. No live traffic changed.

The approved cutover is 23 December 2026 at 00:00 MYT (22 December 16:00 UTC). At the window use the existing compatible pause version and verify 100 percent convergence. Confirm the current writer drained using bounded Worker telemetry and the minimum read-only request receipt evidence for this pause. Use separate admitted and dispatched state filters and a numeric admittedAt lower bound equal to the new pause timestamp when needed. Reuse historical quota and quarantine evidence. Promote the staged Worker while paused, verify bindings and protected routes, then restore Discover on the same verified bundle. Qualify live generation, shared success quota, failed-generation exemption and original-receipt recovery before release. No quota reset or migration. After incompatible writes retain the repaired paused version for containment and recover through a verified compatible correction. Never reactivate a legacy quota writer for rollback.

The operator builds V27 manually only after production qualification. Use the installed Flutter SDK with --release --no-pub --build-name=1.0.0 --build-number=27 and dart-defines VELORA_FIREBASE_PROJECT=velora-73222, VELORA_PUBLIC_ORIGIN=https://rest-api.velora-smart-inventory.workers.dev, VELORA_FIRESTORE_INVENTORY=true, VELORA_PROFILE_AVATAR_UPLOAD=true and VELORA_COOK_NOW_QUALIFICATION=production. Discover and Saved Recipes default true on Android. Gradle sets applicationId com.example.velora and currently assigns the existing debug signing configuration to release. Verify the emitted code, name, package, certificate and SHA-256 against the intended release and prior signer before distribution. Dependency manifests, lockfiles and signing config were unchanged. No APK build, Firebase mutation, live Groq call, billing change or GitHub action occurred. GitHub remains on hold through smartphone and tablet physical acceptance and final APK approval.


## Same-day cutover decision

Keep the approved 23 December 2026 00:00 MYT cutover (22 December 16:00 UTC). The staged worker cannot transition earlier while guaranteeing failed attempts are excluded from successful-generation usage. For an existing current Malaysia-day record without malaysiaSuccessful, workspaceAttempts derives the starting success value from malaysiaAttempts. Its quota read uses that value and issuance can carry it into the workspace record. The existing UTC successful counter measures persisted recipe count in a different time window. The reconciled W3 evidence also shows why this differs from successful generation count: nine success receipts contained ten recipes. Receipt summaries can be evidence for reconstruction, but the staged quota path does not derive its success value from those receipts. No complete production-wide success tally or migration is assumed.

The Malaysia-day rollover naturally excludes the prior day from the new counters without changing historical receipts or usage records. Continue the approved pause, fresh drain verification and staged promotion sequence at that boundary. Preserve the provider-attempt safeguards and controlled forward recovery. No production action, source change, migration, Firebase edit or APK build was performed in this review. FULL LOCK and GitHub hold remain in effect.


## Fixed 24-hour successful-generation quota

REPLACE the planned Malaysia calendar-day success quota with one fixed workspace window. The first persisted nonempty generation establishes successWindowStartedAt on the server. The same authorized transaction writes history, the bound receipt result summary and successWindowCount. Up to 20 successful generations share that deadline across Owner and Staff. At start plus exactly 24 hours the success allowance is eligible again. The next persisted success starts the next window. Settlement assigns a request that crosses a boundary to the window in force when its result is persisted. Invalid, failed, rejected and empty results, Smart Cache reuse and receipt status reads neither start nor increment the window. Preserve receipt recovery, atomicity, duplicate protection and workspace authorization.

KEEP the independent provider-attempt cap and existing Malaysia-day provider and issuance accounting. A cap hit can still prevent new AI work with success capacity remaining. The existing quota response retains dailyLimit for older clients and carries resetAt as epoch milliseconds or null when no success window exists. Flutter displays the server reset with existing locale formatting and removes the midnight-specific attempt-cap message. The existing 429 body and error header support older clients and distinguish transition, temporary contention, provider attempt exhaustion and success quota exhaustion in the updated app.

CANCEL the 23 December Malaysia-midnight deployment schedule. The staged version 192dce47-8818-493f-a39c-d5b0633877c6 is superseded and must not receive production traffic. The current deployed writer records attempts without a reliable success count for the open interval. A safe same-day transition is possible with the replacement's temporary admission hold for workspaces with unexpired old-contract usage. Preserve the recorded attempts and do not synthesize successes or start a new window while that usage remains active. Those workspaces may resume after the preceding accounting window naturally expires. Workspaces without unresolved carryover may start a window on their first persisted success. This is a conservative transition with a possible temporary generation hold. Existing receipts and historical records are retained. No manual reset, edit or backfill is needed.

The three focused backend suites passed 356 tests and the added in-flight boundary test passed separately. Flutter focused transport, quota and Discover tests passed 32 checks and the original-receipt and reset-parsing check passed separately. REAL Worker dry-run SHA-256 C523C0B8C56C6D28BCAEA1EB7110400E29086CCE05A1AE615A70B19FD58A6AE4. The replacement was neither uploaded nor deployed. The production readback at 2026-12-22 12:19:58 UTC confirmed 100 percent traffic on version dbbfa7fb-841e-4235-b06f-cc41f41a914e, deployment fb3af81d-cb9d-43f7-86f5-b85103a3792c.

Immediate production cutover is conditional on approval of the replacement and the temporary transition hold, then a fresh pause and verified drain of the current writer. Promote the verified replacement while paused, verify bindings and protected routes, then reopen and qualify live shared quota, single generation and receipt recovery. After fixed-window writes, preserve records and pause with compatible code for forward recovery. Do not restore any superseded quota writer. Keep FULL LOCK, Groq-only generation, existing photos and fallback, Smart Cache, eight-recipe retention, Cook Now and Stock Deduction. No production mutation, APK build, billing change or GitHub action occurred. V27 remains a manual operator build after live qualification and GitHub stays on hold through final physical acceptance.


## Groq capacity feedback and fixed quota separation

KEEP the authorized fixed 24-hour allowance of 20 persisted successful generations shared by Owner and Staff. Groq capacity and the independent VELORA provider-attempt safety cap remain separate. Failed, invalid, rejected and empty generations, Smart Cache and receipt reads do not increment successful usage or start the success window.

The existing Groq Worker adapter now observes documented response headers from successful responses and HTTP 429. A zero remaining request or token value can establish a hold only with a valid corresponding reset duration. A usable Retry-After on HTTP 429 can also establish a hold. The Worker uses its observation time and the longest applicable reported hold. Missing or malformed hints do not establish a deadline. No Groq remaining count or reset is exposed as workspace quota. See [Groq rate-limit headers](https://console.groq.com/docs/rate-limits#rate-limit-headers).

The trusted handler checks known provider exhaustion before workspace admission and again immediately before sending to Groq. A known pre-admission block uses existing provider rate-limit feedback and does not consume a workspace attempt or success. A block observed after admission follows existing fenced receipt settlement and never increments successful quota. The hold is shared across handlers using the same Worker application instance. Cold starts, other isolates and already in-flight calls do not share that observation. Groq's actual 429 response and existing safeguards remain authoritative for those cases. No cache or receipt lookup is gated by this hold.

Changes are scoped to functions/runtime/discover-groq-dependencies.mjs, functions/backend/application.mjs, functions/https/ai-http.mjs, functions/src/secure-groq-handler.js and existing provider and shared application tests. Existing client responses and feedback are reused. The focused backend suites passed 359 tests. The REAL dry run passed with replacement SHA-256 6273CD920A3233CFBE27B83CBEC16686A8D21FF32E7729FD8E044B3C363EF2F1. Prior fixed-window Flutter evidence is retained. No live Groq calls or production account limits were measured. No deployment, Firebase mutation, APK build or GitHub synchronization occurred. Production cutover remains subject to the documented pause, drain and qualification steps. FULL LOCK and the manual V27 build boundary remain in effect.


### Owner email verification restoration

- APPROVED: Mandatory Owner and Staff email verification.
- SUPERSEDED: Previous Owner verification exemption.
- MODIFY: WorkspaceGate requires verified identity before workspace resolution and navigation.
- REUSE: Existing verification page, Firebase email delivery, token refresh, resume check and resend cooldown.
- KEEP: Existing accounts, workspace records, Staff security and unrelated UI/UX.
- IMPLEMENTED LOCALLY. Owner signup keeps the Firebase session and automatically sends verification through the existing page. After a verified token refresh, existing Owners enter Dashboard and new Owners enter Business Setup. Staff invitation signup retains its existing send and login behavior.
- Workspace provisioning, Worker authorization and tracked Firestore Rules require verified email. Signup retains self-profile access. Canonical membership, receipts and duplicate provisioning safeguards still apply.
- PENDING. Coordinated Worker and Rules deployment, live Firebase email delivery and physical release acceptance require separate authorization.
- OFFLINE PASS. Targeted Flutter analysis reported no issues. 842 Flutter tests and 1,042 backend and Firestore source-contract tests passed. Rules checks covered tracked source and policy fixtures. Firebase runtime and physical acceptance remain pending.
- HOLD: Production deployment, APK rebuild and GitHub synchronization.
- ROLLBACK: Restore scoped verified backup if qualification fails.

### Owner verification production readiness

The integrated REAL Worker passed the Wrangler 4.100.0 dry run and Node syntax check. Module SHA-256 is `14798EA93B29985ED2E303142B6BF2CDE78340C4ABE458A108E5B25E36CDC962`. The existing 842 Flutter and 1,042 backend and Rules source-contract passes, clean targeted analysis and 939 protected-file checks were carried forward. The regressions were not rerun.

Fresh readback showed `rest-api` deployment `374d9cbe-6d9e-4782-86ee-ecf1c57e91e4` at 100 percent on fixed 24-hour quota version `82d39212-e586-4aac-9a0a-1a6b6056f859` (61). Its paused counterpart `59d3d160-0bb8-4545-9012-6adbcbe34359` (60) has the same code ETag, runtime and other bindings. Preserve the 18 live bindings, Groq-only source routing, the 20 persisted successes per workspace per fixed 24-hour window, provider-attempt safeguards, Smart Cache, receipt recovery and Cook Now production qualification. The four existing secret bindings are retained by the approved upload workflow and checked by name on the uploaded version before promotion.

The canonical Rules SHA-256 is `4CC2F341F92A404B4DE00E226525EA7F57DEF9A3489B9D71E5B1240F1A8F31FF`. The Firebase Rules compiler returned HTTP 200 with no issues in a source-only request. Deployed runtime behavior remains pending. The current default Firestore release points to `projects/velora-73222/rulesets/4990dfa8-1088-46ef-991b-e4fa8e593c92`. Its exported source matches the pre-batch Rules SHA-256 `976C63837AB822D2480C532C88D0A1A30C19024852CBF89D86B75FC2C41AFB82`.

Firebase Auth readback confirmed the email provider and verification template configuration, with both Firebase-hosted project domains authorized. The app uses the signed-in user's default Firebase verification action. Production inbox receipt, link completion and refreshed token behavior require separate acceptance. V26 predates the new Owner verification path, so unverified Owners may lose access until they verify and refresh using an accepted verification path. Confirm account access and recovery options before enforcing the change, including for Moka Cafe. Verified Staff must retain their own workspace access even while its Owner is unverified.

Production remains on hold for separate authorization, V26 and Owner transition acceptance, a maintenance window with current drain evidence, readback of the uploaded candidate bindings and deployed Owner/Staff acceptance. See the coordinated procedure in docs/ARCHITECTURE.md. No production changes, emails, APK builds or GitHub operations occurred.


#### Coordinated cutover and recovery

1. Before the change window, re-read active Worker and Rules IDs, retain the current Rules export and verify the candidate hash. Confirm that unverified Owners, including any affected Moka Cafe Owner, can use an approved verification-capable path and then refresh the installed session. Confirm verified V26 Owner and Staff compatibility on designated accounts. Preserve memberships, inventory, quota windows, original receipts and SQLite journals.
2. After separate authorization, stage the exact qualified Worker module using the existing inactive-version workflow with Discover off. Verify all production bindings, scoped admission limits, service entrypoint and environment, Durable Object class and namespace, compatibility flags, Cook Now mode, ingress and observability. The enabled configuration differs only in the existing Discover flag. Capture the uploaded IDs and confirm byte provenance before activation.
3. Activate version 60 for the maintenance pause and confirm 100 percent convergence and settlement of in-flight AI requests using the existing bounded drain procedure. Activate the verified candidate with Discover still paused. Check protected Worker routes and V26 error handling before publishing the exact compiled Rules to the default Firestore release. Keep the interval between Worker and Rules changes short. A Worker-first deployment temporarily leaves direct Firestore reads under the prior policy.
4. Read back both releases and allow Rules propagation. Under separate runtime authorization, verify unverified and stale-token denials, existing Owner access after refresh, new Owner setup and duplicate prevention on designated data, verified Staff access and invitation flow, and Moka Cafe workspace continuity with read-only checks. Verify Saved Recipes, inventory and Cook Now contracts. Reopen Discover on the same candidate module only after the protected checks pass and verify quota, Smart Cache and original-receipt recovery in the approved acceptance scope.
5. For rollback, version 60 contains AI traffic while investigating. Version 61 restores the pre-change enabled Worker when a full rollback is approved. These versions predate mandatory Owner enforcement. For a Rules regression, restore the captured ruleset by repointing the existing default Firestore release to `projects/velora-73222/rulesets/4990dfa8-1088-46ef-991b-e4fa8e593c92`. If reassignment is unavailable, use the existing approved Rules publisher with the hash-verified export. Re-read release IDs and hashes, wait for propagation, and repeat designated access checks. Restore only the affected layer unless recovering the full former policy. Neither rollback rewinds data, quota, receipts or journals. Earlier Malaysia-day and UTC writers are excluded from fixed-window rollback.

### Final cleanup and V27 build readiness

The fixed 24-hour successful-generation AI cutover is complete. The last verified control-plane state is 100 percent on enabled Worker version `82d39212-e586-4aac-9a0a-1a6b6056f859` (61). Keep the shared allowance of 20 persisted successes per workspace per fixed 24-hour window, Groq-only routing, separate provider safeguards, Smart Cache, Saved Recipes and existing receipts. Owner verification is mandatory in the integrated source. Its qualified Worker and compiler-verified Firestore Rules still require the separately authorized coordinated production rollout and acceptance described in the preceding checkpoint.

The Moka Cafe dataset remains in the existing production workspace. Preserve accounts, membership links, inventory and recovery evidence. Validate workspace continuity with designated accounts during authorized acceptance. This local batch made no Firebase data reads or writes and establishes no new dataset counts.

The raw recipe photo collection moved from `C:/Users/23000/VELORA-RecipePhotoCollection` to the repository-local `RecipeCollection/`. All 225 files matched the verified backup before rebasing the 182 local image paths in `RecipeCollection/photo-review-r4/review-manifest.json`. Git ignores the raw collection and Flutter packages the existing catalog assets through `pubspec.yaml`. Keep all integrated images, mappings, attribution and fallback behavior. Further photo expansion and universal photo coverage are cancelled. No additional unused component qualified for removal. Retain legacy recipe and receipt readers, workspace and membership compatibility, Android SQLite journals, limited offline recovery, and Staff invitation recovery and security checks.

V27 local build-input preflight passed. The configured Android SDK 36, NDK 28.2.13676358, Gradle 8.14 and all 83 resolved Flutter package roots are present. The REAL Android Firebase project and app identity match `velora-73222` and `com.example.velora`. The existing release Gradle configuration uses the debug signer, whose SHA-256 matches the recorded V26 certificate. Preserve the documented `1.0.0+27` manual release command and production defines for Firebase project, Worker origin, Firestore inventory and Cook Now. Discover and Saved Recipes retain their Android defaults. The previously documented profile-avatar define has no active source consumer. At preflight, APK build evidence and runtime acceptance were pending. See the consolidated candidate checkpoint below for direct V27 artifact verification and remaining gates.

The qualified Worker module SHA-256 remains `14798EA93B29985ED2E303142B6BF2CDE78340C4ABE458A108E5B25E36CDC962`. The compiler-verified canonical Rules SHA-256 remains `4CC2F341F92A404B4DE00E226525EA7F57DEF9A3489B9D71E5B1240F1A8F31FF`. Prior Owner verification regression evidence is retained. This batch performed no APK build, deployment, Git synchronization or dependency installation.

### Final Discover reliability and recipe naming repair

Cloudflare telemetry on production Worker version `82d39212-e586-4aac-9a0a-1a6b6056f859` recorded an HTTP 422 on `/ai/generate` at 14:14:36 UTC on 22 December 2026. The correlated stages reported `ingredient-quantity`, `no-valid-recipes` and `data-loss`. The rejected provider payload was unavailable. A nearby HTTP 200 did not establish recipe quality or successful persistence.

The local Groq prompt now gives explicit representable-quantity rules and asks for a final check of each ingredient against its inventory row. Dish identity is selected before naming. Keep familiar Malaysian names and established international names in both locales when the ingredients and method support them. Localized instructions must stay consistent with the stated yield, essential ingredients and their forms. Strict validation, quota, fixed 24-hour reset, Smart Cache, receipt-only recovery and existing photo assets and mappings remain in effect.

Offline verification passed 359 backend checks. The focused regression rejects an over-precision quantity without starting or consuming the success window, then accepts a separate valid request. Live improvement and natural naming on actual outputs remain pending. No provider request, deployment, Firebase mutation, Git synchronization or APK rebuild occurred. The previously qualified Owner verification bundle and compiled Rules are retained. The earlier bundle predates this local prompt change.

### Consolidated production candidate and V27 artifact

Wrangler 4.100.0 REAL dry-run and Node syntax check passed for the integrated Owner verification and Groq quantity, natural naming and recipe accuracy candidate. Module path is `C:/Users/23000/AppData/Local/Temp/velora-final-integrated-113efa18-b04a-4067-9a8f-60cadb40ac6c/worker-entry.js`. SHA-256 is `5189837211E6B7C9EAD0967FA8CC903ADB3B5A86B4BE77441C76795527BCD6A4`. The source maps have the same 49 input modules as the earlier qualified Owner verification Worker. Only `functions/src/secure-groq-handler.js` differs. The earlier Worker module and compiler-verified canonical Firestore Rules retain their recorded hashes. The 842 Flutter, 1,042 backend and Rules, and later 359 focused AI passes were reused. No regression suites were rerun.

Cloudflare readback confirmed deployment `374d9cbe-6d9e-4782-86ee-ecf1c57e91e4` at 100 percent on enabled fixed-quota version `82d39212-e586-4aac-9a0a-1a6b6056f859` (61). Version `59d3d160-0bb8-4545-9012-6adbcbe34359` (60) is its paused counterpart with the same code ETag, runtime settings and other bindings. The local configuration matches the live 12 plain-text values, the existing admission Durable Object class and token-source service target, migration tag, compatibility settings, workers.dev, preview and configured observability settings. Preserve the existing Durable Object namespace and all four live secret bindings at the inactive-upload gate. The dry-run contains no production secrets. Confirm uploaded module identity and all 18 bindings before activation.

V27 artifact verification passed for the existing `C:/Users/23000/Downloads/VELORA-V27.apk`. Package is `com.example.velora`, version name `1.0.0`, version code `27`, minimum SDK 24 and compile and target SDK 36. It contains arm64-v8a, armeabi-v7a and x86_64. Android apksigner verified APK Signature Scheme v2 with certificate SHA-256 `D34D110BA42EB61D5A3643A9E8A9AC49E148E0074AB13268401564498ABB403D`, matching V26. APK SHA-256 is `4BBEF57E171BA0B0263E9434D599F73790E88971CB31442C718377B59540C3C1`. This verifies the existing binary, package and signer. Build command provenance, embedded defines, installed behavior and physical acceptance need separate evidence. No APK was rebuilt.

Pending gates are separate deployment approval, the Owner transition path for V26 and Moka Cafe, a paused and drained activation with exact binding readback, coordinated Rules publication, and designated live verification of Owner and Staff access, email delivery and token refresh. Keep Discover paused until protected checks pass, then verify generation reliability, titles, accuracy, the fixed 24-hour successful-generation quota, Smart Cache and original-receipt recovery. Complete physical V27 acceptance before final release and GitHub synchronization.

For recovery, use version 60 for Discover containment and version 61 for an approved restoration of the prior enabled Worker. Restore the previous Rules release only as needed by repointing the default Firestore release to `projects/velora-73222/rulesets/4990dfa8-1088-46ef-991b-e4fa8e593c92` or republishing the hash-verified export. Verify deployment convergence and Rules propagation. These Worker and Rules recovery targets predate mandatory Owner enforcement. Preserve data, quota counters, receipts and journals. No production deployment, Firebase mutation or GitHub operation occurred in this batch.

### Controlled production activation decision

The release owner authorized controlled activation of the integrated REAL Worker and compiled canonical Firestore Rules. Pre-activation stopped at the affected Owner transition gate. The prior Firebase email configuration readback and existing offline tests do not establish that affected V26 Owners, including the designated Moka Cafe scenario, can verify their email, refresh the Firebase token and regain the existing workspace in the installed client. The available session had no designated signed-in client or redacted acceptance record for that transition. Earlier authenticated V26 checks preceded mandatory Owner enforcement. No live transition test was performed.

Fresh Cloudflare readback confirmed deployment `374d9cbe-6d9e-4782-86ee-ecf1c57e91e4` at 100 percent on version `82d39212-e586-4aac-9a0a-1a6b6056f859` (61), Discover enabled and 18 live bindings. Local SHA-256 readbacks matched the integrated Worker `5189837211E6B7C9EAD0967FA8CC903ADB3B5A86B4BE77441C76795527BCD6A4`, canonical Rules `4CC2F341F92A404B4DE00E226525EA7F57DEF9A3489B9D71E5B1240F1A8F31FF` and V27 APK `4BBEF57E171BA0B0263E9434D599F73790E88971CB31442C718377B59540C3C1`. The inactive upload and its identity and 18-binding readback, pause, drain, coordinated Worker and Rules activation and authenticated protected-route acceptance were not reached. No production Worker, Firebase, APK or GitHub change occurred. No rollback was required.

The Master Plan now records activation authorization with the Owner transition gate outstanding. Obtain redacted designated-device evidence of verification, claim refresh and Dashboard recovery for the affected Owner path, including Moka Cafe continuity, and confirm a verified Staff session is available for post-activation checks. The authorized sequence then resumes at inactive module verification, followed by Discover pause, bounded drain evidence and the documented Worker and Rules activation gates. Use version 60 for Discover containment, version 61 for an approved prior Worker restoration and the captured Firestore ruleset for approved Rules recovery. Preserve accounts, quota, receipts, journals and workspace records. Reopen only after the mandatory activation checks pass.

### Coordinated activation checkpoint

The release owner reported V27 Owner transition acceptance 8/8 PASS. The existing Moka Cafe Owner verified email, refreshed the session, entered the existing Dashboard and retained all 50 inventory ingredients. The operator confirmed verified Staff session availability. This cleared the pre-activation Owner transition gate. Repository baseline was `main` at `16eca1eb77f38a768b3ca42739c61ac815ccb5c5` with the retained integrated working tree. The candidate, compiled Rules source and V27 APK SHA-256 values matched their recorded hashes.

Wrangler uploaded inactive Worker version 62 `57c6e724-050f-40c3-a4ec-84c87157989d` at 14:31:29 UTC on 22 December 2026. Cloudflare content readback matched module SHA-256 `5189837211E6B7C9EAD0967FA8CC903ADB3B5A86B4BE77441C76795527BCD6A4`. Runtime settings and all 18 bindings matched paused version 60, including the four secret binding names, token-source service and existing admission Durable Object namespace `d9cf367bf271497789142a2e80f22801`. Version 61 remained at 100 percent during the inactive verification.

Deployment `363e1e1c-8450-4cfc-969b-dd6259c4b25c` switched to paused version 60 at 100 percent at 14:32:29 UTC. The Discover issue and generate routes returned 404. Bounded Cloudflare ingress telemetry from the pause to 14:33:20 UTC showed zero issue or generate events in that query. Firestore aggregate counts at 14:33:29 UTC independently returned zero admitted, zero dispatched and zero receipts with admittedAt at or after the pause boundary.

Deployment `21246afe-2440-4d54-8e69-a2e20cc80c8a` promoted version 62 to 100 percent at 14:33:49 UTC with Discover off. Unsigned workspace creation, Staff list, Saved Recipes list and Cook Now deduction returned 401. Unsigned Discover issue, generate and quota returned 404. These are ingress and unsigned authorization checks. The authenticated Owner and Staff checks and rejection of an authenticated unverified Owner remain pending for this deployment. The Rules publication gate is held. The existing default Rules release was read back before the pause on `projects/velora-73222/rulesets/4990dfa8-1088-46ef-991b-e4fa8e593c92` and this batch has not changed it.

Master Plan position is paused version 62 awaiting designated authenticated Worker evidence. After that gate passes, publish the exact compiled Rules and verify propagation, Owner and Staff access, workspace isolation and unverified Owner rejection. Reopen Discover only after the required security checks pass. Version 60 remains the containment target and version 61 the prior enabled Worker recovery target. Both predate mandatory Worker Owner enforcement. No rollback was executed. Preserve quota counters, receipts, SQLite journals and workspace records. No APK rebuild, Firebase cleanup, commit or push occurred.

### Unverified Owner production acceptance gate

Live case C remains NOT TESTED. No designated unverified Owner Firebase client session was available. The Firebase CLI administrative login cannot substitute for an end-user Firebase ID token. The existing fake identity and shared application tests cover this policy offline. The historical AI smoke tool is isolated to demo or emulator tooling and is unsuitable for production.

Worker version `57c6e724-050f-40c3-a4ec-84c87157989d` remains at 100 percent on deployment `21246afe-2440-4d54-8e69-a2e20cc80c8a` with Discover off. The verifier requires the email-verified claim before the route can evaluate membership. Its HTTP 401 response is shared with other authentication failures. A live result needs independent proof of token validity, the unverified claim and active canonical Owner links, plus a verified positive control.

The smallest preferred test uses an existing designated unverified Owner and requires no mutation. If none is available, one temporary Auth user and one empty workspace require separate approval before creation, along with approval for the temporary user's verification change and exact cleanup. The paired read-only `POST /staff/list` procedure and cleanup paths are recorded in docs/ARCHITECTURE.md. No account, workspace, verification state, Rules release or Worker deployment changed in this review. The Master Plan remains at the authenticated acceptance gate. Keep Discover paused and Rules publication on hold.


#### Controlled case C procedure

1. Prefer an existing designated Owner who already has a valid unverified Firebase client session. Read the Auth and canonical workspace records through the approved read-only operator path. Confirm the UID is enabled, both membership links are active, the cafe owner UID matches and the resolved generation is current. In the designated client, force a fresh Firebase ID token, confirm the production project, matching UID, current issue and expiry times, and `email_verified=false`. Use Firebase's existing signed-in account lookup to independently establish that the genuine, unedited token is accepted for that same account. Keep the token within the client or approved operator session.
2. Send one read-only `POST /staff/list` request to the approved REAL Worker origin with JSON containing that cafe's exact `expectedCafeId` and `expectedMembershipGeneration`. Require HTTP 401 from version 62. Correlate safe status, time and version without logging tokens, email addresses or roster contents. Confirm a verified Owner control receives HTTP 200 on that route with the equivalent valid request shape and correct workspace binding. The generic 401 is sufficient only when token validity, unverified claim, canonical links, control and version are all evidenced. Do not use an unsigned or synthetic token, the client-side verification screen, or a missing-membership account as live evidence.
3. If a temporary subject is necessary, seek separate approval for one unused operator-controlled email, one new Firebase Auth UID, one uniquely named empty workspace, one normal verification email, one administrative verification-state change on the temporary UID only, and the cleanup below. Create the account through the existing Owner signup and verify it normally. Provision the empty workspace through existing Business Setup. Record the exact temporary UID and cafe ID and the four expected Firestore paths. Record the verified 200 control for that same UID, workspace and request. Verify the existing operator has the Firebase Auth user-update permission before creating anything. Using the existing authorized Firebase administration path, set only that temporary UID's emailVerified field to false. Sign in again and verify a fresh genuine token and unchanged active membership. Repeat the same request and require 401. Never change an earlier account, Moka Cafe, inventory, quotas, receipts or Rules.
4. After recording the test, sign out and disable the temporary UID before cleanup. Read back all affected paths and confirm the empty workspace has no additional records or subcollections. Delete only `cafes/{temporaryCafeId}/members/{temporaryUid}`, `user_cafe_memberships/{temporaryUid}`, `cafes/{temporaryCafeId}` and `users/{temporaryUid}` if present, using the existing Firestore operator path. Verify those documents are gone, then delete only the temporary Firebase Auth UID and verify it is absent. If any unexpected record or pending local journal appears, stop before deletion and report the exact item for review. Do not run recursive or collection-wide deletion. Use a disposable client session and sign out when finished.

### Temporary Owner case C preflight

The release owner approved one temporary Owner, one empty workspace, the verified HTTP 200 and authenticated unverified HTTP 401 controls, and exact temporary-resource cleanup. The existing Firebase operator login passed a read-only IAM permission check for Auth user get, create, update and delete and Firestore entity get, list and delete. The approved test remains NOT TESTED pending a supplied unused operator-controlled inbox and normal email verification. No account, workspace, token or cleanup target was created. No verification email was sent.

Fresh Cloudflare readback confirmed version 62 `57c6e724-050f-40c3-a4ec-84c87157989d` at 100 percent under deployment `21246afe-2440-4d54-8e69-a2e20cc80c8a` with Discover off. Firebase readback confirmed the default Firestore release still points to `projects/velora-73222/rulesets/4990dfa8-1088-46ef-991b-e4fa8e593c92`. The Master Plan remains at authenticated acceptance. Rules publication and Discover reopening remain held until the authenticated Owner and Staff gates pass and temporary cleanup is verified.

### V27 authenticated live acceptance checkpoint

The release owner reported physical acceptance against Worker version 62. A, verified Owner, passed 3/3. B, verified Staff, passed 3/3. These are operator-reported live results, recorded separately from direct control-plane and unsigned ingress checks. C, authenticated unverified Owner, remains NOT TESTED.

The already-approved temporary Owner case C test and exact cleanup can continue once an unused operator-controlled verification inbox is identified. No temporary account, workspace or email was created or sent in this checkpoint. The Master Plan retains the Rules publication and Discover reopening hold until case C and exact temporary-resource cleanup pass. Preserve all existing account verification states, memberships and workspace data.

### Case C passed and canonical Firestore Rules published

The release owner reported V27 verified Owner and verified Staff acceptance at 3/3 each on Worker version 62. The temporary Owner case C passed on that same version. The two fresh production Firebase client tokens were independently accepted by Firebase account lookup. The verified control returned HTTP 200 on `POST /staff/list` at 15:02:01 UTC, and the unverified control returned HTTP 401 `unauthenticated` at 15:02:03 UTC on 22 December 2026. The test held the temporary UID, cafe, canonical Owner membership document versions, generation and JSON request constant. Cloudflare invocation telemetry confirmed both status codes on version `57c6e724-050f-40c3-a4ec-84c87157989d`.

The initial cleanup attempt received Firebase HTTP 500 after the temporary UID was disabled. Exact readback confirmed the disable and the expected workspace. The follow-up dependency checks found only the Owner member, no extra profile or quota documents and no linked tickets, receipts or invitations. This direct test session created no local journal. The three exact Firestore documents were deleted with update-time preconditions, then the temporary Auth UID was deleted. Both readbacks verified absence at 15:03:27 UTC. No existing account, workspace or inventory data was changed.

The default Firestore release `projects/velora-73222/releases/cloud.firestore` advanced from `projects/velora-73222/rulesets/4990dfa8-1088-46ef-991b-e4fa8e593c92` to `projects/velora-73222/rulesets/51da4051-3d8a-4b76-9f2c-04150f9751cc` at 15:03:58 UTC. Uploaded source readback matched the compiled SHA-256 `4CC2F341F92A404B4DE00E226525EA7F57DEF9A3489B9D71E5B1240F1A8F31FF`. The release pointer readback passed. Post-publication authenticated Rules propagation and workspace isolation acceptance remain pending.

The Master Plan now holds at post-publication Rules acceptance. Integrated Worker version 62 remains at 100 percent with Discover off. Reopen only after the designated online Owner and Staff reads and the designated cross-workspace denial pass. Preserve the fixed 24-hour quota, receipts, journals, Moka Cafe and prior recovery targets. No rollback, APK rebuild or GitHub operation occurred.

### Post-publication V27 security acceptance

The release owner reported V27 verified Owner Inventory access PASS, all 50 Moka Cafe ingredients retained PASS, and verified Staff Inventory access PASS after Rules publication. These are user-confirmed online device results. Cross-workspace isolation remains NOT TESTED. No genuine designated non-member client session was available to this execution. The Firebase operator login is administrative and cannot substitute for that check. No additional test account or workspace was created.

Direct readback confirmed the active default Firestore Ruleset is `projects/velora-73222/rulesets/51da4051-3d8a-4b76-9f2c-04150f9751cc` with SHA-256 `4CC2F341F92A404B4DE00E226525EA7F57DEF9A3489B9D71E5B1240F1A8F31FF`. Case C retained its Cloudflare-confirmed 200/401 results on version 62 and the verified removal of its three temporary Firestore documents. Fresh Firebase Auth lookup confirmed the temporary identity remains absent.

The Master Plan progressed from local integration and compiled Rules through the V27 Owner transition, inactive Worker verification, drained pause, integrated Worker promotion, authenticated Owner and Staff controls, case C with cleanup, and Rules publication. Live verified Owner and Staff reads now pass. Discover stays off on Worker version `57c6e724-050f-40c3-a4ec-84c87157989d` (62) at 100 percent with all 18 paused bindings intact. Resume only after an authenticated non-member is denied an existing designated document using a read-only client request. This review made no production mutation, source change, APK rebuild or GitHub change. The grey pressed-state highlight clipping refinement is deferred under FULL LOCK and remains outside this security batch.

### Existing-session cross-workspace verification hold

The release owner limited the final isolation check to an existing authorized Firebase client session and an existing designated target workspace where that verified Owner or Staff user has no membership. The current session had no access to an eligible signed-in client and no authorized target document was identified. Cross-workspace isolation remains NOT TESTED. No request was sent to another workspace. The existing Firebase operator login is administrative and does not establish a client Rules denial.

Cloudflare readback confirmed deployment `21246afe-2440-4d54-8e69-a2e20cc80c8a` still serves version `57c6e724-050f-40c3-a4ec-84c87157989d` (62) at 100 percent, with 18 bindings and Discover off. The Master Plan remains at the authenticated cross-workspace isolation gate. Keep the published Rules in place and resume Discover only after the designated client read is denied. This checkpoint created no account or workspace, changed no memberships or data, and made no release change.

### Final production security acceptance and Discover reactivation

The final cross-workspace isolation gate passed on 22 December 2026. The existing Moka Cafe target was confirmed by document-name projection. Firebase independently accepted a fresh, normally verified client token for the approved temporary Auth-only account. The account had no workspace mapping or Moka Cafe member record. The single read-only Firestore client request returned HTTP 403 PERMISSION_DENIED at 15:11:00 UTC on the published Rules. No target document contents were returned. The temporary UID was disabled and deleted, and absence was verified by UID and email at 15:11:04 UTC. This isolation test created no workspace, member, Firestore write or client journal.

The Master Plan now records completion of the coordinated production security cutover. It supersedes the earlier Discover hold after integrated local qualification, V27 Owner transition, paused Worker activation and drain, authenticated Owner and Staff acceptance, case C HTTP 200/401 with scoped cleanup, canonical Rules publication, post-publication V27 Inventory acceptance and the final cross-workspace denial. All 50 Moka Cafe ingredients remained visible to the verified Owner in the operator-reported post-publication acceptance.

Cloudflare activated integrated Worker version 63 `dd37ff92-ab60-4899-9bb5-553a38eee898` at 100 percent on deployment `c9bd3d0a-5b04-4a43-b8a4-39065d7553a8` at 15:12:04 UTC. Uploaded module readback matched SHA-256 `5189837211E6B7C9EAD0967FA8CC903ADB3B5A86B4BE77441C76795527BCD6A4`. The paused and enabled integrated versions match runtime settings and all bindings except the Discover flag. Final live readback confirmed 18 bindings, the existing admission Durable Object namespace and Cook Now production qualification. The existing default Firestore release remains on `projects/velora-73222/rulesets/51da4051-3d8a-4b76-9f2c-04150f9751cc`, with readback SHA-256 `4CC2F341F92A404B4DE00E226525EA7F57DEF9A3489B9D71E5B1240F1A8F31FF`.

Discover is enabled. Unsigned issue, generate, status, quota and recipe-history requests reached authenticated routes and returned 401. These availability probes consumed no Groq quota. A post-reopen quota-consuming generation, live recipe quality and receipt exercise, remaining physical and handover milestones, and GitHub synchronization remain separate. The deferred grey pressed-state clipping refinement stays outside FULL LOCK changes. The V27 APK SHA-256 remains `4BBEF57E171BA0B0263E9434D599F73790E88971CB31442C718377B59540C3C1`.

No rollback occurred. Integrated paused version 62 `57c6e724-050f-40c3-a4ec-84c87157989d` is the first Discover containment target and retains mandatory Worker Owner verification. Legacy recovery versions 60 and 61 predate that enforcement and require an explicitly approved compatibility decision before use. Preserve the active Rules, fixed quota, Smart Cache, receipts, SQLite journals, existing accounts and workspace data. No source edit, APK rebuild or GitHub operation occurred.

### V27 physical AI acceptance and scoped repair

The release owner reported physical acceptance 8/10. Natural Recipe Naming and Cook Now remain open. V27 APK SHA-256 matched the retained artifact. Exact build command and source provenance were not independently established. Cloudflare confirmed active Worker version 63 `dd37ff92-ab60-4899-9bb5-553a38eee898` on deployment `c9bd3d0a-5b04-4a43-b8a4-39065d7553a8`.

Moka Cafe recipe history showed both reported Banana Strawberry Espresso titles persisted as Groq outputs. The Latte was generated around 23:26 MYT on 22 December 2026, corroborated by a version 63 generation HTTP 200. The Smoothie history entry predates version 63. Which path displayed the older entry was not established. The prompt provided natural naming guidance, but the validator checked culinary identity only for Char Kuey Teow. Expiry prioritization can put unrelated stock in the same candidate set, and inventory eligibility alone does not establish culinary coherence. The local prompt now selects an established dish before ingredients, quantities, method and title. It uses early expiry only as a tie-breaker, gives nonexclusive menu examples, and keeps familiar names across locales with localized steps. Fresh Groq validation rejects the reported espresso, banana and strawberry beverage combination rather than renaming it. Existing photo matching, cache behavior, stored recipes, receipt recovery and fixed 24-hour quota remain in place. Older cached or saved results may still be visible.

For Cook Now, the user confirmed the real Moka Cafe Owner attempted the Latte at 1x around 23:28 MYT. Firestore showed 100 ml Espresso, 2500 ml Fresh Milk, 10 pcs Banana and 1700 g Strawberries, all still at version 2 with last document writes before the attempt. Complete bounded post-activation queries found no recipe stock receipt, movement or activity. Cloudflare showed no Cook Now deduction or reconciliation invocation in the 23:26 to 23:31 MYT window. No server commit was observed for the reported attempt. Without the original client failure stage or journal state, the cause remains unconfirmed. The generic message can cover definite failures in authority, SDK preflight, Firebase token acquisition, SQLite preparation and other pre-dispatch checks. Do not retry or replay the attempt to gather evidence.

The existing Flutter planner produced the exact deduction plan offline. The fake REAL Worker left balances of 50 ml, 2300 ml, 9 pcs and 1600 g and passed insufficient-stock atomicity, duplicate prevention and receipt-only recovery. No Cook Now production logic changed. The next diagnosis needs the original redacted client stage, failure code and journal or dispatch state, if available, or a separately authorized instrumented non-production reproduction. Targeted analysis was clean. 250 Flutter tests and 361 backend tests passed.

Master Plan position is local naming repair with backend dry-run and authorized deployment still pending. New recipe behavior needs live Owner acceptance, and Cook Now remains open pending a verified cause and final physical confirmation. The naming repair is backend-only. No APK rebuild is required for new generations. No Worker deployment, live Groq call, Firebase mutation, commit or push occurred. Keep the Inventory pressed-state clipping refinement deferred.

### V27 recipe quality and Cook Now qualification

The prior local naming repair meets the scoped prompt requirements. It selects a coherent menu dish before ingredients, amounts, method and natural title, preserves familiar dish names across English and Malay, and prefers near-expiry stock only between independently suitable choices. The examples are illustrative. The fresh-output guard rejects the reported espresso and two-fruit beverage combination while the existing no-suggestions result for an empty provider response consumes no successful-generation quota. Malformed or unsuitable output remains subject to strict rejection. No recipe, cache, photo, quota or runtime source changed in this qualification batch.

Wrangler 4.100.0 REAL dry-run and Node syntax check passed. The external candidate module is `C:/Users/23000/AppData/Local/Temp/velora-v27-quality-qualified-dead2013-86dd-4b99-bf86-78790817f7a9/worker-entry.js`, SHA-256 `CEE242866F20919BE1EBF383E923589D22480C9F856B2FE2CE0BE42906096619`. The 49 bundled source inputs matched the prior integrated production module except for the approved Groq handler and recipe validator changes. Cloudflare confirmed version 63 at 100 percent with 18 bindings. The declared REAL variables, Durable Object class, token source, migration and runtime settings match live configuration. Preserve the existing namespace and four secret bindings and verify them at the future inactive-upload gate. Active Firestore Ruleset `51da4051-3d8a-4b76-9f2c-04150f9751cc` retained its qualified source hash. Version 62 remains the compatible paused containment target and version 63 the prior enabled recovery target. Preserve the active Rules during a naming-only cutover.

Cook Now was traced from the versioned plan and session capture through SDK server preflight, fresh token acquisition, SQLite prepare and dispatch marker, REST dispatch, acknowledgement or receipt recovery, and UI error mapping. The UI's generic definite-failure text can follow multiple pre-dispatch errors. Existing telemetry and Firestore evidence found no Worker invocation or committed mutation for the reported attempt. The exact quantities already passed offline. Available diagnosis artifacts lacked an original V27 device trace and journal state. The retained V27 APK hash matched. Its precise build command, source snapshot and diagnostic flags remain unverified.

Seven existing mocked pre-dispatch cases passed with diagnostics enabled, and targeted Dart analysis passed. The only test edit sets the replacement mock session to unverified so its expected verification-state mismatch is actually exercised. The cases show that session and authority changes can fail before REST dispatch. They do not identify which check failed on the device. The minimum useful evidence is the original redacted VELORA.CookNow line near 23:28 MYT with stage, code, dispatched and outcomeUnknown, plus existing read-only journal state if already available. Do not reproduce against production, reset client data or clear journals. Without contemporaneous evidence a separately authorized instrumented non-production reproduction is needed. No Cook Now fix or APK requirement is established.

Master Plan progression is V27 physical acceptance 8/10, local naming repair and focused regression, then local REAL deployment qualification. The naming repair is backend-only and awaits approved activation and live recipe acceptance. Cook Now remains a diagnosis gate. Keep the Inventory grey pressed-state clipping refinement deferred and preserve full release locks. No deployment, live Groq quota consumption, Firebase mutation, APK rebuild, commit or push occurred.


<!-- VELORA-V64-AI-LOCK-20261223 -->

## Historical checkpoint - V64 AI acceptance and lock (23 December 2026)

This checkpoint supersedes earlier AI deployment and acceptance status where they conflict. Historical decisions remain retained.

- MODIFY / REPLACE: Production rest-api Worker V63 replaced by V64 at 100% traffic on 2026-12-22 16:03:32 UTC.
- Active V64: 55de5a91-4862-488a-855e-1b9ec2a296c1.
- Exact remote module SHA-256: CEE242866F20919BE1EBF383E923589D22480C9F856B2FE2CE0BE42906096619.
- Verified: 18/18 exposed binding records, Durable Object metadata, additional modules and runtime configuration parity.
- User-reported physical AI acceptance: 10/10 PASS using V27 APK and production V64.
- LOCK: AI generation, natural genuine recipe naming, recipe accuracy, ingredient quantities, method, photo/fallback, near-expiry priority, readiness, quota and Smart Cache. The 23 December 2026 supervisor decision supersedes near-expiry priority as a future strategy. Removal remains pending.
- KEEP: Groq-only approved AI architecture, mandatory Owner verification, workspace isolation and existing security controls.
- KEEP: Fixed 24-hour workspace quota of 20 successful generations; existing cache and failed-generation policy.
- KEEP: V27 APK, SHA-256 4BBEF57E171BA0B0263E9434D599F73790E88971CB31442C718377B59540C3C1.
- OBSERVATION: Repeated banana-based suggestions require evidence before any future diversity change. Older recipes may remain in history/cache. No AI change authorized.
- CURRENT: Cook Now stock deduction diagnosis. Root cause remains unconfirmed. Previous production evidence did not establish a dispatched deduction or committed stock mutation.
- DEFER: Discover unsave defect, Inventory Filter pressed-state clipping, Restaurant demo, approved Firebase cleanup and final release acceptance.
- No new application files, dependencies, APIs, assets or infrastructure authorized.
- No Codex, ADB, APK rebuild, Firebase data mutation or GitHub push authorized for the current diagnosis.
- Retained Gemini/DeepSeek binding metadata does not establish active provider use. Cleanup remains separately controlled.
- Risk: Non-versioned Cloudflare settings parity remains unverified. Secret values are not exposed by binding metadata.
- Rollback target: V63 dd37ff92-ab60-4899-9bb5-553a38eee898. No rollback performed.
- Final release remains pending.

Architecture: V64 changes the existing Groq recipe prompt and validation implementation. Existing Firestore, Cloudflare REST API, Durable Object admission controls and SQLite recovery architecture remain retained. SQLite is not a full offline database or editing mechanism.

<!-- VELORA-COOK-NOW-DIAGNOSTIC-20261223 -->

## Cook Now diagnostic checkpoint

- APPROVED: Temporary diagnostic Android APK.
- MODIFY: lib/screens/suggestions/workspace_recipe_details.dart.
- Previous: Generic Cook Now failure feedback.
- Current: Existing sanitized diagnostics appended only when VELORA_COOK_NOW_IN_APP_DIAGNOSTICS is enabled.
- KEEP: Normal feedback, secure REST deduction, direct Firestore inventory, server authority, SQLite recovery and duplicate protection.
- LOCK: V64 AI and all unrelated UI/UX and functionality.
- VERIFIED: Targeted analysis and regression suites passed in normal and diagnostic modes.
- LIMITATION: Physical diagnostic rendering and original runtime failure remain unverified.
- CURRENT: Production build qualification and diagnostic APK preparation.
- BLOCKER: Exact V27 embedded build flags remain unverified.
- Previous documentation verification failure caused scoped rollback; implementation was reapplied against the verified backup.
- No backend deployment, Firebase mutation, APK rebuild, ADB, Codex or GitHub push.
- Final release remains pending.

<!-- VELORA-V28-DIAGNOSTIC-BUILD-20261223 -->

## V28 diagnostic APK checkpoint

- STATUS: Temporary diagnostic APK built and statically verified; physical acceptance pending.
- KEEP: V27 APK and production Worker V64 remain protected.
- BUILD: Android release 1.0.0+28, com.example.velora.
- BUILD DEFINES: VELORA_FIREBASE_PROJECT=velora-73222; VELORA_FIRESTORE_INVENTORY=true; VELORA_COOK_NOW_QUALIFICATION=production; VELORA_COOK_NOW_IN_APP_DIAGNOSTICS=true.
- CONFIGURATION: Source-qualified REAL Android configuration; exact historical V27 build flags were not recovered.
- KEEP: No staging, emulator, demo or restricted pilot flags.
- VERIFICATION: Package, version, SDK compatibility, ABI coverage, v2 signature and existing signer verified.
- APK: VELORA-V28-Diagnostic.apk
- SHA256: 8DE0C9E30872A8F9CAFCFA215504F2FDFE2BBBD8E134E69E9EFFEC055AB68399
- SIZE: 69.23 MiB
- LIMITATION: Physical diagnostic rendering and original Cook Now failure cause remain unverified.
- No application source changes in this build batch.
- No Firebase mutation, backend deployment, ADB, Codex or GitHub push.
- Final release remains on hold.
- KEEP: Direct Firestore inventory and secure REST Cook Now deduction with SQLite transaction recovery.

<!-- VELORA-COOK-AUTH-DIAGNOSIS-20261223 -->

## Cook Now physical authentication diagnosis

- VERIFIED: V28 diagnostic feedback rendered on Android.
- Recipe: Banana Milkshake, one portion.
- Stock plan: Banana 1 pcs from 10 pcs; Fresh Milk 200 ml from 2.5 L.
- Runtime stage: authentication.
- Error code: unauthenticated.
- Dispatched: false.
- Outcome unknown: false.
- FINDING: This deduction request failed before dispatch.
- LIMITATION: Exact token provider or session-binding defect remains unverified.
- APPROVED: Scoped authentication repair and safe simplification using existing code.
- KEEP: Mandatory email verification, Owner and Staff authorization, workspace isolation, server preflight, SQLite recovery and atomic deduction.
- LOCK: V64 AI and all unrelated UI/UX and functionality.
- CURRENT: Inspect token acquisition, refresh, session binding and shared consumers.
- No security bypass, new dependencies, application files, backend deployment, Firebase mutation, Codex, ADB or GitHub push.
- APK rebuild remains gated by verified repair.
- FINDING: Failure is in client authentication before REST deduction dispatch; existing architecture retained.

<!-- VELORA-COOK-AUTH-RECONCILIATION-20261223 -->

## Cook Now authentication and security regression reconciliation

- HISTORY: Previous repair attempt produced 509 passing and two failing tests; scoped rollback was verified.
- BASELINE: Both failures reproduced without the Cook Now patch.
- MODIFY: test/home_saved_recipes_injection_test.dart.
- REPLACE: Unverified Owner authority fixture with verified account fixture.
- REPLACE: Obsolete unverified Owner Notifications authorization expectation with rejection.
- REASON: Align existing tests with mandatory Owner email verification.
- MODIFY: lib/screens/home/home_page.dart, Cook Now token wiring only.
- PREVIOUS: Forced token refresh through provider default.
- CURRENT: Explicit forceRefresh=false, matching existing AI and Saved Recipes token acquisition.
- MODIFY: test/workspace_inventory_firebase_token_provider_test.dart.
- ADD COVERAGE: Normal token acquisition, expired token rejection, unverified user rejection and changed-session rejection.
- KEEP: Shared provider, token claim validation, timeout, server authorization, workspace isolation and mandatory email verification.
- KEEP: SQLite recovery, server preflight, atomic deduction and duplicate protection.
- LOCK: V64 AI and unrelated UI/UX and functionality.
- VERIFIED: Corrected baseline, scoped production diff, static analysis and targeted regression suites.
- LIMITATION: Forced refresh remains a suspected runtime cause; physical repair success is not yet established.
- CURRENT: Source repair candidate verified; qualified APK rebuild and physical acceptance pending.
- KEEP: V27 and V28 APKs.
- No new repository files, dependencies, backend deployment, Firebase mutation, ADB, Codex or GitHub push.
- MODIFY: Cook Now token acquisition policy only. Shared authentication architecture retained.


<!-- VELORA-V29-BUILD-20261223 -->

## V29 repaired APK and final release naming

- APPROVED: V29 build using verified V28 configuration.
- BUILD: Flutter release, no-pub, version 1.0.0+29.
- BUILD: Android ARM, ARM64 and x64.
- BUILD: Production Firebase project velora-73222.
- BUILD: Direct Firestore inventory enabled.
- BUILD: Production Cook Now qualification.
- BUILD: Temporary Cook Now diagnostics enabled.
- SOURCE: 20 baseline, 515 authentication and 276 diagnostic test executions passed before build.
- HISTORY: Initial APK verification stopped at signer digest extraction after successful Gradle build.
- VERIFIED: Existing APK recovered without rebuild; package, version, SDK, ABI, v2 signature and signer parity verified.
- APK: VELORA-V29.apk.
- SHA256: D18CD205D86F05C2C690A09090C7591902E6ACCFC4117BE360FB398E7FF89542.
- SIZE: 69.24 MiB.
- SIGNER SHA256: D34D110BA42EB61D5A3643A9E8A9AC49E148E0074AB13268401564498ABB403D.
- KEEP: V27, V28, V64 AI and unrelated UI/UX and functionality.
- APPROVED FINAL RELEASE FILENAME: Velora V01.apk.
- KEEP: Monotonic Android versionCode progression independent of filename.
- DEFER: Final APK naming and publication until final acceptance.
- CURRENT: V29 physical Cook Now acceptance pending.
- LIMITATION: Exact original authentication cause remains unverified.
- No APK rebuild during verification recovery, redundant tests, Codex, ADB, backend deployment, Firebase mutation or GitHub push.
- KEEP: Existing architecture and security.


<!-- VELORA-V29-COOK-NOW-LOCK-20261223 -->

## V29 physical Cook Now acceptance and final lock

- APPROVED: User confirmed all 10 V29 physical Cook Now acceptance checks passed.
- VERIFIED BY USER: Installation, Owner workspace access, no pending operation, sufficient stock, single confirmation, successful deduction and synchronized Inventory and Dashboard.
- SOURCE EVIDENCE: 20 baseline, 515 authentication and 276 diagnostic test executions passed before the V29 build.
- APK: VELORA-V29.apk, version 1.0.0+29.
- SHA256: D18CD205D86F05C2C690A09090C7591902E6ACCFC4117BE360FB398E7FF89542.
- LOCK: Cook Now UI/UX, quantity conversion, readiness, authentication, workspace authorization, atomic deduction, duplicate protection and SQLite recovery.
- KEEP: Mandatory email verification and Owner/Staff permissions.
- KEEP: V64 AI functionality under FULL LOCK.
- KEEP: V27, V28 diagnostic and physically accepted V29 APKs unchanged.
- MODIFY BUILD POLICY: Omit VELORA_COOK_NOW_IN_APP_DIAGNOSTICS=true from subsequent normal and final release builds.
- KEEP: Existing compile-time diagnostic mechanism, default false. No source removal or additional abstraction required.
- LIMITATION: Diagnostics remain enabled in the preserved V29 binary. Disabled behavior must be verified in a subsequent APK.
- LIMITATION: Forced refresh was the suspected original authentication cause; exact runtime cause was not independently established.
- HISTORY: Previous documentation attempt stopped before file modification because PowerShell HOME is a reserved read-only variable. Corrected variable naming without application changes.
- NEXT: Scoped Discover AI unsave defect diagnosis, followed by Inventory Filter refinement.
- DEFER: Subsequent APK build until approved development batch verification.
- FINAL RELEASE FILENAME: Velora V01.apk.
- KEEP: Monotonic Android versionCode progression.
- No application source changes, redundant regression tests, APK rebuild, Codex, ADB, backend deployment, Firebase mutation or GitHub push.
- KEEP: Existing authenticated REST deduction, Firestore authority and SQLite recovery architecture.


<!-- VELORA-DISCOVER-UNSAVE-20261223 -->

### Discover AI quick bookmark repair

- PREVIOUS: The canonical Discover result-list bookmark became disabled after saving. Existing tests expected this limitation.
- MODIFY: secure_ai_suggestions.dart, canonical quick bookmark callback only, plus archive acknowledgement verification.
- REPLACE: Save-only callback with Owner-authorized Save/Unsave behavior using the existing repository lifecycle archive operation.
- MODIFY: secure_ai_suggestions_test.dart to reconcile outdated disabled-bookmark expectations and exercise direct removal dispatch and failure retention.
- SUPERSEDED: Staff previously could not archive saved recipes. Existing membership, workspace binding, expected version, idempotency and SQLite recovery remain intact.
- KEEP: Existing bookmark appearance, generated recipe history, Saved Recipes, V64 AI generation, quota, Smart Cache and accepted Cook Now behavior.
- VERIFY: Targeted static analysis and Discover/Saved Recipes regression suites passed.
- LIMITATION: Direct removal failure and dispatch are covered. Successful physical Discover Unsave remains pending; mocked failure coverage is not live archive acceptance.
- LOCK: All unrelated UI/UX and functionality.
- REMOVE / CANCEL / MERGE: None.
- DEPLOYMENT: No backend deployment, Firebase mutation, APK rebuild or GitHub push.
- APK: Preserve V27, V28 and accepted V29. Omit the temporary diagnostic flag in subsequent normal builds.
- NEXT: Complete targeted acceptance coverage as required, then Inventory Filter pressed-state clipping refinement.
- FINAL RELEASE: Velora V01.apk after final verification and approval.


<!-- VELORA-STAFF-UNSAVE-20261223 -->

### Staff Save and Unsave authorization reconciliation

- APPROVED: Active verified Owner and Staff may Save,
  Unsave, Undo and re-save recipes within their own workspace.
- SUPERSEDED: Previous Owner-only Saved Recipe lifecycle
  authorization, including the earlier Discover Unsave checkpoint.
- MODIFY: Existing Discover AI, Shared Recipe Details,
  Saved Recipes, repository and backend lifecycle authorization.
- KEEP: Existing archive, restore, Undo and re-save mechanisms.
  Unsave does not permanently delete recipes.
- KEEP: Flutter and backend recipe data models, Firestore
  schema and Rules. Archive actor metadata must remain genuine.
- KEEP: Verified identity, active membership, workspace isolation,
  membership generation, expected version, atomic transactions,
  idempotency, receipt reconciliation and SQLite recovery.
- ADD: Independent Staff lifecycle regression, actor validation,
  replay and reconciliation coverage in existing test files.
- KEEP: Original Owner lifecycle version sequence and
  historical replay coverage.
- KEEP: Historical provider fixtures for stored-data compatibility.
  Groq remains the sole active AI provider.
- REMOVE/CANCEL/MERGE: No files, features or infrastructure removed.
- LOCK: AI generation, quota, Smart Cache, Cook Now,
  inventory and unrelated UI/UX and functionality.
- HISTORY: R1 stopped at a regex anchor and rolled back.
  R2 passed static analysis and 163/166 backend tests,
  then rolled back. No R1/R2 implementation was retained.
- VERIFIED: R3 targeted backend and Flutter regression
  suites and scoped static analysis passed locally.
- LIMITATION: Complete Staff UI success-path and dedicated
  lifecycle security acceptance remain pending.
- HOLD: Production Worker deployment, APK rebuild,
  physical acceptance and GitHub synchronization.
- NEXT: Complete remaining success-path and security verification,
  Inventory Filter clipping refinement, backend qualification,
  approved deployment and V30 normal APK acceptance.


<!-- VELORA-STAFF-LIFECYCLE-SECURITY-20261223 -->

### Staff lifecycle security verification

- KEEP: Verified Staff Unsave R3 implementation.
- ADD: Dedicated archive and restore authority regressions
  in the existing saved-recipe service test file.
- VERIFIED: Invalid identity, revoked accounts, revoked
  membership, invalid roles, stale and partial membership
  generations, cross-workspace requests and outsider requests
  rejected without recipe or receipt writes in local tests.
- VERIFIED: Revoked membership cannot replay or reconcile
  previously committed Staff lifecycle receipts.
- KEEP: Production source, Firebase Rules, data models,
  SQLite recovery, V64 AI and V29 Cook Now unchanged.
- LIMITATION: Local fake-store verification is not live
  Firebase or physical Android acceptance.
- PENDING: Staff UI success-path verification, Inventory
  Filter highlight refinement and backend qualification.
- HOLD: Production deployment, APK rebuild and GitHub push.


<!-- VELORA-FINAL-UI-REFINEMENT-20261223 -->

### Final Inventory highlight and Staff UI refinement

- MODIFY: Existing Inventory Filter and Sort by controls.
  Pressed-state feedback is rendered within the existing
  rounded visual container instead of the full touch target.
- KEEP: One interactive InkWell, minimum 48dp touch target,
  minimum 32dp visual surface, 8dp radius, padding, typography,
  menu options and verified workspace guard.
- REPLACE: Outer pressed ink with bounded visual color feedback.
  Physical appearance and interaction acceptance remain pending.
- ADD: Pressed-state and cancellation regression in the
  existing Inventory scoped-read test.
- ADD: Five Staff lifecycle acceptance scenarios covering
  archive, Undo, stale acknowledgement, failure and workspace switch.
- ADD: Staff Discover and shared Recipe Details successful
  removal regression with restoration notification coverage.
- KEEP: Original Owner tests and existing failure fixtures.
- KEEP: Staff lifecycle security verification, 169/169 tests.
- KEEP: V64 AI, V29 Cook Now, backend production source,
  Firestore Rules, SQLite recovery and unrelated UI/UX.
- HISTORY: Initial UI refinement attempt failed at a CRLF
  source anchor and was rolled back without retained changes.
- REMOVE/CANCEL/MERGE: No files, features or infrastructure.
- VERIFIED: R2 scoped static analysis and targeted Flutter
  regression passed locally.
- LIMITATION: Physical Android rendering, actual Discover
  re-save and live backend acceptance remain pending.
- HOLD: Production deployment, APK rebuild and GitHub push.
- NEXT: Backend qualification and remaining acceptance.


<!-- VELORA-STAFF-BACKEND-QUALIFICATION-20261223 -->

### Staff backend local qualification

- STATUS: Local backend candidate qualified for deployment review.
- HISTORY: Initial Wrangler wrapper dry-run failed with Windows
  exit code -1073740791. No source changes were retained.
- RECOVERY: Direct Node v24.15.0 invocation of Wrangler 4.100.0
  completed real-profile dry-run with exit code 0.
- KEEP: Approved Staff Save, Unsave and Restore authorization.
- KEEP: Owner permissions, workspace isolation, membership generation,
  receipt reconciliation, SQLite recovery and security.
- KEEP: V64 AI, V29 Cook Now and unrelated functionality FULL LOCK.
- KEEP: Previous 169/169 backend security and 176/176 Flutter
  regression results; not repeated in this qualification batch.
- VERIFIED: Existing candidate syntax, V64 source-map comparison,
  approved R3 service transformation and additional bundle files.
- VERIFIED: Only saved-recipe-service.js differs among mapped inputs.
- MODIFY: Six existing documentation files only.
- ADD: Qualification evidence outside repository.
- REMOVE/CANCEL/REPLACE/MERGE: No application or backend source changes.
- CANDIDATE BUNDLE SHA256: 30E0D965686C570C4059E749D209413A1AB636FA076EA636E41A7EB146784C3E
- CANDIDATE SOURCE MAP SHA256: 3D9B4C03BDECD74DFF6C40B5B43FBAECB6C028CB0BAFFB04EDC0EA42769945B7
- V64 REFERENCE SHA256: CEE242866F20919BE1EBF383E923589D22480C9F856B2FE2CE0BE42906096619
- CONFIGURATION SHA256: 19F6D77E1985F514953DF716A98CDF0796B35853D0AF85BF0AA774B9F84D055E
- SAVED RECIPE SERVICE SHA256: 76F16E39E03C5AFBC6D10101EF6ADA398DBCD859FDAFC6EF9E884C1BFBA9E12C
- QUALIFIED CANDIDATE: C:\Users\23000\AppData\Local\Temp\VELORA-STAFF-QUALIFIED-68f92d08-a900-40fb-85e3-d93ac31ccb1d\qualified-candidate\worker-entry.js
- BACKUP: C:\Users\23000\AppData\Local\Temp\VELORA-STAFF-QUALIFIED-68f92d08-a900-40fb-85e3-d93ac31ccb1d
- LIMITATION: Current remote configuration, binding metadata,
  deployed version and live behavior remain unverified in this batch.
  Local configuration fingerprint does not establish remote parity.
- ROLLBACK TARGET: V64 version
  55de5a91-4862-488a-855e-1b9ec2a296c1,
  subject to remote verification and pending receipt compatibility.
- HOLD: Production deployment, Firebase mutation, APK rebuild
  and GitHub push until separately approved.
- PENDING: Actual Discover re-save and physical acceptance.
- NEXT: Remote preflight and approved production deployment.


<!-- VELORA-STAFF-PRODUCTION-20261223 -->
## Staff Unsave and Restore - V65 Production Checkpoint

- Status: Production backend activated and infrastructure verified.
- Timestamp UTC: 2026-12-22T17:53:11.7476095Z
- Previous production: V64 / 55de5a91-4862-488a-855e-1b9ec2a296c1
- Active production: V65 / ea93e54d-f893-41b4-b572-160b3ffb66e4
- Production traffic: 100 percent.
- Qualified module SHA256: 30E0D965686C570C4059E749D209413A1AB636FA076EA636E41A7EB146784C3E

### Approved implementation

- MODIFY: Existing saved-recipe authorization permits active,
  authorized Staff to archive and restore workspace recipes.
- KEEP: Owner behavior, workspace isolation, membership
  generation, authorization, version checks, audit metadata,
  receipt recovery and SQLite recovery.
- KEEP: Groq-only AI, existing recipe validation, Smart Cache,
  quota enforcement, photo matching and Cook Now.
- ADD / REMOVE / CANCEL / REPLACE / MERGE: None.
- No new API route, dependency, feature or infrastructure.
- Existing qualified V65 candidate reused without further upload.

### Deployment history and verification

- Initial V65 upload passed exact module and exposed version
  configuration comparison.
- Worker-level settings comparison differed after upload.
  Activation was stopped and V64 traffic was retained.
- Historical pre-upload Worker settings parity could not be
  established from available evidence.
- User explicitly approved current operational settings as the
  accepted baseline, including the historical parity limitation.
- Approved settings backup SHA256: 5E3162AF60DEE228A2FA6A6480B9EA4458963820ABBC407DE45E6A78563A2418
- Previous V65 activation succeeded at 100 percent traffic.
- Previous activation was rolled back successfully because
  the smoke-check command used an unverified GET /ai/status
  route and received HTTP 405.
- No backend defect was established by that verification error.
- Source route declaration was subsequently inspected.
- Corrected production smoke checks:
  POST /ai/issue: HTTP 401.
  POST /ai/generate: HTTP 401.
- Corrected unsigned AI smoke checks: 2/2 PASS.
- Recipe history and other routes were not included in this
  production smoke check.
- Final V65 exact module and exposed version configuration
  parity passed.
- Approved operational settings remained unchanged.
- Secret values are not exposed through remote metadata.
- Previous local qualification and security tests retained.
- Authenticated Staff production functionality and physical
  acceptance remain pending.

### Locks and release control

- V64 AI functionality remains FULL LOCK.
- V29 Cook Now remains FULL LOCK.
- All unrelated approved UI/UX and functionality remain locked.
- Inventory Filter refinement remains locally verified,
  with physical acceptance pending.
- V27, V28 and V29 APKs preserved.
- V30 normal APK requires separate approval.
- Cook Now diagnostic flag remains disabled by default in
  source; normal APK verification remains pending.
- No Firebase cleanup, direct Firebase mutation, GitHub push
  or APK rebuild performed in this batch.
- Final semantic documentation reconciliation remains pending.
- Final release remains on hold pending required acceptance.

### Recovery

- Rollback target: V64 / 55de5a91-4862-488a-855e-1b9ec2a296c1
- Rollback module SHA256: CEE242866F20919BE1EBF383E923589D22480C9F856B2FE2CE0BE42906096619
- V64 traffic restoration and exact module recovery were
  verified in the preceding activation attempt.
- Rollback after Staff use requires pending receipt and
  lifecycle compatibility assessment.
- Operational settings backup retained.
- Previous recovery backup: C:\Users\23000\AppData\Local\Temp\VELORA-STAFF-ACTIVATION-105a0ff2-82d9-4681-ad40-9638adec8a2a
- Current recovery backup: C:\Users\23000\AppData\Local\Temp\VELORA-V65-FINAL-c8260a6e-b64a-4fad-89e7-6b2fdd7a4589


<!-- VELORA-V30-BUILD-20261223 -->
## VELORA V30 - Normal Android APK Checkpoint

- Status: Built and technically verified.
- Physical acceptance: Pending.
- Timestamp UTC: 2026-12-22T17:57:38.7839250Z
- APK: C:\Users\23000\Downloads\VELORA-V30.apk
- Package: com.example.velora
- Version: 1.0.0+30
- APK size: 69.23 MiB
- APK SHA256: 3FCB7FD8BFAE9B5A38C3FFA72EF9B0C8D56E7D8D25B6A61EFE7CE70F2B90AF23
- Signing certificate SHA256: D34D110BA42EB61D5A3643A9E8A9AC49E148E0074AB13268401564498ABB403D
- Signature: APK v2 verified.
- Signing identity matches accepted V29.
- Existing Android Debug signing certificate retained for
  installation compatibility; final signing review pending.
- minSDK: 24.
- targetSDK: 36.
- ABIs: arm64-v8a, armeabi-v7a, x86_64.
- Application manifest not debuggable.

### Approved build scope

- INCLUDE: Previously verified Staff Unsave and Restore,
  existing Undo and re-save functionality.
- INCLUDE: Previously verified Discover bookmark correction.
- INCLUDE: Previously verified Inventory Filter pressed feedback.
- KEEP: Existing Cook Now authentication correction.
- KEEP: Production backend V65 / ea93e54d-f893-41b4-b572-160b3ffb66e4
  from the last verified deployment checkpoint.
- KEEP: All unrelated approved UI/UX and functionality.
- KEEP: Groq AI, Smart Cache, recipe validation, photo matching,
  workspace isolation, authorization and SQLite recovery.
- Cook Now diagnostic define omitted.
- Existing source diagnostic default is false.
- No staging, emulator, mock, demo or pilot flags supplied.
- Normal diagnostic-disabled runtime behavior requires
  physical acceptance.

### Build configuration

- Flutter release APK.
- Build name: 1.0.0.
- Build number: 30.
- Target platforms: android-arm, android-arm64, android-x64.
- VELORA_FIREBASE_PROJECT=velora-73222.
- VELORA_FIRESTORE_INVENTORY=true.
- VELORA_COOK_NOW_QUALIFICATION=production.
- VELORA_COOK_NOW_IN_APP_DIAGNOSTICS omitted.

### Change control and verification

- MODIFY: Six existing documentation files only.
- ADD: V30 APK release artifact outside repository.
- Application source ADD / MODIFY / REMOVE: None.
- CANCEL / REPLACE / MERGE: None.
- Previous local source qualification and security tests retained.
- No redundant source test suite executed in this build batch.
- Protected repository files unchanged: 980.
- V27, V28 and V29 APK hashes preserved.
- No backend deployment or authenticated production API test.
- No Firebase cleanup or direct Firebase mutation.
- No GitHub commit or push.
- Historical pre-upload Worker settings parity limitation
  remains documented and approved.
- V30 physical acceptance remains pending on smartphone
  and tablet.
- Final release remains on hold.
- Final FYP APK filename remains Velora V01.apk.

### Recovery

- Previous accepted APK: V29.
- Existing Android signing identity preserved.
- Downgrade installation may be rejected by Android version
  enforcement; do not uninstall or clear application data
  without recovery and pending-operation assessment.
- Recovery backup: C:\Users\23000\AppData\Local\Temp\VELORA-V30-BUILD-cd0f0e64-9130-49ab-9ca3-7d1b710b624c


<!-- VELORA-AI-DIVERSITY-R3-20261223 -->
## AI Recipe Diversity and Reliability - R3

- Status: Local implementation and targeted regression verified.
- R1: Failed before source write due to exact anchor mismatch.
- R2: Four AI regression cases passed, but three shared application
  tests retained superseded Owner-only lifecycle assertions.
  Scoped rollback completed and protected hashes were preserved.
- MODIFY: functions/src/secure-groq-handler.js.
- MODIFY: functions/test/secure-groq-handler.test.js.
- MODIFY: functions/test/shared-application.test.mjs.
- Previous: banana-heavy examples and expiry-first result ranking.
- Current: balanced advisory diversity across supplied inventory,
  fewer missing required ingredients first, expiry second.
- Previous: exact normalized title comparison.
- Current: additional reordered milkshake and smoothie modifier
  normalization, preserving distinct drink forms and existing aliases.
- ADD: Four AI regression tests within the existing test file.
- REPLACE: Superseded Staff lifecycle denial assertions with
  authorized archive, restore and receipt recovery verification.
- Staff authorization behavior was already approved and deployed
  in V65; this batch changes integration tests, not Staff service.
- KEEP: Unauthorized access rejection, workspace isolation,
  membership generation checks and Free request budget coverage.
- KEEP: Strict ingredient and quantity validation.
- KEEP: Existing inventory selection limit and receipt recovery.
- KEEP: Smart Cache, quota, history and single provider dispatch.
- KEEP: Photo matching, Cook Now, Staff permissions and all
  unrelated approved UI/UX and functionality.
- REMOVE / CANCEL / MERGE: None.
- New repository files, dependencies, assets and APIs: None.
- Targeted test executions passed: 463.
- Protected files unchanged: 977.
- V27 through V30 APK hashes preserved.
- Production V65 remains the last verified active backend.
- No live provider call, quota consumption, deployment,
  APK rebuild, Firebase cleanup or GitHub push.
- DEFER: Broader inventory selection until compatible receipt
  recovery and provider payload handling are established.
- Limitation: Existing 20-item inventory selection bias remains.
- Limitation: Reordered drink matching is conservative lexical
  normalization, not general semantic equivalence.
- Limitation: Mocked-provider regression does not prove live diversity.
- Production qualification and physical acceptance pending.
- Rollback backup: C:\Users\23000\AppData\Local\Temp\VELORA-AI-DIVERSITY-R3-3b2be2ae-58c4-4361-b389-393e6fb362b4


<!-- VELORA-AI-DIVERSITY-R4-20261223 -->
## AI Balanced Inventory Selection - R4

- Status: Local implementation and targeted regression verified.
- MODIFY: functions/src/secure-groq-handler.js.
- MODIFY: functions/test/secure-groq-handler.test.js.
- Previous: fixed earliest twenty eligible inventory items.
- Current: for history-enabled generation above twenty eligible
  items, retain the earliest ten and select ten from the remaining
  eligible inventory using deterministic ticket-based rotation.
- For twenty or fewer eligible items, retain existing expiry order.
- Non-history selection remains unchanged.
- ADD: Internal resultSummary.selectionVersion value 1.
- Existing receipts without a selection version retain legacy
  reconstruction. Unknown versions fail closed.
- Existing response schema and usedCount maximum twenty retained
  for compatibility with the V30 Android parser.
- KEEP: Inventory maximum one hundred records and 32 KiB provider
  request guard.
- KEEP: Inventory digest, result digest, membership authorization,
  expiry checks and strict recipe validation.
- KEEP: R3 naming, readiness ranking and duplicate improvements.
- KEEP: Smart Cache, quota and single provider dispatch.
- KEEP: Cook Now, Staff permissions and all unrelated approved
  UI/UX and functionality.
- ADD: Three regression tests in the existing test file.
- REMOVE / CANCEL / MERGE: None.
- REPLACE: Fixed selection for new history-enabled generations
  with deterministic balanced selection.
- New repository files, dependencies, APIs and assets: None.
- Targeted test executions passed: 466.
- Protected files unchanged: 978.
- All V27 through V30 APK hashes preserved.
- No live generation, quota consumption, Firebase mutation,
  deployment, APK rebuild or GitHub push.
- Production V65 remains active.
- Limitation: Rotation increases potential ingredient coverage
  across generations but does not guarantee unique selections
  or diverse provider output.
- Limitation: Legacy receipt regression uses a small inventory.
  Large legacy receipt and rotation coverage qualification pending.
- Rollback risk: Older Workers do not understand selectionVersion.
  Receipts created after R4 deployment may not recover on V65.
  Deployment and rollback compatibility must be qualified first.
- Local rollback backup: C:\Users\23000\AppData\Local\Temp\VELORA-AI-DIVERSITY-R4-864cfcd0-042c-4432-b529-2623baf55f12


<!-- VELORA-AI-QUALIFICATION-R5-20261223 -->
## Final AI Qualification - R5

- Status: Local regression qualification and Worker dry-run build
  completed. Production deployment remains on hold.
- MODIFY: functions/test/secure-groq-handler.test.js.
- ADD: Five qualification tests within the existing test file.
- ADD: Test-only handler factory injection for legacy comparison.
- KEEP: All R3 and R4 production source unchanged.
- KEEP: V30 response compatibility and twenty-item request limit.
- KEEP: Strict validation, quota, Smart Cache, Cook Now, Staff
  authorization and all unrelated approved locks.
- Verification: 471 targeted tests passed, zero failures,
  skipped or cancelled.
- Rotation: Forty independent mocked tickets tested.
- Maximum inventory: 100 accepted; 101 rejected before dispatch.
- Provider payload: Long-name inventory fixture remains within
  existing 32768-byte request limit.
- Legacy recovery: Pre-R4 large inventory receipt recoverable
  under current handler without another provider dispatch.
- Rollback limitation: Pre-R4 selection implementation cannot
  recover a newly generated receipt requiring rotated stock
  outside its original selection. Recovery fails closed.
- Pre-R4 reference SHA256: E5CD5AAEFB0A8A5B66158A5DB3B084471103F003B205BF3921C71C23ABB15181.
- Reference is R3 source with legacy selection, not execution
  of the exact deployed V65 Worker.
- Local Worker candidate SHA256: 32F99F26E093923778F76378FF8AD07754F5E082331825554C0DD84263B3C07E.
- Candidate source map SHA256: 68B76337E8105526E1BF8958876F276E203F802A56E826FC2D590685B2252863.
- Candidate directory: C:\Users\23000\AppData\Local\Temp\VELORA-AI-QUALIFICATION-R5-a41d74b0-1f4c-49bd-9211-f616ac6e4797\qualified-candidate.
- Protected repository files unchanged: 979.
- V27 through V30 APK hashes preserved.
- REMOVE / CANCEL / REPLACE / MERGE: None.
- No production source change, new repository file,
  dependency, API, Firebase mutation or APK rebuild.
- No live provider request, quota consumption, GitHub push
  or production deployment.
- Production V65 remains the last verified active Worker.
- Deployment approval, rollback risk acceptance, candidate
  source provenance review and physical acceptance pending.
- Rollback backup: C:\Users\23000\AppData\Local\Temp\VELORA-AI-QUALIFICATION-R5-a41d74b0-1f4c-49bd-9211-f616ac6e4797.


<!-- VELORA-AI-PORTABILITY-R7-20261223 -->
## R6 Worker Provenance and R7 Test Portability

- R6 verified all 49 Worker source inputs against qualified V65.
- 48 inputs unchanged; only secure-groq-handler.js differs.
- 48 repository source inputs match the current working tree.
- The remaining node-built-in-modules:node:crypto input is an
  unchanged runtime-generated source map entry, not a missing
  application source file.
- Candidate Worker module syntax passed.
- MODIFY: functions/test/secure-groq-handler.test.js only.
- REPLACE: Temporary legacy backup loading with test-only
  reconstruction of the pre-R4 selection contract.
- Reason: Preserve reproducible regression tests after temporary
  backup deletion or repository transfer.
- Reconstructed normalized source matched the verified pre-R4
  reference during qualification.
- Verification: 471 targeted tests passed without the external
  legacy environment variable; zero failures, skipped or cancelled.
- KEEP: Existing production handler and qualified Worker candidate.
- KEEP: All approved UI/UX, Staff permissions, quota, validation,
  Smart Cache, Cook Now and receipt integrity.
- ADD / REMOVE / CANCEL / MERGE: No production changes.
- No new repository files or dependencies.
- Candidate SHA256:
  32F99F26E093923778F76378FF8AD07754F5E082331825554C0DD84263B3C07E
- Candidate rebuild not required.
- Limitation: Test-only reconstruction represents pre-R4 source,
  not execution of the exact deployed V65 runtime.
- Legacy rollback may leave some new rotated-stock receipts
  unavailable. Recovery remains fail-closed.
- Future changes to selection anchors require test reconciliation.
- Production V65 retained; deployment requires explicit approval.
- No live provider dispatch, quota consumption, Firebase mutation,
  GitHub push or APK rebuild.
- Rollback backup: C:\Users\23000\AppData\Local\Temp\VELORA-AI-PORTABILITY-R7-9bdd25b3-80f6-4695-8e87-87a4962dbf71.


<!-- VELORA-AI-PRODUCTION-20261223 -->
## AI Diversity and Reliability - Production Activation

- STATUS: Qualified R3-R7 Worker activated and verified.
- APPROVED: Production deployment and documented legacy rollback
  receipt limitation accepted by the project owner.
- REPLACE: Active V65 Worker traffic with the qualified AI Worker.
- Active Worker version ID: 0e99fdb5-c6cd-4345-b7de-f09b9bd1cad9.
- Active remote module SHA256: 32F99F26E093923778F76378FF8AD07754F5E082331825554C0DD84263B3C07E.
- KEEP: V65 rollback version ea93e54d-f893-41b4-b572-160b3ffb66e4.
- V65 rollback module SHA256: 30E0D965686C570C4059E749D209413A1AB636FA076EA636E41A7EB146784C3E.
- KEEP: V30 APK and all previously approved UI/UX and functionality.
- KEEP: Existing Worker configuration, 18 binding records,
  authentication safeguards and Staff authorization.
- Verification: 471 local regression tests previously passed.
- Verification: 49 source inputs compared; only the approved AI
  handler changed relative to V65.
- Verification: Exact uploaded remote module matched qualified
  candidate before and after activation.
- Verification: 100 percent traffic on the new Worker version.
- Verification: Historical operational settings matched and
  production settings and binding configuration preserved.
- Verification: Unsigned POST /ai/issue and /ai/generate both
  rejected with HTTP 401.
- No authenticated AI generation or live quota consumption.
- MODIFY: Production deployment and these six project documents.
- ADD / REMOVE / CANCEL / MERGE: No application source changes.
- No Firebase cleanup, APK rebuild, dependency changes or GitHub push.
- Limitation: Legacy rollback may leave some rotated-stock
  receipts unavailable; recovery remains fail-closed.
- Limitation: Secret binding metadata was verified, not secret values.
- Live recipe quality and physical smartphone/tablet acceptance
  remain pending.
- Documentation and deployment evidence backup: C:\Users\23000\AppData\Local\Temp\VELORA-AI-ACTIVATION-2c4ed8db-bea6-4aef-847a-c27b9176e03f.


<!-- VELORA-FINALIZATION-F01-20261223 -->
## V30 Final Physical Acceptance - 23 December 2026

- STATUS: User-confirmed physical acceptance 13/13 PASS.
- REPLACE: V29 with V30 as the latest accepted release candidate.
- KEEP: Earlier APKs and historical verification evidence.
- Accepted APK: VELORA-V30.apk.
- SHA256: 3FCB7FD8BFAE9B5A38C3FFA72EF9B0C8D56E7D8D25B6A61EFE7CE70F2B90AF23.
- Previously verified production Worker:
  0e99fdb5-c6cd-4345-b7de-f09b9bd1cad9.
- Production module SHA256:
  32F99F26E093923778F76378FF8AD07754F5E082331825554C0DD84263B3C07E.
- LOCK: All approved UI/UX and accepted functionality.
- No new feature development without explicit approval or
  authorized confirmed-defect repair.
- Final release remains pending finalization gates.

### Accepted Architecture Baseline

KEEP: Existing Flutter Android architecture, Firebase Auth,
Firestore, Cloudflare Workers REST API, Groq, Brevo, SQLite
transaction recovery and Shared Preferences.
Groq remains the sole active AI provider.
Limited Offline Mode remains read-only.
Preserve workspace isolation and version-aware receipt recovery.
The previously accepted legacy rollback receipt limitation remains.
No architecture or production source changes occurred in F01.

### F01 Change Control

MODIFY: Six existing project documents.
ADD: Physical acceptance and local preparation evidence.
REMOVE / CANCEL / MERGE: None.
KEEP: All application source and approved locks.
Restaurant requirements and catalog references captured.
Exact inventory dataset remains pending.
Workspace isolation references captured; no new live test.
No Firebase mutation, production deployment, live AI generation,
APK rebuild, new repository files or GitHub push.
Rollback backup: C:\Users\23000\AppData\Local\Temp\VELORA-FINALIZATION-F01-c628a88d-8f52-4fed-81d6-fcb493ef655d.
Preparation evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FINALIZATION-F01-c628a88d-8f52-4fed-81d6-fcb493ef655d\restaurant-preparation.


<!-- VELORA-FIREBASE-FC02A-20261223 -->
## FC01 / FC02-A-R3 Firebase Cleanup Checkpoint

- FC01 completed: 15 workspaces, 5 Auth accounts,
  22 membership records and 27 mappings.
- APPROVED REMOVE: W001 and W003-W015; A003-A005.
- KEEP: W002 Moka Cafe, A001 Owner and A002 Staff.
- Snapshot captured: 1227 documents across 11 root
  collections; zero missing parents.
- Previous membership verification failed because the
  audit incorrectly required a role in the user mapping.
- Corrected audit follows canonical membership role,
  active links, schemaVersion, ownerUid and generation.
- No Firebase schema, membership or Rules repair required
  by this specific audit mismatch.
- Protected canonical Owner and Staff checks passed
  against the captured snapshot.
- Protected inventory: 50 documents.
- Preliminary subtree manifest: 583.
- External dependency review: 381.
- Backup JSON checksums verified.
- Snapshot is not atomic and restoration is untested.
- Auth metadata is not a complete credential backup.
- No Firebase requests or mutations in R3.
- Destructive execution remains on hold.
- All approved UI/UX, functionality and V30 FULL LOCK.
- All previous cancellation decisions remain in force.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC02A-da264450-807c-44d4-9d44-cc1bfa57c200.

### F01 Catalog Correction

Actual ingredient catalog: 196 entries.
Restaurant-compatible: 84.
Previous count of one was an array enumeration error.
The approved Restaurant stock plan remains 50 ingredients.

Canonical authorization uses workspace membership role,
ownerUid, active membership and mapping links, schemaVersion
and matching optional generation. Mapping role is not
required by the inspected canonical contract.
No architecture modification performed.


<!-- VELORA-FIREBASE-FC02B-20261223 -->
## FC02-B Local Dependency Classification

- Existing qualified snapshot reused: 1227 documents.
- KEEP classification: 263.
- REMOVE CANDIDATE classification: 600.
- REVIEW REQUIRED: 364.
- Possible orphan identities: 26.
- Blocked parent deletions: 0.
- Protected mixed references: 0.
- All snapshot documents classified exactly once.
- Actual field shapes and source context captured.
- Candidate classification does not authorize deletion.
- Opaque keys and indirect references require source-based
  ownership confirmation before destructive execution.
- No Firebase requests, writes or deletions.
- Preserve W002, A001 and A002.
- All approved UI/UX, functionality and V30 FULL LOCK.
- All previous cancellation decisions remain in force.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC02B-fd8df615-aac1-404e-9e90-9ea5ef923bba.

Existing Firestore architecture preserved. Administrative
cleanup classification does not change canonical
authorization, AI quota, receipts or invitation controls.


<!-- VELORA-FIREBASE-FC02C-20261223 -->
## FC02-C Dependency Reconciliation

- Reused qualified snapshot of 1227 Firestore documents.
- KEEP: 264.
- REMOVE CANDIDATE: 896.
- REVIEW REQUIRED: 67.
- Historical identities linked exclusively to obsolete
  workspaces: 17.
- Opaque records: 25.
- Operational state reviews: 2.
- Blocked parent deletions: 0.
- Explicit workspace, account, ticket, invitation and
  usage-subject relationships evaluated.
- Historical identity candidates require approval before
  inclusion in a destructive manifest.
- Hashed invitation limit keys remain protected until
  actual source formula and ownership are verified.
- Snapshot freshness and operational lock qualification
  remain mandatory before deletion.
- No Firebase requests, writes or deletions.
- No application source, backend or APK changes.
- Preserve W002, A001, A002 and all approved locks.
- All previous cancellations remain in force.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC02C-70c2d1fe-3c06-44fe-8cba-2a1b6feb2e90.

Administrative cleanup preserves existing canonical
authorization, AI quota, invitation controls and
operational recovery. No architecture change.


<!-- VELORA-FIREBASE-FC02D-20261223 -->
## FC02-D Final Local Manifest Preparation

- Reused qualified snapshot of 1227 Firestore documents.
- KEEP: 266.
- Approved-scope candidates: 589.
- Additional approval candidates: 323.
- Total proposed removal: 912.
- Retained unresolved: 49.
- Historical identities: 17.
- Invitation limit keys uniquely matched:
  23 of 23.
- Blocked parent deletions: 0.
- Auth deletion candidates: 3.
- Manifest SHA256: 87df61021b7fa6d836187d4ebc8354d7c6aee49af9e9e2d4038cfc70ffc96d42.
- Source-proven SHA-256 invitation limit derivation used.
- Unresolved identities and operational locks retained.
- Additional historical and external dependency candidates
  require explicit scope approval.
- Local manifest is not authorized for destructive execution.
- Fresh Firebase readback, operational qualification and
  deletion approval remain mandatory.
- Snapshot restoration remains untested.
- Auth metadata does not preserve complete credentials.
- No Firebase requests or mutations.
- No application source, backend or APK modifications.
- Preserve W002, A001 and A002.
- All approved UI/UX and functionality FULL LOCK.
- All previous cancellations remain in force.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC02D-bc4d4507-01d5-4dc3-b563-25c0c762586b.

Invitation limits use SHA-256 keys derived from UID,
operation and time bucket. Administrative reconciliation
does not modify rate limiting or authorization.


<!-- VELORA-FIREBASE-FC02E-20261223 -->
## FC02-E Fresh Production Read-Only Verification

- User approved FC02-D scope for fresh verification only.
- Approved manifest SHA256: 87df61021b7fa6d836187d4ebc8354d7c6aee49af9e9e2d4038cfc70ffc96d42.
- Proposed removal: 912 Firestore documents.
- Proposed retention: 315 Firestore documents.
- Additional candidates: 323.
- Linked historical identities: 17.
- Auth removal candidates: 3.
- Fresh Firestore documents: 1227.
- Fresh root collections: 11.
- Fresh Auth accounts: 5.
- Added documents: 0.
- Missing documents: 0.
- Changed documents: 0.
- Auth differences: 0.
- Snapshot unchanged: True.
- Protected issues: 0.
- Retained dependency reviews: 0.
- Parent conflicts: 0.
- Operational locks: 2.
- Operational locks in removal scope:
  0.
- Operational locks preserved pending exact contract qualification.
- Fresh evidence is a sequential read, not an atomic snapshot.
- No Firestore data or Auth mutations.
- No application source, backend or APK modifications.
- No destructive authorization granted.
- Preserve W002, A001 and A002.
- All approved UI/UX and functionality FULL LOCK.
- All previous cancellations remain in force.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC02E-dfa859b8-baa0-44b0-9b0f-fabc452f73ef.

Production Firestore and Auth were inspected using existing
Firebase CLI authentication. Canonical authorization,
operational locks, quota and invitation controls unchanged.


<!-- VELORA-FIREBASE-FC02F-20261223 -->
## FC02-F Local Dependency and Execution Gate

- Approved read-only verification scope: 912 documents.
- Retained Firestore records: 315.
- Obsolete Auth targets: A003, A004 and A005.
- Preserve A001, A002 and W002 Moka Cafe.
- Approved manifest SHA256: 87df61021b7fa6d836187d4ebc8354d7c6aee49af9e9e2d4038cfc70ffc96d42.
- Nested dependency hits: 4.
- Protected removal hits: 0.
- Operational locks: 2.
- Operational lock conflicts:
  2.
- Parent conflicts: 0.
- Local reference gate passed:
  False.
- Planned conditional batches: 10.
- Recovery documents: 912.
- Actual operational source semantics captured for review.
- Exact-string dependency checks do not prove all
  indirect or encoded relationships.
- Fresh execution preconditions and separate destructive
  approval remain mandatory.
- Auth deletion must occur after Firestore verification.
- Recovery restoration remains untested.
- No Firebase requests or mutations.
- No application source, backend or APK changes.
- All approved UI/UX and functionality FULL LOCK.
- All previous cancellations remain in force.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC02F-c10d1e85-b0f3-4760-b9c7-72ae47e4e58d.

Existing AI operational locks, receipts, quota controls
and canonical authorization remain unchanged.
Administrative deletion is not an application feature.


<!-- VELORA-FIREBASE-FC02G-20261223 -->
## FC02-G Targeted Operational Lock Resolution

- Original approved read-only scope: 912 documents.
- Two retained AI workspace locks reviewed.
- Ownership qualified: 2 of 2.
- Conditional expiry evidence consistent:
  2 of 2.
- Potential additional removals:
  2.
- Hypothetical removal: 914.
- Hypothetical retention: 313.
- Hypothetical dependency hits:
  0.
- Hypothetical protected hits:
  0.
- Hypothetical parent conflicts:
  0.
- Actual quota implementation captured for semantic review.
- Numeric timestamp interpretation is conditional until
  source semantics are confirmed.
- Original approved manifest remains unchanged.
- Revised manifest is hypothetical and not authorized.
- Auth removal targets remain A003, A004 and A005.
- Preserve W002, A001 and A002.
- Administrative testing data cleanup only.
- KEEP all AI generation tickets and request mechanisms,
  Groq, quota, Smart Cache, recovery and security logic.
- No Firebase requests or mutations.
- No application source, backend, Rules or APK changes.
- All approved UI/UX and functionality FULL LOCK.
- All previous cancellations remain in force.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC02G-4d5349fd-fec7-4eea-98bc-1b607ec365e2.

KEEP existing AI quota, ticket, receipt and lock
architecture. Only obsolete testing documents are
under administrative cleanup review.


<!-- VELORA-FIREBASE-FC03-BLOCKED-20261223 -->
## FC03 Firebase Cleanup Execution Stopped

- Status: BLOCKED_OR_PARTIAL.
- Approved manifest SHA256: 92ff109c1de5c28263b105261fa31e6507937baf6bc56094e6d3abe18f862f46.
- Verified Firestore removals:
  0.
- Verified Auth removals:
  0.
- Execution stopped on a failed or unknown condition.
- Reason: Production document count changed.
- Actual production state requires reconciliation.
- Do not rerun the destructive command automatically.
- No automatic restoration or further deletion authorized.
- Preserve execution journal and recovery evidence.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC03-e76c6ffd-901b-4b8a-89a3-9626e4c66a26.
- All approved functionality and architecture FULL LOCK.
- All previous cancellations remain in force.



<!-- VELORA-FIREBASE-FC03R2-20261223 -->
## FC03-R2 Production Reconciliation

- Approved removal manifest: 92ff109c1de5c28263b105261fa31e6507937baf6bc56094e6d3abe18f862f46.
- Original baseline: 1227 documents.
- Fresh documents: 1231.
- Added: 4.
- Missing: 0.
- Changed: 0.
- Changed removal targets: 0.
- Missing removal targets: 0.
- Changed retained records: 0.
- Missing retained records: 0.
- Dependency hits: 0.
- Parent conflicts: 0.
- Protected reference hits: 0.
- Protected integrity: True.
- Protected inventory: 50.
- Auth unchanged: True.
- Original targets unchanged: True.
- Local reference gate: True.
- Existing 914-document destructive approval retained.
- No additional deletion targets authorized.
- No Firebase mutations performed.
- All approved UI/UX and functionality FULL LOCK.
- KEEP all existing AI mechanisms and security.
- All previous cancellations retained.
- Production backend and accepted V30 APK unchanged.
- Fresh execution preconditions remain mandatory.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC03R2-7b95b64d-534e-4d9b-82d9-81ab449a346e.

### FC03-R4 execution and verification

FC03-R4 deleted and verified 914 approved Firestore documents and 3 exact Auth users. All 317 retained documents, including the four additional records, remained unchanged. All 14 obsolete workspace roots are absent. The remaining workspace is Moka Cafe, with 50 inventory items and two unchanged protected Auth accounts. Restaurant Demo is the next separate approval gate.

The batch preserves all database mechanisms and application source. Sequential readbacks are not globally atomic. The execution journal and recovery evidence are external to Git. Firestore backups do not restore original server metadata, and Auth metadata cannot restore original credentials or sessions. No automatic restoration is authorized.

Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC03R4-89eedb80-8545-4f4c-b0b2-e06099f737eb.

### VELORA-RESTAURANT-DEMO-2026-12-23

Restaurant population reused authenticated inventory creation. Each creation produced an inventory item, initial stock movement and activity record through the existing atomic mutation contract. No architecture changes.

Verification: 50/50 authenticated creations; 150 new inventory-related records; protected Moka collections unchanged; V30 APK and protected source hashes unchanged. No backend deployment or GitHub synchronization in this batch.

Recovery: retained local manifest, before/after snapshots and mutation journal. No automatic deletion or rollback of production records.
