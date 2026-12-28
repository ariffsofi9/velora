## Current release direction

V41 Smart Menu is deployed and partially accepted. V38 remains the physically accepted baseline.

V42 adds local AI foundation and compact global styling inspired by ZUS Coffee App. VELORA retains its branding and existing workflows. Dataset import remains planned for V44.

## Smart Menu

Open **Inventory → Menu** as a verified Owner. Enter a dish name, then select **Auto-Fill Ingredients** or **Isi Bahan Automatik**. Review the proposed amount and unit for each ingredient. Map unresolved rows to a compatible item or open **Register Inventory Item** and complete the existing confirmation flow. The draft stays open while registering an item. Enter the selling price, review the serving yield and select **Save Menu**. Stock readiness applies when preparing the menu.

Use **Recover Ingredients** when a request remains pending. Manual setup and Discover **Add to Menu** remain available. V41 physical acceptance was 8 PASS, 3 FAIL and 4 PENDING.

## Development controls

Use Codex Light for implementation and pure PowerShell in VS Code Terminal for verification, tests, GitHub synchronization and Gradle APK builds. Chrome execution and preview and Antigravity have stopped. Android smartphone and tablet physical acceptance remains required. The through-V44A synchronization is a specifically authorized exception. See [AGENTS.md](AGENTS.md) for the development policy and [TASKS.md](TASKS.md) for release gates.

<!-- VELORA-V38-ACCEPTED BEGIN -->
## V38 accepted checkpoint

Accepted development baseline: V38 (1.0.0+38), Android.
Workspace Menu, Business Insights, Sales and Cook Now passed physical acceptance.

Recorded V38 build command:

    flutter build apk --release --no-pub --build-name=1.0.0 --build-number=38 --target-platform=android-arm,android-arm64,android-x64 --dart-define=VELORA_FIREBASE_PROJECT=velora-73222 --dart-define=VELORA_FIRESTORE_INVENTORY=true --dart-define=VELORA_COOK_NOW_QUALIFICATION=production --dart-define=VELORA_BUSINESS_INSIGHTS_ENABLED=true

Use a new build number for future candidates. Preserve signing identity, existing app data and SQLite journals.

<!-- VELORA-V38-ACCEPTED END -->

# VELORA

Flutter AI smart inventory application for food and beverage businesses.
## Current checkpoint — 25 December 2026

Historical checkpoint (superseded): V38 was FULL LOCKED when V39 local development began. See the current V41 checkpoint above.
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

## Setup and build

Use installed Flutter SDK, resolved dependencies and existing Android Gradle toolchain. REAL Firebase project `velora-73222`; package `com.example.velora`. Keep credentials in Worker bindings. Consult accepted build evidence before any rebuild; no new build authorized by this document. See docs/ARCHITECTURE.md and docs/PROJECT_STATUS.md.

## Historical build reference (not a new build authorization)

The V30 recorded command used `flutter build apk --release --no-pub --build-name=1.0.0 --build-number=30 --target-platform=android-arm,android-arm64,android-x64 --dart-define=VELORA_FIREBASE_PROJECT=velora-73222 --dart-define=VELORA_FIRESTORE_INVENTORY=true --dart-define=VELORA_COOK_NOW_QUALIFICATION=production`. Do not reuse its build number for a new release; inspect the accepted V36 configuration first. Preserve app data and SQLite journals.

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

### Product direction
VELORA is an Android business-first smart inventory application. The approved next refinement integrates existing AI capabilities into a compact business dashboard and contextual inventory/menu workflows.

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

## V42 local workflow

Enter the menu name first, then choose **Auto-Fill Ingredients** or add requirements manually. The selling price uses decimal RM with up to two decimal places. Positive per-serving quantities must fit the displayed unit. **Save Menu** confirms the workspace write through its existing receipt. **Recover Ingredients** checks the existing AI ticket. Pending menu writes use the separate Menu recovery action.

The Dashboard uses verified inventory and active Menu records. Where Business Insights is enabled, it shows monthly sales and forecast availability using the existing workspace-scoped service. See [PROJECT_STATUS.md](docs/PROJECT_STATUS.md) for release status and [PROGRESS.md](PROGRESS.md) for local evidence.

## Inventory and Workspace Menu

Use the permanent search field above the Ingredients/Menu tabs. The heading shows the current count. Add sits beside Filters and Sort by for Ingredients, or beside the tabs for Menu.

Open **Inventory** in bottom navigation, then select **Ingredients** or **Menu**. The Menu sidebar groups loaded records by linked ingredients and follows the visible category as you scroll. Use **Load more** to include additional authorized Menu pages in search.

Menu items with stock for one serving show their photo, name and price. Red **Out of stock** indicates one serving cannot be made. **Stock unavailable** indicates a reliable result could not be determined. Review batch readiness in Details. Owners can use **Menu options** to switch between **Active** and **Inactive**, or check a pending operation. Select an item to open full-screen Details, review ingredients and batch readiness, and use **Check Stock & Prepare** for an active menu. Owners use **Manage Menu** to edit, deactivate or activate. The editor retains **Auto-Fill Ingredients**, explicit review and **Save Menu**.

V43E-A.1 awaits owner visual review. See [Project Status](docs/PROJECT_STATUS.md) and [Progress](PROGRESS.md) for qualification evidence. Dashboard and navigation changes belong to V43E-B.

## V43E-B Dashboard and floating navigation

**Latest V43E-B.1 decision:** Dashboard presentation uses Business Overview First: combined sales performance and inventory summary, soft AI briefing, responsive flat recommendations and three recent activities. Existing four-destination floating navigation is preserved.

Dashboard shows the existing greeting and workspace above unified briefing, recommendation, business performance and activity cards. Home, Inventory, Insights and Account use the floating bar.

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

### Latest Project Checkpoint

VELORA V43E-C is the latest physically accepted Android UI/UX checkpoint. AI Batches 01–09, V43F and V44A are locally verified, with the limitations below.

