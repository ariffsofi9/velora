## Historical authorized V41 release tasks

- Complete selective source and documentation synchronization.
- Qualify the REAL Worker bundle and verify production baseline and rollback compatibility.
- Upload an inactive Worker version; independently verify remote module and configuration before promotion.
- Build and verify V41 APK using qualified production configuration and retained signing identity.
- Stop for smartphone/tablet physical acceptance and explicit FULL LOCK.
- Keep V42 UI/UX and V43 Dataset Import implementation on hold.
- Retain costing, forecasting, business AI, unresolved regression and final cleanup tasks.

## Historical V41 release and acceptance gates

- Record V40 physical acceptance as 8 PASS, 1 FAIL and 6 PENDING. Preserve the eight passed workflows in [PROGRESS.md](PROGRESS.md).
- Await separate approval for the V41 Worker deployment and Android APK build. Verify remote module identity, configuration, traffic, package, version, signer and APK hash.
- On approved phone and tablet hardware, verify ingredient relevance, per-serving amounts and units, unresolved mapping, incomplete-save protection, registration at insufficient stock and same-ticket recovery. Recheck the locked V40 workflows and verify English/Malay and Light/Dark presentation.
- Obtain physical acceptance and FULL LOCK before application source synchronization. Follow the [milestone order](docs/ROADMAP.md) for all subsequent work.

## Historical checkpoint - V39 pending release work

- Verify V39 on approved Android phone and tablet hardware after approval to produce a candidate APK.
- Verify the production Smart Menu route, shared quota and recovery after authorization for production qualification.
- Synchronize application source only after physical acceptance and FULL LOCK. Verified documentation-only changes synchronize automatically.
- Defer Ingredient Cost, Menu Costing, Dataset Import, forecasting qualification and Profit Optimization to their approved milestones.

<!-- VELORA-V38-ACCEPTED BEGIN -->
## V38 accepted checkpoint

COMPLETED: V38 build recovery, remote module verification and all 12 physical acceptance checks.
CURRENT: V38 acceptance checkpoint and GitHub synchronization.
NEXT: Await screenshot-based refinement scope for V39.
ON HOLD: Moka Cafe reset and Dataset Import.
PENDING: Integrated business AI, forecasting, promotion, Smart Restock, interrupted recovery and final release regression.

<!-- VELORA-V38-ACCEPTED END -->

# VELORA — Task queue
## Current checkpoint — 25 December 2026

Historical checkpoint (superseded): V38 was FULL LOCKED when V39 local development began. See the current V41 checkpoint above.
## Remaining tasks

- R5 applied and integrity verified; reconcile unresolved technical contracts during relevant development.
- Menu editor permissions and mutation interaction tests completed locally; remaining Cook Now qualification: prioritize actual Menu deduction, receipt handling, refresh and physical SQLite recovery after backend compatibility verification. Additional synthetic modal teardown and in-flight disposal qualification are deferred to final regression.
- Dataset Import design and implementation; validate Cafe Dataset V2 without live population.
- Dashboard Business Overview; integrate existing forecasting and Business-First Discover AI; resolve Promotion Data Access HTTP 503.
- Refine recipe accuracy, naming, photo matching, freshness strategy and integrated quota/cache qualification.
- Custom Gallery blocked by secure shared storage; persistent business AI cache deferred.
- Resolve remaining regression evidence, production verification, phone/tablet acceptance, final cleanup, authorized Firebase cleanup, GitHub synchronization and FYP handover.

## Evidence and precedence

Current sections supersede historical decisions. Full original section evidence is retained in [PROGRESS.md](PROGRESS.md) under the historical evidence registry. Historical records are not active instructions. Consult actual source for unresolved contracts.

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

### Active task checklist
- [x] Actual source and dependency audit
- [x] Verified backup
- [x] V41 source synchronization
- [x] Identify inactive V41 Worker candidate
- [x] Verify remote candidate module and configuration
- [x] Promote qualified candidate
- [x] Build and verify V41 APK
- [ ] Physical acceptance
- [ ] Global theme and scoped Dashboard implementation
- [ ] Inventory/Menu refinement and costing
- [ ] Dataset import and forecasting evaluation
- [ ] Discover/Insights and full AI integration
- [ ] Final qualification and release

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

## Open V42 qualification and release tasks

- On authorized phone and tablet hardware, retest manual Add Menu, generated ingredient and price prefill, and menu-name-first Auto-Fill Ingredients. Keep the four unchecked V41 scenarios open until measured: missing ingredient confirmation, incomplete save rejection, zero stock and pending recovery without duplicate generation or deduction.
- Recheck the eight previously passed workflows, English/Malay, light/dark and accessible compact layouts. Qualify switched workspaces and real data coverage through the existing Business Insights route.
- Await approval before selective GitHub synchronization, deployment or an APK build. Confirm Worker/client compatibility and rollback treatment for version-2 Discover receipts. Keep the V38 accepted APK and V41 test APK.
- Keep costing, dataset import, real-data forecast qualification and full Dashboard Business AI integration in the approved order in [ROADMAP.md](docs/ROADMAP.md).

## V43 open qualification and contract decisions

