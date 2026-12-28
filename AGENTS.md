## Historical release control - V41

- APPROVED: V41 consolidated release qualification, selective source synchronization, Worker deployment and APK build.
- REPLACE: For this V41 batch only, qualified source may synchronize before physical acceptance. This supersedes earlier acceptance-before-sync instructions for this batch.
- FULL LOCK BY DEFAULT. Unlock only explicitly approved components. Preserve all unrelated UI/UX, functionality, security, architecture and accepted APKs.
- V42 uses ZUS Coffee App as its primary global UI/UX reference. Actual VELORA branding and functionality remain authoritative. Each page requires scoped approval.
- V43 Dataset Import remains approved but not implemented.
- No V42 implementation, Firebase data mutation or live dataset population in V41.
- V38 remains the physically accepted baseline until explicit V41 acceptance.

## Historical checkpoint - V41 Smart Menu

- V38 is the accepted FULL LOCK baseline. V40 production physical acceptance recorded 8 PASS, 1 FAIL and 6 PENDING. Preserve the eight passed workflows recorded in PROGRESS.
- V41 replaces inventory-first Find Match with Owner-only Auto-Fill Ingredients. Groq receives the dish name. The Worker matches the resulting per-serving requirements against active inventory and preserves unresolved rows, including in an empty workspace.
- Retain the existing Owner review, secure Add Item flow, Save Menu and readiness boundaries. Explicit recovery can resume an authenticated issued ticket under atomic admission. Other pending tickets recover through the receipt path.
- V41 deployment and APK build require separate approval. Physical acceptance and FULL LOCK precede application source synchronization.

## Historical checkpoint - V39 Unified Workspace Menu

- ADD Owner-only Find Match and Add to Menu through the existing Menu Editor.
- REMOVE standalone Saved Recipes navigation and active Save/Unsave actions. CANCEL Saved Recipe matching as a prerequisite.
- KEEP manual menu setup, verified catalog selection, generated details and instructions, Cook Now, Smart Cache, shared quota and receipt recovery.
- LOCK unrelated V38 behavior. Preserve historical recipe links and receipts. Require Owner review and an explicit Save Menu.
- DEFER production deployment, Firebase changes, APK release and application source synchronization until separately approved.

<!-- VELORA-V38-ACCEPTED BEGIN -->
## V38 accepted checkpoint

V38 is physically accepted and FULL LOCKED. Preserve all approved UI/UX, functionality, security and architecture. Future screenshot-based refinements require explicit scoped approval and must preserve V38. Full remote module verification, complete build configuration and end-to-end verification remain mandatory for applicable releases. Reuse verified evidence when the corresponding artifact has not changed.

<!-- VELORA-V38-ACCEPTED END -->

# VELORA — Working Instructions
## Current checkpoint — 25 December 2026

Historical checkpoint (superseded): V38 was FULL LOCKED when V39 local development began. See the current V41 checkpoint above.
## Development control

- Use Codex Light for implementation and pure PowerShell in VS Code Terminal for verification, tests, GitHub synchronization and Gradle APK builds. Chrome execution and preview and Antigravity have stopped. Android smartphone and tablet physical acceptance remains required. The explicitly authorized through-V44A GitHub synchronization is a one-time workflow exception. Reuse verified evidence unless source drift or a confirmed defect warrants repeating a check.
- Inspect existing source and dependencies; reuse existing files, services and assets. No unrelated changes or unnecessary dependencies.
- Preserve approved UI/UX, branding, typography, responsive layouts, themes, languages, functionality and security. Obtain approval for scope changes and physical acceptance.
- Back up scoped files, verify hashes, run relevant tests and preserve unrelated working-tree changes. Roll back only the affected batch.
- Balanced security: retain authentication, verified email, workspace isolation, role permissions, atomic mutations, quota and SQLite recovery. Simplify redundant checks only with evidence; never weaken security to pass tests.
- Update existing sections of all eight MD according to their purpose. Keep one current decision per feature. Record cancelled, removed and superseded decisions concisely; distinguish cancellation from verified source removal.
- Record exact files, reasons, verification, blockers and rollback. Report STATUS, MODIFY, REMOVE, ADD, CANCEL, REPLACE, MERGE, KEEP, DOCUMENTATION, VERIFICATION, GITHUB, FIREBASE & BACKEND, APK, RISKS & BLOCKERS and ROLLBACK.
- Stage approved files only; verify branch, remote, diffs and secrets. Automatically commit and push verified documentation-only changes. Application source requires physical acceptance, FULL LOCK and synchronization approval unless the owner explicitly authorizes an exception. The through-V44A authorization permits synchronization of locally verified changes while their production and physical checks remain pending. Never force push. Preserve accepted APK and verify package, version, signature, build configuration and SHA256. Phone and tablet acceptance required before final release.
- No production deployment, Firebase mutation or live dataset population without authorization. Never expose credentials.
## Approved scope and decisions

- Android smartphones and tablets; iOS cancelled, Web excluded from FYP, Chrome internal preview only.
- Firebase Auth and Firestore, Cloudflare Worker REST, Groq only, Brevo, Android SQLite recovery and Shared Preferences; Flutter/Dart/Kotlin/Gradle.
- Verified Owner and Staff share authorized workspace workflows; Owner manages membership and Menu mutations. Workspace identity is cafeId, not the business category.
- Inventory includes item management, stock movements, history, expiry tracking and alerts. Limited Offline Mode is read-only; SQLite is not a full database backup.
- Workspace Menu is integrated into Inventory: Create, Edit, Active/Inactive, Activate/Deactivate. Internal archive/restore operations and archived state retained. Dedicated Archive Page cancelled. Inactive menus excluded from preparation and active recommendations.
- Registered Menu uses linked ingredients, batch yield, an optional private thumbnail, live readiness and maximum servings. Cook Now uses confirmed portions and atomic deduction; no automatic revenue. Record Sale does not deduct stock again.
- Shared Recipe Details, Groq generation, existing Smart Cache and photo catalog retained. Fixed 24-hour successful-generation allowance of 20 per workspace, separate provider safeguards; final integrated qualification remains pending.
- Business Insights V36 locked; deterministic seven-day demand forecasting implemented locally with Moving Average, Linear Regression, chronological evaluation, MAE/RMSE/applicable MAPE and insufficient-data handling.
- Business-First Discover AI: Prepare, Promote, Restock and existing Explore New Recipes; trusted business context and integrated presentation pending. Near-expiry prioritization cancelled as strategy; source/production removal pending. Keep expiry safety and expired ingredient exclusion.
- Dataset Import approved by project owner, not supervisor approval: Excel/CSV inventory and Menu, proposed standard template, validation, preview, duplicate detection and confirmation. Manual Add Item/Menu retained. Exact permissions, formats and persistence require design qualification. No live population authorized.
- Owner gallery photos for existing registered Menus use private Firestore thumbnails. Build 52 and production acceptance are pending.
## Execution and evidence rules

- Read the current relevant document and actual source before modifying a feature. If source and documentation conflict, report the conflict and resolve it with evidence; do not restore cancelled features.
- Distinguish planned, implemented, locally verified, deployed, physically accepted and locked. Do not repeat completed work without a confirmed defect or missing verification.
- Preserve canonical membership, email verification, workspace isolation, atomic stock/history writes, idempotency, receipt-only recovery and quota enforcement. No automatic replay of uncertain mutations.
- Keep current requirements in SPEC, architecture in ARCHITECTURE, verified status in PROJECT_STATUS, milestones in ROADMAP, evidence in PROGRESS, pending tasks in TASKS and setup in README. Do not append identical reports to all eight documents.
- Inspect dependencies and consumers before removal; record retained legacy paths and reasons. Firebase cleanup and deployment require explicit authorization and integrity protection.
- Use consolidated commands with scoped backups, protected hashes and relevant tests. Request terminal output when needed. No build without authorization. Preserve the accepted APK.
- FYP evidence must distinguish previous and current implementations. Verify schema before ERD/data dictionary and use genuine references.

## Evidence and precedence

Current sections supersede historical decisions. Full original section evidence is retained in [PROGRESS.md](PROGRESS.md) under the historical evidence registry. Historical records are not active instructions. Consult actual source for unresolved contracts.

## Real-project development priority

- Prioritize consolidated implementation in the existing project.
- Reuse existing production code and verified tests.
- Avoid repetitive synthetic qualification without new evidence.
- Use essential regression and physical testing to verify actual behavior.
- Deferred tests remain pending, not passed or cancelled.
- Preserve authorization, workspace isolation, atomic mutations, receipt recovery and all unrelated approved functionality.
- Production deployment and final acceptance require authorization.

## Qualified V41 release checkpoint - 2026-12-25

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

### Development control
Full lock by default. Global styling approval does not authorize unrelated structural or functional changes. Preserve existing files and obtain approval for any necessary new file.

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

## Historical V42 batch control

- MODIFY the existing Menu editor, Smart Menu request lifecycle, Discover generation policy, global theme and Dashboard within the approved V42 scope.
- KEEP V38 as the physically accepted FULL LOCK baseline. V41 is deployed and partially accepted with 8 PASS, 3 FAIL and 4 PENDING. The owner authorized concurrent V42 development.
- LOCK unrelated layouts, workflows, security and architecture. Retain Groq, expiry safety, atomic admission, quota and receipt-only menu mutation recovery.
- DEFER category-grid redesign, Discover navigation replacement, ingredient costing, dataset import, complete Business AI integration and release work. Synchronization requires subsequent approval. No deployment, Firebase mutation or APK rebuild in this batch.

## V43 Inventory and Menu checkpoint