- Smartphone and tablet acceptance: 22/22 passed.
- Accepted UI/UX and unrelated functionality are locked.
- Existing architecture and technology stack remain unchanged.
- Next development focus: AI feature improvement.
- GitHub synchronization completed (4b2e6a9); production qualification remains pending.
- This checkpoint is not the final production release.

## AI Batch 01 - Smart Menu matching (locally verified)

Smart Menu now resolves a small reviewed set of catalog synonyms (for example Milk to Fresh Milk) and keeps different products (condensed milk, instant coffee, chocolate syrup) for Owner review. Backend source only; not deployed, no APK rebuild. See PROGRESS.md for evidence.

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
- Existing Moving Average and Linear Regression now have direct regression coverage.
- This is local qualification, not production AI acceptance.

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
- Existing statistical forecasting has controlled baseline evaluation evidence.
- See PROGRESS.md for measured metrics and evaluation limitations.
## AI Batch 04B - Smart Prepare

Smart Prepare combines tomorrow's demand forecast with the available serving capacity of all required ingredients. Forecast and recommended preparation are distinct. Existing batch readiness and Cook Now remain unchanged.

Verification: 00:05 +123: All tests passed!
Rollback: C:\Users\23000\AppData\Local\Temp\VELORA-AI-BATCH04B-20261225-230921-929
Limitations: synthetic evidence only; no multi-menu allocation, production deployment or device acceptance.

## AI Batch 05B - Smart Restock

Dashboard Smart Restock now estimates additional ingredient quantities from qualified next-day demand and shared menu requirements.

## AI Batch 06B - Recipe Accuracy

AI recipe generation includes targeted essential-ingredient validation for named dishes, including spaghetti and Char Kuey Teow.

## AI Batch 06C - Complete Recipe Generation

Groq recipe generation includes complete-dish guidance, natural naming, essential ingredient combinations and explicit missing ingredients.

## AI Batch 07C - Bilingual Photo Matching

The offline recipe photo catalog contains 94 existing images with expanded English/Malay exact-title coverage.

## AI Batch 08E - Memory Preview Validity

Discover memory previews and persistent results use a shared 12-hour freshness policy. Existing offline access and cache isolation remain unchanged.

## AI Batch 08F - Candidate Qualification

Smart Cache candidate reuse was locally qualified against nine synthetic inventory scenarios using mocked AI transport.

## AI Batch 08G - Rotation Lifecycle

Discover retains qualified rotated previews within the existing 12-hour cache validity policy.

## AI Batch 08H - Fresh Preview Integrity

Fresh Discover generation retention is locally qualified against an expired previous memory preview.

## AI Batch 09 - Quota and recovery qualification

The local Worker qualifies 20 committed AI successes per workspace over a fixed 24-hour window. Approved receipt recovery reads the original result. Independent provider safeguards may stop dispatch while successes remain.

## V43F - Menu category and costing

Registered menus can be grouped as Food or Beverage. Older menus remain Unclassified until an Owner chooses a category. Owners using the secure Inventory transport can store an optional purchase rate and see estimates in Menu Details. Legacy prices retain their original amounts and unspecified basis until confirmed.

## V44A - Read-only dataset preview

On Android, verified Owners can open Inventory ? Menu ? Menu options ? Preview CSV dataset. Choose UTF-8 CSV up to 256 KiB with at most 500 records, 24 columns and 4,096 characters per cell. The preview shows recognized columns, existing matches and row issues. Use ISO dates (YYYY-MM-DD), bare RM decimals, and explicit units. Menu ingredient requirements use `name:quantity:unit` separated by semicolons. For example:

```csv
type,name,category,quantity,unit,expiry date,ingredients,servings,selling price,price basis
ingredient,Milk,Dairy,1,L,2030-01-02,,,,
menu,Latte,beverage,,,,Milk:200:ml,1,6.50,per serving
```

Optional purchase cost, purchase quantity and purchase unit go in separate columns. V44B.1 locally verifies the registration plan behind the preview, including exact quantities and ingredient dependencies. The Android preview reads the dataset and offers registration only after separate Owner confirmation. XLSX remains deferred. The headless V44B.2 registration service limits encoded requests to 64 KiB. The initial backend verification failed five import tests because the routes configured the shared handler above its limit. The repair passed local verification. V44B.3 adds Owner confirmation, progress and receipt recovery.

V44B.2 registration is locally qualified. CSV preview supports up to 256 KiB. Registration requests are limited to 64 KiB.

Open Inventory > Menu > Menu options > Preview CSV dataset. Qualified plans can be reviewed and confirmed explicitly. Check saved imports observes receipts for the current workspace membership. Requests exceeding 64 KiB require smaller valid files that keep ingredient dependencies together.

The existing mocked import fixture now exercises the English light smartphone and Malay dark tablet dialogs, including cancellation and saved imports. The 52/52 regression baseline precedes these additions. Run the extended suite before marking import UI qualified.

V44A and V44B.1 through V44B.3 are locally qualified. Final Flutter verification passed 52/52 after the tablet fixture was corrected to measure the preview card and content. Android device and production acceptance remain pending.

V45 is locally qualified. Early-month forecasts use eligible adjacent-month sales, and stock recommendations use the exact Malaysia forecast date. The initial run passed 156 of 157 tests. The repaired decreasing-demand fixture passed its targeted rerun. See PROGRESS.md for the synthetic evaluation. External data evaluation remains pending. V45 is synchronized.

## V45A historical sales import

V45A is implemented and locally qualified. The historical period guard prevents overlapping import reservations and normal sales in reserved periods. V44 CSV import and qualified V45 forecasting remain available under their existing contracts.

