## Historical milestone order before V42 implementation

1. CURRENT: V41 Smart Menu release qualification, selective GitHub synchronization, Worker deployment, APK verification and physical acceptance.
2. V42: ZUS-inspired unified UI/UX. Approve individual pages and preserve existing global setup and unrelated functionality.
3. V43: Dataset preparation and import. Resolve required ingredient costing, menu costing and persistence contracts before implementation.
4. Final business AI integration: Profit Intelligence, forecasting, promotion, Smart Restock, recipe accuracy, quota and cache qualification.
5. Final regression, security, approved cleanup, smartphone/tablet acceptance, documentation, GitHub synchronization and FYP release.

The previous active milestone order is superseded where sequencing differs. Previously approved feature scope remains retained. Exact costing implementation scope and scheduling require reconciliation before development.

## Historical V41 milestone order

1. Unified Smart Menu in V41. Dish-name-only auto-fill, deterministic matching and Owner-confirmed missing-ingredient resolution are implemented locally. V40 recorded 8 PASS, 1 FAIL and 6 PENDING. Qualify V41 production and Android after release approval.
2. Ingredient Cost & Profit Intelligence, including Dashboard UI/UX Redesign.
3. Dataset Preparation & Import.
4. AI Model Training & Business Intelligence.
5. Final AI Verification, Cleanup & Acceptance.

V38 remains the accepted FULL LOCK baseline. V41 deployment, APK build, physical acceptance and FULL LOCK are pending.

## Approved Business-Centric AI Master Plan

### Product direction

- REPLACE: Recipe-centric primary direction with
  business-centric inventory and decision support.
- ADD: Ingredient Cost, Menu Costing, Profit Optimization,
  AI Model Training and Evaluation.
- KEEP: Existing recipe generation, inventory,
  sales, Business Insights, alerts and Cook Now.
- LOCK: All unrelated approved UI/UX and functionality.

### Workspace Menu scope

- CANCEL: Cooking Instructions for registered Workspace Menu.
- CANCEL: Proposed Menu Instructions editor, optional backend
  field, persistence contract and AI instruction generation.
- REMOVE: Registered Menu preparation tabs; implemented locally.
- KEEP: Instructions for AI-generated recipes and historic recipe content.
- V41 Smart Menu determines per-serving requirements from the dish name and matches active inventory after generation.
- KEEP: Owner review, manual price input, serving yield,
  catalog photo selection and stock deduction.
- REASON: Registered menus prioritize operational costing
  and inventory consumption over cooking guidance.
- No Instructions schema migration is authorized.

### AI and deterministic processing

- AI: Groq contextual recipe and menu recommendations,
  promotion suggestions and business decision support.
- PREDICTIVE MODEL: Moving Average baseline and trainable
  Linear Regression using chronological historical sales.
- EVALUATION: MAE, RMSE and applicable MAPE.
- DETERMINISTIC: Ingredient mapping, stock arithmetic,
  costing, revenue, margins, expiry alerts, catalog auto-fill,
  import validation and stock deduction.
- Smart Restock combines forecast demand with deterministic
  stock and replenishment calculations.
- Groq context grounding is not model fine-tuning.
- No Groq fine-tuning or additional AI provider approved.

### Costing and profitability

- ADD: Ingredient purchase cost and unit-cost calculation.
- ADD: Menu ingredient cost per serving and batch.
- ADD: Estimated ingredient-based contribution and margin.
- ADD: AI recommendations using verified business metrics.
- Missing cost must remain unknown, not zero.
- Ingredient-based margin must not be described as net profit.
- Historical costing and price snapshots require contract
  inspection before implementation.
- Owner confirmation remains required for business mutations.

### Active roadmap

1. Qualify V39 Unified Workspace Menu on approved Android hardware and production after release authorization.
2. Implement Ingredient Cost and Menu Costing.
3. Prepare Moka Cafe Dataset with cost and sales context.
4. Perform workspace reset only after deletion approval.
5. Implement approved Dataset Import.
6. Train and evaluate demand forecasting models.
7. Integrate profit-oriented menu, promotion, pricing
   and restock recommendations.
8. Refine existing Dashboard and Discover presentation.
9. Complete regression, cleanup, physical acceptance,
   documentation, GitHub synchronization and final release.

<!-- VELORA-V38-ACCEPTED BEGIN -->
## V38 accepted checkpoint

1. COMPLETED / LOCKED: V38 Workspace Menu, Business Insights, Sales and Cook Now.
2. CURRENT: V38 documentation and GitHub synchronization.
3. NEXT: User-approved screenshot-based V39 refinements.
4. ON HOLD: Controlled Moka Cafe workspace reset, pending separate deletion approval.
5. APPROVED / NOT IMPLEMENTED: Dataset Import using Moka Cafe Dataset.
6. PENDING: Dashboard Business Overview and Business-First Discover AI integration.
7. PENDING: Demand Forecasting integration, promotion production qualification and Smart Restock.
8. PENDING: Final AI accuracy, freshness, photo matching, quota and cache qualification.
9. PENDING: Final regression, recovery, security, smartphone/tablet acceptance and final lock.
10. DEFERRED: Approved cleanup, final documentation, GitHub, FYP APK and handover.

FYP report writing remains open.

<!-- VELORA-V38-ACCEPTED END -->

# VELORA roadmap
## Current checkpoint — 25 December 2026

Historical checkpoint (superseded): V38 was FULL LOCKED when V39 local development began. See the current V41 checkpoint above.
## Release dependencies

- V38 remains the physically accepted release. V39 requires local verification, an approved Android candidate, backend compatibility and phone/tablet acceptance.
- Promotion Data Access previously returned HTTP 503 for a valid insufficient-sales request. Resolve that checkpoint before integrated promotion work.
- Final FYP handover and Firebase cleanup remain subject to their separate requirements and approvals.

## Evidence and precedence

Current sections supersede historical decisions. Full original section evidence is retained in [PROGRESS.md](../PROGRESS.md) under the historical evidence registry. Historical records are not active instructions. Consult actual source for unresolved contracts.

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

### Superseded milestone order before V43E-B

**Latest V43E-B.1 decision:** V43E-B.1 final Dashboard correction precedes V43E-C consolidated UI qualification. After physical acceptance, prioritize early AI improvement using Antigravity, then approved costing/category contracts, V43G Firebase cleanup, V44 dataset import, predictive demand and remaining AI integration. Standalone mass source cleanup remains canceled.

V43E-A is physically accepted. Complete V43E-A.1 header review before V43E-B Dashboard and Floating Navigation, V43E-C final UI/UX qualification, and V43F costing and category contracts.

1. V42 AI Foundation and Global Theme is locally qualified.
2. V43 Inventory and Menu is locally implemented. V43E-A is physically accepted. V43E-A.1 awaits header acceptance.
3. V43E-B Dashboard and navigation refinement is the next scoped batch.
4. V43F required contract approval at this historical checkpoint.
5. V44 dataset import and automatic ingredient/menu population.
6. V45 existing forecasting model training and evaluation using qualified data.
7. V46 complete Business AI and Insights.
8. V47 full Dashboard AI and Business Performance integration.
9. Final synchronization, deployment, verified APK and physical release acceptance, subject to their release gates.

### Historical milestone order at V43E-B