- MODIFY only the existing Inventory and Workspace Menu interface and its direct presentation, plus scoped tests and documentation. Keep the V42 theme, Dashboard, navigation, Discover, authentication, Account and all unrelated workflows locked.
- KEEP existing Firebase, Worker, Groq, stock, menu, sales and recovery contracts. No production writes, deployment, APK rebuild or synchronization under this authorization.
- DEFER persistent ingredient costing pending an approved cost basis, Owner-only visibility contract, rounding policy and selling price basis. Inventory or Menu category schema changes also require separate approval.
- KEEP V38 as the physically accepted baseline. V41 remains 8 PASS, 3 FAIL and 4 PENDING. V42 and V43 physical acceptance remain open.

## V43E-A and V43E-A.1 control

V43E-A passed all 18 physical checks per the owner and is locked outside the approved header changes. V43E-A.1 covers permanent contextual search, heading counts, compact Add placement and filter spacing. Stop for review before building or synchronizing.

- V43E-A covers the Inventory header, Menu Catalog, full-screen Menu Details and Owner lifecycle presentation in the existing Inventory source. Use Ingredients and Menu tabs under the Inventory heading. Menu defaults to Active and Owners switch filters through Menu options. Show red Out of stock only when usable ingredients cannot make one serving, and Stock unavailable for unreliable data.
- The fixed footer shows the stored selling price and exposes preparation only for active menus. Owner management is in the top bar. Preserve existing batch validation, authority checks, coordinator mutations and receipt recovery.
- Lock Inventory ingredient workflows and all source outside approved V43E-B presentation. V43E-A is the accepted Menu and header baseline. Git synchronization, deployment, Firebase mutation and APK builds require separate approval.
- V43E-B Dashboard and navigation is locally qualified. V43F is locally verified under the approved costing and category contracts. See [PROGRESS.md](PROGRESS.md) for local evidence, V43D history and rollback.

## V43E-B Dashboard and floating navigation

**Latest V43E-B.1 decision:** V43E-B.1 supersedes the previous one-card-per-section Dashboard direction. Use Business Overview First with two content cards, flat responsive recommendations and flat recent activity. Keep the compact greeting, floating navigation, global theme, Inventory/Menu and existing business logic locked. Antigravity is reserved for AI development; VS Code PowerShell handles UI refinement and release operations. Groq remains the sole runtime generative AI provider.

V43E-B authorizes Dashboard cards, compact localized greeting and the floating four-destination container. V43E-A.1 and unrelated UI, security and backend functionality stay locked. V43E-C acceptance and release authorization remain pending.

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

### Active Development Rules

- V43E-C is the latest physically accepted UI/UX checkpoint.
- Full lock applies to all accepted and unrelated components.
- Unlock only explicitly approved scope or authorized defect repair.
- Historical workflow: Antigravity was reserved for approved AI development. Pure PowerShell supersedes this decision.
- VS Code and PowerShell remain the workflow for UI maintenance,
  documentation, verification, APK builds and GitHub synchronization.
- Groq remains the sole runtime generative AI provider.
- Modify existing source where sufficient; avoid unnecessary files,
  dependencies, APIs, abstractions and architecture changes.
- Acceptance testing covers changed scope and relevant regressions.
- Synchronize all eight existing project documents after approved batches.

## AI Batch 01 - Smart Menu ingredient matching

- APPROVED scope: functions/src/secure-groq-handler.js and functions/test/secure-groq-handler.test.js only. Baseline V43E-C commit 4b2e6a9.
- RULE: Smart Menu auto-accepts only exact, existing bilingual or reviewed catalog-synonym matches. A single candidate is never sufficient evidence. Uncertain matches stay in missingIngredients for the existing Owner link/register review.
- LOCK: UI/UX, data contracts, quota, receipts, authorization, catalog and all other AI behavior. No deployment, commit or push without separate approval.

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
- KEEP: Existing forecast algorithms and production data contracts.
- LOCK: No unrelated source or UI/UX modification.
- Development workflow: lightweight pure PowerShell batches.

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
- KEEP: Existing production forecasting and model-selection contract.
- LOCK: All approved UI/UX and unrelated functionality.
- Do not claim real-world forecasting accuracy from synthetic fixtures.
## AI Batch 04B - Smart Prepare

KEEP approved Dashboard layout and full-batch eligibility. Smart Prepare is a read-only planning recommendation. Reuse validated recipe stock checks and exact quantity conversion. Never treat planning servings as a reservation or authorize deductions above existing transaction limits.

Verification: 00:05 +123: All tests passed!
Rollback: C:\Users\23000\AppData\Local\Temp\VELORA-AI-BATCH04B-20261225-230921-929
Limitations: synthetic evidence only; no multi-menu allocation, production deployment or device acceptance.

## AI Batch 05B - Smart Restock

Preserve Smart Prepare, Cook Now and accepted UI. Forecast Restock is read-only and must use exact ingredient units. Existing Suggestions restock reminders remain unchanged.

## AI Batch 06B - Recipe Accuracy

Fresh provider culinary validation now requires recognized spaghetti pasta when the title explicitly names spaghetti. Preserve strict quantities, stored recipe recovery, existing prompt and unrelated functionality.

## AI Batch 06C - Complete Recipe Generation

Preserve existing prompt contracts when refining Groq guidance. Complete recipes require coherent ingredient combinations, quantities, preparation and yield. Do not force a minimum ingredient count or expand dish-specific hardcoding by default.

## AI Batch 07C - Bilingual Photo Matching

Preserve exact catalog photo matching. Add only reviewed aliases with unambiguous dish identity. Do not use fuzzy matching or unrelated images.

## AI Batch 08E - Memory Preview Validity

KEEP the 12-hour Discover cache policy. Preserve original timestamps during restoration. Do not extend merged or rotated previews merely by reading or reusing cached recipes.

## AI Batch 08F - Candidate Qualification

KEEP selective candidate cache revalidation. Do not invalidate otherwise feasible recipes solely because stock quantity changed.

## AI Batch 08G - Rotation Lifecycle

KEEP original candidate timestamps. MODIFY rotated memory preview retention without extending the validity of merged recipes. Preserve existing candidate qualification and authority controls.

## AI Batch 08H - Fresh Preview Integrity

MODIFY fresh memory preview retention. Preserve current browsing while storing only the fresh result when merged-preview validity is expired or unavailable. Never grant expired recipes a new cache lifetime.

## AI Batch 09 - Quota and recovery qualification

Keep the approved shared workspace allowance of 20 committed successful operations across Discover, Smart Menu and Smart Promote. The first persisted success starts the fixed server 24-hour window. Keep independent provider and issuance safeguards, bound receipts and workspace authority.

## V43F - Menu category and costing

V43F is locally qualified under the approved contract. Owners manage Food/Beverage categories, explicitly confirm per-serving prices and manage private purchase rates. Staff retain the existing menu and stock access. Observe cost-bearing receipts through the existing recovery route. Keep physical and production acceptance open.

## V44 qualified local checkpoint

V44A, V44B.1, V44B.2 and V44B.3 are locally complete, qualified and locked. Preserve approved CSV preview, Owner confirmation, shared admission, per-row transactions, private purchase rates, receipt-only recovery and partial completion. Automated V44B.2 qualification passed 226/226. Final V44B.3 widget qualification passed 52/52. Android smartphone and tablet physical acceptance and production verification remain pending. V45 Predictive Demand is locally qualified. Git staging, commit and push require explicit approval. Preserve the dataset collection pause and V47A through V47D sequence.

V45 is locally qualified and locked. Preserve cross-month forecast coverage, Malaysia business dates, the existing Moving Average and Linear Regression models, and read-only Smart Prepare and Smart Restock. Naive Forecast is test-only. V45 is synchronized. V45A historical import precedes V46.

## V45A historical sales import control

FULL LOCK all unrelated UI/UX, functionality, architecture, security and approved implementations by default. Unlock only components explicitly approved for the current batch. Preserve V45 as qualified, locked and synchronized. V45A precedes V46. Option A authorizes the shared period guard in the canonical sales mutation transaction.

V45A Option A is implemented, locally qualified and locked. Preserve Owner confirmation, the workspace period guard, durable source identity, exact amounts, ledger-only corrections and receipt-only recovery. V45A is synchronized at 7cb172050b8d47b4bea4b15dd6a27a3b3861ef6c.

Follow V47A Dataset and Baseline Evaluation, V47B Lightweight LLM Optimization, optional V47C Fine-tuning subject to time, complexity, compatibility and resources, and V47D Comparative AI Evaluation with controlled API usage. Fine-tuning must not delay the final APK or FYP submission.

V46 deterministic decision evidence is approved and locally qualified. Earlier expiry ranking cancellation is superseded only for exact demand ties among eligible batch-ready Dashboard Prepare candidates. Keep Explore ordering, financial policy and Groq activation locked.

The earlier V46 baseline passed 158/158 local Flutter tests. Synchronization awaits explicit approval. Do not change production during the documentation checkpoint.

V46-R1 is implemented within the approved Insights calendar comparison scope. Keep Dashboard production, forecasting, bounded expiry ranking, financial evidence-only policy and unrelated code locked. Native qualification passed.

V46-R1.1 authorizes only the three lint braces and existing Dashboard fixture coverage. Keep all other implementation locked. The eight Markdown documents are authoritative factual references for FYP writing. Keep internal change and approval history separate from academic claims.

V46 is implemented, locally qualified, locked and synchronized at ba9de956. Keep financial evidence-only scope locked. The eight documents are authoritative factual FYP references. Keep internal change, approval and rollback records separate from academic report prose.

## Groq Business AI integration

V47 is implemented, locally qualified and locked. Preserve the Owner-only Business Insights lifecycle, deterministic Dashboard and Business Insights recommendations, workspace isolation, private cost data, shared quota and receipt-only recovery. GitHub staging, commit and push require explicit approval for this checkpoint. Preserve the excluded Wrangler cache.

Use descriptive progress names and retain historical identifiers, test names, backups and commits for traceability. Use the approved specification, source and verified evidence as academic FYP references. Internal change decisions and operational history serve development traceability. Describe the final system, methodology, evaluation and limitations in academic prose.

