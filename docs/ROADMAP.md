# VELORA roadmap

Use the [specification](SPEC.md) for release requirements, the [architecture](ARCHITECTURE.md) for boundaries, and [project status](PROJECT_STATUS.md) for verified builds, deployment and acceptance.

## Development sequence

1. **REAL Android, Tablet, Web and Staff Removal Acceptance.** Complete the remaining device, consumed-invitation and offline revocation checks.
2. **Manual GitHub checkpoint.**
3. **Hallmark UI/UX Redesign and Dark Mode.**
4. **Conservative Repository Cleanup and Maintainability Improvement.**
5. **Verified Legacy and Emulator Retirement.** Trace consumers and retain recovery and rollback evidence.
6. **Groq AI Integration and Shared Saved Recipes.** Verify workspace-scoped suggestions, explicit saves and Owner archive and restore.
7. **Smart Notifications and Backend Integration.** Qualify stock and membership triggers and delivery on each platform.
8. **Final Release and UAT.** Qualify Android, tablet and HTTPS Web. Complete optimization, testing, survey and FYP delivery.

### Deferred Hallmark activity requirement

Show at most the latest five records on Dashboard Recent Activity. **View All** opens the complete history. Preserve all activity records. Consider a bounded Dashboard query and paginated full history. Keep presentation consistent across Android phones, tablets and Web in Light and Dark Mode.

Use Matt Pocock Skills for later architecture, maintainability and handover. Reserve Flutter Trim for cleanup analysis. Simplify Codebase remains optional.

## Agreed repository maintenance plan