1. V43E-B Dashboard and Floating Navigation.
2. V43E-C Consolidated UI/UX Qualification.
3. Early V46 AI Feature Improvement with existing data.
4. V43F Menu Category and Costing.
5. V43G Firebase Cleanup and Workspace Preparation.
6. V44 Intelligent Dataset Import.
7. V45 Predictive Demand Intelligence.
8. Remaining V46 Business Decision Intelligence.
9. V47 Final AI Integration.
10. V48 Final Security and Production Verification.
11. V49 Final APK and Release.
12. FYP Report and Final Handover.

Cancel standalone architecture cleanup and mass removal of legacy source, assets and dependencies. Begin early AI work with Smart Prepare, Smart Promote, Smart Restock, AI Recipe Exploration and AI Business Briefing. Costing and forecasting depend on approved data contracts. V43G requires a read-only collection audit, verified backup, explicit deletion or reset approval, selective cleanup and integrity verification.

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

### Active Master Plan

At the V43E-C checkpoint, the following milestone order superseded earlier roadmap ordering
where a conflict exists. Historical implementation records are retained.

1. V43E-A Inventory and Menu refinement - COMPLETED.
2. V43E-A.1 contextual search and header - COMPLETED.
3. V43E-B floating navigation - COMPLETED.
4. V43E-B.1 Dashboard refinement - COMPLETED.
5. V43E-C Gradle APK and physical UI/UX acceptance - COMPLETED.
6. Final UI/UX lock - APPROVED.
7. Documentation and GitHub synchronization - CURRENT.
8. Early AI feature improvement using Antigravity - NEXT.
9. V43F Menu category and ingredient costing - LOCALLY VERIFIED.
10. V43G selective Firebase cleanup and workspace preparation - PLANNED.
11. V44A Dataset Preview and V44B.1 Registration Plan - LOCALLY VERIFIED. V44B.2 Execution and V44B.3 Import UI - LOCALLY VERIFIED AND LOCKED.
12. V45 Predictive Demand - LOCALLY QUALIFIED AND LOCKED.
13. V46 Business Decision Intelligence - PLANNED.
14. V47 Final AI Integration - PLANNED.
15. Final security and production verification - PLANNED.
16. Final APK, FYP report reconciliation and handover - PLANNED.

Future implementation remains subject to scope and contract approval.
Standalone mass cleanup remains cancelled.

## Active AI plan

AI Batch 01 (Smart Menu matching) is locally complete. Next candidates, each requiring approval: forecast baseline and tests, deterministic Smart Prepare/Restock, recipe regression fixtures. V43F, V43G, V44-V47 unchanged.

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
- COMPLETE: AI Batch 02A targeted forecast inspection.
- COMPLETE: AI Batch 02B existing forecast regression qualification.
- NEXT: AI Batch 03 forecast baseline evaluation.
- KEEP: Remaining approved milestone order and release gates.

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
- COMPLETE: AI Batch 02B forecast regression qualification.
- COMPLETE: AI Batch 03 forecast baseline evaluation.
- NEXT: AI Batch 04 Smart Prepare logic.
- KEEP: Remaining approved milestones and release gates.
## AI Batch 04B - Smart Prepare

AI Batch 04A and 04B locally completed. NEXT: AI Batch 05 Smart Restock. DEFER shared-stock allocation until a multi-menu preparation plan is implemented. Preserve existing forecast algorithms pending V45 qualification.

Verification: 00:05 +123: All tests passed!
Rollback: C:\Users\23000\AppData\Local\Temp\VELORA-AI-BATCH04B-20261225-230921-929
Limitations: synthetic evidence only; no multi-menu allocation, production deployment or device acceptance.

## AI Batch 05B - Smart Restock

AI Batch 05 Dashboard Smart Restock local implementation completed. Next: Batch 06 Recipe Naming and Accuracy. Existing Suggestions restock integration remains outside this batch.

## AI Batch 06B - Recipe Accuracy

AI Batch 06B targeted essential-ingredient refinement completed locally. Remaining Batch 06 work: representative semantic recipe quality evaluation and any confirmed naming defects.

## AI Batch 06C - Complete Recipe Generation

Batch 06C complete-recipe prompt refinement completed locally after R2 recovery. Catalog compatibility and live semantic evaluation remain pending before final AI acceptance.

## AI Batch 07C - Bilingual Photo Matching

AI Batch 07C targeted photo alias refinement completed locally. Broader semantic photo accuracy remains subject to final AI evaluation.

## AI Batch 08E - Memory Preview Validity

AI Batch 08E memory preview TTL completed locally. Persistent ingredient identity and candidate timestamp lifecycle qualification remain pending before Smart Cache closure.

## AI Batch 08F - Candidate Qualification

Candidate inventory revalidation qualification completed locally. Persistent ingredient identity and rotation timestamp lifecycle remain open.

## AI Batch 08G - Rotation Lifecycle

AI Batch 08G rotation lifecycle refinement completed locally. Persistent ingredient identity and expired merged-preview handling remain subject to targeted qualification.

## AI Batch 08H - Fresh Preview Integrity

AI Batch 08H fresh preview retention completed locally. Persistent ingredient identity qualification remains pending before Smart Cache closure.

## AI Batch 09 - Quota and recovery qualification

Batch 09 quota and recovery verification is complete locally. The V43F contract was approved separately. Persistent cache ingredient identity remains open.

## V43F - Menu category and costing

V43F category and costing is locally verified. Qualify the coordinated Worker/Rules/client release separately. V43G Firebase Cleanup and Workspace Preparation and actual database import remain deferred. Persistent cache ingredient identity remains open.

## V44A - Read-only dataset preview

V44A deterministic CSV understanding, validation and read-only preview is locally complete. V43G selective cleanup remains deferred until before an authorized live import. V44B.1 qualifies registration and ingredient links locally. Owner confirmation, mutations, durable idempotency and recovery require V44B.2.

## Historical master plan through V44A

| State | Milestone |
|---|---|
| Completed and accepted | V01–V43E-C Core Development and UI/UX |
| Locally verified | AI Batches 01–09, with documented limitations |
| Locally verified | V43F Menu Category and Costing |
| Locally verified and locked | V44A Dataset Import Foundation |
| Locally verified and locked | V44B.1 Validated Dataset Import Plan |
| Locally verified and locked | V44B.2 Dataset Import Execution |
| Locally verified and locked | V44B.3 Owner confirmation and recovery UI |
| Qualified, locked and synchronized | V45 Predictive Demand |
| Locally qualified and locked, synchronization pending | V45A Historical Sales Dataset Import |
| Locally qualified and locked, synchronization pending | V46 Business Decision Intelligence |
| Historical pending status | V47 Final AI Integration |
| Pending | V47A Dataset and Baseline Evaluation |
| Pending | V47B Lightweight LLM Optimization |
| Optional, subject to time, complexity, compatibility and resources | V47C Optional LLM Fine-tuning |
| Pending | V47D Comparative AI Evaluation with controlled API usage |
| Pending | V43G Selective Firebase Cleanup |
| Pending | V48 Security and Production Verification |
| Pending | V49 Final APK and Acceptance |
| Pending | FYP Report and Handover |

