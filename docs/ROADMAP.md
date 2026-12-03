# VELORA roadmap

Use the [specification](SPEC.md) for release requirements, the [architecture](ARCHITECTURE.md) for boundaries, and [project status](PROJECT_STATUS.md) for verified builds, deployment and acceptance.

## Development sequence

The REAL Android smartphone is the first release and UAT target. Firebase Spark provides Auth and direct Firestore inventory transactions, with Limited Offline Mode for supported read and recovery workflows. The Cloudflare REST API remains the trusted backend for protected operations.

1. **Stable checkpoint reconciliation and manual GitHub save.** Use the existing user-reported REAL smartphone functional acceptance as the checkpoint baseline. Review Rules source parity and the exact staging manifest.
2. **Manual cleanup, reference repair and validation.** Preserve active behavior, release evidence and journals. Review historical tooling in separate retirement batches. Manually save the validated cleanup.
3. **Groq primary, DeepSeek fallback and Shared Saved Recipes.** Complete Discover using authorized workspace inventory, the existing Worker issue and generate flow, explicit recipe saves, and Owner archive and restore.
4. **Smart Notifications and final optimization.** Verify low stock, out of stock, near expiry, expired items and delivery. Refine typography, startup responsiveness, UI polish and API and Firestore usage.
5. **Final REAL Android smartphone acceptance.** Verify Auth, Owner and Staff lifecycle, workspace isolation, inventory, both providers, Saved Recipes, notifications, Profile, offline behavior, startup and themes.
6. **UAT, survey and FYP completion.** Prepare the stable Android APK, installation instructions, UAT scenarios, survey, feedback analysis and FYP documentation.

Tablet acceptance is deferred. iOS and Web are optional. Public app-store publication, advanced forecasting and costing are deferred.

### Hallmark design foundation and review

Material Design 3, the VELORA theme tokens and the responsive sizing and density contract guide Stage A. Use local Flutter layout constraints, accessible touch targets, text scaling and real F&B workflows to set proportions. The warm-brown reference may inform color and mood only. The warm mocha, soft beige and neutral palette remains the design direction.

Use universal bottom navigation in the workspace shell across Android and Web, including tablet and desktop windows. Keep the surface full width and center the five controls within a 520 logical-pixel group. The responsive sizing and density contract continues to govern the page content. Full-screen flows keep their own navigation.

