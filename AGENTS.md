## Current checkpoint - V40 Smart Menu refinement

- V38 remains the physically accepted FULL LOCK baseline.
- V39 APK was built and its package, version, signature and SHA256 verified.
- Historical V39 activation reached 100%; its module baseline was reconciled before V40 upload.
- V39 physical acceptance is partial: 10/15 checks passed. The remaining five checks are not all confirmed defects.
- V40 is the production release candidate pending physical acceptance; V38 remains the accepted FULL LOCK baseline.
- MODIFY: Smart Menu accepts zero or more matched ingredients, with 1-10 required ingredients overall.
- REMOVE: Mandatory minimum of one matched inventory ingredient.
- REPLACE: Forced matching with explicit missing-ingredient results. No unrelated ingredient should be selected merely to satisfy validation.
- KEEP: Owner authorization, workspace isolation, strict units and quantities, receipt recovery, shared success quota, manual menu confirmation and unrelated FULL LOCK functionality.
- Verification: previous V40 batch passed 128 Flutter and 333 backend tests, with 989 protected files unchanged.
- Additional qualification: all-missing receipt settlement and repeated recovery passed without a second success-quota charge.
- MODIFY: Fresh authenticated terminal unavailable responses clear the local pending Smart Menu ticket without automatic redispatch.
- KEEP: Genuine pending responses retain their ticket and use authenticated receipt-only recovery.
- Verification: targeted Smart Menu tests cover terminal unavailable, all-missing receipt recovery and no duplicate dispatch. The existing editor lifecycle test additionally verifies that an empty ingredient configuration cannot mutate storage.
- KEEP: Existing unresolved ingredient save guard; no editor implementation redesign.
- Verification: the existing Owner Menu Editor widget lifecycle now covers all-missing AI results, displayed ingredient names and quantities, blocked incomplete saves, no automatic repeat request, and explicit rematch followed by the existing confirmed mutation lifecycle.
- Local V40 editor and terminal recovery qualification is complete for the tested scenarios. No additional production implementation changes were required.
- Cumulative qualification: 465 distinct passing tests; the existing editor lifecycle test was expanded and rerun, not counted twice.
- STATUS: V40 production release candidate verified; physical acceptance pending.
- Worker version: e82ef89d-76bf-4b41-8c29-074433587f9e.
- Previous Worker: 2fda16c1-219d-4a3d-b37f-af5cddd46644.
- Worker module SHA256: 04ACCAC7D7B78A4A118210888F15610B6195F4BB755A05E4A9A8238567EC7139.
- Production traffic: 100 percent verified.
- V39 baseline module reconciled before V40 upload.
- Uploaded and post-activation remote module hashes match the qualified V40 candidate.
- APK: VELORA-V40.apk; package com.example.velora; version 1.0.0+40; size 70.24 MB.
- APK SHA256: E496CCDCF0DB908B9A7A3E8975A6E4F750666AF00A13C036EEB49D2BAF3F39DB.
- APK signer SHA256: D34D110BA42EB61D5A3643A9E8A9AC49E148E0074AB13268401564498ABB403D.
- Existing Android Debug signing identity retained for FYP testing.
- APK identity, signature and armeabi-v7a, arm64-v8a and x86_64 ABIs verified during original build.
- Local qualification: 465 distinct passing tests retained.
- Protected source: 985 files verified unchanged.
- KEEP: Previous V38 and V39 APKs, existing UI/UX, security, Firebase data, quota and receipt history.
- Release recovery reused the qualified APK and uploaded Worker without rebuilding or uploading again.
- No direct Firebase mutation or cleanup performed.
- NEXT: V40 physical acceptance, application source synchronization and FULL LOCK.
- Pending production evidence: actual Groq ingredient accuracy, live pending recovery, missing-ingredient mapping on Android and final acceptance.
- Empty workspace behavior remains unchanged; expansion is not yet implemented.
- Historical pre-release checkpoint superseded by verified V40 release evidence. Firebase cleanup remains unperformed.
- Application source remains local until physical acceptance and FULL LOCK.
- Ingredient Cost and Profit Intelligence, Dataset Import, AI Model Training and final release remain subsequent milestones.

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

Historical checkpoint (superseded): V38 was FULL LOCKED when V39 local development began. See the current V40 checkpoint above.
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