- Qualify the implemented Inventory and Menu experience on physical Android phone and tablet hardware. Keep the V41, V42 and V43 acceptance results separate.
- Approve a durable ingredient cost contract using integer sen and a positive supported quantity/unit basis. Decide how rates are sourced and updated, who may view and write them, when rounding occurs, and whether menu selling price represents one serving or a batch. Preserve historical sales snapshots and all Staff permission boundaries. Complete batch cost, per-serving cost, estimated gross profit and margin tests after approval.
- Review V42 and V43 together before selective synchronization or a coordinated Worker/client rollout. The V41 Worker cannot recover V42 selection-version-2 Discover receipts, so resolve such receipts before any downgrade. Keep the accepted and candidate APKs and do not populate data.

## V43E-A.1 acceptance

Review the updated header screenshots and confirm V43E-A.1 on phone and tablet after a separately authorized build. V43E-A physical acceptance is already recorded. Defer V43E-C, and retain the V43F contract approval gate.

- Review the phone and tablet Flutter screenshots recorded in [Progress](PROGRESS.md). Keep V43E-A.1 visual approval and physical Android qualification open for the revised header and its Owner/Staff controls.
- Keep V43D Dashboard and bottom navigation locked. V43E-B is locally qualified for Dashboard and floating navigation.
- V43F implementation is locally verified. Confirm production compatibility and physical acceptance.
- Keep Git synchronization, deployment and APK release subject to separate approval.

## V43E-B Dashboard and floating navigation

**Latest V43E-B.1 decision:** Review V43E-B.1 actual Flutter rasters before V43E-C. Verify Dashboard density, soft colors, charts, recommendation grid, recent activity and protected floating navigation on phone/tablet. After physical acceptance, lock UI/UX and begin scoped AI improvement. Firebase cleanup and costing contracts retain separate approval gates.

Review the consolidated V43E-A.1 and V43E-B presentation for V43E-C before starting AI improvement or authorizing an APK.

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

### Current Task Checkpoint

- [x] V43E-C Gradle APK build and qualification.
- [x] Smartphone physical UI/UX acceptance.
- [x] Tablet physical UI/UX acceptance.
- [x] Final accepted UI/UX lock.
- [x] Acceptance documentation update, subject to batch verification.
- [ ] Approved GitHub commit and push.
- [x] Close the historical Antigravity workflow. Pure PowerShell through VS Code Terminal is the default.
- [ ] Approved AI accuracy and recommendation improvements.
- [x] Menu category and costing contract approval.
- [ ] Selective Firebase cleanup approval and verification.
- [ ] Intelligent Dataset Import.
- [ ] Predictive Demand and Business Decision Intelligence.
- [ ] Final AI integration and production qualification.
- [ ] Final release and FYP handover.

## AI Batch 01 tasks

- DONE (local): Smart Menu generic-to-specific matching with zero false-positive automatic matches in labelled fixtures.
- PENDING: Worker deployment qualification (separate approval); physical Smart Menu verification; forecast baseline and tests; deterministic Smart Prepare/Restock allocation (next batches, not approved).
- V43F is locally verified. Dataset import contracts remain pending.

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
- [x] AI Batch 02A forecast source inspection.
- [x] AI Batch 02B forecast regression qualification.
- [ ] AI Batch 03 naive baseline evaluation.
- [ ] Resolve zero-demand representation and monthly history limitations in an approved future batch.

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
- [x] AI Batch 02B forecast regression qualification.
- [x] AI Batch 03 synthetic baseline evaluation.
- [ ] AI Batch 04 Smart Prepare logic.
- [ ] Future real-business forecast evaluation.
- [ ] Approved multi-month and genuine zero-demand contracts.
## AI Batch 04B - Smart Prepare

Completed locally: Smart Prepare inspection, stock-capacity calculation, forecast cap, bilingual recommendation and targeted regression. Next: Smart Restock. Pending: actual workspace evaluation, physical acceptance and authorized GitHub synchronization.

Verification: 00:05 +123: All tests passed!
Rollback: C:\Users\23000\AppData\Local\Temp\VELORA-AI-BATCH04B-20261225-230921-929
Limitations: synthetic evidence only; no multi-menu allocation, production deployment or device acceptance.

## AI Batch 05B - Smart Restock

Batch 05B local Dashboard Restock qualification completed. Pending: dedicated Dashboard integration tests, live workspace verification, device acceptance and consolidated GitHub synchronization. Next development batch: AI Batch 06.

## AI Batch 06B - Recipe Accuracy

Completed: targeted spaghetti identity qualification. Pending: catalog alias coverage, representative live semantic evaluation, deployment and physical acceptance. No model training or live quality improvement is claimed.

## AI Batch 06C - Complete Recipe Generation

Completed locally: Batch 06C-R2 prompt refinement and regression recovery. Pending: catalog compatibility, representative live recipe evaluation, deployment and physical acceptance.

## AI Batch 07C - Bilingual Photo Matching

Completed locally: targeted bilingual photo alias refinement. Pending: representative live photo accuracy and Android acceptance.

## AI Batch 08E - Memory Preview Validity

Completed locally: memory preview TTL refinement. Pending: persistent ingredient identity, candidate timestamp lifecycle and final cache efficiency evaluation.

## AI Batch 08F - Candidate Qualification

Completed: candidate inventory revalidation qualification. Pending: persistent identity, rotation timestamp lifecycle and final cache closure.

## AI Batch 08G - Rotation Lifecycle

