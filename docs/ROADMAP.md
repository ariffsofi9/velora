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

<!-- END VELORA-SMART-MENU-RECOVERY-NATIVE-QUALIFICATION-20261227 -->