## Pre-training baseline APK and Worker compatibility

The Real Cloud pre-training baseline APK is built and hash-verified at version 1.0.0+44. Production Worker compatibility and physical acceptance remain open. Before future APK builds, enumerate and hash immutable retained APKs and separately back up and hash both mutable Gradle release outputs. Preserve the FYP documentation policy and require explicit approval for production changes.

## Qualified Real Cloud Worker preparation

Qualified Real Cloud Worker preparation preserves the production traffic and the qualified application and backend. Promotion requires active Firestore Rules provenance, inactive candidate upload, remote module and configuration verification, and a final traffic guard. Formal baseline smartphone and tablet testing is cancelled. Baseline APK review is informal and physical acceptance is not a gate to continue. Final smartphone and tablet acceptance remains mandatory.

## Firestore Rules readback and deployment readiness

Firestore Rules readback confirmed a compatibility gap. The active release denies the qualified Owner ingredient purchase-rate read. Hold Worker upload and promotion until the approved Rules publication passes authenticated readback. Preserve Staff and cross-workspace denial and client write denial.

## Qualified Firestore Rules and REAL Worker release preparation

The existing qualified Firestore Rules publication and REAL Worker release are authorized for the gated native PowerShell run. Codex preparation only. Verify active Rules bytes before inactive upload, verify remote module and runtime parity before promotion, and preserve separate Rules and Worker rollback decisions.

## Release Integrity Guard Repair

Qualified Firestore Rules publication passed. Resume the native release at the Worker stage only after authenticated readback confirms the published Rules and the previous Worker still carries all traffic. Verify raw configuration bytes for each copy and Git-normalized provenance for both copies.

## Worker Upload Reconciliation

The inactive upload stopped on Cloudflare resource authorization. Resume only with an authorized credential scoped to version writes for the existing `rest-api` Worker. Preserve the completed Rules publication and all candidate, runtime and traffic gates.

## Rules Readback Reliability Repair

Version 72 is already at 100%. Use the read-only promoted release verification path. Preserve both Rules digests and unique readback evidence.

## Final Production Evidence Reconciliation

Production Rules and Worker verification and the AI baseline configuration freeze are complete. Continue with Dataset Preparation & AI Baseline Evaluation. Preserve the production artifacts, FYP evidence policy, controlled usage and final smartphone and tablet acceptance. Git synchronization of the eight documents awaits explicit approval.

## Dataset Requirements and Preparation

Requirements and evaluation methodology are prepared. Preserve the frozen implementation, retained artifacts and qualified production configuration. Use cafe operations as the primary quantitative case for this general F&B application. Dataset acquisition, generation, transformation into new fixtures, live evaluation and fine-tuning require separate approval. Keep private data outside production and out of reports. Current specifications and verified evaluation evidence are FYP references. Internal change history stays in PROGRESS.

## Dataset Qualification, Transformation and Ground Truth Preparation

Use the separately stored original synthetic scenarios for any subsequently approved offline pilot. Exclude conditional external records from qualified inputs until provenance and use rights are documented. Preserve the frozen release and FYP evidence policy. Dataset preparation does not authorize provider traffic, training or production import.

## Unified Dataset Preparation and Offline Validation

Keep the frozen baseline unchanged. The synthetic Excel masters and targeted offline importer, forecast and deterministic matching validation are complete. Future unified import, natural naming and developer-controlled image refinement require separately authorized implementation. Keep the FYP documentation and qualified production evidence policies.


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

Ground truth and controlled baseline pilot preparation is complete. Preserve the frozen source and existing splits. Keep independent review, isolated workspace creation, live provider work and Git synchronization gated. Synthetic evidence supports FYP methodology without establishing real-world performance.

## Live Evaluation Dataset Alignment and Documentation Synchronization Preparation

Preserve the aligned synthetic derivative and original held-out evidence. The 26 December 2026 Malaysian reference is valid only for the documented offline qualification. Revalidate dates and all approval gates before live activity. Synchronize both documentation milestones in one scoped native commit after approval.

## AI Baseline Evaluation

AI Baseline Evaluation is the current consolidated milestone. Preserve frozen source and evidence, keep live generation at zero until ordered authorization and stop-control gates pass, and keep independent human judgments separate from synthetic metrics. Preserve the FYP policy.

### Remaining baseline qualification

Keep milestone 6 open. The retained Cloudflare preflight logs provide invocation identifiers but do not establish attributed outbound attempts. Require telemetry qualification and explicit Owner/workspace/import confirmation before advancing to their dependent operations.

### Minimal provider observability

The telemetry-only backend candidate is locally qualified. Preserve the original nine frozen AI hashes and version 72. Production promotion, real provider correlation and pilot consumption require separate approval.

### Qualified production telemetry release

Preserve the verified telemetry release. Production provider qualification and pilot authorization remain separate gates.

### Historical sales Android acceptance

Keep the historical CSV validation and accepted baseline locked. Investigate the selected Android file and entered period before authorizing an application fix. Use saved-import status only for both displayed identifiers.

### Historical sales partial import

Preserve committed Existing Cafe sales and the baseline APK. Investigate receipt state without replay. Production continuation requires a verified row classification and separate authorization.

### Historical sales recovery readiness

Historical sales recovery remains receipt-only until the Owner identifies the original journal entry and completes status reconciliation. Keep the accepted workspace and committed sales locked.

### Interrupted import dismissal

Keep the shared Dataset Import dialog and coordinator locked until an interruption dismissal defect can be reproduced. Preserve the device journal and use receipt-only recovery.

### Dataset import reliability investigation

Preserve journal and transaction safeguards. The December 26 import window contains a production Worker CPU termination on the status route. Require scoped profiling before changing the Worker. Cancel, Hide and Reopen require an approved session ownership and cancellation boundary.

### Dataset import session and status optimization

Dataset Import session ownership now belongs to the existing workspace coordinator. Preserve explicit cooperative cancellation, receipt-only recovery and the historical period guard. Production promotion and Android acceptance remain gated.

### Dataset Import production deployment

The qualified Dataset Import release is synchronized and deployed on Worker 74. Keep application source and the frozen AI baseline locked. AI optimization must preserve the original baseline artifacts, configuration and evaluation evidence. Keep the APK, physical acceptance, historical recovery and production CPU verification deferred.

### Consolidated AI evaluation readiness

Prioritize AI feature qualification and the frozen baseline before unrelated refinements. Capture the baseline before optimization. Preserve the 12-milestone Master Plan, the initial pilot limits and serialized stop controls.

### Discover retirement and Insights consolidation

VELORA focuses on AI-powered F&B management and decision support. Standalone Discover generation is retired from current navigation. Keep compatibility routes and historical data for retained APKs and recovery. Preserve Smart Menu, Business AI, shared quota and forecast behavior.

### Smart Menu baseline HTTP failure

Keep the Smart Menu baseline frozen and preserve Chicken Toast. Diagnose the observed upstream HTTP failure without a new generation or mutation replay. Any instrumentation change requires separate approval.

### Groq request compatibility diagnosis

Keep GPT-OSS 20B payloads frozen while the rejected parameter remains unknown. The approved local change adds transport diagnostics only. Preserve quota, receipts and retired Discover navigation.

### Controlled Groq compatibility repair

Smart Menu and Business AI V2 omit response_format under the approved compatibility repair. Keep the existing strict JSON validators, quota and receipts. Preserve the legacy recipe and promotion request contracts.

### Groq compatibility production release

Worker 75 (9696384f-2344-4981-a3d8-d8282741463c) serves 100% under deployment ccc5a841-25fe-468a-acf6-db204c4bcdf9. Source checkpoint is 05fcc665f7f1f79b1729d5480a0560eecef380c3 and module SHA256 is 11C9C41AC97319B1C5A7B77177520004ADBD37E27405F9F6D2DF4CD5922AD900. Runtime parity, Firestore Rules readbacks and route preflights passed. Smart Menu and Business AI V2 omit response_format and retain strict output validation. Targeted backend qualification remains 42/42. Live application qualification remains pending within milestone 6 of the existing 12-milestone Master Plan. Release evidence: C:\Users\23000\AppData\Local\Temp\VELORA-Groq-Production-Handoff-05fcc665\evidence\Deploy-20261227-005917-611.

### Worker 75 Smart Menu delivery diagnosis

Worker 75 Smart Menu incident reached a committed result before the final account check returned 401. Preserve the receipt, quota and authorization checks. Do not replay generation.

### Smart Menu secure recovery and preparation terminology

Keep Smart Menu post-dispatch HTTP 401 recovery bound to the original ticket and status only. Preserve Owner authority, final account checks and existing Business AI journal recovery.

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


Development control:
Preserve the approved 17-file scope and all unrelated
functionality. Do not repeat qualified tests unless source
changes or a confirmed defect invalidates the evidence.
Never bypass final account authorization to deliver AI output.

ROLLBACK:
- Implementation backup: C:\Users\23000\AppData\Local\Temp\VELORA-SmartMenu-Recovery-20261227-011201-215
- Release preparation backup: C:\Users\23000\AppData\Local\Temp\VELORA-Consolidated-Release-20261227-012610-940
- Restore only the relevant verified scope.
- Never force-push or rewrite published history.

Use synchronized checkpoint `27a5c0806ffd3730c0d966615dd6e67025554d50` for the qualified recovery release candidate. Upload, activation and Android build each require separate approval. Preserve Worker 75 as the verified rollback baseline.

The Android recovery release uses canonical version `1.0.0+45` and matching isolated Flutter Android properties. Smartphone and tablet physical acceptance is deferred. Preserve the existing milestone structure.

AI Stage 1 is locally qualified within scoped offline evidence. Preserve the frozen Smart Menu prompt, provider configuration and recorded baseline. Controlled live SM01 requires separate Owner approval and reconciled provider-attempt and quota evidence.