Use Codex Light for implementation and pure PowerShell in VS Code Terminal for verification, tests, GitHub synchronization and Gradle APK builds. Chrome execution and preview and Antigravity have stopped. Android smartphone and tablet physical acceptance remains required. V44B.3 follows qualified V44B.2 execution. V47C model training and architecture changes require separate authorization. Defer APK builds until AI development and local qualification are complete. Release work requires separate authorization.

V47A evaluates suitable existing Coffee Shop Sales, Restaurant Sales and Recipes datasets. Pause additional searches unless a material gap appears. Notebooks are methodology references. Licensing, cleaning and evaluation remain pending. V47A through V47D precede V43G.

V44B.3-FINAL-R1 closed automated qualification at 52/52. V45 Predictive Demand is locally qualified. Physical Android acceptance and production verification remain separate. Defer APK builds until AI development and local qualification are complete.

V45 local qualification combines the previous 156 passing tests and the targeted 1/1 specialist fixture rerun. V45A precedes V46 Business Decision Intelligence. V47, V47A, V47B, optional V47C and V47D, V43G, V48 and V49 retain their approved sequence.

V45A historical sales import precedes V46. Option A implements shared cross-channel sales overlap prevention. Preserve V47, V47A, V47B, optional V47C and V47D, V43G, V48 and V49 in their approved order.

V45A historical sales and period boundaries are locally qualified and locked. V46 Business Decision Intelligence starts after approved GitHub synchronization. Retain V47A through V47D, V43G, V48 and V49, including final physical acceptance. For FYP evaluation, cafe is the primary quantitative case and restaurant is optional secondary coverage. Preserve the external dataset collection pause.

V46 local regression passed. Final scoped qualification passed. Groq Business AI UI activation was deferred to V47 at this checkpoint and keep multi-menu allocation deferred. Preserve the sequence through V49.

V46 passed its scoped local regression. Final qualification passed and synchronization completed at ba9de956. Groq UI activation was deferred to V47 at that checkpoint. Multi-menu allocation remains deferred.

V46-R1 passed local qualification. Groq UI activation was deferred to V47 at the V46-R1 checkpoint. Multi-menu allocation remains deferred and cafe remains the primary quantitative case.

V46-R1.1 addresses the analysis interruption and prepares remaining recommendation coverage. Keep synchronization and subsequent milestones gated on qualification. Preserve the roadmap through V49.

V46 is locally qualified, locked and synchronized at ba9de956. Retain V47 Final Groq Business AI Integration, V47A Dataset and Baseline Evaluation, V47B Lightweight LLM Optimization, optional V47C, controlled V47D, V43G, V48, V49 Consolidated Gradle APK, Android physical acceptance and FYP handover. Menu Pricing Assistance is an unapproved proposal.

## Approved Master Plan

**Current progress** Final Documentation Reconciliation. Groq Business AI integration (V47) is implemented, locally qualified and locked.

1. Approved GitHub Synchronization (completed).
2. Pre-Training Baseline Gradle APK (built and verified).
3. Deployed Worker compatibility verification and deployment (completed for module, runtime and route preflight scope).
4. Formal Smartphone and Tablet Baseline Testing (cancelled). Baseline APK review is informal.
5. Dataset Preparation and Baseline Evaluation (V47A). Verify provenance and licensing. Preserve the dataset collection pause and the cafe-primary, restaurant-optional evaluation scope.
6. LLM Optimization (V47B), covering prompt, context and validation refinement.
7. Optional LLM Fine-tuning (V47C), subject to feasibility and compatibility. Fine-tuning changes model weights and must not delay final release or FYP submission.
8. Comparative AI Evaluation (V47D) with controlled API usage.
9. Approved Selective Firebase Cleanup (V43G).
10. Final Security and Production Verification (V48).
11. Final Gradle APK (V49).
12. Physical Acceptance and FYP Handover.

Keep the pre-training baseline APK separate from the final APK. Record the source commit, APK SHA256, package and version, build configuration, signing identity, Worker version and source provenance, Groq model identifier, prompt and validation configuration, controlled inputs and outputs, workspace and inventory snapshots, and smartphone and tablet evaluation evidence. The APK alone does not freeze server-side AI behavior. Reuse equivalent evaluation conditions for comparison and capture baseline evidence before optimization or training.

## Pre-training baseline APK and Worker compatibility

GitHub synchronization and the native Gradle baseline APK are complete. Next, obtain separate approval to qualify and deploy the compatible existing Worker bundle, then verify the deployed source, runtime configuration and rollback version. Record controlled baseline evaluation evidence before optimization. Keep training optional and the final native Gradle APK separate.

## Qualified Real Cloud Worker preparation

Formal Smartphone and Tablet Baseline Testing is cancelled. Baseline APK use is informal and does not gate continuation. Retain controlled AI baseline evaluation after the compatible Worker configuration is frozen. Final smartphone and tablet acceptance remains mandatory before release.

## Firestore Rules readback and deployment readiness

The active Rules readback is complete and identified the missing qualified Owner purchase-rate permission. The owner approved publication of the unchanged Rules. Verify the resulting active source before proceeding with the Worker release. Controlled AI baseline evaluation remains planned. Formal baseline device testing remains cancelled and final smartphone and tablet acceptance remains mandatory.

## Qualified Firestore Rules and REAL Worker release preparation

The approved release sequence covers Firestore Rules publication, inactive Worker qualification and production promotion. See the current repair checkpoint below. Hold controlled AI baseline evaluation until the deployed configuration is frozen. Formal baseline smartphone and tablet testing remains cancelled. Final device acceptance is mandatory.

## Release Integrity Guard Repair

Firestore Rules publication and byte-equivalent readback are complete. The next operation is the guarded native Worker resume. Retain controlled evaluation, informal baseline APK review and mandatory final smartphone and tablet acceptance. Formal baseline device testing remains cancelled.

## Worker Upload Reconciliation

The Worker resume paused on the Cloudflare credential's access to `rest-api` version upload. Correct the operator credential scope before resuming. Keep controlled AI evaluation, informal baseline APK review and mandatory final smartphone and tablet acceptance. Formal baseline physical testing remains cancelled.

## Rules Readback Reliability Repair

Worker promotion has completed. Finish read-only post-promotion qualification before controlled AI evaluation. Formal baseline physical testing remains cancelled and final device acceptance remains mandatory.

## Final Production Evidence Reconciliation

Production verification and the pre-training configuration freeze are complete. Next is **Dataset Preparation & AI Baseline Evaluation**, including provenance, licensing, comparable inputs and controlled evaluation. Formal baseline smartphone and tablet testing remains cancelled. Informal APK review is permitted and final device acceptance remains mandatory.

## Dataset Requirements and Preparation

After approval, qualify provenance and usage rights, obtain or generate the minimum missing linked cafe snapshot, and validate transformations outside production. Freeze cohort, locale, dates, ground truth and held-out cases before controlled baseline evaluation. Evaluate deterministic forecasting and import behavior offline first, then obtain separate approval for any controlled provider usage. Compare against optimization only after recording the baseline. Prompt/context tuning, deterministic validation changes and model weight fine-tuning are separate tracks. Fine-tuning remains optional. Final smartphone and tablet acceptance remains mandatory.

## Dataset Qualification, Transformation and Ground Truth Preparation

Next is approval for a small offline synthetic baseline pilot, including actual importer preview qualification and independent culinary/localization review before any separate provider-use approval. Continue provenance clearance in parallel for real-business evaluation. Production import, training and optimization remain gated.