Completed locally: qualified rotation preview retention and timestamp preservation. Pending: persistent ingredient identity, expired merged-preview qualification and quota/recovery verification.

## AI Batch 08H - Fresh Preview Integrity

Completed locally: fresh preview retention after expired previous preview. Pending: persistent ingredient identity, production acceptance and quota/recovery.

## AI Batch 09 - Quota and recovery qualification

Batch 09 local quota qualification is complete. Keep persistent cache ingredient identity, live verification and deployment open. Continue category and costing under the independently approved V43F contract.

## V43F - Menu category and costing

V43F implementation and local regression are complete. Keep Rules runtime checks, coordinated Worker/Rules/client release, physical acceptance, Git synchronization and V43G cleanup open. Persistent cache ingredient identity remains pending.

## V44 completion and next milestone

- V44A, V44B.1, V44B.2 and V44B.3 are locally qualified and locked. Keep production verification and physical Android smartphone/tablet acceptance open.
- V45 is synchronized. Begin V46 after V45A qualification. Keep V47A dataset preparation and evaluation and V47B, optional V47C and V47D ahead of V43G.
- Pause searches for additional datasets unless there is a material gap. Qualify licensing, cleaning and evaluation before using candidate Coffee Shop Sales, Restaurant Sales and Recipes datasets. Notebook files are methodology references.
- Keep XLSX and secure semantic mapping deferred. Preserve the V43F and AI Foundation release gates, persistent cache ingredient identity work and the accepted V43E-C baseline.
- Synchronize the approved V44B checkpoint only after explicit authorization. Preserve the Wrangler cache edit and all retained APKs.

V45 qualification is complete locally. Keep the 156 prior passes and one R1 targeted pass as combined evidence. Retain the synchronized 14-file V45 checkpoint. Defer external evaluation until suitable files and provenance are verified. No additional dataset searches are planned absent a material gap.

V45A implementation and local qualification are complete. The V45A checkpoint is synchronized. V46 qualification is pending.

Keep production verification and physical Android smartphone/tablet acceptance open. Prepare schema-validated datasets for established and new F&B workspaces. Cafe is the primary quantitative case, with optional restaurant secondary validation. Keep period cancellation and reopening deferred. Retain optional V47C and controlled V47D API usage, and preserve the roadmap through V49.

Historical V46 qualification plan: qualify in VS Code PowerShell using Dashboard, scoped Insights and Cook Now stock fixtures. Check general F&B cold start and English/Malay physical presentation. Cafe remains the primary quantitative FYP case, with optional restaurant secondary validation. Keep Groq UI activation and multi-menu allocation deferred.

Qualify the approved UTC calendar-date comparison repair before V46 coverage closure. Add focused revenue, stock-aware promotion, fallback and bilingual phone/tablet recommendation assertions in existing fixtures. Keep GitHub synchronization, production verification and physical acceptance pending.

Run native V46-R1 formatting, analysis and targeted Flutter qualification. Include the existing Menu costing visibility and expiry threshold fixtures. Preserve the previous backend evidence and keep production, synchronization and device acceptance separate.

Native formatting, scoped analysis and Dashboard, Insights, Cook Now, costing visibility and expiry regressions are complete. Final local execution evidence is recorded. Use verified descriptions for FYP writing and retain internal traceability separately.

V46 local qualification is complete. The approved V46 scope synchronized at ba9de956, excluding the Wrangler cache. Keep production verification and physical smartphone/tablet acceptance open. Groq Business AI UI activation was deferred to V47 at this checkpoint and keep multi-menu shared-stock allocation deferred. Menu Pricing Assistance requires separate approval.

## Groq Business AI checkpoint follow-up