Keep Smart Menu v1 and use Owner-controlled draft selection. Temporary Prepare overrides require separate transaction approval.

Flexible Prepare is implemented locally. Keep Worker and APK release separate from source qualification.

Keep Business AI grounded in canonical Owner-only evidence. Preserve the Groq prompt and model until live baseline evidence is available.

Stage 3 keeps generation frozen until independent fresh SM01 and BA01 evidence is captured. Keep exact alias, expiry safety and image fallback rules.

Stage 4 preserves the frozen provider, cache, quota and recovery behavior. Keep live timing and production quota claims gated on authenticated evidence.

Stage 5 stopped before dispatch pending authenticated Owner preflight. Keep both baseline configurations frozen.

Fresh live AI evaluation and comparative optimization are deferred. Preserve the pinned SM01 and BA01 inputs, authored ground truth, frozen configuration and approved protocol.

Unified Dataset Import/Export is at the contract approval gate. Preserve Owner-only admission, existing CSV compatibility, row atomicity and receipt-only recovery. Approve XLSX tooling, export completeness, stable identity and custom menu category contracts before implementation.

Unified Dataset implementation is partial. CSV file selection uses one Owner entry and existing authenticated admission. Keep XLSX, incremental identities, historical extensions, custom categories and export gated until their contracts are qualified.

Keep the verified CSV checkpoint and the existing receipt contract. Menu photo import may use only the existing catalog allowlist.

Keep the locally qualified menu-photo checkpoint unpublished until explicitly approved. XLSX remains an isolated tooling experiment pending dependency and security approval.

Ingredient photo import is implemented locally. Keep XLSX tooling isolated pending production dependency approval and full decoder qualification.

XLSX qualification remains isolated. Production adoption requires approval and a hardened workbook and identity contract.

Milestone 10 direction is approved for future design: permanent workspace deletion must clean workspace-owned data and orphaned records subject to required retention, while preserving other workspaces, personal accounts and shared catalog assets. Verify local workspace cache cleanup. No cleanup is authorized in this batch.

Durable dataset identity is opt-in for new ingredient/menu plans only. Keep legacy recovery, historical protections and the approved Milestone 10 cleanup direction.

Keep the XLSX decoder isolated while package-wide relationship validation and mixed-workbook receipt orchestration remain unqualified.

Mixed-workbook execution remains gated on explicit server admission and an exact child-plan recovery contract. Keep existing CSV and receipt-only behavior.

Prioritize AI completion. Pause Milestone 8 and preserve pending import source, recovery evidence and documentation.

Both SM01 and BA01 remain blocked at authenticated Owner preflight. Keep dataset implementation paused and require separate live approval.

Use manual Android evaluation only. ADB and USB debugging are prohibited. Build APKs only through the existing Gradle workflow when separately approved.

Confirm the canonical Owner workspace against original New Cafe import evidence. If that linkage is unavailable, require explicit Owner approval for a replacement evaluation binding supported by verified dataset evidence.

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

Treat Firebase CLI readback as administrative evidence. Require manual confirmation of the installed V45 app and evaluation Owner session, usable telemetry correlation and separate approval before live dispatch.

The Owner approved the revised single-tap Recover Ingredients protocol. This supersedes exact pre-tap ticket identity. Require a full five-minute idle window, fresh zero-resumable-ticket readback, counter capture, telemetry access and confirmation of the unchanged Android draft, Owner session and recovery button.

Milestone 6 Stage 5 scope is frozen to the approved Master Plan and existing recovery mechanisms. Add Menu refinement and new features remain outside this batch. Preserve unrelated functionality under FULL LOCK.

Business AI Live Evaluation is current under the existing Stage 5 scope freeze. The Owner temporarily deferred Smart Menu Recovery & Verification and fresh Smart Menu Live Evaluation. Preserve their original tickets and receipts and keep all unrelated work under FULL LOCK.

AI Optimization & Comparative Evaluation — Offline Qualification is the current work focus. The Owner temporarily deferred Smart Menu Recovery & Verification, Smart Menu Live Evaluation, Business AI Live Evaluation and Historical Sales Status Verification. Preserve all tickets, receipts and pinned evidence. Keep qualified production behavior frozen until a valid baseline supports an approved change.

The Owner resumed Milestone 8 Unified Dataset Import & Export Refinement. Unified Dataset Admission & Dependency Validation is current. The prior dataset hold is superseded. Live AI qualification is temporarily deferred. Preserve FULL LOCK and require approval for a new API or persisted parent-plan contract.

The Owner approved the minimum read-only mixed-workbook API and versioned SQLite parent plan. Local headless admission and child recovery are implemented. Keep unrelated functionality under FULL LOCK. Production adoption, larger graph design, workbook UI and XLSX integration remain outside this approval.

Unified Dataset Capacity Qualification is current. Keep the implemented 100-row, 100-canonical-reference and 64 KiB mixed limits until the Owner approves a larger bounded contract. Preserve FULL LOCK, original recovery evidence and deferred live AI work.

New Moka Cafe Dataset Preparation supersedes the former reference dataset direction for Milestone 8. The new external workbook is fully synthetic. Preserve previous datasets and receipts. No production import, application changes or capacity changes are authorized by preparation.

Bounded Admission & Transport Refinement is locally qualified. Compact mixed requests retain the 64 KiB cap and support up to 565 combined rows, 120 catalog rows, 445 sales rows, 228 recipe relationships and 120 canonical references. The earlier proposed 210-row contract is superseded and was never implemented. Keep UI, live AI and production release controls locked.

Unified Dataset Execution & Recovery is locally qualified. Preserve the approved compact and verbose capacity, original receipts, and full lock outside dataset work. The rationalized 50-ingredient, 35-menu Moka workbook is the current reference. The prior 70-ingredient, 50-menu workbook remains historical evidence.

Production XLSX Integration is Owner-approved and implemented locally. Keep Excel Plus pinned to 2.29.4 and the declared Dart constraint at ^3.11.4. Preserve the existing CSV flow, 565-row compact graph, explicit Owner confirmation and original receipt recovery. Deployed Worker and physical Android checks require separate authorization. Production XLSX Export is the next progress.

Production XLSX Export is blocked at the Owner contract decision. Keep the completed XLSX import and legacy CSV behavior locked. Approval is needed for an Owner-scoped paginated export read, a versioned workbook identity and ledger contract, and a dataset save action in the existing Android bridge. Preserve existing authorization, stock and receipt guarantees.

Production XLSX Export and Round-Trip Integrity is Owner-approved and implemented locally. Preserve the read-only Owner snapshot, versioned verification path, legacy XLSX and CSV admission, and existing recovery. The V2 workbook verifies canonical rows within the source workspace without stock or ledger writes. Production deployment and Android physical acceptance retain their separate gates.
<!-- END VELORA-SM01-CANDIDATE-BINDING -->


### Unified Dataset Interface Refinement - 2026-12-28

Owner-approved scoped Dataset interface refinement: Active is the default menu view, Archived Menus opens the existing inactive view, and Active Menus returns from it. Keep Import Dataset, Download Dataset and Import History. Standalone pending-operation access remains until equivalent automatic or contextual recovery is verified. FULL LOCK unrelated UI/UX and functionality.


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
This is a mandatory development and acceptance rule.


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
Mandatory rule: Defer intermediate physical acceptance; preserve final smartphone and tablet acceptance.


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
Mandatory development priority and scope freeze.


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

Milestone 06 is current and blocked before live dispatch. Run SM01 then BA01 only after fresh case-specific preflight and separate explicit approval for each single attempt. Keep Groq openai/gpt-oss-20b, quotas, cache, receipts, protected UI and the verified APK locked. Milestone 07 requires frozen live evidence and confirmed weaknesses. Milestone 09 remains on hold.

### Android Insights availability repair

The Milestones 06 and 07 consolidation is closed at its recorded live evidence gates. For Android release packaging, carry forward the approved REAL defines including VELORA_BUSINESS_INSIGHTS_ENABLED=true. Verify that the signed APK contains the Insights, Workspace Menu and Dataset routes in each shipped ABI before treating it as a feature-enabled candidate.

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

### Milestone 06 live eligibility - 28 December 2026

Milestone 06 remains at the controlled live gate. Read-only Owner, workspace and quota readback was qualified for both cases. Keep the accepted Android build and current configuration locked. Require current Android Owner continuity and separate explicit approval for SM01 and, after settlement and authoritative coverage, BA01. Hold Milestone 07 and Milestone 09.

### Smart Menu result delivery repair

Smart Menu may make one status-only check of the original ticket after an uncertain generation delivery error. The check must omit resumeIssued and use the current Owner episode and existing validation. Preserve explicit recovery, matching rules, prompts, quota and authority. The live baseline still requires separate approval and fresh evidence.

The locally qualified candidate is published to Downloads. Physical acceptance remains pending. The prior accepted APK remains backed up and verified.

## Smart Menu Single-Action Simplification

- MODIFY: Use Find Match / Cari Padanan for both Smart Menu action states.
- REMOVE: User-facing Recover Ingredients terminology.
- REPLACE: Expired-request guidance with the same Find Match action.
- MERGE: Visible generation and recovery labels only.
- KEEP: Existing pending-ticket recovery and secure result validation.
- LOCK: Save Menu validation, authorization, quota enforcement and unrelated UI/UX.

- R2 APK build and technical verification passed. The Owner approved all eight initial R2 physical checks. Keep controlled Part 06 and final smartphone and tablet release acceptance open.

KEEP Smart Menu production source, prompt, validator, Save Menu and recovery contracts. Part 05 has local fixture evidence. Part 06 live qualification requires explicit Owner approvals.