## Unified Dataset Preparation and Offline Validation

Preserve the offline-validated synthetic workbook and CSV package. Next is independent ground-truth review and approval for a controlled baseline pilot. Direct unified workbook import, Natural Menu & Recipe Naming Refinement and developer-controlled Global Menu & Ingredient Image Catalog refinement are future design directions. Keep current CSV workflows and the frozen AI configuration in place.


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

Next approval gates are independent review, date-eligible scenario planning, and an observable provider-attempt budget before a separately approved controlled baseline pilot. Preserve formal baseline device testing cancellation and mandatory final device acceptance. Optimization and optional model-weight fine-tuning follow recorded baseline evidence.

## Live Evaluation Dataset Alignment and Documentation Synchronization Preparation

Review the 11 cases independently, qualify provider observability and stop controls, approve the isolated workspace and revalidate live dates before a controlled pilot. Custom business-exclusive images remain pending approval only. Natural naming, developer-controlled images and direct unified XLSX remain future directions. Formal baseline device testing stays cancelled and final device acceptance remains mandatory.

## AI Baseline Evaluation

### Completed

1. Core Application & Backend Development.
2. Production Deployment & Baseline APK.
3. Dataset Preparation & Offline Validation.
4. Ground Truth & Evaluation Protocol, preparation scope.
5. Live Evaluation Dataset Alignment & Documentation.

### Current

6. AI Baseline Evaluation, including offline results and pending runtime, controlled provider and human review.

### Upcoming

7. AI Optimization & Comparative Evaluation.
8. Unified Dataset Import Refinement.
9. Global Menu & Ingredient Image Catalog Refinement.
10. Final System Qualification & Cleanup.
11. Final APK & Physical Acceptance.
12. Final FYP Handover.

Keep fine-tuning optional, real-world rights gating in place, custom business-exclusive images pending approval, verified natural names and developer-controlled mapping, and direct XLSX as future. Formal baseline device testing stays cancelled and final smartphone/tablet acceptance is mandatory.

### Remaining baseline qualification

Milestone 6 remains current, including provider telemetry, isolated runtime import, the gated five-case pilot and independent review. The consolidated 12-milestone sequence remains in effect.

### Minimal provider observability

Milestone 6 remains in progress. Local telemetry implementation is complete. Production qualification and safe serialized execution are still within milestone 6. Preserve the remaining 12-milestone Master Plan.

### Qualified production telemetry release

AI Baseline Evaluation remains milestone 6 in the existing 12-milestone Master Plan. Runtime import, live provider qualification and independent review remain gated.

### Historical sales Android acceptance

Keep the 12-milestone Master Plan. Under Unified Dataset Import Refinement, retain the proposed historical popup simplification, period detection, stable source identity handling, incremental import and duplicate conflict handling. These proposals remain deferred.

### Historical sales partial import

Retain Unified Excel import, incremental import and duplicate conflict handling, and simplified historical period confirmation under Unified Dataset Import Refinement. Defer DD/MM/YYYY display and input standardization while preserving canonical ISO technical dates. Keep the existing 12 milestones.

### Historical sales recovery readiness

Under Unified Dataset Import Refinement, defer single Excel upload, automatic dataset detection, incremental import, duplicate prevention and conflict handling, removal of the manual Historical Sales Period popup, automatic period detection with stable source identity, DD/MM/YYYY display and input with canonical ISO contracts, and simplified preview and confirmation. Keep the 12 approved milestones.

### Interrupted import dismissal

Keep interruption and dismissal qualification within AI Baseline Evaluation. Retain the existing 12 milestones and all deferred Unified Dataset Import Refinement decisions.

### Dataset import reliability investigation

Keep Dataset Import reliability within the existing 12-milestone plan. Defer unified Excel upload, automatic historical period detection, incremental import refinement and DD/MM/YYYY standardization.

### Dataset import session and status optimization

Keep AI Baseline Evaluation within the 12-milestone plan. Preserve deferred unified Excel upload, automatic historical period detection, incremental import refinement and DD/MM/YYYY presentation.

### Dataset Import production deployment

Keep the existing 12-milestone Master Plan. AI Baseline Evaluation remains milestone 6 and incomplete. Dataset Import release evidence is retained, and deferred production CPU verification, APK build, physical acceptance and historical recovery remain open. Later optimization must preserve the frozen baseline for comparison.

### Consolidated AI evaluation readiness

Milestone 6 AI Baseline Evaluation remains current. Prioritize its completion, then milestone 7 AI Optimization & Comparative Evaluation. Preserve the remaining 12-milestone sequence and defer the corrected Dataset Import APK, physical acceptance, production CPU verification, unified Excel import, period detection, incremental import, DD/MM/YYYY and global image catalog refinements.

### Discover retirement and Insights consolidation

Cancel future Discover-specific D01, D02 and D03 evaluation within existing milestone 6. Retain Smart Menu, Business AI, forecasting, and applicable quota, cache, timing and observability evaluation. Preserve the 12 milestones and keep optimization gated on retained baseline evidence.

### Smart Menu baseline HTTP failure

Keep AI Baseline Evaluation at milestone 6 of 12. Smart Menu live quality remains unscored after the observed transport failure. Preserve the revised Insights scope and cancellation of future Discover evaluation.

### Groq request compatibility diagnosis

Keep AI Baseline Evaluation at milestone 6 of the 12-milestone Master Plan. Smart Menu live quality remains unscored. Keep Business AI and forecasting in scope and future Discover evaluation cancelled.

### Controlled Groq compatibility repair

Keep AI Baseline Evaluation at milestone 6 within the 12-milestone Master Plan. Preserve the original failure evidence and qualify the corrected request before comparative evaluation. Discover remains retired from current navigation.

### Groq compatibility production release

Worker 75 (9696384f-2344-4981-a3d8-d8282741463c) serves 100% under deployment ccc5a841-25fe-468a-acf6-db204c4bcdf9. Source checkpoint is 05fcc665f7f1f79b1729d5480a0560eecef380c3 and module SHA256 is 11C9C41AC97319B1C5A7B77177520004ADBD37E27405F9F6D2DF4CD5922AD900. Runtime parity, Firestore Rules readbacks and route preflights passed. Smart Menu and Business AI V2 omit response_format and retain strict output validation. Targeted backend qualification remains 42/42. Live application qualification remains pending within milestone 6 of the existing 12-milestone Master Plan. Release evidence: C:\Users\23000\AppData\Local\Temp\VELORA-Groq-Production-Handoff-05fcc665\evidence\Deploy-20261227-005917-611.

### Worker 75 Smart Menu delivery diagnosis

Keep the Smart Menu delivery issue within milestone 6 and retain the existing 12 milestones. Preserve the prior Groq compatibility evidence and defer further live qualification.

### Smart Menu secure recovery and preparation terminology

Keep this recovery repair in milestone 6 and preserve the existing 12-milestone Master Plan. Live baseline evidence and Android acceptance remain gated.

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


Current milestone sequence:
1. Smart Menu recovery and Prepare terminology - implemented.
2. Native qualification - completed.
3. Documentation and GitHub synchronization - current.
4. Worker release qualification and activation - pending approval.
5. Consolidated Android APK - pending approval.
6. Smartphone/tablet acceptance - pending.
7. Remaining AI qualification and optimization - pending.