The approved Notched V uses Espresso (#3B271B), Cinnamon (#8B5E43), Sand (#E8D9C9) and Cream (#FAF7F2). Use the dimensional mark on introductory screens and the simplified silhouette for Android and Web icons. Splash and Welcome cap content at 360 and 400 logical pixels respectively. Both layouts use 24 logical-pixel padding and scroll on short viewports. Splash loading reflects session restoration. Visual acceptance of Splash, Welcome, Login, Dashboard, Inventory and Appearance remains open.

Show at most the latest five records on Dashboard Recent Activity. **View All** opens the complete history. Preserve all activity records. Use progressive loading where data volume justifies it. Apply the [iconography and list standards](SPEC.md#iconography-and-list-density) as each screen is refined. Keep presentation consistent across Android phones, tablets and Web in Light and Dark Mode.

Review Login, Dashboard, Inventory and Appearance before extending the redesign. Use the [application states and forms contract](SPEC.md#application-states-interactions-and-forms) and [spacing contract](SPEC.md#spacing-padding-and-visual-rhythm) for each remaining screen. Check each screen against the [Dark Mode accessibility contract](SPEC.md#dark-mode-and-accessibility).

- Redesign Splash, Register, Verify Email and Business Setup. Verify Email needs clear instructions, resend feedback and safe rechecking on app resume. Preserve verified-email and session guards.
- Align Add Item, Edit Item, Item Details, Stock In, Stock Out and History.
- Keep Owner and Staff Team Management compact. Staff may view active members of their own business without other members' email addresses or Owner-only actions. Verify any required roster authorization change separately.
- Use a blue Verified label in Profile and align Alerts, AI Suggestions and Saved Recipes. Discover, Shared Saved Recipes and Smart Notifications retain separate activation gates.

Use Matt Pocock Skills for later architecture, maintainability and handover. Reserve Flutter Trim for cleanup analysis. Simplify Codebase remains optional.

## Agreed repository maintenance plan

Place new code with its owning feature and follow existing conventions. Keep the active Flutter and Worker layout while it serves its current callers. Treat the [future layout](ARCHITECTURE.md#future-repository-layout) as historical planning for larger changes.

1. Capture current entry points, release manifests and focused test commands. The explicit `functions/package.json` test list omits Staff HTTP, invitation HTTP, Brevo and Worker admission suites.
2. Start with approved unreferenced UI candidates and non-bundled design-source moves. Preserve any pending edits before removing their files. Keep the active Recent Activity card in its current location.
3. Trace conditional imports, Gradle targets, Docker copy lists, Wrangler entry points, release scripts and fixture loaders before retiring any linked module. Preserve recovery and Worker import closures.
4. Verify the specific routes, assets and tests affected by each approved batch. Record build results and REAL acceptance separately.

### Retirement candidates from the review

- **Superseded or unreferenced UI.** Review `lib/widgets/dashboard/recent_activity_card.dart`, `lib/core/utils_core/expiry_helper.dart`, `lib/screens/inventory/add_item/widgets_add/add_item_image_box.dart`, `lib/screens/inventory/widgets_inventory/mark_as_used_dialog.dart` and `lib/screens/reports/reports_page.dart`. The older activity card and expiry helper have live counterparts. Keep the scoped activity card and canonical inventory expiry policy.
- **Bundled design references.** Check `assets/images/velora-dashboard-reference.png`, `assets/images/velora-dashboard-style1.png`, `assets/images/auth/asset_preview.png` and `assets/images/auth/botanical_asset_sheet.png` before moving them outside the bundle. Preserve `leaf_small_1.png` while visual tests use it and preserve the launcher icon input and generated platform icons.
- **Emulator-only tooling.** Trace the six `firebase.*-emulator.json` configs, their launchers, scripts, docs and emulator-only tests. Treat `functions/scripts/run-staff-emulators.js`, `functions/scripts/staff-job-supervisor.cpp`, `functions/test/staff-emulator-preflight.test.js` and `functions/test/staff-job-supervisor.windows.test.js` as a linked batch. Keep the Spark Rules-only acceptance config separate. Trace remaining callable consumers before any dependency proposal and preserve the Groq validator in `functions/ai1/recipe-service.js`.
- **Historical and local material.** Reconcile `README.md` with the current docs and retain `VELORA_PROGRESS.md` as historical evidence. Review the tracked `.wrangler/cache/cf.json` and unusual untracked root files with the owner. Preserve local exports, release evidence and recovery data.

## Platform scope and prior acceptance evidence

Use the shared Flutter source for supported targets and retain platform adapters for storage, lifecycle and notifications. For optional Web work, the local REAL Chrome workspace profile may explicitly opt in to `http://localhost:58561`. Keep that opt-in disabled in production Web builds.

Apply Minimum Necessary Security with two workspace roles. Verified active Owners and Staff receive ordinary inventory access through canonical workspace membership. Owner authorization protects team and workspace administration. Preserve workspace isolation, atomic inventory and history, and duplicate prevention. Recovery holds should cover conflicting operations and their affected documents so independent work can continue.

**Workspace** is the F&B category shown in setup and Profile. **Business Name** identifies the individual business in the UI. Many independent businesses can use the same category, and each account has one active business membership. The existing unique business ID scopes data access. The shared Flutter alignment passed focused local verification at that checkpoint.

The user confirmed REAL Android acceptance for the recovery APK installation, Owner sign-in and existing workspace access, a fresh independent Add and both history updates, minimize and resume, and cached reads during a temporary disconnect. Internet connectivity returned. The user also confirmed Inventory Recovery Check outcome and Android–Web inventory synchronization.

1. **Deployed and verified.** The Workspace Creation and Team Management admission repairs are active on `rest-api` at 100% as version `f96b9bf2-0aa0-440f-8b95-69af207c8130`. The module hash, runtime settings, bindings, logging and non-mutating HTTP responses were verified. Version `0c8cb4cb-2a6b-4241-ace6-a7044df28995` is the rollback checkpoint.
2. **Earlier Chrome Workspace Creation passed**, as reported by the user. Perform one eligible-account Catering acceptance per platform with the deployed validation repair. Verify automatic Dashboard routing and Owner and Business Settings persistence. The existing Android recovery APK can be used for creation; the validation APK adds field-specific feedback.
3. Verify automatic online workspace authorization recovery on Android and Web. Automatic Android offline notification dismissal has passed.
4. **Chrome Owner invitation issuance passed**, including the one-time code and expiry. Revoke the invitation whose code appeared in a screenshot, then continue with a private replacement. Verify redemption, ordinary Staff inventory access, denied redemption for a revoked invitation, removal and access denial, and Android parity.

Preserve unresolved historical records. Reuse the existing recovery APK and Web artifacts unless a concrete defect requires source changes.

The user reported REAL Chrome invitation issuance and inbox delivery. The latest corrected Web build recorded 8 Staff Removal passes, zero failures and one result not verified. Keep this earlier Web result separate from the user-reported smartphone checkpoint and the future final smartphone acceptance.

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