SM01 telemetry is READY FOR CONTROLLED OBSERVATION. Historical ticket joins are verified across earlier Worker versions. Require current Android Owner and pinned-draft continuity, fresh counters and separate generation approval. Keep the registered Chicken Toast untouched.

Milestone 06 remains open. The Owner approved one generation-only SM01 tap and the instruction was issued. Confirm whether it occurred before giving another instruction. Reuse any still-unused approval after a fresh transient gate. Observe an uncertain original ticket by status only. BA01 requires authoritative historical receipts, original menu identity reconciliation, prior settlement and separate approval. The Owner approved consolidating routine APK builds and physical acceptance at Milestone 11. Routine acceptance is deferred. Final smartphone and tablet acceptance remains mandatory. Continue independent Codex Light qualification against the frozen baseline. M07A retains the existing production forecast selector. Milestone 06 remains PARTIAL and Milestone 07 is neither globally complete nor released. BA01 live remains deferred until authoritative sales coverage is established. Defer separate Save Menu persistence qualification to Final System Qualification.

Milestone 06 Final Baseline Evaluation Closure is current. Preserve completed M07A and KEEP and LOCK production forecast selection. Hold all remaining Milestone 07 work. The single SM01 authorization stays limited to the original action. Confirm its Android disposition before any further instruction. Keep BA01 live deferred, independent review open, separate Save Menu persistence at Final System Qualification, and routine build and physical acceptance at Milestone 11.

The Owner confirmed the SM01 Find Match tap and reported an Android recovery instruction. The single-tap authorization is consumed. Keep the draft open and hold recovery until the original ticket and dispatch safety are verified.

Owner-authorized Smart Menu corrective refinement is locally qualified. Keep Find Match and Cari Padanan as the single actions and reconcile the original ticket internally. Preserve existing status authorization and never allow automatic issued-ticket continuation. Keep original SM01 unresolved and its approval consumed. Milestone 06 remains PARTIAL and Milestone 07 on hold.

Milestone 06 closure preparation keeps the original SM01 action consumed. Require new identifying evidence before further live readback. A distinct post-repair evaluation requires an explicit targeted APK exception and separate approval for one generation. Keep all remaining Milestone 07 work on hold.

The Owner approved and this batch used one evaluation-only APK exception for SM01-R1. Preserve accepted R2, frozen M06 and completed M07A. Keep installation and physical preflight pending, with any live generation subject to a fresh gate and separate explicit approval. The original SM01 approval remains consumed.

For scoped VELORA repairs, start from the observed path and existing fixture, reproduce the failure, apply the smallest verified source change, run affected tests and analysis, then update the six mandatory documents together. Reuse qualified evidence. Keep routine builds and final physical acceptance at Milestone 11 and preserve existing approval gates.

For an isolated Android release copy, prepare Flutter native plugin metadata offline with the enforced lockfile before running the existing Gradle wrapper. Require the generated registrant and startup plugin evidence in the APK. Preserve R2, the failed evaluation artifact, and the latest qualified source.

Owner approved Build 46 initial Android acceptance at 7/7. SM01-R1 remains blocked for dispatch until fresh Worker compatibility and separate single-action approval are established. The original SM01 approval remains consumed.

Build 46 direct Find Match delivery is Owner-reported. Keep SM01-R1 unqualified until its receipt and workspace are correlated. Preserve the canonical matcher and do not repeat generation for this observation.

### Insights UI/UX refinement R3 - 2026-12-28 13:43:47

- MODIFY: Existing monthly revenue chart presentation.
- REPLACE: Revenue bars with a line chart and selectable points using the existing custom painter.
- Reason: Improve readability of recorded monthly sales trends without introducing new dependencies.
- KEEP: Actual revenue values, date gaps, zero and negative revenue, date selection, responsive layout and existing theme.
- REMOVE: Inventory Movements from the main Insights Sales presentation only.
- Reason: Reduce repeated information and visual clutter in the main Sales page.
- KEEP: Both existing secondary movement presentation references, inventory records, stock history and backend aggregation.
- MODIFY: English/Malay insufficient-data forecast guidance now explains the 14-day sales requirement and seven-day demand estimate.
- KEEP: Existing forecast message prefixes and widget test assertions.
- LOCK: Forecast algorithms, eligibility rules, sales calculations, Business AI, Dashboard, Inventory, Smart Menu, authorization and workspace isolation.
- ADD/CANCEL/MERGE: None.
- Affected source: lib/screens/suggestions/business_insights_page.dart
- Verification: Scoped static analysis and existing Insights regression suite passed.
- Previous attempt: 68 passed and 6 failed because the revised forecast wording removed text expected by existing widget tests. Scoped rollback verified 7/7.
- Resolution: Preserve existing bilingual insufficient-data prefixes while improving the explanatory text. No test assertions weakened or removed.
- Risk: Android visual acceptance and actual secondary movement access remain pending.
- Build 46 retained. No APK rebuild, live generation, Firebase mutation or backend deployment.
- Milestone 06 remains ACTIVE and PARTIAL. Existing frozen evaluation evidence and outstanding live qualification requirements remain unchanged.
- GitHub synchronization pending authorization.
- Rollback: C:\Users\23000\AppData\Local\Temp\VELORA-Insights-UI-20261228-134021

### Business AI single-action refinement - 2026-12-28 13:48:29

- MODIFY: Business AI recommendation interaction.
- REMOVE: Separate Check original result button.
- MERGE: Generation and original-ticket recovery into the existing primary action.
- ADD: One bounded status-only check when the initial generation returns pending.
- KEEP: Existing promotion journal, ticket identity, result validation, workspace isolation, Owner authorization, duplicate request protection and quota rules.
- KEEP: No automatic retry of quota-rejected generation.
- KEEP: Existing service, REST endpoints, Groq configuration, Firebase and backend architecture.
- MODIFY: Existing widget test interaction contract for single-action delivery.
- KEEP: Provider action sequence, malformed-result, quota, stale-response and authority assertions.
- Test limitation: Replacement-workspace UI test confirms no automatic dispatch or stale result display; explicit empty-journal recovery interaction is no longer exposed by the UI.
- Affected files: lib/screens/suggestions/business_insights_page.dart and test/ai_insights_scoped_test.dart
- Verification: Scoped analysis and existing Insights regression suite passed.
- LOCK: Insights R3 line chart, Forecast algorithms, Sales, Inventory, Dashboard, Smart Menu and unrelated functionality.
- Milestone 06 remains ACTIVE and PARTIAL.
- Pending: Android acceptance, live AI qualification and independent review.
- No APK rebuild, live provider call, Firebase mutation, deployment, commit or push.
- Rollback: C:\Users\23000\AppData\Local\Temp\VELORA-Business-AI-Single-Action-20261228-134806-877

## M06 Consolidated Checkpoint - 2026-12-28 14:21 MYT

- KEEP the existing 12-milestone Master Plan.
- M06 remains CURRENT / PARTIAL.
- Separate functional acceptance from formal AI evaluation.
- Preserve original criteria, frozen evidence and pending live requirements.
- Use Inspect, Implement, Verify, Document, Next.
- Avoid repeated audits, tests and routine APK rebuilds.
- Pure PowerShell workflow while Codex tokens are unavailable.
- FULL LOCK unrelated UI/UX, functionality and security.
- Do not weaken Save Menu validation without confirmed diagnosis.
- No production deployment or GitHub push without approval.

During temporary workspace authority suspension, keep the scoped Inventory/Menu navigation for the same cache-readable workspace and require active authority for online actions. Preserve intentional legacy and injected-stock compatibility paths. Continue targeted verification for Milestone 06.

M10 System Stabilization and Final Cleanup is current. M01 through M05 are completed and locked. M06 and M07 are partial and frozen, with completed M07A locked. M08 is completed and M09 is on hold. Preserve mandatory live and independent evaluation. Full account/workspace reset requires a verified restoration drill and separate destructive approval.

M10 reset preparation captured a provisional encrypted exact-ID manifest. Permanent deletion remains unauthorized. Require effective writer freeze, unresolved-operation evidence, a fresh manifest and an isolated restoration drill before requesting destructive approval.

M10 remains current. Provisional reset execution excludes the evaluation dependency hold, seven invitation security counters and the expired admitted ticket and receipt. Require approved portable recovery custody, an isolated restoration drill, writer freeze and a fresh manifest before destructive approval.

Build 47 R2 has 13/14 Owner-reported Android checks passed and locked. Save Menu remains the sole reported failure. The scoped unresolved-link repair passed local qualification. Physical retest remains pending.

M06/M07 easy evidence consolidation is complete. Keep both milestones PARTIAL and FROZEN, M07A completed and locked, M10 current, and Firebase reset on hold. Preserve all seven original cases and mandatory reviewer requirements.

M10 synchronization covers the qualified Save Menu repair, its existing regression and the six mandatory documents. Repository artifact review retained the tracked Wrangler cache because it has an unrelated local change and existing ignore coverage. Firebase reset remains HOLD.

### M10 final Firebase reset gates

Keep all 256 Firestore and three Auth execution holds. A release requires an exact-path or UID mapping to independently recoverable original evidence and confirmation that the evaluation or pending operation no longer needs live data. Require independent recovery-key custody and an authorized isolated rehearsal before requesting a writer freeze. Destructive execution requires separate approval of the refreshed exact-ID scope.

The Owner approved the selective production cleanup objective for `velora-73222`. Execution remains gated by evidence preservation, operation settlement, portable custody, an authorized isolated restoration rehearsal, writer freeze and final exact-scope approval. Current authorization prohibits access to every other Firebase project.

### M10 Workspace-Only Cleanup

Workspace-Only Cleanup supersedes Full Application Reset. Only records verified against existing workspaces can enter the exact-ID deletion scope. Preserve every Auth identity, user profile, profile avatar and user-level AI quota record. Existing evidence, recovery, portable custody, restoration, writer freeze and exact-scope approval gates remain mandatory.