Place new code with its owning feature using the [future layout](ARCHITECTURE.md#future-repository-layout). Follow existing local conventions while the migration is pending. Reuse existing implementations, and add files or abstractions only when they have a clear responsibility.

When structural work is approved, follow this order:

1. Reconcile onboarding with the canonical docs and capture current entrypoints, release manifests and focused test commands. The explicit `functions/package.json` test list omits the Staff HTTP, invitation HTTP, Brevo and Worker admission suites. Record how to run them before changing test discovery.
2. Pilot the live Recent Activity card move from Home into Dashboard. Update the Dashboard import and the Dashboard and Activity test imports. Run targeted analysis and those tests.
3. Group active Inventory and Team code with their tests one slice at a time. Keep file moves separate from behavior changes and retain the roster Auth-stream regression.
4. Map consumers before moving recovery or backend modules. Include conditional imports, Gradle targets, Docker copy lists, Wrangler entrypoints, release scripts and fixture loaders. Check module resolution and local Worker packaging after an approved backend move. Verify matching Android and Web builds after structural migrations and record REAL acceptance separately.
5. Retire legacy paths in their own milestone. Approve an exact remove, modify, preserve and review manifest after checking source, test, asset, build and operational references. A missing import alone does not establish removability.

### Retirement candidates from the review

- **Superseded or unreferenced UI.** Review `lib/widgets/dashboard/recent_activity_card.dart`, `lib/core/utils_core/expiry_helper.dart`, `lib/screens/inventory/add_item/widgets_add/add_item_image_box.dart`, `lib/screens/inventory/widgets_inventory/mark_as_used_dialog.dart` and `lib/screens/reports/reports_page.dart`. The older activity card and expiry helper have live counterparts. Keep the scoped activity card and canonical inventory expiry policy.
- **Bundled design references.** Check `assets/images/velora-dashboard-reference.png`, `assets/images/velora-dashboard-style1.png`, `assets/images/auth/asset_preview.png` and `assets/images/auth/botanical_asset_sheet.png` before moving them outside the bundle. Preserve `leaf_small_1.png` while visual tests use it and preserve the launcher icon input and generated platform icons.
- **Emulator-only tooling.** Trace the six `firebase.*-emulator.json` configs, their launchers, scripts, docs and emulator-only tests. Treat `functions/scripts/run-staff-emulators.js`, `functions/scripts/staff-job-supervisor.cpp`, `functions/test/staff-emulator-preflight.test.js` and `functions/test/staff-job-supervisor.windows.test.js` as a linked batch. Keep the Spark Rules-only acceptance config separate. Trace remaining callable consumers before any dependency proposal and preserve the Groq validator in `functions/ai1/recipe-service.js`.
- **Historical and local material.** Reconcile `README.md` with the current docs and retain `VELORA_PROGRESS.md` as historical evidence. Review the tracked `.wrangler/cache/cf.json` and unusual untracked root files with the owner. Preserve local exports, release evidence and recovery data.

## Cross-Platform Feature Parity

Develop Android phones, Android tablets and Web together in every shared milestone. Use one Flutter implementation for authentication, workspace and business settings, dashboard, inventory and histories, staff, session stability, offline reconnection, inventory recovery, Brevo, Groq, shared saved recipes, and UI/UX including Dark Mode. Use platform adapters for storage, lifecycle and notifications where needed.

Build Android and Web from the same application source snapshot and shared REAL Firebase, Worker and inventory settings. Record build identifiers and any intentional platform differences. The local REAL Chrome workspace profile may opt in to `http://localhost:58561`. Production Web keeps that opt-in disabled. Require separate Android and Web functional acceptance before marking a shared feature complete.

Apply Minimum Necessary Security with two workspace roles. Verified active Owners and Staff receive ordinary inventory access through canonical workspace membership. Owner authorization protects team and workspace administration. Preserve workspace isolation, atomic inventory and history, and duplicate prevention. Recovery holds should cover conflicting operations and their affected documents so independent work can continue.

**Workspace** is the F&B category shown in setup and Profile. **Business Name** identifies the individual business in the UI. Many independent businesses can use the same category, and each account has one active business membership. The existing unique business ID scopes data access. The shared Flutter alignment is implemented and passed focused local verification. Android and Web REAL acceptance remains open.

The user confirmed REAL Android acceptance for the recovery APK installation, Owner sign-in and existing workspace access, a fresh independent Add and both history updates, minimize and resume, and cached reads during a temporary disconnect. Internet connectivity returned. The user also confirmed Inventory Recovery Check outcome and Android–Web inventory synchronization.

1. **Deployed and verified.** The Workspace Creation and Team Management admission repairs are active on `rest-api` at 100% as version `f96b9bf2-0aa0-440f-8b95-69af207c8130`. The module hash, runtime settings, bindings, logging and non-mutating HTTP responses were verified. Version `0c8cb4cb-2a6b-4241-ace6-a7044df28995` is the rollback checkpoint.
2. **Earlier Chrome Workspace Creation passed**, as reported by the user. Perform one eligible-account Catering acceptance per platform with the deployed validation repair. Verify automatic Dashboard routing and Owner and Business Settings persistence. The existing Android recovery APK can be used for creation; the validation APK adds field-specific feedback.
3. Verify automatic online workspace authorization recovery on Android and Web. Automatic Android offline notification dismissal has passed.
4. **Chrome Owner invitation issuance passed**, including the one-time code and expiry. Revoke the invitation whose code appeared in a screenshot, then continue with a private replacement. Verify redemption, ordinary Staff inventory access, denied redemption for a revoked invitation, removal and access denial, and Android parity.

Preserve unresolved historical records. Reuse the existing recovery APK and Web artifacts unless a concrete defect requires source changes.

The user reported REAL Chrome invitation issuance and inbox delivery. The latest corrected Web build recorded 8 Staff Removal passes, zero failures and one result not verified. Record the remaining phone and physical tablet results separately. Follow the development sequence above.

## Historical approval and planning notes

The notes below preserve earlier sequencing and phase assessments. Use the development sequence above for current plans.

### Approved Firebase-first direction, 2026-11-28

REAL clients default to Firestore SDK transactions, with `VELORA_FIRESTORE_INVENTORY=false` reserved for rollback and historical REST recovery. Full membership Rules are live following verified Chrome Add acceptance. Staff inventory operations and automatic reconnection remain open. See the [inventory cutover runbook](firebase/inventory-cutover.md).

After that gate, the approved sequence is:

1. Protected Worker workspace creation and administration, with scoped Firestore workspace reads.
2. Specialized REST Team Management, Staff lifecycle and Brevo transactional email. Verify inbox delivery and membership access on Android and Web.
3. Combined Groq AI Integration and Shared Firestore Saved Recipes with existing membership permissions.
4. REAL HTTPS Flutter Web deployment for UAT respondents.
5. Manual Hallmark setup and final UI/UX, including Dark Mode.
6. Consumer-audited infrastructure cleanup.
7. Final Android and Web acceptance.
8. UAT preparation, respondent testing, survey evaluation and FYP delivery.

Those later milestones retain their own implementation and activation gates. Passwords remain within Firebase Authentication. Server credentials remain within the specialized backend.

VELORA is a cafe-scoped inventory management application built with Flutter and Firebase. The product direction is reliable stock visibility, accountable stock changes and safe operational assistance within each verified cafe workspace.

Read [PROJECT_STATUS.md](PROJECT_STATUS.md) for the implemented baseline at `03e853a`. All phases and workflows below are **proposed future functionality: NOT IMPLEMENTED** at that checkpoint, except where an existing baseline is explicitly described. No timelines or release commitments are assigned. Each phase needs scoped approval and verification before implementation.

### Phase 2.4D at the earlier checkpoint

**NOT IMPLEMENTED:** contains-search on inventory names/categories, a dedicated category filter, selectable sorting and retryable list errors. Existing prefix search, status filters and fixed expiry sorting provide the starting point. Preserve workspace scoping, loading/empty distinctions and existing stock/security behavior; verify combined filters and Chrome presentation.

### Phase 2.4E at the earlier checkpoint

**NOT IMPLEMENTED:** a securely readable cafe activity feed using `cafes/{cafeId}/activities`, with bounded pagination, validated events and explicit access rules. Trusted inventory operations already write activity audits, but that does not make the feed complete. Replace reliance on global activity reads only through a reviewed scoped integration; clients must not forge audit events.

### Phase 2.4F at the earlier checkpoint

**NOT IMPLEMENTED:** server-authorized archive lifecycle with explicit state, permissions, confirmation and audit semantics. Define how archived items affect lists, history, stock operations and future restore behavior before implementation. Preserve audit records; do not introduce unaudited deletion or migrate legacy data implicitly.

### Earlier AI Suggestions and Recipe Details planning

**NOT IMPLEMENTED:** secure generation, cafe-scoped cache/quota/saved-recipe storage and trusted Recipe Details integration. Current local inventory insights and legacy recipe UI/helpers are not a secure generation workflow. Review backend identity, membership, credential handling, validation and data isolation before enabling any AI action. AI Suggestions generation remains disabled in the meantime.

### Earlier Cook Now planning

**NOT IMPLEMENTED:** server-authorized multi-item stock deduction. Require a reviewable ingredient/item mapping and quantities, explicit confirmation, current membership authorization, input and stock/version validation, idempotency and an atomic audit trail. Define all-or-nothing handling for insufficient stock and concurrent changes; never deduct through client writes or legacy global collections. Cook Now remains disabled until the secure workflow is implemented, tested and explicitly approved for activation.

### Earlier cross-cutting decisions

Invitation/removal/ownership-transfer policy, auth/revocation UI lifecycle, deployed rules/index review, legacy-data disposition and any production cutover require separate design and authorization. Do not infer these from existing UI screens or draft rules. No commit, push, deployment, production mutation or migration is authorized by this roadmap.