In Inventory > Menu options, verified Owners can choose Import historical sales, enter an authoritative source slug and inclusive YYYY-MM-DD dates, then preview and confirm. CSV columns include source transaction ID, business date, registered menu ID or unique menu name, quantity, and historical unit price or exact revenue in RM. Malay headers are supported. Continue a partial import with the original source and exact period. Current inventory is unaffected.

Final qualification passed 315 backend and 174 Flutter tests, with the five historical sales cases included in the backend total. GitHub synchronization, production verification and Android device acceptance are separate gates.

VELORA supports general F&B businesses with historical datasets and new businesses without sales history. Cafe is the primary quantitative FYP case. Restaurant is optional secondary presentation and validation coverage.

Dashboard Prepare gives target date, forecast and stock capacity. Restock separates forecast shortages from threshold reminders. Promote requires recorded sales and current batch readiness. Insights compares consecutive completed recorded days when available. The saved V46 regression passed. Final scoped qualification passed.

The saved native V46 run passed 158/158 tests. The existing run directly qualifies demand tie ordering and forecast eligibility. Recommendation presentation and the consecutive-day revenue comparison have coverage gaps.

V46-R1 compares consecutive Malaysia business-date labels using UTC calendar arithmetic. Missing observations remain unavailable, while recorded zero revenue stays valid. The prior 158/158 result precedes this repair.

V46-R1.1 fixes three block-lint findings and adds Dashboard scenarios for forecast shortages, stock thresholds, missing or incompatible links, and archived stock. Native qualification passed.

V46 provides workspace-scoped forecasts, advisory Prepare, Restock and stock-aware Promote. Financial evidence distinguishes recorded revenue and historical profit from current ingredient-cost estimates. Missing costs remain unknown and private purchase rates are Owner-only. Local English/Malay phone and tablet widget qualification passed; physical acceptance remains open.

Owners with a verified online workspace can request advisory Business AI in Business Insights and check an original result after interruption. The existing Worker evaluates current-month evidence.

## Groq Business AI integration

Business Insights combines deterministic demand and stock evidence with optional Groq advisory generation for a verified online Owner. The Worker builds trusted workspace context, validates its output, and supports receipt-only recovery. Staff retain authorized operational access. English and Malay presentation supports Android smartphones and tablets.

The integration is locally qualified and locked with 767 scoped regression passes. See [Project status](docs/PROJECT_STATUS.md) for evidence and limitations, [Specification](docs/SPEC.md) for requirements and [Roadmap](docs/ROADMAP.md) for baseline and final release gates.

## Pre-training baseline APK and Worker compatibility

The pre-training reference is `VELORA-BASELINE.apk` (1.0.0+44), built with native Gradle Release from `cb85278c69455799b2dc1bf596f2d3cb334c913b`. It targets Firebase `velora-73222` and the existing REAL Worker origin. The artifact passed signature and integrity checks. Production compatibility and Android smartphone/tablet acceptance remain open.

## Qualified Real Cloud Worker preparation

The baseline APK is available for informal review. Controlled AI baseline evaluation remains planned. Formal baseline phone and tablet testing is cancelled, and final device acceptance remains mandatory. The compatible Worker candidate is packaged locally. Production promotion remains gated on Rules and remote candidate verification.

## Firestore Rules readback and deployment readiness

The REAL baseline APK and Worker candidate remain verified artifacts. Production Firestore Rules currently deny the APK's direct Owner purchase-rate read. Worker release remains gated on separate Rules approval. Informal baseline APK review may continue. Formal baseline device testing remains cancelled.

## Qualified Firestore Rules and REAL Worker release preparation

The release handoff is prepared for Rules publication followed by the compatible Worker. The baseline APK remains available for informal review. Deployment completion and live compatibility require evidence from the native run.

## Release Integrity Guard Repair

The qualified Rules are active. The Worker release paused at a local integrity guard before upload. The repaired external command supports a readback-gated resume without publishing Rules again.

## Worker Upload Reconciliation

The published Rules match the qualified source. The inactive Worker upload was denied by Cloudflare. No candidate version was created during the attempt and production traffic remains on V41.

## Rules Readback Reliability Repair

The compatible Worker is deployed. Post-promotion verification resumes without another upload. Final smartphone and tablet acceptance remains mandatory.

## Final Production Evidence Reconciliation

The qualified production Worker and Firestore Rules were verified against the pre-training baseline APK (1.0.0+44). The frozen configuration is ready for Dataset Preparation & AI Baseline Evaluation. Production route registration passed CORS preflight. Authenticated positive-path verification and final physical acceptance remain separate.

## Dataset Requirements and Preparation