### M10 Selective Cleanup — Retain cafe alip

Selective Cleanup — Retain cafe alip supersedes Workspace-Only Cleanup. Bind protection to the exact cafe document path in the encrypted scope. Preserve all original holds and shared or ambiguous dependencies. Final deletion requires portable recovery, a rehearsed restore, a writer freeze and separate approval of the refreshed exact-ID scope.

### M10 Selective Cleanup Phase 1

Phase 1 supersedes the portable-backup and isolated-restore prerequisites for this selective cleanup only. The Owner explicitly waived both and accepted the recovery risk. Keep the existing encrypted backup. Require an effective writer freeze, a fresh eligible exact-ID scope and separate destructive approval.

### M10 Temporary Freeze Control Preflight

The Owner approved temporary reversible Phase 1 writer controls. Read-only preflight verified Firebase configuration access. Applying any control remains gated on complete coverage and exact rollback settings. The available Worker subdomain control affects read traffic as well as mutations and does not establish whether admitted work has drained.

### M10 Approved Maintenance Downtime

The Owner approved temporary Worker read and write downtime. Phase 1 still requires a verifiable drain or fence for already admitted operations before scope refresh. Preflight left production settings unchanged.

### M09 current development sequence

M09 Full Image Catalog Replacement is CURRENT. CANCEL automated Firebase cleanup and REMOVE automated deletion, writer-freeze and maintenance workflows from active development. Manual Firebase cleanup is Owner-managed outside the development roadmap. Preserve historical records, encrypted backups and evaluation evidence. No Firebase deletion was completed. M10 verified source stabilization and source cleanup are COMPLETED and LOCKED. Keep M06/M07 PARTIAL and FROZEN pending simplified consolidated final evaluation, and M07A COMPLETED and LOCKED. Preserve all 12 milestone numbers.

### M08 Dataset Import Compatibility

M08 compatibility triage is active while M09 is paused. Preserve both original workbooks and all import safeguards. The actual Moka workbook passed local production decode and empty-workspace preview. Record the Android failure as unresolved until the selected bytes, app version and source-dialog values can be correlated. Moka Cafe is a functional workspace and requires separate approval for formal M06/M07 substitution.

### M08 Dataset Portability and Import Reliability

M08 portability refinement retains independent Owner imports for compatible CSV and unbound XLSX datasets. Preserve workspace-bound XLSX export verification, destination-only references and the existing import identity and receipt contracts. Android acceptance remains pending. M06/M07 evidence stays frozen and automated Firebase cleanup remains cancelled.

### M09 Simplified Ingredient and Menu Image Management

M09 Simplified Ingredient & Menu Image Management supersedes compulsory bulk replacement of all 277 bundled catalog images. Keep existing catalog identities and attribution. Automatic defaults are locally qualified. Optional Owner custom upload requires approval of private workspace-scoped persistence. Preserve M08 portability, frozen M06/M07 evidence and the cancellation of automated Firebase cleanup.

### M09 Completion and Build 48 Provenance

M09 source qualification is complete for the automatic catalog scope. Add Item and Add/Edit Menu use automatic defaults. Existing Edit Item photo actions stay in their existing workflow. Custom menu uploads remain gated on private workspace storage. Build 48 compiled and is retained as an unqualified candidate because production source changed during compilation.


<!-- VELORA-B48-R2-CHECKPOINT-20261228 -->
## Build 48 R2 Development Control — 28 December 2026

This checkpoint supersedes conflicting older execution instructions.

- Codex CLI in the terminal is prohibited.
- Terminal work uses native PowerShell, Flutter, Gradle and Git commands.
- AI-assisted implementation and documentation reasoning use the Codex VS Code extension only.
- Build 48 R2 is the current technically verified physical test candidate.
- Preserve all qualified UI/UX, functionality, architecture and security.
- Do not modify application source during APK compilation.
- Custom Menu Image Upload remains blocked and on hold.
- Record physical acceptance separately from technical APK verification.
- Reconcile all six project documents after approved changes.
- GitHub synchronization requires authorization.
- Do not use ADB.
<!-- END-VELORA-B48-R2-CHECKPOINT-20261228 -->

## M08B Dataset Import Simplification

M08B supersedes the manual source and sales-period prompts for new file selections. Keep automatic validation, destination-scoped preview, explicit Owner confirmation and receipt-only recovery. Keep the original workbooks, approved Build 48 R2, M09 custom-upload hold and unrelated behavior locked. Missing operational values block import.

<!-- VELORA-M06A-SMART-MENU-CLOSURE-20261228 -->

### M06A - Simplified Smart Menu Evaluation Closure

Decision checkpoint: 28 December 2026.
Owner approval: M06A simplified evaluation scope.

This checkpoint supersedes earlier Smart Menu evaluation
closure requirements only where explicitly stated.
Historical plans, case assignments and evidence remain retained.

- KEEP SM01 deterministic evidence: 3/3 canonical links
  and exact per-serving quantities. Bread 2 pcs,
  chicken 100 g and lettuce 20 g. Yield three requires
  6 pcs, 300 g and 60 g.
- KEEP SM02 objective evidence: one exact bilingual link,
  precision/recall/F1 1.00, zero false links, three correct
  abstentions and exact quantity of 1 pcs.
- REPLACE the unresolved original SM03 overlay with revised
  case SM03-R: retained Milk 150 ml ambiguity, absence and
  incompatible piece-unit fixtures, 3/3 correct abstentions.
  Preserve the held-out assignment.
- REPLACE the unresolved original SM04 overlay with revised
  case SM04-R: retained Milk 150 ml to Susu 0.15 L exact
  match and incompatible piece-unit abstention, 2/2 correct
  decisions. Preserve the development assignment.
- Revised fixtures are supplementary historical evidence
  adopted under the revised scope. They are not executions
  of the original unresolved overlays. SM04-R does not
  establish an exact volume-to-mass test result.
- DEFER original SM01 live settlement. Original attributable
  receipt, quota delta, provider dispatch and Android latency
  remain unverified. Functional acceptance does not substitute
  for the controlled original evaluation.
- KEEP 15/15 passing Smart Menu transport tests from
  VELORA-M06-SmartMenu-R2-20261228-180112.
- The inventory widget test name filter returned exit code 79
  because no tests matched. This is not an application test
  failure and provides no additional passing widget evidence.
- MERGE remaining independent assessments into one reviewer
  session covering actual outputs, Malay label, revised cases,
  relevance, completeness, quantity plausibility and adjudication.
- No reviewer scores or new provider outputs are claimed.
- LOCK all existing application source, UI/UX, functionality,
  permissions, security and architecture.

Status:
M06A local technical evidence reconciliation is complete
under the approved revised scope.
Formal independent assessment remains pending.
Original SM01 controlled live settlement remains deferred.
M06 overall and M07 remain partial.
No new tests, provider calls or live mutations are required
for this documentation-only checkpoint.

M08B remains locally qualified, with live Dataset Import
and portability acceptance pending. Build 48 R2 retains
its previously reported 18/20 physical acceptance.
Custom Menu Image remains on hold.

#### Development control

Use Pure PowerShell only. Do not invoke Codex or ADB.
Do not repeat qualified Smart Menu development without a
confirmed defect. Preserve original and revised case
identities separately. Never invent independent scores.

<!-- VELORA-M06B-BUSINESS-AI-CLOSURE-20261228 -->

### M06B - Simplified Business AI Evaluation Closure

Decision checkpoint: 28 December 2026.
Owner approval: M06B simplified evaluation scope.

This checkpoint reconciles retained Business AI evidence
and supersedes earlier closure requirements only where
explicitly approved. Historical evaluation records and
original development/held-out assignments remain retained.

#### BA01 - Business recommendations

KEEP the verified offline synthetic evaluation using
100 December sales events. Retained evidence supports
Prepare, Promote and Restock recommendation qualification
and withholding when sales coverage is incomplete.

DEFER the original controlled live BA01 evaluation.
Historical evidence verified 17/66 November and 10/100
December original commitments, with 139 unknown and
no verified mapping to the current original case IDs.

The synthetic offline evidence does not establish live
production recommendation accuracy or authoritative sales
coverage. No replacement live dataset is approved by
this checkpoint.

#### BA02 - Cold-start and insufficient data

KEEP deterministic withholding when evidence is insufficient.
No provider output is expected for this retained case.
Unsupported sales, demand, quantities and financial claims
must remain withheld.

MERGE independent assessment of the actual Malay
insufficient-data explanation into the consolidated
reviewer session. No new reviewer score is claimed.

#### BA03 - Incomplete coverage and authorization

KEEP 2/2 retained offline route checks using real HTTP
composition with in-memory fixtures.

- Staff: HTTP 403 before advisory evidence reads.
- Verified Owner: HTTP 200 insufficient-data.
- Zero ticket creation, provider dispatch and writes
  in both retained checks.

Preserve workspace isolation, authorization, eligible
inventory, expiry exclusion, canonical references,
observed sales versus demand and unknown financial values.

Staff advisory assessment remains not applicable.
MERGE the remaining Owner explanation assessment into
the consolidated reviewer session. An actual authorized
Owner output or explicitly approved evaluation variant
is still required where retained evidence is insufficient.

#### Demand Forecast

KEEP completed and locked M07A optimization.
Retained original comparison used 84 predictions per model,
12 chronological splits and zero exclusions.

The M07A comparison retained 105 predictions per policy
with identical results and 400 additional predictor calls
for the alternative policy. Keep the existing selector.
No new forecast optimization or repeated evaluation.

#### Consolidated independent assessment

Combine Smart Menu and Business AI independent assessment
into one reviewer session while preserving case-level
results, revised case identifiers and original assignments.

Review actual available outputs for evidence fidelity,
relevance, completeness, language clarity, quantity
plausibility where applicable and appropriate withholding.

