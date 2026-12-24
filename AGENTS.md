<!-- VELORA-V38-ACCEPTED BEGIN -->
## V38 accepted checkpoint

V38 is physically accepted and FULL LOCKED. Preserve all approved UI/UX, functionality, security and architecture. Future screenshot-based refinements require explicit scoped approval and must preserve V38. Full remote module verification, complete build configuration and end-to-end verification remain mandatory for applicable releases. Reuse verified evidence when the corresponding artifact has not changed.

<!-- VELORA-V38-ACCEPTED END -->

# VELORA — Working Instructions
## Current checkpoint — 25 December 2026

V36 is physically accepted and locked. V37 development is active; no V37 APK or production acceptance is established. Local changes await GitHub synchronization. The latest explicit decisions supersede historical records. See PROGRESS.md for evidence and TASKS.md for remaining work.
## Development control

- Native PowerShell in VS Code only; no Codex or OpenCode.
- Inspect existing source and dependencies; reuse existing files, services and assets. No unrelated changes or unnecessary dependencies.
- Preserve approved UI/UX, branding, typography, responsive layouts, themes, languages, functionality and security. Obtain approval for scope changes and physical acceptance.
- Back up scoped files, verify hashes, run relevant tests and preserve unrelated working-tree changes. Roll back only the affected batch.
- Balanced security: retain authentication, verified email, workspace isolation, role permissions, atomic mutations, quota and SQLite recovery. Simplify redundant checks only with evidence; never weaken security to pass tests.
- Update existing sections of all eight MD according to their purpose. Keep one current decision per feature. Record cancelled, removed and superseded decisions concisely; distinguish cancellation from verified source removal.
- Record exact files, reasons, verification, blockers and rollback. Report STATUS, MODIFY, REMOVE, ADD, CANCEL, REPLACE, MERGE, KEEP, DOCUMENTATION, VERIFICATION, GITHUB, FIREBASE & BACKEND, APK, RISKS & BLOCKERS and ROLLBACK.
- Stage approved files only; verify branch, remote, diffs and secrets. Obtain commit/push approval; never force push. Preserve accepted APK and verify package, version, signature, build configuration and SHA256. Phone and tablet acceptance required before final release.
- No production deployment, Firebase mutation or live dataset population without authorization. Never expose credentials.
## Approved scope and decisions

- Android smartphones and tablets; iOS cancelled, Web excluded from FYP, Chrome internal preview only.
- Firebase Auth and Firestore, Cloudflare Worker REST, Groq only, Brevo, Android SQLite recovery and Shared Preferences; Flutter/Dart/Kotlin/Gradle.
- Verified Owner and Staff share authorized workspace workflows; Owner manages membership and Menu mutations. Workspace identity is cafeId, not the business category.
- Inventory includes item management, stock movements, history, expiry tracking and alerts. Limited Offline Mode is read-only; SQLite is not a full database backup.
- Workspace Menu is integrated into Inventory: Create, Edit, Active/Inactive, Activate/Deactivate. Internal archive/restore operations and archived state retained. Dedicated Archive Page cancelled. Inactive menus excluded from preparation and active recommendations.
- Registered Menu uses linked ingredients, batch yield, stored catalog photoId, live readiness and maximum servings. Cook Now uses confirmed portions and atomic deduction; no automatic revenue. Record Sale does not deduct stock again.
- Shared Recipe Details, Saved Recipes, Groq generation, existing Smart Cache and photo catalog retained. Fixed 24-hour successful-generation allowance of 20 per workspace, separate provider safeguards; final integrated qualification remains pending.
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
- Use consolidated native PowerShell commands with scoped backups, protected hashes and relevant tests. Request terminal output, not redundant exports. No build without authorization; preserve accepted APK.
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
