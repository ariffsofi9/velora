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

- Use Codex when sufficient usage quota is available. Use native PowerShell in VS Code when Codex is unavailable or its quota is exhausted. Both methods follow the same development, security, verification, backup, rollback and documentation requirements. Consolidate related work and reuse verified evidence unless a defect or missing check requires repeating it.
- Inspect existing source and dependencies; reuse existing files, services and assets. No unrelated changes or unnecessary dependencies.
- Preserve approved UI/UX, branding, typography, responsive layouts, themes, languages, functionality and security. Obtain approval for scope changes and physical acceptance.
- Back up scoped files, verify hashes, run relevant tests and preserve unrelated working-tree changes. Roll back only the affected batch.
- Balanced security: retain authentication, verified email, workspace isolation, role permissions, atomic mutations, quota and SQLite recovery. Simplify redundant checks only with evidence; never weaken security to pass tests.
- Update existing sections of all eight MD according to their purpose. Keep one current decision per feature. Record cancelled, removed and superseded decisions concisely; distinguish cancellation from verified source removal.
- Record exact files, reasons, verification, blockers and rollback. Report STATUS, MODIFY, REMOVE, ADD, CANCEL, REPLACE, MERGE, KEEP, DOCUMENTATION, VERIFICATION, GITHUB, FIREBASE & BACKEND, APK, RISKS & BLOCKERS and ROLLBACK.
- Stage approved files only; verify branch, remote, diffs and secrets. Automatically commit and push verified documentation-only changes. Application source requires physical acceptance, FULL LOCK and synchronization approval. Never force push. Preserve accepted APK and verify package, version, signature, build configuration and SHA256. Phone and tablet acceptance required before final release.
- No production deployment, Firebase mutation or live dataset population without authorization. Never expose credentials.
## Approved scope and decisions

- Android smartphones and tablets; iOS cancelled, Web excluded from FYP, Chrome internal preview only.
- Firebase Auth and Firestore, Cloudflare Worker REST, Groq only, Brevo, Android SQLite recovery and Shared Preferences; Flutter/Dart/Kotlin/Gradle.
- Verified Owner and Staff share authorized workspace workflows; Owner manages membership and Menu mutations. Workspace identity is cafeId, not the business category.
- Inventory includes item management, stock movements, history, expiry tracking and alerts. Limited Offline Mode is read-only; SQLite is not a full database backup.
- Workspace Menu is integrated into Inventory: Create, Edit, Active/Inactive, Activate/Deactivate. Internal archive/restore operations and archived state retained. Dedicated Archive Page cancelled. Inactive menus excluded from preparation and active recommendations.
- Registered Menu uses linked ingredients, batch yield, stored catalog photoId, live readiness and maximum servings. Cook Now uses confirmed portions and atomic deduction; no automatic revenue. Record Sale does not deduct stock again.
- Shared Recipe Details, Groq generation, existing Smart Cache and photo catalog retained. Fixed 24-hour successful-generation allowance of 20 per workspace, separate provider safeguards; final integrated qualification remains pending.
- Business Insights V36 locked; deterministic seven-day demand forecasting implemented locally with Moving Average, Linear Regression, chronological evaluation, MAE/RMSE/applicable MAPE and insufficient-data handling.
- Business-First Discover AI: Prepare, Promote, Restock and existing Explore New Recipes; trusted business context and integrated presentation pending. Near-expiry prioritization cancelled as strategy; source/production removal pending. Keep expiry safety and expired ingredient exclusion.
- Dataset Import approved by project owner, not supervisor approval: Excel/CSV inventory and Menu, proposed standard template, validation, preview, duplicate detection and confirmation. Manual Add Item/Menu retained. Exact permissions, formats and persistence require design qualification. No live population authorized.
- Custom Gallery upload approved but blocked by secure shared storage. No local path or public URL workaround.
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
- V43E-B Dashboard and navigation is locally qualified. V43F costing and persistent category contracts still require approval. See [PROGRESS.md](PROGRESS.md) for local evidence, V43D history and rollback.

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
- GITHUB: Local acceptance documentation updated; synchronization pending.
- LIMITATION: Physical UI/UX acceptance is not final AI, backend,
  security or production release acceptance.
- ROLLBACK: Preserve V43E-C accepted APK and verified source baseline.
- DOCUMENTATION BACKUP: C:\Users\23000\AppData\Local\Temp\VELORA-V43EC-Acceptance-20261225-221957-315

### Active Development Rules

- V43E-C is the latest physically accepted UI/UX checkpoint.
- Full lock applies to all accepted and unrelated components.
- Unlock only explicitly approved scope or authorized defect repair.
- Antigravity is reserved for approved AI development.
- VS Code and PowerShell remain the workflow for UI maintenance,
  documentation, verification, APK builds and GitHub synchronization.
- Groq remains the sole runtime generative AI provider.
- Modify existing source where sufficient; avoid unnecessary files,
  dependencies, APIs, abstractions and architecture changes.
- Acceptance testing covers changed scope and relevant regressions.
- Synchronize all eight existing project documents after approved batches.