This sequence is a sub-plan within the existing 12 milestones,
not a replacement Master Plan.

ROLLBACK:
- Implementation backup: C:\Users\23000\AppData\Local\Temp\VELORA-SmartMenu-Recovery-20261227-011201-215
- Release preparation backup: C:\Users\23000\AppData\Local\Temp\VELORA-Consolidated-Release-20261227-012610-940
- Restore only the relevant verified scope.
- Never force-push or rewrite published history.

The existing 12-milestone plan now records the Worker bundle qualification step as complete. Separate approval gates remain for upload, promotion and Android build, followed by live recovery and device acceptance.

Keep the existing 12-milestone Master Plan. Smartphone and tablet physical acceptance is deferred. The next development focus, in order, is Smart Menu AI, Business AI, AI Accuracy & Intelligence, AI Performance & Reliability, and Final AI Qualification.

AI Stage 1 adds offline Smart Menu qualification within the existing 12-milestone Master Plan. AI Baseline Evaluation remains separate from AI Optimization & Comparative Evaluation. Preserve the original baseline, optional weight fine-tuning as a separate decision, and deferred dataset import, image catalog and physical acceptance work.

Keep the 12-milestone plan, separate AI baseline and optimization, and defer phone and tablet acceptance. Prepare overrides await transaction approval.

Flexible Prepare remains within the existing milestone structure. Fresh AI baseline, production release and physical acceptance remain pending.

Keep Stage 2 offline qualification within the existing 12 milestones. AI Baseline Evaluation remains separate from Optimization and Comparative Evaluation. Fresh SM01, live BA01 and physical acceptance remain pending or deferred as previously approved.

Keep the 12 milestones and separate frozen baseline, optimization and comparative evaluation. After independent baseline review, consider only evidence-supported prompt guidance or reviewed aliases; keep physical acceptance deferred.

Keep baseline, optimization and comparative evaluation separate in the existing 12 milestones. Fresh SM01 and BA01 remain pending. Smartphone and tablet acceptance remains deferred.

Retain the 12-milestone Master Plan. Baseline measurement precedes any optimization or comparative evaluation. Physical acceptance remains deferred.

Fresh live AI evaluation and comparative optimization are deferred. Preserve the pinned SM01 and BA01 inputs, authored ground truth, frozen configuration and approved protocol.

Keep the existing 12 milestones. Approve the workbook, identity, category and export contracts first, then qualify XLSX and CSV compatibility, incremental admission and history, export round trip, and the synthetic Moka Cafe fixture.

Keep the 12 milestones. Qualify workbook parsing before durable reconciliation and historical extension, then categories, export round trip, catalog integration and Moka Cafe validation. Full asset creation remains in Milestone 9. AI evaluation remains deferred.

Preserve the 12 milestones. Qualify safe XLSX input and durable identity before export round-trip or synthetic Moka workbook generation. Full catalog assets remain in Milestone 9.

The 12-milestone plan remains in effect. XLSX adoption, incremental identity, history extension, dynamic categories, complete Owner export and the Moka workbook remain pending. Live AI, comparative optimization and physical acceptance remain deferred.

Preserve the 12 milestones. Finish Dart preflight parity and workbook semantics before durable identity, round-trip export and the Moka workbook. Live AI and physical acceptance remain deferred.

Keep the 12 milestones. Complete workbook hardening, source identity and bounded historical admission before export and Moka workbook generation. AI evaluation, comparative optimization and physical acceptance remain deferred.

Preserve the 12 milestones. Milestone 8 stays open. Milestone 10 now requires retention-aware workspace and orphan cleanup, preservation of other workspaces, personal accounts and the global catalog, and verified local cache cleanup.

Preserve the 12 milestones. Milestone 8 still needs a source-aware workbook producer and full round-trip qualification. Workspace deletion policy must account for identity and receipts subject to retention.

Keep the 12 milestones and the retention-aware workspace deletion requirements. XLSX adoption awaits security and mixed-workbook contract qualification.

Keep the 12 milestones, the shared catalog lock and retention-aware workspace deletion. Qualify mixed admission and recovery before workbook activation.

Keep the 12 milestones. Pause Milestone 8 until AI baseline, evidence-led optimization and final acceptance gates are addressed.

Keep the 12 milestones. Milestone 9 plans full image catalog replacement, with superseded images removed only after verifying references, fallback and replacement coverage.

Complete AI before resuming Dataset Import and Export or Full Image Catalog Replacement. Preserve the 12 milestones and manual smartphone and tablet acceptance.

Milestone 6 proceeds from SM01 preflight to its approved dispatch and settlement, then BA01 preflight and separately approved dispatch. Preserve both baselines for independent review before comparative optimization.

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

Continue Milestone 6 with the remaining SM01 Android and telemetry gates. Identify the canonical BA01 workspace for receipt-only historical reconciliation before its separate live approval.

Keep Smart Menu recovery within Milestone 6. Resolve exact original-ticket correlation and dispatch prevention before the conditionally approved single recovery tap and any subsequent fresh SM01 dispatch.

Continue the approved Milestone 6 sequence. Settle the approved single-tap recovery before resuming fresh SM01 and BA01 under their existing prerequisites and separate approvals. Dataset and Image Catalog work remain on hold.

Within Milestone 6 Stage 5, prioritize Business AI Live Evaluation while Smart Menu Recovery & Verification and fresh Smart Menu Live Evaluation are temporarily deferred. Preserve the approved 12 milestones, the master sequence after AI and all downstream holds.

Continue the approved 12-milestone sequence. The present offline preparation does not close Milestone 6. Preserve fresh baselines and independent review before an approved optimization, then run a matched comparative evaluation and final AI qualification. Hold dataset import/export, image replacement, system cleanup, final APK and FYP handover.

Restore Milestone 8 to active development under the Owner decision. Keep the 12 milestones and defer remaining live AI qualification. Prioritize approval and qualification of mixed-workbook admission before workbook activation, export and Moka Cafe qualification. Image Catalog Replacement and downstream release work remain on hold.

The approved bounded admission and parent recovery foundation is locally qualified. Continue remaining Unified Dataset Execution & Recovery qualification before XLSX Compatibility & Integration, export UI and Moka Cafe qualification. Keep larger mixed graphs deferred and preserve the 12 milestones.

Keep the 12 milestones and the existing hold on Full Image Catalog Replacement. After capacity-contract approval, qualify bounded admission and recovery before integrating XLSX, export UI or the final Moka Cafe reference workbook. Remaining AI live checks stay deferred.

The new Moka Cafe reference workbook is prepared within Milestone 8. Decide the bounded whole-workbook admission contract with the actual workbook before integration or import qualification. Keep Image Catalog Replacement and remaining live AI qualification on hold and preserve the 12-milestone plan.

Bounded compact admission and the synthetic operating-schedule refinement are locally complete. Moka reference preparation does not implement a business calendar. Keep deployment, Android SQLite verification, production XLSX integration, Import & Export UI and Full Image Catalog Replacement in their approved sequence.

Advance from locally qualified Unified Dataset Execution & Recovery to the separate Production XLSX Integration progress. Keep the rationalized Moka reference and preserve capacity for the original 565-row graph. Full Image Catalog Replacement and remaining AI live qualification remain on hold or deferred as approved.