The dataset preparation requirements are in [SPEC](docs/SPEC.md#dataset-requirements-and-preparation). The application imports bounded UTF-8 CSV for ingredients, registered menus and historical sales. Workbooks, pipe-delimited transaction exports and recipe corpora need offline preparation. Cafe is the primary evaluation case. Restaurant, bakery and beverage scenarios may extend coverage using the same contracts. Baseline performance has yet to be measured with the identified material.

## Dataset Qualification, Transformation and Ground Truth Preparation

Two original synthetic cafe scenarios are prepared outside the repository. The existing-cafe submission inputs cover 28 ingredients, four menus and 166 historical sales. The cold-start inputs cover ten ingredients and three menus with no sales. Source-grounded static validation passed. Actual offline application parser preview passed in the later unified dataset checkpoint. Workspace-dependent qualification remains pending.

## Unified Dataset Preparation and Offline Validation

Two synthetic master workbooks are available outside the repository. The existing cafe has Ingredients, Menus and Historical Sales. The new cafe has Ingredients and Menus. Use the qualified CSV companions with the current Owner import flow. Direct XLSX and single-upload processing are future refinements. All five source CSVs passed actual offline preview and plan validation with controlled identities.

## Ground Truth Review and Controlled Baseline Pilot Preparation

The 11-case external reviewer pack and matched comparison protocol are prepared. The five CSVs already passed actual offline importer preview with controlled identities. Independent quality scoring, workspace-dependent import and live evaluation remain pending.

## Live Evaluation Dataset Alignment and Documentation Synchronization Preparation

Date-aligned synthetic cafe workbooks and CSV companions are prepared externally. Actual offline preview passed all five inputs. The alignment does not establish authenticated import, human review or live AI performance. Direct XLSX import remains a future refinement.

## AI Baseline Evaluation

Synthetic forecast performance was measured over 84 frozen holdout targets, and the retained bilingual matcher overlay was scored separately. Live provider behavior, runtime acceptance and human quality scoring remain open within AI Baseline Evaluation.

### Remaining baseline qualification

The synthetic baseline artifacts remain available for reproducible offline analysis. Runtime import, the five-case pilot and independent reviewer scores remain pending.

### Minimal provider observability

The isolated REAL Worker dry run passed. The observability candidate adds best-effort transport and lifecycle events for Discover, Smart Menu and Business AI. Runtime import, live provider qualification and independent review remain pending.

### Qualified production telemetry release

The telemetry Worker passed production release readback and route preflights. Live AI qualification and final acceptance remain pending.

### Historical sales Android acceptance

The Android baseline accepted 28 Existing Cafe ingredients and four menus. Historical sales acceptance failed at preview. Use the aligned fixture with source identifier `synthetic-cafe-a-aligned` and inclusive dates `2026-11-14` through `2026-12-25`.

### Historical sales partial import

Existing Cafe historical preview accepted all 166 rows and registration committed a partial observed result on Android. Full ledger acceptance remains open. Use Check saved imports to observe receipts.

### Historical sales recovery readiness

On the original Android device, open Inventory, Menu, Menu options, and Check saved imports. Review receipt-backed row statuses in Dataset import. The saved-import picker displays shortened IDs only.

### Interrupted import dismissal

The Android Owner reported an interrupted historical import with 27 of 166 rows committed and an unresponsive Close button. The existing widget fixture dismissed the interrupted dialog and reopened saved imports. Physical verification remains pending.

### Dataset import reliability investigation

The observed Android import progressed from 13 to 27 committed rows before interruption. Production readback found a status-route CPU termination during that window. Preserve the original Android journal for receipt-only checks.

### Dataset import session and status optimization

An active import offers Cancel Import and Hide. Hide leaves the same session running while the app stays open. Inventory shows its progress and can reopen it. Close acknowledges the terminal result. Existing saved imports provide receipt-only recovery after a process restart.

### Dataset Import production deployment

Dataset Import session controls and request-local date validation are implemented and locally qualified. Worker 74 serves the backend optimization. The corrected Android APK and device acceptance are deferred, so baseline APK 1.0.0+44 does not provide the new controls.

### Consolidated AI evaluation readiness

AI Baseline Evaluation is the current priority. Existing synthetic forecast and deterministic matching evidence is retained. Live Groq qualification and independent human review remain open. The baseline APK remains 1.0.0+44.

### Discover retirement and Insights consolidation

The third navigation destination is Insights. Sales presents authorized performance and history, Forecast shows recorded and predicted quantities, and Business AI provides Owner advisory with shared quota and original-result recovery. Current navigation no longer exposes standalone Generate Recipe. Retained APKs are unchanged.

### Smart Menu baseline HTTP failure

The New Cafe Chicken Toast baseline returned no generated ingredients. Recovery displayed that the previous request ended. The existing menu was preserved. Worker logs record provider HTTP failures in the corresponding window.

### Groq request compatibility diagnosis

The Smart Menu baseline encountered two provider HTTP 400 invalid_request_error responses. Request settings remain unchanged. Local diagnostics now add upstream HTTP status and a coarse failure category.

### Controlled Groq compatibility repair

A controlled Smart Menu diagnostic returned HTTP 400 with JSON Object Mode and HTTP 200 with valid ingredients after omitting response_format. The compatibility change is locally qualified. Live application qualification remains pending.

### Groq compatibility production release

Worker 75 (9696384f-2344-4981-a3d8-d8282741463c) serves 100% under deployment ccc5a841-25fe-468a-acf6-db204c4bcdf9. Source checkpoint is 05fcc665f7f1f79b1729d5480a0560eecef380c3 and module SHA256 is 11C9C41AC97319B1C5A7B77177520004ADBD37E27405F9F6D2DF4CD5922AD900. Runtime parity, Firestore Rules readbacks and route preflights passed. Smart Menu and Business AI V2 omit response_format and retain strict output validation. Targeted backend qualification remains 42/42. Live application qualification remains pending within milestone 6 of the existing 12-milestone Master Plan. Release evidence: C:\Users\23000\AppData\Local\Temp\VELORA-Groq-Production-Handoff-05fcc665\evidence\Deploy-20261227-005917-611.

### Worker 75 Smart Menu delivery diagnosis

The baseline Android Smart Menu test displayed no ingredients after the Worker returned 401. The provider returned HTTP 200 and the Worker logged successful settlement before that response.

### Smart Menu secure recovery and preparation terminology

Workspace menu preparation now uses Menu Details and Prepare terminology in English and Malay. Smart Menu retains the original ticket when authentication fails after dispatch so the authorized Owner can check the original result.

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


Project overview:
VELORA supports registered-menu preparation and secure
Smart Menu result recovery. Prepare is a display terminology
refinement, not a replacement of the stock deduction engine.
The latest repair is locally qualified; production and Android
release acceptance remain separate gates.

ROLLBACK:
- Implementation backup: C:\Users\23000\AppData\Local\Temp\VELORA-SmartMenu-Recovery-20261227-011201-215
- Release preparation backup: C:\Users\23000\AppData\Local\Temp\VELORA-Consolidated-Release-20261227-012610-940
- Restore only the relevant verified scope.
- Never force-push or rewrite published history.

The synchronized Smart Menu recovery changes have a locally qualified REAL Worker bundle. Production still serves Worker 75. An Android build containing ticket retention and physical acceptance of the recovery flow remain pending.

The Android recovery release targets `com.example.velora` version `1.0.0+45`. The retained baseline remains `1.0.0+44`. Device acceptance is deferred.

Smart Menu Find Match suggests per-serving requirements from the menu name. Workspace matching uses verified ingredient identities and exact supported units. The Owner reviews unresolved ingredients and explicitly saves the draft. Batch readiness uses live stock and configured yield. Technical Android release 1.0.0+45 remains the baseline, with device acceptance deferred.

Add/Edit Menu supports selecting ingredients before saving. Batch availability and restock guidance use existing stock checks.

Owners can change ingredient selection in the Prepare sheet for one configured batch. Staff retain the standard recipe flow.

Insights combines recorded sales and deterministic seven-day forecasts. Business AI selects from verified recommendations. Live advisory qualification remains pending.

Saved menu names retain their stored culinary identity across English and Malay. Catalog photos use verified identities and preserve the existing missing-photo fallback.

Smart Menu and Business AI recover previously committed output by original ticket. The retained Discover preview cache is a separate feature and is not an active suggestion cache for either flow.

Fresh Smart Menu and Business AI pilot results remain pending. Stage 5 verified offline inputs and the production Worker, and requires an authenticated Owner session for live evidence.

Fresh live AI evaluation and comparative optimization are deferred. Preserve the pinned SM01 and BA01 inputs, authored ground truth, frozen configuration and approved protocol.

Proposed Dataset management actions are Import Dataset, Download Dataset and Import History. Import accepts one workbook with Ingredients, Menus and Menu Ingredients, with Sales History permitted to be absent. Export is an Owner-controlled workspace dataset, not a Firestore backup.

Use Import Dataset for supported CSV files. The app detects historical sales from the source transaction header and retains the existing source and period confirmation. Import History opens saved import recovery. Workbook import and Download Dataset remain pending.

New imported menus can receive a matching bundled catalog photo. Unmatched menus retain the existing placeholder. Workbook import and Download Dataset remain pending.

CSV remains the supported import format. The four-sheet XLSX round trip succeeded in a temporary Dart project; workbook import and export are not enabled in the app.

New CSV ingredients can receive a bundled catalog photo. Existing records retain their photo. XLSX import and Download Dataset remain pending.

The isolated Dart probe checked bounded XLSX decoding and basic bilingual worksheet semantics. Production import remains the qualified CSV workflow.

The photo import checkpoint is published. XLSX remains isolated while full worksheet and persistence validation are completed. Workspace deletion is a future Milestone 10 workflow subject to retention and isolation.

Incremental source-aware ingredient and menu imports can reuse a confirmed record without resetting stock. The existing CSV UI still uses its legacy plan; no workbook entry is exposed.

CSV remains the production import format. The hardened isolated XLSX probe rejects unrecognized package parts and retains a valid four-sheet round trip.

The headless planner can split a historical-only plan into size-checked requests. The app still uses existing CSV import and does not start mixed-workbook imports.

Smart Menu and Business AI have offline qualification. Fresh Owner-operated SM01 and BA01 remain gated.

The retained V45 APK matches the Worker 76 release baseline for the existing AI routes. Flexible Prepare subset handling is later source and is outside this pilot.

Install the verified V45 APK manually and use screenshots, screen recordings and Owner confirmation for acceptance. Current evaluation is gated before live dispatch.

For manual SM01 preflight, use the hash-verified V45 APK and confirm that the installed copy came from that artifact. Use the original saved import receipts to identify the evaluation dataset and workspace.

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

The existing Firebase CLI login verified SM01 workspace authority and stock on 27 December 2026. For Android preflight, confirm the installed V45 artifact and that the signed-in Owner session opens the same workspace and the unsaved English Chicken Toast draft.

Leave the V45 Chicken Toast draft and current app session open. The single approved recovery tap remains gated on exact ticket correlation and verified dispatch prevention. Leave Find Match untouched.

Preserve the open V45 draft and session. The approved recovery protocol uses a full five-minute idle window, fresh readback and the unchanged Recover Ingredients button for a single manual tap after preflight passes.

Business AI Live Evaluation is in preflight. To obtain Android historical import status, open the original saved import in the authenticated Owner session and use its status check. Preserve the original journal and leave Generate Advice untouched.

Offline qualification evidence is retained for Smart Menu matching, stored photos, Flexible Prepare, Business AI context and deterministic forecasting, and AI reliability. The live evaluation steps are deferred. Resume each case with its authenticated preflight and separate approval.

The supported workflow remains CSV import and Import History. Mixed workbooks remain blocked before confirmation. Existing saved imports continue to recover through their original receipts.

The existing CSV action and Import History remain the supported Android workflow. Local headless mixed-workbook admission requires a source-aware catalog, historical period and sales references. The mixed path accepts up to 100 total rows and 100 distinct canonical references within the actual 64 KiB encoded envelope.

The current headless mixed import remains limited to 100 combined rows and 100 canonical references. A compact synthetic Moka shape with 70 ingredients, 50 menus and one sale per day for 90 days fit the 64 KiB envelope. Denser fixtures exceeded it. The final Moka workbook is not qualified.

The synthetic reference workbook is C:/Users/23000/Downloads/MokaCafe_Dataset.xlsx. Reference business date is 27 December 2026 MYT. Ingredients, Menus, Menu Ingredients and Sales History contain the opening inventory, recipes and 90 completed days of synthetic menu-day sales in MYR. Direct production XLSX import remains unavailable.

The revised synthetic reference workbook is C:/Users/23000/Downloads/MokaCafe_Dataset.xlsx. It uses the 27 December 2026 MYT reference and the 28 September–26 December window with scheduled closures and shortened trading days. Closures have no sales rows. Direct XLSX import and export UI remain later work.

C:/Users/23000/Downloads/MokaCafe_Dataset.xlsx is the rationalized synthetic reference. It retains 50 ingredients, 35 menus and 157 recipe links with 276 sales rows over the same 90-day calendar and 73 trading days. Its 85 catalog items are a reference set. Direct production XLSX import remains a separate progress.

The local Android source supports CSV and XLSX through Import Dataset. Reuse the same catalog source identifier for workbook revisions and the same ledger source for sales from one system. Give Sales History its inclusive date range. Review the admission decisions before confirming. Import History uses the saved plan for recovery after the file is closed. The retained V45 APK predates this integration. Flutter 3.41.7 and Dart 3.11.5 resolve the locked dependencies offline.

The reviewed source exposes Import Dataset and Import History. Download Dataset and Android workbook save are pending. The current import workbook cannot round-trip archived records, original transaction identities or linked reversals. Production XLSX Export is blocked pending an approved contract.

Download Dataset is available in the local Android source under the Owner Menu options. Choose a Malaysia sales date range, then save the XLSX with the Android document picker. The catalog reflects the export snapshot. Sales rows identify linked events outside the selected range and flag reporting-only records. Opening the exported workbook in its source workspace compares it with current authorized records. Use the legacy import workflow for new source records.
<!-- END VELORA-SM01-CANDIDATE-BINDING -->


### Unified Dataset Interface Refinement - 2026-12-28

Local Menu interface refinement uses Archived Menus and Active Menus terminology while preserving the unified CSV/XLSX import, workbook download, import history and existing recovery access. Deployment and physical acceptance remain pending.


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
Use the specified APK filename for qualified UI/UX builds.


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
Menu recovery visibility is contextual in the local source.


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
Remaining development prioritizes Dataset completion followed by AI evaluation.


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

Milestone 08 release evidence is retained. The current AI pilot requires the evaluation Owner to use the verified Android build and complete the current-workspace, input, quota, cache, ticket and telemetry gates. Smart Menu and Business AI run serially with one approved attempt each. No new live scores or timing results are available.

### Android Insights availability repair

The published 1.0.0+45 APK omitted the feature-enabled Insights path. The corrected candidate uses the existing REAL Android release configuration with Insights explicitly enabled. Android confirmation requires opening Insights under the current verified workspace using the corrected candidate.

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

The accepted Android package is Velora 1.0.apk, version 1.0.0+45. The next controlled action is an English Chicken Toast draft in VELORA Evaluation under the verified Owner. Confirm the draft and its pending state without generating. Business AI remains gated on the Existing Cafe original ledger coverage.

### Smart Menu result delivery repair

Find Match normally displays the generated ingredients when the response arrives. If delivery is interrupted after dispatch, the app can display a completed receipt found by one automatic status check. Recover Ingredients remains available if the result cannot be settled. The confirmed repair affects delivery, and the reported unmatched ingredient result remains uncorrelated.

The locally qualified Smart Menu candidate is available at C:/Users/23000/Downloads/Velora 1.0.apk. Physical acceptance remains pending.

## Smart Menu Single-Action Simplification

Smart Menu uses Find Match / Cari Padanan to obtain ingredient suggestions and continue pending requests through the existing secure recovery mechanism.

Users review matched ingredients, resolve missing ingredients and verify quantities before saving.

Existing Groq integration, quota enforcement and menu validation are preserved. Physical acceptance remains pending.

R2 is available at C:/Users/23000/Downloads/Velora 1.0 - Smart Menu Single Action.apk. The retained Velora 1.0.apk is a separate artifact. The Owner approved all eight initial checks on R2. Final smartphone and tablet release acceptance remains open.

Local Chicken Toast fixtures verify canonical matching and exact quantity conversion. Controlled live matching, Save Menu and quota outcomes remain pending.

For the next SM01 gate, confirm the signed-in verified Owner, VELORA Evaluation and the English Chicken Toast draft on R2. Before a separately approved Find Match, capture current stock, ticket availability and quota counters. Observe generation only. The active registered Chicken Toast already has yield 3, so leave Save Menu untouched.

The 28 December 2026 SM01 backend refresh passed after the Owner confirmed the R2 session and English Chicken Toast draft. The Owner received the instruction for the single approved Find Match tap. Keep the draft open for settlement verification.

## Milestone 06 consolidated baseline

Milestone 06 has an external consolidated baseline record at %TEMP%/VELORA-M06-Consolidated-20261228-113514-329. Before any further SM01 action, report whether the previously instructed single tap occurred and provide the Android result and Malaysia time if available. Keep the draft open and leave Save Menu untouched. Independent reviewers use the frozen original review pack once outputs are available.

The approved workflow uses Codex Light, existing accepted R2 and local technical verification for independent development. Routine APK builds and physical acceptance move to Milestone 11. Final smartphone and tablet acceptance remains mandatory. The frozen Milestone 06 inputs and results remain separate from M07A evidence. SM01 outcome and independent review remain pending. BA01 live is deferred pending authoritative receipt coverage.

For Milestone 06 closure, report whether the approved SM01 tap occurred. Provide the Malaysia time and Android outcome if it did. Keep the original English Chicken Toast draft and leave Find Match, Recover Ingredients and Save Menu untouched during reconciliation. The existing independent reviewer workbook stays frozen. The companion case evidence is in %TEMP%/VELORA-M06-Closure-20261228-115421-137/reviewer-evidence.csv.

For the unresolved SM01 recovery instruction, provide the approximate tap time in MYT and exact Android message. Keep the draft open and leave Recover Ingredients, Find Match and Save Menu untouched.

The locally verified Smart Menu refinement keeps one Find Match or Cari Padanan action and one Finding ingredients state. The same tap can apply an authorized committed receipt after interrupted delivery. An unresolved match retains its state and shows concise feedback. Accepted Android R2 remains the previous artifact. This batch did not build or physically qualify a replacement.

Milestone 06 closure materials separate the original SM01 incident, the locally verified repair and a proposed post-repair Android run. Accepted R2 remains the pre-repair artifact. The closure companion provides the proposed build exception, evaluation steps and reviewer handoff. No new Android action is authorized.

SM01-R1 evaluation APK: C:/Users/23000/Downloads/Velora 1.0 - Smart Menu Evaluation.apk. Package com.example.velora, version 1.0.0+45, 77297616 bytes, SHA256 2D57C75984630475A89627FA88C179F6D9DA3AB26837244D775AFF2CB4DDDF5A. Release APK Signature Scheme v2 and R2 signer D34D110BA42EB61D5A3643A9E8A9AC49E148E0074AB13268401564498ABB403D verified. Install only as an Android update to the verified accepted R2 and preserve app data. Confirm launch, verified Owner, VELORA Evaluation, English and the unsaved pinned Chicken Toast draft. Verify Find Match is the only generation action and report pending state before interacting. Leave Find Match and Save Menu untouched.

The local Inventory Menu repair keeps a verified registered menu open across an equivalent catalog refresh. Confirmed removal, a changed menu version or authority loss still disables stale interactions. The reported physical Android bottom-sheet trigger remains unconfirmed. Use targeted local verification for this change and retain the existing APKs.

The evaluation APK with SHA256 2D57C75984630475A89627FA88C179F6D9DA3AB26837244D775AFF2CB4DDDF5A is blocked by missing native startup plugins. Use the verified offline plugin preparation step in the next PowerShell Gradle build. Leave existing installs and pending data intact during qualification.

Build 46 (1.0.0+46) passed all seven initial Android checks per the Owner. Evaluation APK: C:/Users/23000/Downloads/Velora 1.0 - Build 46-20261228-131018.apk. Recorded SHA256 D6A0AA243FD089ED849DD838C5D9D9BD80143DB92263AD99C643CF775B179C36. Leave Find Match and Save Menu untouched during preflight.

Build 46 displayed Chicken Toast ingredients directly per the Owner. The displayed stock classifications differ from the pinned Evaluation inventory. Keep the draft and use the action time and workspace displayed on Android for read-only reconciliation.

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

- Latest physically tested candidate: Build 46, version 1.0.0+46.
- Initial Android acceptance: 7/7 passed.
- Smart Menu functional acceptance in cafe alip: 7/7 passed.
- Business AI functional acceptance: 2/7 passed, five pending.
- Save Menu disabled defect remains unresolved.
- Latest Insights UI and Business AI single-action refinements
  are locally verified but are not included in Build 46.
- Final release and consolidated smartphone/tablet acceptance
  remain pending.

Inventory/Menu now retains its navigation through a same-workspace authority pause. Menu data clears while online authority is unavailable and reloads when it returns. The locally verified repair awaits physical Android confirmation. Build 46 remains the accepted prior artifact.

The latest local stability repair remains qualified and Build 46 remains preserved. M10 removed an unused local-midnight quota helper. The account and workspace reset is in planning only. The accepted APK and frozen FYP evidence remain separate from eventual reset execution.

M10 verified source and documentation are approved for GitHub synchronization. The proposed account and workspace reset is blocked pending writer freeze, ownership review and restoration qualification. Build 46 remains the retained physical artifact.

The M10 final readiness review classified all eleven ownership holds. Four orphan UID-keyed application profiles are provisional candidates and seven unattributable invitation counters are retained. Reset remains blocked. Do not clear Android data or replay pending operations.

Build 47 R2 is com.example.velora 1.0.0+47, min SDK 24 and target SDK 36, with arm64-v8a, armeabi-v7a and x86_64. Retained artifact SHA256 1404D31AE43B434050A7CA8FC72862BE824F3D03D995166E948043253E0D171E. The repair is local and requires a later approved physical retest.

Frozen forecast and matching results and their comparative limits are consolidated in PROJECT_STATUS. Build 47 R2 remains 13/14 Owner-reported physical checks with Save Menu awaiting a physical retest of the locally verified M10 repair. No additional device, live or release qualification occurred.

Build 47 R2 remains 13/14 Owner-reported physical checks. The accepted APK is preserved and the locally verified Save Menu repair awaits physical retest.

### M10 final Firebase reset gates

On each original Android device and workspace, view Stock History for the affected item, the existing Menu pending-operation notice and Inventory > Menu > Menu options > Import History. Record visible status and Malaysia time for pending or unknown entries. Leave retry, recovery, save and import controls untouched. For the restore rehearsal, designate a backup custodian and an existing private nonproduction Firebase project with Auth and Firestore enabled. Authorize that project explicitly before any transfer or restore.

The production cleanup decision is recorded. Before scheduling cleanup, provide the original-device Stock, Menu and Import History observations and designate an independent backup custodian. Isolated restoration requires a separate decision specifying an existing authorized nonproduction project because this batch permits access only to production.

### M10 Workspace-Only Cleanup

After separately authorized cleanup and readback, the retained verified Owner signs in with the existing account and uses the existing Create Workspace flow. Verify the old membership mapping cleared, canonical Owner authority is established for the new workspace and account-level quota is retained. This is a post-cleanup acceptance check and remains pending.

### M10 Selective Cleanup — Retain cafe alip

Continue to use the existing cafe alip workspace and accounts. The retained snapshot shows one Owner and one active membership mapping for that workspace. Verify Owner access and any current Staff access after cleanup. Stop if current membership differs from the protected scope.

### M10 Selective Cleanup Phase 1

Phase 1 stopped at the writer-freeze gate. To proceed, identify an existing authorized maintenance control or provide scoped approval for temporary, reversible controls covering direct Firestore clients, Worker mutations, Auth sign-ups and administrative writers. Preserve cafe alip and the deferred workspace.

### M10 Temporary Freeze Control Preflight

Phase 1 is at the writer-freeze gate. The live Worker uses its enabled workers.dev endpoint for application traffic. A whole-endpoint pause would affect reads as well as writes. A maintenance window needs an explicit decision on that interruption and a verified way to fence or drain Worker and privileged Firebase writers.

### M10 Approved Maintenance Downtime

Maintenance downtime is authorized. Phase 1 stopped before applying it because available evidence could not verify completion of in-flight privileged writes. Keep the prior encrypted scope provisional.

### M09 current development sequence

M09 replacements must use the existing catalog paths and canonical mappings. Supply each approved file with its source, creator or rights holder, redistribution permission and required credit. Use recognizable individual ingredient subjects on clean neutral backgrounds and accurate realistic finished dishes. The replacement manifest is retained outside the repository. Manual Firebase cleanup is Owner-managed outside development, and historical Firebase cleanup evidence remains preserved.

### M08 Dataset Import Compatibility

For the Moka workbook, provide a stable lowercase catalog source identifier and a stable lowercase sales source identifier. The workbook covers 2026-09-29 through 2026-12-26 inclusive. The generic XLSX message also appears for invalid preview inputs, including a blank catalog identifier. Inspect the local preview before any confirmation. The older VELORA workbook requires a separately prepared supported copy with required, verified fields.

### M08 Dataset Portability and Import Reliability

To reuse a compatible dataset, open Import Dataset as Owner in the destination workspace. Use stable lowercase source identifiers and enter the inclusive historical period when Sales History is present. Confirm historical sales only when they belong to the named destination. Versioned workspace exports are for verification in their original workspace. The legacy VELORA workbook still requires preparation in the supported format.

### M09 Simplified Ingredient and Menu Image Management

Menu photos are optional. Add/Edit Menu matches the name and available ingredient context against the existing recipe catalog and uses the existing placeholder when no reliable match is available. Manual ingredient registration and Smart Menu ingredient registration share the catalog fallback on save. Dataset imports still apply catalog photographs automatically. Custom upload is pending shared-storage approval.

### M09 Completion and Build 48 Provenance

The retained Build 48 candidate was built as com.example.velora version 1.0.0+48. Metadata, APK signature and native plugin checks passed in its build report. Its source integrity guard failed. Physical acceptance requires a candidate built from a stable verified source snapshot. The existing accepted APKs remain preserved.


<!-- VELORA-B48-R2-CHECKPOINT-20261228 -->
## Latest Android Test Candidate — Build 48 R2

Build 48 R2 was technically verified on 28 December 2026.

- Package: com.example.velora
- Version: 1.0.0+48
- APK size: 74.65 MiB
- Flutter 3.41.7 / Dart 3.11.5
- Android smartphone and tablet target
- Current local APK: Velora 1.0 - Build 48-R2-20261228-173619.apk

The candidate includes the latest local working tree, including the qualified Save Menu repair, M08A dataset portability and M09 automatic image management.

Existing Dashboard, Inventory/Menu navigation, Smart Menu, Business Insights, Business AI, sales, forecasting and security remain within the preserved scope.

The packaged catalogs contain 183 ingredient photos and 94 recipe photos.

Custom menu image upload, replacement and removal are not implemented. Physical Android acceptance and final release remain pending. This candidate uses the existing debug signer for testing.
<!-- END-VELORA-B48-R2-CHECKPOINT-20261228 -->

### M08B Dataset Import Simplification

In Inventory ? Menu options ? Import Dataset, select a CSV or XLSX file, review the preview, and confirm the import for the current workspace. The app detects sales history and derives the date range from the sales rows. Use Import History after an interruption. You can select the same portable file in a different workspace and separately confirm there. For the older VELORA Cafe workbook, add actual ingredient categories and expiry dates and confirm the menu price basis in the workbook. Purchase costs are optional.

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

#### Project progress

Smart Menu functional development remains accepted and locked.
The revised local evaluation evidence is reconciled.
Formal assessment and remaining release qualification
are not yet complete.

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

#### Business AI progress

Business AI local technical evaluation evidence is
reconciled under the revised approved scope.
Prepare, Promote and Restock functionality remains locked.
Formal independent assessment and original live evidence
remain outstanding.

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

#### AI evaluation progress

Smart Menu, Business AI and AI reliability local technical
evidence reconciliation is complete under the approved
revised scope.

Existing AI functionality and forecast selection remain
locked. Formal independent assessment and deferred
live measurements remain outstanding.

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

Dataset Import retains its existing user workflow.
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

Project overview:
Ingredients retain automatic reference images.
Registered Menu photos represent the Owner's products and remain
optional. The published Build 51 predates the private photo feature.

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

### Registered Menu photos and Build 52

An Owner can open an existing Menu in Inventory, choose Edit Menu and add,
replace or remove its optional photo. Save a new Menu first to enable photo
controls. The Grid, Details and preparation sheet show the confirmed private
thumbnail or the existing placeholder. Staff can view active Menu photos. If a change is
pending, use **Check photo status** in the editor before starting another
photo change. Import History remains the entry point for resuming a dataset.

Build 52 is available in Downloads as `Velora 1.0 - Build 52-20261228-204134-048.apk`.
Package com.example.velora, version 1.0.0+52. APK SHA256 is
`2EBC0E19AB0EB717B641B47016CBFC619B047AEB9ABCF395CC173F00D2466B9F`.
The matching REAL Worker is version 78. Install the candidate as an update
and retain app data. Record smartphone and tablet results against the
checklist in [ROADMAP](docs/ROADMAP.md#build-52-and-final-acceptance-gates).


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

**Release overview:** Build 52 is the smartphone-accepted release
candidate. Android tablet acceptance and final release synchronization
remain pending. Dataset registration and custom Menu photos passed
smartphone acceptance.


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

**Release status:** Build 52 has passed smartphone and tablet physical
acceptance with 68/68 user-confirmed checks. The application is an
accepted final release candidate. Final repository synchronization,
remaining research evidence and handover are pending.