- Local scoped qualification and approved GitHub synchronization are complete. Preserve the verified Worker and Flutter evidence and the excluded Wrangler cache.
- Preserve the verified separate native Gradle baseline APK and establish deployed Worker compatibility. Obtain separate approval for deployment if required. Capture controlled baseline evaluation evidence before optimization or training.
- Keep direct Business Insights reconnect, production compatibility, culinary accuracy, dataset provenance and real-data evaluation as open evidence items. Follow the [approved master plan](docs/ROADMAP.md#approved-master-plan).

## Pre-training baseline APK and Worker compatibility

Baseline APK build and artifact verification are complete. Obtain approval for the compatible REAL Worker deployment scope covering shared dataset import, historical sales, monthly Insights and the qualified Owner-only Business AI lifecycle. Verify module provenance, runtime configuration, rollback readiness and existing Rules compatibility before any traffic change. Freeze server evidence before optimization and reserve mandatory smartphone and tablet acceptance for final release. No training, dataset import or production calls were performed in this reconciliation.

## Qualified Real Cloud Worker preparation

Firestore Rules readback verified the exact missing Owner-only purchase-rate match. Resolve the Rules compatibility gate before upload or promotion. After Rules qualification, verify the inactive remote candidate module and bindings, recheck active traffic and then qualify non-mutating production behavior. Formal baseline device testing is cancelled. Retain informal APK review, controlled AI evaluation and mandatory final device acceptance.

## Firestore Rules readback and deployment readiness

Authenticated readback confirmed the active Rules do not grant the qualified Owner purchase-rate get. Separate approval to publish the unchanged qualified Rules source is granted. Execute only through the gated native release run. Verify the active release and source digest after publication before preparing the Worker traffic-change command. Keep the existing candidate and baseline APK.

## Qualified Firestore Rules and REAL Worker release preparation

Run the consolidated release script through native VS Code PowerShell with approved Cloudflare credentials. Reconcile actual Rules and Worker identifiers, runtime parity and safe route observations only after reading the native output. Keep APK, source, cache, and retained qualification locked.

## Release Integrity Guard Repair

Resume the existing native release with `-ResumeAfterRules` after local integrity qualification. Require fresh pointer and digest readback for the already-published Rules, then qualify the inactive Worker before promotion. Review native evidence before updating Worker status.

## Worker Upload Reconciliation

Use the existing authorized Cloudflare workflow with version read and write access for `rest-api`, then run the existing native `-ResumeAfterRules` command. Keep inactive module and binding parity, traffic promotion and Rules guards. Do not publish Rules again.

## Rules Readback Reliability Repair

The repair checkpoint handed off read-only post-promotion verification for version 72. Preserve the verified V41 rollback target and the prior Rules export.

## Final Production Evidence Reconciliation

Production release verification and configuration freeze are complete. Obtain approval for the exact eight-document synchronization. Next development milestone is Dataset Preparation & AI Baseline Evaluation. Retain pending authenticated positive-path checks and mandatory final Android smartphone and tablet acceptance.

## Dataset Requirements and Preparation

### Proposed evaluation protocol for approval

1. For each authorized source retain a checksum, retrieval date, license or business consent, extraction window, timezone and currency evidence, source-to-field mapping and transformation/rejection ledger. Remove customer/Staff identifiers and credentials, pseudonymize workspace and transaction identities reproducibly, keep snapshots outside production, label synthetic material, and isolate dev cases from held-out evaluation. Check duplicates, missing links, exact MYR sen, unit families, reconciled revenues and chronology before qualifying inputs.
2. Ground truth: freeze approved ingredient identities and bilingual/catalog equivalents, required per-serving amount and unit family, batch yield, expected unmatched/ambiguous entries, inventory and expiry snapshots, sales-day coverage and expected deterministic actions. Record scenario ID, feature, input and snapshot hashes, locale, expected behavior, actual output, metric, result, config and evidence location, run timestamp, cache state, failure category and reviewer scores. Use identical cases and conditions before and after optimization. Separate development and held-out cases by menu/recipe family or time where possible.
3. Discover: report structural-valid outputs over attempted requests, recognizable names, ingredient availability and compatibility, exact units, yield, coherent instructions, locale and photo identity. Validate evidence and safety separately. Existing Discover policy preserves expiry exclusion; near-expiry preference is not a Discover scoring requirement. For Smart Menu measure precision TP/(TP+FP), recall TP/(TP+FN) and harmonic-mean F1 on resolvable links. Unsafe automatic assignments are FP, missed resolvable links are FN; genuinely missing or ambiguous cases score separately by correct abstention/review, never as successful links. Report exact unit conversion, per-serving correctness and batch scaling separately. Report quantity reviewer tolerance only after defining acceptable recipe ranges with the reviewers. Keep Owner review.
4. Business AI: check deterministic evidence and current readiness, exact sales and finance provenance, insufficient-data withholding, stock usability and workspace isolation. Assess Groq advice for relevance, feasibility, fidelity and bilingual clarity, not for ownership of stock, forecast or monetary values. Expiry context applies only as implemented, including V46's exact preparation-demand tie within today through day three. Use two independent bilingual/culinary reviewers where feasible, blinded to configuration, with adjudication for disagreements. Proposed scale per criterion: 0 unsafe/unsupported, 1 substantial correction, 2 usable with minor correction, 3 correct and actionable. Suggest zero accepted authority/safety or unsupported monetary violations because these are hard contracts. Use pilot agreement and dispersion to propose quality/latency thresholds for Owner approval. No experimental threshold is approved yet.
5. Forecasts: chronological rolling origins with unseen seven-day periods, same matched observed targets for naive last value, average and regression, no future data leakage, no random split. MAE = mean absolute error; RMSE = root mean squared error; MAPE = mean absolute percentage error ?100. Report production-compatible MAPE as unavailable if any actual is zero; any supplementary nonzero-only MAPE must state its denominator. Report n, excluded/missing dates and eligible menus per origin, model and calendar coverage. Aggregate micro MAE by target count, pooled RMSE from squared errors, and compare per-menu and macro results separately. Verified zero targets can be used in offline MAE/RMSE with the evaluation calendar. No new performance results are available.
6. Efficiency: record end-to-end timings, provider latency only when observable, attempt/rejection/timeout/capacity categories, provider calls, committed successes and quota deltas. Report Discover hit rate as eligible cache hits over eligible reads, and avoided provider calls against matched cold cases. Keep cold and warm runs separate. Observe receipt recovery without replay; separate provider activity from committed success and account for provider safeguards. The 12-hour cache is Discover-specific.
7. Proposed schedule: qualify inputs and run deterministic/replay cases offline first; after separate approval pilot up to 12 fresh successful calls per authorized workspace window (four each for Discover, Smart Menu and Business AI, balanced across locales), leaving eight under the shared limit of 20. Record server allowance before each slot and stop earlier on provider guards, depleted quota or evidence drift. Continue in separately approved 24-hour windows with repeated matched runs where feasible. A provider attempt may occur without charging a committed success. Preserve raw outputs and reviewer records securely. Freeze baseline results before any optimization. Prompt/context refinement, deterministic validator/matcher changes, statistical forecast evaluation and LLM weight fine-tuning remain distinct. Do not tune against held-out answers.

Next approval: prepare the minimum permission-cleared cafe snapshot and labeled offline evaluation fixtures from reviewed materials. Approve any actual dataset acquisition/generation, independent review plan and controlled provider run separately.

## Dataset Qualification, Transformation and Ground Truth Preparation

Approve an offline pilot using the synthetic English/Malay cases and one locked forecast origin first. Verify actual preview acceptance in an offline harness when approved, then review exact and bilingual matches, missing/ambiguous links, readiness and evidence withholding. Assign independent human reviewers to named culinary and advisory criteria. Obtain original title and publisher, version/source URL, usage terms or business permission, geography, currency, transaction grain and business-date evidence before admitting any conditional external data. Keep live provider evaluation, production import and training out of this milestone.

## Unified Dataset Preparation and Offline Validation

Use the external ground-truth checklist to obtain independent culinary, locale and advisory review before an approved controlled AI baseline pilot. Preserve held-out assignments. Require separate approval for real-world data, workspace import, live provider usage, optimization and any future XLSX, naming or catalog implementation. No owner verification or production execution was performed by the offline pilot.


### Business-exclusive menu images - pending approval

Optional custom images for business-exclusive menus remain a
proposal only. No implementation, storage architecture, API,
dependency, gallery or camera addition is approved.

Existing developer-controlled bundled image catalogs,
automatic verified mappings and fallback behavior remain
unchanged.

Workspace isolation, storage authorization and cross-device
availability require separate inspection and approval before
implementation.

This proposal does not supersede the frozen baseline or
authorize any application source or image asset modification.

## Ground Truth Review and Controlled Baseline Pilot Preparation

Proposed ceilings are four successes per feature, 12 overall, eight reserved, and 16 total provider attempts with six per feature. Actual case availability gives a conditional maximum of five fresh successes (D01?D03, SM01 and BA01). No live run is currently authorized. Admission counters and client request counts do not establish measured provider attempts per feature or experimental window. Approve observability and a serialized, authorized execution plan before any live pilot. Obtain independent reviewer scores, qualify current-date stock and business context, and approve isolated synthetic workspaces separately. Preserve original case inputs, assignments and frozen dates.

## Live Evaluation Dataset Alignment and Documentation Synchronization Preparation

Synchronize the eight reviewed documents together through the prepared PowerShell handoff after approval. D01, D02, D03, SM01 and BA01 remain a conditional five-success maximum. D03's expired-stock arm is offline only. BA02 stays a cold-start withholding case, BA03 separates Staff denial and Owner review, and REL01 stays offline. Current live allocation is zero. Keep the 20-success production allowance and proposed limits of 12 total and four per feature, with 16 total attempts and six per feature.

## AI Baseline Evaluation

Remaining ordered approval gates within AI Baseline Evaluation: authorize the isolated accounts/workspaces, supported CSV imports and authenticated acceptance; confirm provider-attempt observability and serialized stop controls; recheck Malaysia date, quota and snapshots; authorize the conditional D01, D02, D03, SM01, BA01 pilot; obtain blinded independent reviewer judgments. Maximum five cohort successes under proposed 12 overall/four per feature and 16 total/six per feature attempt ceilings. Authorized live allocation remains zero.

### Remaining baseline qualification

First qualify retained dispatch and terminal evidence in the existing Cloudflare Observability view. If that evidence is unavailable, seek separate approval for minimal correlated dispatch and terminal logging. Obtain the existing Owner account reference and explicit creation or reuse and CSV import authorization for the two synthetic workspaces. Accept receipts and verify quantities, counts and historical ledger-only behavior before considering the preapproved conditional D01, D02, D03, SM01 and BA01 pilot. Collect independent scores only after real outputs exist.

### Minimal provider observability

After separate release approval, verify the inactive module digest and complete remote runtime parity against version 72, verify active Rules and traffic, and only then consider promotion. Confirm retention, ingestion delay and required event correlation with a separately authorized in-budget pilot request. Keep one request outstanding and reconcile terminal, validation, quota and receipt. Retain the five-case, five-success initial cap and wider 12-success/16-attempt overall and four-success/six-attempt per-feature ceilings.

### Qualified production telemetry release

Qualify provider-event completeness with a separately authorized in-budget cohort request after workspace and runtime import gates pass. Continue independent review after pilot outputs exist.

### Historical sales Android acceptance

Capture the Android-selected CSV hash, entered source and dates and local business date. Inspect saved import status using the signed-in Owner and existing Check saved imports workflow. Keep historical physical acceptance and baseline evaluation gated. No repeat New Cafe ingredient/menu acceptance is required under the Owner equivalence decision.

### Historical sales partial import

Use the authenticated Owner's Check saved imports and capture the final committed, unknown, rejected and pending counts with timestamp and progress state. Reconcile both monthly ledgers. Preserve committed transactions, abstain from replay and obtain approval if a new continuation contract becomes necessary.

### Historical sales recovery readiness

Record the original historical import prefix, complete a status-only check, and capture the committed, pending, rejected and unknown tallies before authorization for continuation. Verify both monthly ledgers, unchanged stock and the four retained menus before marking baseline evaluation readiness.

### Interrupted import dismissal

Capture a device recording of the interrupted dialog, enabled Close tap and resulting behavior, plus timestamp and redacted import status or admission evidence. Preserve the local journal. Reconcile the remaining receipts before any continuation.

### Dataset import reliability investigation

Profile the authorized full-size status path offline, retaining workspace authorization, historical validation and receipt identities. Obtain approval to move execution ownership to the existing workspace coordinator and introduce a cooperative stop-dispatch boundary before implementing Cancel, Hide and Reopen. Keep Android acceptance and final receipts pending.

### Dataset import session and status optimization

After separate approval, qualify the corrected Worker under production CPU limits and perform Android acceptance of Cancel, Hide, Reopen and Close. Reconcile the 139 historical outcomes by receipt only before considering production continuation.

### Dataset Import production deployment

Keep production CPU verification, corrected APK build, physical acceptance and receipt-only reconciliation of 139 unresolved rows deferred. Live AI Baseline Evaluation remains incomplete. Preserve frozen inputs and model configuration before any optimization or comparison.

### Consolidated AI evaluation readiness

Recheck Malaysia date and the original snapshots, establish authority and cache/budget conditions, and qualify real telemetry with the first explicitly authorized in-budget pilot action. Keep BA01 gated on authoritative current-month coverage after receipt-only reconciliation. Obtain independent scoring before baseline closeout and matched optimization.

### Discover retirement and Insights consolidation

Retain SM01 and eligible Smart Menu cases and BA01 subject to authoritative sales evidence, plus relevant quota, cache, timing, receipt and observability checks. Preserve the original D01 screenshot where held and attach it if available. Keep Discover compatibility until older APK consumers and outstanding generation receipts are retired through a separately approved release. Android acceptance and guarded synchronization remain pending.

### Smart Menu baseline HTTP failure

Preserve the original Smart Menu evidence and Chicken Toast. Check existing provider-side operational metadata for the two timestamps if available. Any future observability repair should record only upstream status and safe settlement/status categories. Keep live requests and baseline changes gated.

### Groq request compatibility diagnosis

Inspect the existing Groq request detail for the exact rejected field or safe parameter identifier and compare with a successful request for the same feature. Any synthetic provider comparison needs separate approval and one variable at a time. Keep deployment and live baseline pending.

### Controlled Groq compatibility repair

Keep live Smart Menu and Business AI acceptance and deployment separately gated. The direct Smart Menu test used synthetic data and did not exercise app authorization, quota or receipts. Preserve the original evaluation records and use authorized live app evidence for remaining baseline work.

### Groq compatibility production release

Worker 75 (9696384f-2344-4981-a3d8-d8282741463c) serves 100% under deployment ccc5a841-25fe-468a-acf6-db204c4bcdf9. Source checkpoint is 05fcc665f7f1f79b1729d5480a0560eecef380c3 and module SHA256 is 11C9C41AC97319B1C5A7B77177520004ADBD37E27405F9F6D2DF4CD5922AD900. Runtime parity, Firestore Rules readbacks and route preflights passed. Smart Menu and Business AI V2 omit response_format and retain strict output validation. Targeted backend qualification remains 42/42. Live application qualification remains pending within milestone 6 of the existing 12-milestone Master Plan. Release evidence: C:\Users\23000\AppData\Local\Temp\VELORA-Groq-Production-Handoff-05fcc665\evidence\Deploy-20261227-005917-611.

### Worker 75 Smart Menu delivery diagnosis

Capture safe subreason telemetry for the final authenticated account check if retained evidence cannot distinguish lookup failure, deadline, or rejected account or token state. Qualify preservation of the original pending ticket on a post-dispatch 401 and authenticated status-only recovery before approving a repair. No new generation for this incident.

### Smart Menu secure recovery and preparation terminology

Run the scoped native verification and Android text-fit and recovery acceptance before release. Preserve the original production receipt and obtain privacy-safe account-check telemetry if the underlying incident needs further diagnosis.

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


Completed:
- Scoped recovery implementation.
- Registered-menu terminology refinement.
- Native regression qualification.

Pending:
- Complete GitHub synchronization.
- Qualify the next Worker candidate.
- Obtain production activation approval.
- Obtain consolidated APK build approval.
- Verify Smart Menu and Business AI on Android.
- Confirm Prepare terminology and deduction behavior
  on smartphone and tablet.

ROLLBACK:
- Implementation backup: C:\Users\23000\AppData\Local\Temp\VELORA-SmartMenu-Recovery-20261227-011201-215
- Release preparation backup: C:\Users\23000\AppData\Local\Temp\VELORA-Consolidated-Release-20261227-012610-940
- Restore only the relevant verified scope.
- Never force-push or rewrite published history.

Local Worker qualification is complete. After separate approval, upload the qualified module inactive and verify remote digest, bindings and rollback gates before promotion. Android build and phone/tablet acceptance remain pending. The original discarded ticket's recoverability remains unverified.

Smartphone and tablet physical acceptance is deferred. Continue Smart Menu AI, Business AI, AI Accuracy & Intelligence, AI Performance & Reliability, then Final AI Qualification. The original account-check failure branch and discarded-ticket recoverability remain unresolved.

Await separate approval for one SM01 live attempt on the verified New Cafe snapshot. Keep the existing Chicken Toast menu unchanged. Confirm active Owner authority, current stock and expiry state, known cache condition, provider telemetry and available attempt budget before requesting generation. Record dispatch, terminal result, validation, latency, receipt and quota delta. If dispatch is uncertain, stop new generation and use status-only recovery. Hold all provider changes until baseline evidence is captured.

Qualify draft selection and restock. Obtain the recovery evidence and fresh SM01 baseline. Seek approval for the temporary Prepare subset contract and its receipt, actual-cost and journal implications.

Retain full-recipe compatibility and collect separate production and physical acceptance after approved release. Fresh Smart Menu baseline remains pending.

Before live BA01, verify authoritative historical receipt coverage, current Malaysia business month, eligible stock, Owner authority, quota and telemetry. Preserve original input hashes and independent human scoring. Keep the existing prompt and openai/gpt-oss-20b configuration.

Seek separate approval for a serial one-attempt SM01 and one-attempt BA01 pilot. Reconcile historical recovery, BA01 receipt coverage, current qualifying stock, Owner access, cache and quota headroom, and ticket-correlated telemetry before dispatch. Stop on uncertainty and preserve independent review.

Before the separately approved SM01 and BA01 pilot, verify current Owner and workspace, sales and usable stock, cache or receipt state, success and attempt headroom, and ticket-correlated telemetry. Allow one provider attempt per case, in series. Stop on uncertainty and recover only the original ticket.

Use the authenticated Owner app to complete SM01 and BA01 preflight. Reconcile any original pending ticket by status only. Capture independent review and observed timings before proposing an optimization under neutral configuration identifiers.

Fresh live AI evaluation and comparative optimization are deferred. Preserve the pinned SM01 and BA01 inputs, authored ground truth, frozen configuration and approved protocol.

Approve XLSX library or native adapter, durable source-key reconciliation and historical-period extension policy, Owner export pagination and reversal treatment, and workspace-derived menu categories. Then generate and validate MokaCafe_Dataset.xlsx with 70 unique ingredients, 50 unique menus, complete valid links and synthetic sales. Workspace name and filename remain user-selected.

Establish bounded XLSX library compatibility and tests, durable source-key reconciliation and protected period extension. Qualify paginated Owner export including reversals, dynamic workspace display categories, and persisted catalog photo assignments. Then generate and validate MokaCafe_Dataset.xlsx and report 70 ingredient and 50 menu image coverage.

Establish bounded XLSX decoding and build compatibility. Qualify durable identity, historical overlap extension and complete Owner export preserving reversals before generating the Moka workbook or reporting image coverage.

Before adoption qualify the bounded preflight, Android build compatibility, typed cells and stable workbook identities. For ingredient photos, reuse exact catalog and unique reviewed alias resolution, validate supported catalog references in the Worker, and preserve existing records and receipt manifests.

Approve production XLSX dependency only after Dart preflight parity, typed bilingual worksheet validation, Android compatibility and bounded batches with durable source and reversal identities. Keep complete Owner export, categories, final dropdown and Moka Cafe pending.

Keep 500 sales rows provisional. Plan bounded batches under the encoded 64 KiB limit with stable source IDs, unchanged period reservation and original row receipts. Qualify overlap extension and reversal-preserving round trip before production.

Finish package-wide relationships, semantic and catalog-reference tests, durable identity admission, bounded sales batches and overlap-safe reservations before XLSX adoption. Design retention and cross-workspace deletion checks separately for Milestone 10.

Qualify a workbook producer for explicit namespace and external IDs, and separately approve changed-record mutation rules. Keep existing historical reservation protection, no batching, and retain shared catalogs and other workspaces during any future deletion.

Qualify package-wide relationship graphs, semantic cell and catalog validation, worksheet-specific capacity and mixed-workbook atomic admission boundaries before enabling XLSX. Preserve original receipts and the historical overlap guard.

Specify a canonical dependency and preflight contract, plus immutable parent-to-child journal entries and a provably-undispatched marker. Preserve child dataset, row and operation identities. No uncertain write replay or workbook-wide atomicity claim.

Obtain authenticated Owner preflight and separate live approval. Run SM01 then BA01, one attempt each, and capture ticket, result, settlement, timing and independent assessment.

Open the manually installed V45 app under the evaluation Owner session and verify live prerequisites and BA01 receipts. Preserve bundled assets until Milestone 9 replacements and every consumer are verified.

Manually sign in as Owner on V45, collect SM01 and BA01 workspace, stock, expiry, quota and receipt evidence, and stop if any gate is unverified. Obtain separate authorization before Find Match or Generate Advice.

Collect one redacted Owner evidence package covering SM01 authority, scenario linkage, installed build, live stock, quota, provider budget, ticket/cache state and telemetry. Collect BA01 original historical status and month coverage through saved-import receipt checks.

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

Confirm the V45 Android Owner session and original-ticket UI state, and obtain Cloudflare and Groq correlation evidence for SM01. Obtain the exact BA01 production workspace label or existing import-session reference before reconciling its original receipts. Keep live dispatch separately gated.

Correlate the pending Android Chicken Toast attempt with its original receipt and verify dispatch prevention. The Owner has conditionally approved one V45 recovery tap once both conditions pass.

Under revised approval, confirm the same draft and session remained idle for the full five-minute issue window and verify the fresh ticket, counter and telemetry checks. Reconcile the original receipt, ticket counts, provider-attempt counter and success counter immediately after the authorized tap.

For Business AI Live Evaluation, retain the 27 verified receipts and reconcile the 139 missing outcomes against the original Android saved-import journal through its status check. Record rejected and pending states if available. Complete authoritative pinned coverage before requesting one separate Business AI dispatch approval.

Resume the deferred manual work only when authorized. For SM01, settle the existing recovery gate, verify the original evaluation workspace and current stock, and capture one approved fresh baseline. For BA01, use status-only historical reconciliation for the 139 missing receipts and verify the same workspace and conditions before its own approved attempt. Capture original responses, telemetry and quota deltas, then obtain independent scores, compare matched configurations and run scoped final regression and Android acceptance.

Approve the minimum mixed-workbook contract before implementation. Add a read-only Owner-scoped preflight request for the entire bounded graph, preserving existing row and status semantics. Extend the existing SQLite import journal with a versioned original parent plan, resolved bindings and child identities. Implementation must cover mutable revalidation, receipt-only recovery and rejection of oversized or unresolved graphs before execution.

Continue Unified Dataset Execution & Recovery with deployment-compatible Worker CPU and runtime checks and real Android SQLite recovery when separately authorized. Preserve the 64 KiB ceiling. The planned Moka reference contains at least 120 catalog rows before sales and requires a separate larger-graph contract before mixed admission. Existing workbook UI and XLSX integration remain pending.

Await approval to qualify at most 210 total mixed rows, 120 catalog rows, 90 sales rows and 120 distinct canonical references, under the unchanged 64 KiB request ceiling. Before implementation, confirm the target workbook actually fits the encoded requests. Use at most 100 documents per Firestore batch inside one admission transaction and verify deployed Worker resource usage and Android recovery only when separately authorized.

Use the delivered 565-row workbook to decide the next bounded admission design. The prior 210 combined and 90 sales proposal does not fit. A new contract must cover 120 catalog rows, 445 sales rows and up to 120 catalog references on identical re-import, with a validated representation within the 64 KiB request and response bounds or a separately approved transport design. Preserve whole-graph dependency validation before child dispatch and original recovery.

The previously proposed 210-row contract is superseded without implementation. Next qualify the implemented compact path against deployed Worker resource budgets and physical Android journal persistence only with separate approval. Integrate production XLSX and Import & Export UI in their later progress. Keep SM01/BA01 historical evidence and deferred live evaluations intact.

Next progress is Production XLSX Integration under its own approved scope. Retain current bounds and run deployed Worker resource and physical Android SQLite qualification only when authorized. Preserve unresolved pending recovery records and original BA01 evidence.

Production XLSX Integration is implemented locally. When separately authorized, qualify the deployed Worker under its resource limits and verify the picker and original receipt recovery with physical Android SQLite persistence. Production XLSX Export is the next implementation progress. Full Import & Export UI refinement, Full Image Catalog Replacement and deferred live AI checks retain their existing gates.

Resolve Production XLSX Export before moving to the unified interface. Approve a complete Owner-scoped cursor read and the workbook contract for canonical identities, original source bindings, archived state, empty sales and linked ledger reversals. For legacy sales whose original external transaction ID is unavailable, require verified original source evidence for direct re-import. Approve the existing Android bridge extension for local document save. Then test coverage and Malaysia-inclusive date ranges, workbook generation, lossless supported round-trip and oversize reporting.

Production XLSX Export and Round-Trip Integrity is implemented locally. When separately authorized, qualify Firestore snapshot reads and paginated resource use on the deployed Worker. Verify Android file creation, cancellation and storage failure on a phone and tablet. The next implementation progress is Unified Dataset Import & Export UI/UX refinement.
<!-- END VELORA-SM01-CANDIDATE-BINDING -->


### Unified Dataset Interface Refinement - 2026-12-28

Continue Unified Dataset Import & Export UI/UX refinement by qualifying existing pending-operation recovery consumers before removing the standalone action. Preserve original receipts, SQLite recovery and contextual access. Then complete Final Dataset Qualification.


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
Complete safe contextual recovery, qualify affected tests, then build and verify Velora 1.0.apk.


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
Next: Qualify pending, restart, journal-error and authority-change visibility before the Gradle APK build.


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
Complete contextual UI qualification, Final Dataset Qualification and Gradle build before resuming AI evaluation.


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

For SM01, verify the installed build, approved VELORA Evaluation Owner episode, pinned Chicken Toast stock and expiry, locale, pending original-ticket status, cache, quota and telemetry. The closed draft invalidated prior recovery approval. For BA01, reconcile original receipts read-only and verify the actual Existing Cafe workspace, Malaysia month and Egg Salad Toast stock. Separately approve each one-attempt dispatch. Capture original result, receipt, counter deltas, end-to-end and available provider timing, then obtain independent rubric scores before Milestone 07.

### Android Insights availability repair

Verify the corrected candidate on Android using a verified workspace and open Insights. Confirm the current month loads and the existing Retry or coverage feedback remains accurate if applicable. Preserve the published APK as its own artifact. Await separately authorized dispatch for the blocked AI milestones.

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