Milestone 8 has local Production XLSX Integration evidence for bounded decoding, normalized admission and receipt-only recovery. Advance to Production XLSX Export under its separate scope, then the unified Import & Export interface. Keep deployed Worker qualification, physical Android acceptance and Full Image Catalog Replacement in their approved sequence.

Production XLSX Export remains the current Milestone 8 progress and is blocked pending the Owner decision on export reads, workbook identity and ledger semantics, and Android local save. Resume local qualification after that decision. The unified interface and physical acceptance retain their later gates.

Milestone 8 now includes the local Production XLSX Export and Round-Trip Integrity implementation. Continue to Unified Dataset Import & Export UI/UX refinement under its own scope. Deployed resource qualification and physical Android file and SQLite acceptance remain open.
<!-- END VELORA-SM01-CANDIDATE-BINDING -->


### Unified Dataset Interface Refinement - 2026-12-28

Milestone 8 remains current: Unified Dataset Import & Export UI/UX refinement. Scoped menu navigation is locally qualified. Recovery presentation consolidation remains pending before Final Dataset Qualification. Full Image Catalog Replacement remains on hold.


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
Current sequence: Recovery Presentation Consolidation, Final Dataset Qualification, Gradle APK Build and Physical Acceptance.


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
Continue Final Dataset Qualification without intermediate physical acceptance.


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
Execution priority: 08, remaining 06, remaining 07, then approved 09, 10, 11 and 12. This supersedes conflicting earlier execution priorities.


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

Continue Milestone 06 with a verified and explicitly approved SM01 attempt, original receipt settlement and a separately verified and approved BA01 attempt. Freeze the outputs and independent review under the same rubric before any approved Milestone 07 comparison. Retain the previous configuration when evidence does not justify a change. Milestone 09 stays on hold.

### Android Insights availability repair

The targeted Insights availability repair restores the Android build configuration. Verify the corrected candidate on Android before recording availability acceptance. The closed Milestones 06 and 07 consolidation retains its unresolved live gates and Milestone 09 remains on hold.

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

Continue Milestone 06 at the SM01 Android Owner and single-dispatch gates. BA01 requires authoritative receipt-backed reporting coverage and a separate approval after SM01 settlement. Freeze both outcomes and scores before Milestone 07. Keep Milestone 09 on hold.

### Smart Menu result delivery repair

Complete physical acceptance of the scoped Smart Menu delivery candidate before resuming the separately authorized Milestone 06 live baseline. Milestone 07 remains gated on valid baseline evidence. Milestone 09 remains on hold.

## Smart Menu Single-Action Simplification

Current checkpoint: Smart Menu single-action R2 APK technically qualified.

Remaining sequence:
1. Physical Android acceptance.
2. Ingredient matching accuracy qualification.
3. Smart Menu save and controlled live qualification.
4. GitHub and documentation synchronization.
5. Milestone 06 - AI Baseline Evaluation.
6. Milestone 07 - AI Optimization and Comparative Evaluation.
7. Milestone 09 - Full Image Catalog Replacement (on hold).
8. Milestone 10 - Final System Qualification and Cleanup.
9. Milestone 11 - Final APK and Physical Acceptance.
10. Milestone 12 - Final FYP Handover.

Earlier separate recovery-label plans are superseded. Unrelated approved milestones remain unchanged.

R2 APK build and technical verification are complete. The Owner approved all eight initial R2 physical checks. Final smartphone and tablet release acceptance remains a separate milestone. Ingredient matching, quantity accuracy, live Save Menu and quota qualification follow. AI Baseline Evaluation and Optimization remain upcoming.

Next, verify the current Android Owner session and English Chicken Toast draft, clear the telemetry gate and obtain separate approval for one controlled generation. Save Menu has its own approval gate. Confirm exact stored recipe requirements, receipt and quota deltas, and unchanged stock before broader AI evaluation.

Milestone 06 remains open. Complete a separately approved generation-only SM01 observation after Android continuity and fresh read-only gates. Hold Milestone 07 until the mandatory baseline evidence is complete. Any persistence qualification needs a separately approved case that preserves the registered Chicken Toast and pinned dataset.

Milestone 06 awaits the outcome of the single approved SM01 Android action following Owner continuity confirmation and a fresh backend pass. Settle the generation-only case before preparing a separate persistence qualification. Milestone 07 remains on hold pending mandatory baseline evidence.

## Milestone 06 consolidated baseline

The Owner approved consolidating routine APK builds and routine physical acceptance at Milestone 11. Final smartphone and tablet acceptance remains mandatory. Keep all twelve milestones, accepted R2, local verification and essential live AI evaluation. Milestone 06 remains PARTIAL. M07A independent qualification is complete with KEEP production forecast selection. Milestone 07 is neither globally complete nor released. Defer BA01 live until authoritative sales coverage is established and separate Save Menu persistence qualification until Final System Qualification.

The Owner directed completion of Milestone 06 before any further Milestone 07 work. Completed M07A and the KEEP forecast decision are preserved. Keep all twelve milestones. Reserve routine builds and physical acceptance for Milestone 11 with final smartphone and tablet acceptance mandatory. Separate Save Menu persistence qualification remains deferred to Final System Qualification.

Milestone 06 remains PARTIAL at original-ticket reconciliation after the reported SM01 tap. The existing generation approval has been consumed. Milestone 07 remains on hold.

The authorized Smart Menu corrective refinement is locally verified outside the frozen baseline. Preserve Milestone 06 PARTIAL, independent review, BA01 coverage and Milestone 07 hold. Routine APK builds and physical acceptance remain deferred to Milestone 11. Separate Save Menu persistence qualification remains deferred to Final System Qualification.

Preserve all twelve milestones. Milestone 06 remains PARTIAL and Milestone 07 remains on hold. Routine APK builds and physical acceptance stay at Milestone 11. Any earlier evaluation-only APK requires an explicit scoped Owner exception and does not alter final smartphone and tablet acceptance.

The approved SM01-R1 evaluation APK exception is built and technically verified. Routine rebuild and final phone/tablet acceptance stay at Milestone 11. Preserve all twelve milestones, Milestone 06 PARTIAL, Milestone 07 ON HOLD and M07A KEEP and LOCK.

The scoped Inventory Menu refresh repair is locally verified. Keep the simplified workflow of reproduction, targeted qualification and one documentation sync. Preserve the 12 milestones, Milestone 06 PARTIAL, Milestone 07 ON HOLD and M07A KEEP and LOCK. Routine APK builds and final smartphone/tablet acceptance stay at Milestone 11.

Milestone 06 remains ACTIVE and PARTIAL. All later milestones stay ON HOLD. Replacement evaluation packaging uses the existing PowerShell and Gradle wrapper workflow, followed by startup preflight. Preserve the twelve milestones, accepted R2 and completed M07A.

Milestone 06 remains ACTIVE and PARTIAL. Milestones 07 through 12 remain on hold. Build 46 initial Android acceptance is complete. SM01-R1 still requires current Worker verification and separate live approval. Final device acceptance remains at Milestone 11.

Milestone 06 is ACTIVE and PARTIAL. Treat the Build 46 delivery report as pending live correlation. Hold later milestones and preserve all twelve Master Plan milestones.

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