Record unavailable evidence explicitly. Do not fabricate
scores, substitute synthetic results for live results,
or claim reviewer agreement without actual assessments.

#### Status and scope

M06B local technical evidence reconciliation is complete
under the approved revised evaluation scope.

M06A and M06B local reconciliation are complete.
M06 overall remains partial because independent assessment
and deferred original live evidence remain unresolved.
M07 comparative and live reliability evidence remains partial.

No application source, runtime functionality, architecture,
security controls, permissions or UI/UX changes.

M08B remains locally qualified with physical Dataset Import
and portability acceptance pending.
Build 48 R2 retains the previously reported 18/20 physical
acceptance. Custom Menu Image remains on hold.

No new tests, Groq calls, production mutations, deployments,
APK builds or GitHub synchronization in this batch.

#### Development control

Do not repeat qualified Business AI or forecast development
without a confirmed defect. Use Pure PowerShell only.
Do not invoke Codex or ADB.

Preserve original BA01 evidence and deferred status.
Do not substitute unrelated workspace data or invent
independent assessment results. Existing approval gates
remain mandatory.

<!-- VELORA-M07B-AI-EVALUATION-CLOSURE-20261228 -->

### M07B - Simplified AI Reliability and Comparative Evaluation Closure

Decision checkpoint: 28 December 2026.
Owner approval: M07B simplified evaluation scope.

Preserve all original evidence, case identities, approved
revised cases and historical development decisions.
This checkpoint changes evaluation closure scope only.
No runtime functionality or architecture is changed.

#### Matching accuracy

KEEP retained SM01 deterministic canonical matching
and exact quantity evidence.

KEEP SM02 bilingual matching, correct abstentions and
exact quantity evidence.

KEEP approved SM03-R and SM04-R revised fixtures under
M06A. Preserve original unresolved overlays as historical
records. Do not describe revised fixtures as executions
of the original cases.

Do not combine unrelated fixture populations into an
unsupported aggregate accuracy score.

#### AI reliability

KEEP existing deterministic quota enforcement,
authorization, workspace isolation, duplicate prevention,
ticket handling and receipt recovery evidence.

KEEP the latest 15/15 passing Smart Menu transport tests
from VELORA-M06-SmartMenu-R2-20261228-180112.

The retained transport evidence includes interrupted
delivery recovery, post-dispatch HTTP 401 recovery,
same-ticket handling, invalid response rejection,
Staff denial and cross-workspace protection.

Retain historical correlation evidence for five tickets.
Historical correlation does not establish a fresh
production run or a matched before/after experiment.

#### Quota and cache

KEEP existing quota and cache implementation unchanged.

Retain deterministic quota control evidence and historical
receipt correlation. Do not claim fresh live quota
consumption or settlement from these local results.

The retained 12-hour recipe compatibility cache is
historical evidence for that specific cache path.
Do not generalize its duration or effectiveness to every
Smart Menu or Business AI request.

DEFER fresh attributable live quota measurement,
cache-hit dispatch avoidance measurement and controlled
live recovery measurement.

No additional provider call is authorized by this checkpoint.

#### Response time

KEEP existing historical telemetry and timing evidence
in its original records.

Distinguish provider fetch-to-terminal duration,
Worker invocation duration and Android end-to-end latency.
These are separate measurement boundaries.

DEFER fresh Android end-to-end latency measurement,
matched production before/after timing comparison,
token consumption and provider cost measurements
where attributable evidence is unavailable.

Do not claim measured latency improvement, cost reduction
or cache savings without comparable supporting evidence.

#### Forecast comparison

KEEP the completed original forecast comparison:
84 predictions per model, 12 original chronological
splits and zero exclusions.

Retain the original MAE, RMSE and MAPE results with
their original targets, model definitions and evaluation
boundaries. Do not recalculate or replace historical
values without the original evidence.

KEEP M07A completed and locked.

The retained M07A comparison used 105 predictions per
policy, identical results and 400 additional predictor
calls for the alternative policy.

Retain the existing selector. Do not merge the original
84-prediction comparison with the separate 105-prediction
M07A experiment.

#### Consolidated FYP evaluation

MERGE retained Smart Menu, Business AI, forecast and
reliability evidence into the consolidated FYP evaluation.

Report separately:
- Verified deterministic and offline results.
- Historical production telemetry.
- Accepted functional behavior.
- Revised evaluation cases.
- Deferred or unavailable fresh live measurements.
- Independent subjective assessment.

Preserve original evidence references and experimental
boundaries. Do not invent reviewer scores, provider
outputs, performance gains or statistical significance.

Independent assessment remains pending and must use
actual available evidence. Unavailable evidence must
be explicitly recorded.

#### Status

M07B local technical evidence reconciliation is complete
under the approved revised evaluation scope.

M06A and M06B local reconciliation remain complete.
M07A forecast optimization remains complete and locked.

Original SM01 and BA01 controlled live evaluations
remain deferred.

Fresh live quota, cache efficiency, recovery and Android
latency measurements remain deferred and unverified.

Formal independent assessment remains pending.

M06 and M07 overall evaluation are not fully completed.
The approved local technical reconciliation work is
complete; deferred measurements are not passing results.

M08B remains locally qualified with physical Dataset
Import and workspace portability acceptance pending.

Build 48 R2 retains its previously reported 18/20
physical acceptance. Custom Menu Image remains on hold.

No new tests, provider calls, source modifications,
production mutations, deployments, APK builds or
GitHub synchronization are performed by this batch.

#### Development control

Do not repeat qualified AI development or forecast
optimization without a confirmed defect.

Use Pure PowerShell only. Do not invoke Codex or ADB.

Preserve original experimental boundaries, revised case
identifiers and evidence limitations. Deferred measurements
must not be represented as completed tests.

No new live AI call, deployment or release is authorized
by this documentation checkpoint.

<!-- VELORA-M08C-R2-SIMPLE-RECOVERY-20261228 -->

### M08C-R2 - Simple Dataset Import Recovery

- MODIFY: Existing dataset import coordinator only.
- REPLACE: Immediate interruption after recoverable status failures
  with one additional read-only status request for network failure
  or request timeout during active import.
- MODIFY: Check the original receipt once after an uncertain mixed
  row mutation acknowledgement. Continue only after verified commit.
- KEEP: Durable dispatch CAS, operation identity, workspace authority,
  dependency checks, cancellation and duplicate prevention.
- KEEP: Unknown receipts and conflicts stop further unsafe dispatch.
- KEEP: Existing UI/UX, APIs, backend, validation and Import History.
- ADD: Automatic ingredient receipt recovery regression.
- MODIFY: Three existing ingredient, menu and sale regression
  expectations to reflect confirmed receipt recovery without replay.
- Previous batch: 49 passed, 3 failed, 1 skipped; scoped rollback passed.
- R2: Scoped analysis and dataset regression suite passed.
  Exact results retained in regression-test.log.
- The transient status retry branch has no new dedicated regression
  in this batch; production behaviour remains unverified.
- Build 49 Moka Cafe incident: 27/361 reported committed.
  Actual production receipt count and incident cause remain unverified.
- Next: Authorized APK build and physical Dataset Import acceptance.
- Separate Menu loading diagnosis remains deferred.
- No new source files, dependencies, APIs or architecture.
- No deployment, Firebase mutation, GitHub push or APK rebuild.

Development rule: Never replay an uncertain dataset mutation.
Evidence and rollback: C:\Users\23000\AppData\Local\Temp\VELORA-M08C-R2-20261228-183026-746

### M08D-R7 Menu Read and Dataset Preview

- STATUS: Menu read resilience and Dataset Preview feedback locally qualified.
- MODIFY: Existing Business Insights service with one bounded Menu read retry after 400 ms.
- MODIFY: Existing Inventory page with bilingual Menu-specific preview failure feedback.
- ADD: Six dedicated regression cases in the existing platform journal test file.
- KEEP: Monthly Business Insights, strict validation, import sessions, committed records, receipts, duplicate protection and workspace authority.
- KEEP: All unrelated UI/UX, functionality and architecture.
- REMOVE / CANCEL / MERGE: None.
- VERIFICATION: Missing retry reproduced, scoped static analysis and dedicated regression group passed.
- HISTORICAL: R4 passed 140 existing regression tests before scoped rollback. R6 stopped before source modification.
- LIMITATION: Production root cause and actual Android incident resolution remain unverified.
- APK: Build 50 preserved. Build 51 approval pending.
- GITHUB / FIREBASE / BACKEND: Unchanged.


### Build 51 - M08D-R7 Technical Qualification

- STATUS: Build 51 technically verified and published from the retained candidate without recompilation.
- ADD: Android APK version 1.0.0+51 at C:\Users\23000\Downloads\Velora 1.0 - Build 51-20261228-191422-896.apk.
- SHA256: 6B1E802593AA6BBDF3D8DC6B0557CCC5CE7A153C6018588B977301C0AF4C623E.
- KEEP: Qualified M08D-R7 source, six dedicated regression passes, strict Menu validation, Dataset Import receipts and workspace security.
- VERIFICATION: Original compilation, package, SDK, ABI, signature, 289 packaged asset paths and required plugins passed. Candidate hash, package and signature rechecked.
- PRESERVATION: Owner confirmed five historical APKs were intentionally deleted outside the build command. Revised baseline of seven retained historical APKs verified against original hashes.
- KEEP: All remaining APKs and unrelated application source.
- REMOVE / CANCEL / REPLACE / MERGE: No application changes in this batch.
- APK: Physical Android acceptance pending. Existing Android debug signing identity retained for compatibility.
- LIMITATION: Production Menu loading and Dataset Preview incident resolution remain unverified.
- M09: Parallel read-only preflight completed. Custom Menu image storage architecture remains pending approval. No billing activation or storage provisioning.
- GITHUB / FIREBASE / BACKEND: Unchanged.
- EVIDENCE: C:\Users\23000\AppData\Local\Temp\VELORA-B51-Finalize-20261228-192114-640.