- KEEP 01-05: completed and locked.
- KEEP 08: Unified Dataset Development and Deployment completed.
- KEEP Insights Packaging Repair: approved and locked.
- CURRENT 06: AI Baseline Evaluation, PARTIAL.
  Completed: offline qualification, dataset preparation,
  ground truth, forecast metrics, reviewer pack preparation
  and Smart Menu functional acceptance.
  Pending: exact-case evidence, independent scoring,
  formal live evaluation, final evidence freeze and synchronization.
- 07: AI Optimization and Comparative Evaluation, PARTIAL.
  M07A forecast selection verified and locked.
  Remaining scope on hold.
- 09: Full Image Catalog Replacement, ON HOLD.
- 10: Final System Qualification and Cleanup.
  Retain unresolved Save Menu defect for diagnosis and repair.
- 11: Final APK and smartphone/tablet physical acceptance.
- 12: Final FYP Handover.

No new milestones. No renumbering. No pending evaluation
requirement is cancelled by this checkpoint.

Historical stability checkpoint: Milestone 06 was CURRENT and PARTIAL. Build 46, frozen evaluation evidence and completed M07A KEEP and LOCK remain preserved.

Master Plan checkpoint: M01–M05 COMPLETED and LOCKED, M06 PARTIAL and FROZEN, M07 PARTIAL and FROZEN with M07A completed and locked, M08 COMPLETED, M09 HOLD, and M10 CURRENT for System Stabilization and Final Cleanup. M11 covers the final APK, phone/tablet acceptance and remaining mandatory live evaluation. M12 covers final evaluation closure and FYP handover. Preserve all twelve milestones.

M10 remains current. Preserve the 12 milestones, M06 and M07 PARTIAL and FROZEN, original evaluation and independent review gaps, accepted APKs, and final APK and physical qualification at Milestone 11. No destructive reset approval is active.

M10 remains CURRENT. Preserve all twelve milestones, M06 and M07 PARTIAL and FROZEN, locked M07A, Build 46 and mandatory physical and independent evaluation. Final reset is blocked pending backup portability, restore verification and controlled post-freeze reconciliation.

M10 remains current. Preserve all twelve milestones and the 13 accepted Build 47 R2 checks. Save Menu requires physical verification of the locally qualified repair. M06 and M07 remain PARTIAL and FROZEN. Firebase reset remains HOLD.

M01–M05 completed and locked; M06 and M07 partial and frozen, with M07A completed and locked; M08 completed; M09 hold; M10 current; M11 final APK, phone/tablet acceptance and mandatory live evaluation; M12 evaluation closure and handover. Easy M06/M07 calculations are consolidated. Live cases and independent scoring remain required.

M10 remains CURRENT. M06 and M07 remain PARTIAL and FROZEN and M07A remains completed and locked. Keep all twelve milestones and the physical Save Menu and original evaluation gates. Firebase full reset remains HOLD.

### M10 final Firebase reset gates

M10 remains CURRENT. M06/M07 remain PARTIAL and FROZEN, and M07A remains COMPLETED and LOCKED. The reset sequence is Owner Android observation, authorized portable custody and isolated rehearsal, resolution or exclusion of remaining live dependencies, separate freeze approval, fresh exact-ID scope review and separate destructive approval.

M10 remains CURRENT. The Owner approved the cleanup objective and retained all execution gates. M06/M07 remain PARTIAL and FROZEN, with M07A COMPLETED and LOCKED. The next decision is explicit authorization for an existing isolated restoration target under separate scope.

### M10 Workspace-Only Cleanup

M10 remains CURRENT under Workspace-Only Cleanup. Full Application Reset is superseded. M06/M07 remain PARTIAL and FROZEN, and M07A remains COMPLETED and LOCKED. Resolve workspace evidence and recovery dependencies, qualify portable restoration, obtain freeze and exact-scope approvals, then verify retained-Owner workspace creation after cleanup.

### M10 Selective Cleanup — Retain cafe alip

M10 remains CURRENT with Selective Cleanup — Retain cafe alip. One of the three target workspace parents remains held. M06/M07 remain PARTIAL and FROZEN and M07A remains COMPLETED and LOCKED. Cleanup and retained-access verification remain open.

### M10 Selective Cleanup Phase 1

M10 remains CURRENT. Phase 1 stops at effective writer freeze. Scope refresh and its final destructive approval follow freeze verification. Phase 2 remains deferred. M06/M07 remain PARTIAL and FROZEN, and M07A remains COMPLETED and LOCKED.

### M10 Temporary Freeze Control Preflight

M10 Phase 1 remains current at complete writer-freeze verification. Final scope refresh and destructive approval follow the freeze. M06/M07 and the held third workspace remain frozen, and M07A stays completed and locked.

### M10 Approved Maintenance Downtime

M10 Phase 1 remains current at the in-flight writer verification gate. The third workspace and its 68 holds remain deferred. M06/M07 stay partial and frozen, and M07A remains completed and locked.

### M09 current development sequence

Active sequence: M09 Full Image Catalog Replacement → Build 48 → Physical Acceptance → simplified consolidated M06/M07 final evaluation → M11 Final APK → M12 FYP Handover. Preserve all 12 milestone numbers. M06/M07 remain PARTIAL and FROZEN, and M07A remains COMPLETED and LOCKED. M10 verified source stabilization and source cleanup remain completed and locked. Automated Firebase deletion, writer-freeze and maintenance workflows are removed from this roadmap. Manual Firebase cleanup is Owner-managed outside it.

### M08 Dataset Import Compatibility

M08 implementation remains historically completed. The newly reported compatibility issue is tracked separately and M09 is temporarily paused. Moka Cafe is a functional test workspace. Formal M06/M07 evaluation cases remain frozen unless separately approved. Automated Firebase cleanup remains cancelled.

### M08 Dataset Portability and Import Reliability

M08 original implementation stays historically complete. Portability and import feedback are locally qualified, with Android verification pending. M09 remains paused at the existing checkpoint. Keep M06/M07 frozen and automated Firebase cleanup cancelled.

### M09 Simplified Ingredient and Menu Image Management

M09 simplified image management replaces the bulk acquisition plan. The 277-photo replacement requirement is cancelled. Automatic bundled images are locally qualified. Private workspace storage approval gates optional custom upload, replacement, removal and cross-device verification. Preserve the M08 qualification and the existing final evaluation and release sequence.

### M09 Completion and Build 48 Provenance

The M09 automatic image-management source scope is locally complete. Build 48 remains unqualified on source provenance. Build qualification and physical acceptance remain open. Custom upload remains behind separate approval for private storage and receipt-backed persistence. Preserve M08A qualification, frozen M06/M07 evaluation and cancelled automated Firebase cleanup.


<!-- VELORA-B48-R2-CHECKPOINT-20261228 -->
## Current Execution Checkpoint — Build 48 R2

This checkpoint supersedes conflicting older milestone status entries.

- M01-M05: Preserve completed and locked milestones.
- M06: AI Baseline Evaluation remains partial/frozen.
- M07: AI Optimization and Comparative Evaluation remains partial/frozen.
- M07A: Completed and locked.
- M08/M08A: Dataset implementation and portability locally qualified; latest Android acceptance pending.
- M09: Automatic image management locally qualified. Custom menu image upload, replacement and removal blocked/on hold pending private storage decision.
- M10: Completed system stabilization and source cleanup preserved.
- Build 48 R2: Technical APK verification completed.
- CURRENT: Documentation reconciliation and Android physical acceptance.
- NEXT: Resolve confirmed acceptance defects only, if any.
- PENDING: Custom menu image storage decision.
- PENDING: Authorized GitHub synchronization.
- PENDING: Remaining M06/M07 evaluation evidence.
- M11: Final APK and physical acceptance pending.
- M12: Final FYP handover pending.

Compulsory replacement of all 277 catalog photos remains cancelled.

Automated Firebase cleanup remains cancelled. Manual Owner-managed cleanup is outside the active development roadmap.

Do not declare final completion until required acceptance, evaluation and release decisions are resolved.
<!-- END-VELORA-B48-R2-CHECKPOINT-20261228 -->

### M08B Dataset Import Simplification

M08B simplifies portable dataset selection and validation. Keep the rejected legacy workbook as source evidence until actual required values are supplied. Track Android smartphone/tablet acceptance and live import qualification separately. Preserve M08A portability, the M09 custom-upload hold, frozen M06/M07 evidence and completed M10 cleanup.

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

#### Revised milestone sequence

- M06A: Local Smart Menu technical reconciliation complete.
- M06: Business AI evaluation and consolidated independent
  assessment remain pending.
- M07: Remaining comparative and live reliability evidence.
- M07A: Completed and locked.
- M08B: Locally qualified; physical import acceptance pending.
- M09: Automatic images locked; custom images on hold.
- M10: Completed and locked.
- M11: Final release qualification.
- M12: Final FYP report and handover.

Do not reopen completed technical work without a confirmed
defect. Existing release and deployment approval gates remain.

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

#### Revised milestone sequence

- M06A: Smart Menu local technical reconciliation complete.
- M06B: Business AI local technical reconciliation complete.
- M06: Consolidated independent assessment pending.
- M06: Original SM01 and BA01 live evidence deferred.
- M07: Remaining comparative and live reliability evidence.
- M07A: Completed and locked.
- M08B: Locally qualified; physical acceptance pending.
- M09: Automatic images locked; custom images on hold.
- M10: Completed and locked.
- M11: Final release qualification.
- M12: Final FYP report and handover.

Next evaluation work: reconcile M07 existing evidence
and identify genuinely unresolved reliability measures.
No new live generation or deployment is authorized.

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

#### Revised remaining milestone sequence

- M06A: Smart Menu local reconciliation complete.
- M06B: Business AI local reconciliation complete.
- M07A: Forecast optimization completed and locked.
- M07B: AI reliability and comparative evidence
  reconciliation complete.
- M06/M07: Consolidated independent assessment pending.
- M06/M07: Original controlled live evaluations and
  fresh reliability measurements deferred.
- M08B: Locally qualified; physical import and
  portability acceptance pending.
- M09: Automatic images locked; custom images on hold.
- M10: Completed and locked.
- M11: Final release qualification.
- M12: Final FYP report and handover.

Next development focus: remaining Dataset Import physical
acceptance, subject to approved APK build and any required
deployment decision.

Do not reopen completed AI technical work without a
confirmed defect. Existing release approval gates remain.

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

M08C local repair qualified; next checkpoint is authorized APK build and physical acceptance.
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

### Build 52 and final acceptance gates

1. **Complete.** REAL rest-api Worker 78 was uploaded inactive, verified and
   promoted after checking the active traffic and Firestore Rules. Remote
   module bytes, compatibility flags and bindings matched. Route preflights
   and post-promotion Rules readback passed. Version 77 is the traffic
   rollback target. Retain photo documents and receipts during any rollback.
2. **Complete.** Build 52 was built and verified in Downloads. The build
   preflight checks are retained for reproducibility. Before a Gradle
   release build, hash the eight immutable APKs and
   separately back up and hash the two mutable Gradle APK outputs. Use the
   existing REAL cloud identity, package com.example.velora, Build 52
   version override and current signer. Verify package, version, SDK,
   three ABIs, signature, required assets, APK SHA256 and source provenance.
   Retain `Velora 1.0 - Build 52-<timestamp>.apk` alongside the existing APKs.
   Use the Build 51 recipe with `--build-number=52`.

   ```powershell
   flutter build apk --release --no-pub --target=lib/main.dart --build-name=1.0.0 --build-number=52 --target-platform=android-arm,android-arm64,android-x64 --dart-define=VELORA_FIREBASE_PROJECT=velora-73222 --dart-define=VELORA_FIRESTORE_INVENTORY=true --dart-define=VELORA_COOK_NOW_QUALIFICATION=production --dart-define=VELORA_BUSINESS_INSIGHTS_ENABLED=true
   ```

   The mutable outputs are `build/app/outputs/apk/release/app-release.apk`
   and `build/app/outputs/flutter-apk/app-release.apk`.
3. **Pending physical acceptance.** On an Android smartphone and tablet,
   install Build 52 as an update and preserve app data. Verify Owner upload, replacement
   and removal, recovery feedback, reopening persistence, Staff view-only,
   placeholders, Save Menu without a photo, automatic ingredient images
   and Edit Item photo controls. Verify smartphone/tablet layout,
   Light/Dark Mode, English/Malay and the locked workflows.
4. In Moka Cafe, open the original import through Import History. Verify
   Hide and View Progress, then use explicit Resume Import. Confirm receipts
   and 50 ingredients, 35 Menus, 276 dated sales, 361 committed parent rows
   and 157 linked ingredients. Verify retained records, absence of
   duplicates, Inventory/Menu refresh and access to sales. The last
   confirmed position remains 28 of 361.
5. Verify Smart Menu and Business AI on devices under the existing
   authorization, shared quota and recovery policy. Keep live comparative
   results, performance evidence and independent reviewer results pending
   until measured. Record actual smartphone and tablet results.
6. After qualification and explicit synchronization approval, verify main
   and the remote baseline, stage only the accepted files, check the diff
   and credentials, push normally and verify the commit. Handover includes
   the approved APK hash, commit-specific ZIP, setup, architecture,
   security, evidence and remaining FYP limitations.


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

**Current milestone sequence:**

- COMPLETE: M01-M10 approved local development.
- COMPLETE: Build 52 technical qualification and Worker 78 release.
- COMPLETE: Smartphone physical acceptance.
- COMPLETE: Smartphone dataset recovery and registration acceptance.
- CURRENT: Tablet physical acceptance.
- PENDING: Quantitative live AI and independent comparative evaluation.
- PENDING: Approved final GitHub synchronization and release.
- PENDING: Final handover.

Do not reopen completed feature development without a confirmed defect.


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

**Latest milestone sequence:**

- COMPLETE: M01-M10 approved local development.
- COMPLETE: Worker 78 production release.
- COMPLETE: Build 52 technical qualification.
- COMPLETE: M11A smartphone acceptance and documentation.
- COMPLETE: M11B tablet physical acceptance.
- COMPLETE: Dataset recovery and registration acceptance.
- COMPLETE: M11C final physical acceptance documentation, once verified.
- PENDING: Quantitative AI evaluation and independent comparative evidence.
- PENDING: Actual Firebase quota verification.
- PENDING: M11D approved final GitHub synchronization.
- PENDING: M12 final release handover.

No further feature development is planned.