### M08E-R3 - Explicit Dataset Import Resume

Checkpoint: VELORA-M08E-R3-EXPLICIT-RESUME-20261228

- MODIFY: Existing DatasetImportCoordinator.startRecovery accepts
  explicit resumeUndispatched, defaulting to false.
- ADD: Owner-confirmed Resume Import within existing Import History.
- ADD: Coordinator regressions for pending-row continuation,
  receipt-only history, repeated Resume and uncertain-child protection.
- KEEP: Original dataset identity, admission, operation keys,
  journal, workspace authority and duplicate protection.
- KEEP: All original recovery regressions.
- KEEP: Hide remains presentation-only; Menu loading remains locked.
- VERIFICATION: Scoped analysis and dataset/inventory suites passed.
- Build 51 incident: 28/361 committed; Menu loading physically passed.
- Original live interruption cause remains unconfirmed.
- Resume cannot force replay of uncertain or rejected mutations.
- Dedicated Resume UI interaction and live completion remain pending.
- REMOVE / CANCEL / REPLACE / MERGE: None.
- No new source files, pages, dependencies or infrastructure.
- No deployment, Firebase mutation, APK rebuild or GitHub push.
- M09 remains approved but not implemented; no billing activation.
- Rollback evidence: C:\Users\23000\AppData\Local\Temp\VELORA-M08E-R3-20261228-193644-960

### M09-R5 - Simplified Image Management

Decision ID: VELORA-M09-R5-SIMPLIFIED-IMAGE-MANAGEMENT

Historical decision. M09-R6B applies the revised scope below.

- KEEP automatic ingredient catalog matching and existing
  ingredient photo controls.
- REPLACE registered Menu image priority:
  previous Custom > Catalog > Placeholder;
  revised Custom > Placeholder.
- REMOVE automatic catalog presentation from registered
  Menu only, during the subsequent implementation.
- ADD optional Owner gallery photo upload, replacement
  and removal after successful Menu registration.
- KEEP Save Menu independent of image availability.
- KEEP manual Menu registration, Smart Menu AI-assisted
  registration and CSV/XLSX Dataset Import.
- KEEP recipe photo catalog and active AI photo consumers.
  Do not delete shared assets or catalog infrastructure.
- KEEP Staff read-only access to Menu photos.
- KEEP existing workspace isolation, authorization,
  version checks, transaction receipts and recovery.
- KEEP Firestore-only bounded custom thumbnail storage.
- No billing activation, Firebase Storage, R2, new
  dependencies or new infrastructure.
- No global request-limit or journal-limit increase.
- No unrelated UI/UX or functionality modifications.

This decision superseded automatic registered Menu photos. See M09-R6B
for the current implementation and release status.

Development control:
Use pure PowerShell only. Reuse existing photo processing,
Menu services and widgets. Protect unrelated files.
Do not repeat completed audits without a concrete need.
No Codex, ADB, unapproved deployment or APK rebuild.

### M09-R6A-R5 - Registered Menu Renderer Qualification

Status: Locally implemented and targeted regression passed.

R4 static analysis passed and regression reported 81
passed, one skipped and one failed. The failed assertion
at inventory_secure_edit_test.dart:919 required automatic
Cappuccino catalog rendering, which the approved M09
simplification superseded. R4 source was rolled back.

R5 reconciles the exact affected assertion. Registered
Cappuccino without a custom photo must display the
existing placeholder and must not render the automatic
Cappuccino catalog asset.

MODIFY:
- lib/screens/inventory/inventory_page.dart
- test/inventory_secure_edit_test.dart

REMOVE automatic registered Menu catalog rendering,
asynchronous renderer state and unused listEquals import.

REPLACE the superseded catalog assertion with positive
placeholder and negative automatic-image assertions.

KEEP all other Menu lifecycle assertions, Save Menu,
archive/restore, workspace security, image geometry,
ingredient images, AI recipe catalog and shared assets.

At this checkpoint, assignment and editor wording remained open.
M09-R6B supersedes that interim state.

### M09-R6B release controls

M09-R6B implements optional private registered Menu photos. Keep the
independent receipt-backed photo operation, bounded JPEG thumbnail and
current workspace authority checks. Preserve legacy catalog IDs, automatic
ingredient images, Edit Item photo controls, AI recipe photos and M08 import
sessions. Keep the other approved components locked. Production Worker
deployment and the Build 52 APK build were approved and verified. Worker
78 (52766d78-6311-4eac-bd5a-58d8b6c48286) serves 100% of REAL traffic.
Build 52 is the smartphone and tablet acceptance candidate. Stop for
physical acceptance. GitHub staging, commit and push require explicit
approval. Automated production data cleanup is cancelled.


### M11A - Build 52 Smartphone Acceptance

Decision ID: VELORA-M11A-B52-PHONE-ACCEPTANCE
Date: 2026-12-28
Evidence: User-confirmed physical acceptance report.

- Build 52: com.example.velora, version 1.0.0+52.
- APK SHA256: 2EBC0E19AB0EB717B641B47016CBFC619B047AEB9ABCF395CC173F00D2466B9F.
- REAL Worker 78: previously verified at 100% production traffic.
- Smartphone: 34 passed, 0 failed, 0 pending.
- Tablet: 0 passed, 0 failed, 34 pending.
- Observations: none reported.
- Smartphone UI/UX and functionality are approved and locked.
- Moka Cafe dataset: 361/361 rows committed, 50 ingredients,
  35 registered Menus, 276 historical sales and 157 ingredient links.
- Hide, View Progress and explicit Resume Import passed.
- No duplicate committed rows reported.
- Smart Menu and Business AI functional acceptance passed on smartphone.
- Quantitative live AI evaluation and independent comparative evidence
  remain pending.
- Actual Firebase quota usage remains unverified.
- No new feature development is authorized.
- Final release remains pending tablet acceptance and approved GitHub
  synchronization. Confirmed defects require scoped repair only.

This checkpoint supersedes earlier pending smartphone acceptance
and 28/361 dataset progress records without deleting historical evidence.

**Development control:** Freeze approved Build 52 behavior. Preserve
all unrelated UI/UX, functionality, security and architecture.
Do not repeat completed development or smartphone acceptance without
a confirmed defect. Automated production data cleanup remains cancelled.


### M11C - Build 52 Full Physical Acceptance and Development Freeze

Decision ID: VELORA-M11C-B52-FULL-PHYSICAL-ACCEPTANCE
Date: 2026-12-28
Evidence: User-confirmed smartphone and tablet physical acceptance.

RELEASE CANDIDATE

- Application: VELORA.
- Package: com.example.velora.
- Version: 1.0.0+52.
- Accepted APK: Velora 1.0 - Build 52-20261228-204134-048.apk.
- APK SHA256: 2EBC0E19AB0EB717B641B47016CBFC619B047AEB9ABCF395CC173F00D2466B9F.
- Minimum SDK: 24. Target SDK: 36.
- Existing APK signer preserved.
- REAL Worker 78 previously verified at 100% production traffic.
- Worker version: 52766d78-6311-4eac-bd5a-58d8b6c48286.
- Deployment: bf5c38f2-293a-48f1-ac0c-a33e5770a852.
- Previous rollback references: Worker 77 and Build 51.

PHYSICAL ACCEPTANCE

- Smartphone: 34 passed, 0 failed, 0 pending.
- Tablet: 34 passed, 0 failed, 0 pending.
- Combined: 68 passed, 0 failed, 0 pending.
- Smartphone acceptance was individually reported.
- Tablet acceptance was confirmed collectively by the user.
- No physical defects were reported in these acceptance confirmations.
- These are user-confirmed physical results, not automated test counts.

ACCEPTED FUNCTIONALITY

- Application launch, authentication and workspace access.
- Dashboard, navigation, Inventory and registered Menu management.
- Automatic ingredient images and existing Edit Item controls.
- Optional Owner custom Menu photos and Staff read-only access.
- Menu preparation, Cook Now and Save Menu.
- Dataset import, receipt reconciliation and recovery.
- Smart Menu, ingredient matching and missing ingredient handling.
- Business Insights and Business AI functional behavior.
- English, Malay, Light Mode, Dark Mode and responsive Android layouts.

DATASET ACCEPTANCE

- Moka Cafe: 361/361 registration rows committed.
- 50 ingredients, 35 registered Menus, 276 historical sales.
- 157 ingredient links are nested Menu configuration records.
- No duplicate committed rows reported.
- Preserve the completed dataset and existing receipts.
- Do not repeat import or delete production data for acceptance.

DEVELOPMENT FREEZE

- LOCK all approved UI/UX, functionality, security and architecture.
- KEEP Build 52 as the accepted final release candidate.
- KEEP Groq-only AI, Firestore primary database and Worker REST API.
- KEEP existing SQLite recovery and limited offline behavior.
- KEEP automatic ingredient images and private custom Menu photos.
- CANCEL further unapproved feature development and redesign.
- KEEP automated production data cleanup cancelled.
- Confirmed defects require scoped approval, repair and verification.
- No APK rebuild is required solely for documentation updates.

REMAINING RELEASE WORK

- Quantitative live AI evaluation remains pending.
- Independent comparative reviewer evidence remains pending.
- Actual Firebase quota usage remains unverified.
- Final GitHub synchronization and commit-specific ZIP remain pending.
- Final release handover remains pending.
- Functional acceptance does not establish comparative AI accuracy,
  latency, token efficiency or production quota measurements.

This decision supersedes earlier pending tablet acceptance statements.
Historical acceptance records remain preserved.

**Final development control:** Build 52 smartphone and tablet behavior
is approved and locked. Development is frozen. Only approved confirmed
defect repair is permitted. Preserve all existing security controls,
workspace isolation, receipts and data integrity.
