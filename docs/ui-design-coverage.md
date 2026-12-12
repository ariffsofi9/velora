# VELORA UI design coverage

The full application redesign and its batch roadmap are cancelled. The active
direction restores the saved V1 presentation and retains the latest Splash,
authentication, Business Setup and onboarding. Individual UI changes are
requested separately. Approved functional and security requirements remain in
scope independently of the cancelled visual designs.

The restoration uses saved commit `1a65ea04afb7cb526958fec65741bf5f240dbdb4`.
The supplied ZIP matches the checked presentation files. The V1 APK remains
the visual reference, with source-to-APK provenance unverified.

The restoration retains the Flutter SDK's `flutter_localizations` dependency
and its transitive `intl` dependency for the current locale support. It also
retains the layout, motion, localization and branding components consumed by
authentication and onboarding. Inventory stock shortcuts and filters,
notification-to-alert navigation, and language preferences remain supported
through their existing routes and services.

## Selective Business Setup Step 1 update

Guided Business Onboarding is approved for Step 1. It uses the official wordmark,
the existing segmented progress indicator, an accessible category grid and a
Continue action in an adaptive footer. Steps 2 and 3 reuse the guided header,
progress indicator and theme. Step 3 uses compact review sections and distinct
Edit actions. Workspace validation and provisioning remain on their existing
paths. Local qualification and signed-in visual acceptance must be recorded
after running the Batch 02 checks.

## Historical redesign record

The earlier batch records below are retained for traceability.

Batch 05C reconciles Dashboard and Inventory against the supplied screenshot set and written brief. Acceptance requires a comparison against the running app on the established local Chrome origin. Offline renders exercise the production widgets with fixture data.

The 8 December 2026 Final Design Decision Registry supplies the stable IDs and scope. The subsequent implementation briefs authorize local Codex work, establish cinnamon as the primary brand accent and supply the recovered Dashboard D, Recent Activity D, Inventory A and Add Item references. The images contain sample data. The app continues to display data from the verified workspace.

## Design criteria

- Use the shared cinnamon, white and warm charcoal theme. Reserve warning, error and success colors for meaningful states.
- Give each section a clear hierarchy. Prefer flat rows and dividers. Use cards to group information users assess together.
- Keep icons for actions, navigation and meaningful states. Keep copy that helps users decide or act. Use the actual authorized data for counts, activity and profile details.
- Keep touch targets, text scaling, keyboard access, reduced motion and both themes in the review. Record visible differences from the approved references.

## Coverage matrix

| Feature ID | Current implementation evidence | Open for acceptance |
| --- | --- | --- |
| `HOME-DASHBOARD` | Option D. The overview uses the workspace name, current date, greeting, avatar, notification bell and scoped counts. Stock In and Stock Out reuse the Inventory list for item selection and open the existing stock adjustment form with the same workspace repository and adapter. The attention row opens Alerts. | APPROVED AND LOCKED. Signed-in acceptance remains separate. |
| `HOME-RECENT` | Option D. Shows up to five scoped records. Each row uses the item name, operation and relative time, with signed stock quantities at the trailing edge where width permits. View All keeps the existing route. | VISUAL ACCEPTANCE PENDING. Compare a populated signed-in feed. Narrow layouts move a signed quantity beneath the operation to keep labels readable. |
| `INV-LIST` | Option A. Compact title and count, search, a single filter sheet, five status filters, a divider and compact rows. The existing Stock History shortcut is retained as an accessible row action. Archived Items, recovery and Limited Offline Mode remain available. | APPROVED AND LOCKED. |
| `INV-ADD`, `INV-EDIT` | Add Item and Edit Item share optional photo selection and catalog search. | Threshold removal is locked. Photo controls await visual approval. |
| `HOME-ACTIVITY` | The existing Activity History route remains available from View All. | APPROVED AND LOCKED. |
| `AUTH-SPLASH`, `AUTH-WELCOME`, `AUTH-GET-STARTED`, `AUTH-SELECTION`, `AUTH-LOGIN`, `AUTH-OWNER-REGISTER`, `AUTH-STAFF-REGISTER`, `AUTH-FORGOT`, `AUTH-VERIFY`, `AUTH-WORKSPACE`, `AUTH-BUSINESS-1`, `AUTH-BUSINESS-2`, `AUTH-BUSINESS-3` | REC-02 preserves the existing entry and authority flow. The working tree includes account selection, revised forms and optional Business Setup address. | Verify individual references and online/offline authority states at their own checkpoints. |
| `HOME-NAV`, `NAV-BOTTOM` | Existing five destinations retained, including Profile avatar support. | Bottom Navigation is approved and locked. Signed-in navigation acceptance remains separate. |
| `INV-IN`, `INV-OUT`, `INV-HISTORY` | Stock In, Stock Out and unified Item History use the existing workspace paths. | APPROVED AND LOCKED. |
| `INV-DETAIL`, `INV-LIFECYCLE` | Approved Item Details layout and existing reversible Remove Item workflow. | Updated headings, confirmation and restoration await visual acceptance. Positive-stock guidance was visually confirmed. |
| `INV-ARCHIVED`, `INV-RECOVERY`, `INV-BATCH-FEFO`, `AI-RESTOCK` | Archive and recovery paths remain available. REC-04 and REC-05 govern batch, FEFO and restock policy. | Batch and FEFO activation depend on separate schema, migration, Rules and transaction qualification. |
| `ALERT-ACTIVE`, `ALERT-INBOX`, `ALERT-PREF` | Compact unified inbox with distinct active conditions and notification history, plus scoped delivery preferences. | Batch 10. Verify badge, filtering, read-state and delivery behavior. |
| `AI-DISCOVER`, `AI-RESULTS`, `AI-DETAIL`, `AI-SAVED`, `AI-SAVED-DETAIL`, `AI-HISTORY`, `AI-COOK` | Preserve the approved recipe-first direction, shared recipe views, explicit saving and atomic Cook Now design. | Integration depends on separately qualified authority, data, provider routing and stock contracts. |
| `TEAM-DIRECTORY`, `TEAM-INVITE`, `TEAM-JOIN`, `TEAM-RECOVERY` | Native directory, inline Owner invitations, step-by-step authorized joining and context-aware recovery. | Later batches. Verify invitation delivery, scope, revocation and recovery. |
| `SETTINGS-PROFILE`, `SETTINGS-EDIT`, `SETTINGS-PREF`, `SETTINGS-BUSINESS`, `SETTINGS-ACCOUNT`, `SETTINGS-APP-INFO` | Shared profile avatar, inline appearance and language, business edit, dedicated account management and minimal app-info footer. | Later batches. Destructive account deletion remains deferred. |
| `SCOPE-FOOD-MENU` | Removed from the approved product scope. | HOLD for dependency-audited cleanup and preservation of stored data. |

The filter sheet uses a bounded width on large screens and scrolls on short screens. Category and Sort by stack on narrow screens to keep the selected labels readable. Reset restores the category and sort defaults. The list's Clear filters action also resets search and status after a no-match result.

## Batch 05C change manifest

- Dashboard presentation uses `dashboard_content.dart`, `dashboard_header.dart`, `dashboard_quick_action_card.dart`, `inventory_health_card.dart` and `inventory_overview.dart` under `lib/widgets/dashboard`, plus `recent_activity_card.dart` under `lib/screens/home/widgets_home`.
- Inventory presentation uses `inventory_page.dart` and the existing `inventory_card.dart` and `inventory_list_controls.dart` widgets under `lib/screens/inventory`.
- Regression coverage uses `dashboard_page_test.dart`, `dashboard_premium_test.dart`, `inventory_scoped_read_test.dart`, `profile_avatar_display_test.dart` and the opt-in `redesign_visual_test.dart`.
- The reference-matching pass also changes `dashboard_page.dart`, `home_page.dart`, `inventory_filter_chips.dart`, the shared expiry label, and the Home wiring and inventory data integrity tests.

## Verification and remaining acceptance

- Offline Flutter checks cover the five status filters, the shared stock adapter and verified workspace used by both shortcuts, navigation without a mutation, and the signed quantity in Recent Activity.
- Offline widget captures cover Light and Dark at widths from 360 to 1920 logical pixels. The active filter sheet was inspected at 360 pixels in both themes. The narrow-screen regression also opens the filter sheet at 320 pixels and 200% text scale.
- Signed-in Chrome acceptance remains open. At `http://localhost:58561`, review Dashboard with a real business name, avatar, unread badge and activity. Open both stock shortcuts through item selection and close the forms without submitting. In Inventory, review all five filters, open the filter sheet, and check Archived Items and Stock History access.

## Item Details and Item History on 9 December 2026

Splash and its animation, Welcome, Login, Sign Up, Email Verification, Forgot Password, Business Setup, Join Workspace and Invitation Flow, Dashboard, Global Activity, Bottom Navigation and Inventory are approved and locked. Stock In and Stock Out were approved and locked on 9 December 2026. On the same date the user approved the threshold-presentation removal in Add Item and Edit Item.

- **Item History is approved and locked**, including its expanded records. All inventory history entry points use the same presentation.
- **Item Details** has an approved layout. The requested Storage & Expiry and Item History typography refinement is awaiting visual confirmation.
- **Remove Item** with stock remaining was visually confirmed to show Stock Out guidance. Confirmation and restoration are awaiting visual acceptance.
- **Add Item and Edit Item** threshold removal remains locked. The updated optional photo selection is awaiting visual approval.

## Engineering skills

- Hallmark 2.0.0 guided hierarchy, density and use of existing theme tokens. Flutter widget captures and layout assertions cover the Dart UI. [Hallmark upstream](https://github.com/nutlope/hallmark)
- The upstream Ponytail instructions were reviewed. This batch follows the brief's reuse-first principles by reusing the inventory list, scoped repository, stock adjustment form and recovery entry point. Installing the Codex plugin and trusting its hooks are separate environment changes. [Ponytail upstream](https://github.com/DietrichGebert/ponytail)
- The installed Simplify Codebase guidance was used for a focused caller and reuse review. The pass retains existing routes, Rules and recovery paths and introduces no parallel inventory implementation or dependencies.
- Flutter Trim was unavailable in the installed skills. Cleanup remains deferred until the replacement UI is qualified.

## Feature Freeze and Scope Reduction - 2026-12-09

Approved scope removals:
- Archived Items Page.
- Recently Deleted Page.
- 30-day recovery.
- User-facing Restore Item.
- Notification History Page.
- Separate Alert Details Page.
- Separate Restock Suggestions Page.
- Separate Batch Management Page.
- OS/push notifications.
- Advanced analytics and reports.

All existing approved UI/UX remains locked, including
Item Details and the dynamic Add/Edit photo label.

Keep the approved Remove Item menu and confirmation layout.
Removal retains historical records and existing zero-stock,
workspace authority, idempotency and reconciliation controls.

In-app alerts use the existing Alerts Page and Item Details.
Dashboard bell count represents active alert conditions,
not unread notification history.

Internal lifecycle compatibility and mutation recovery
remain protected. No hard deletion or live data migration.

Dedicated pages are removed only after reference checks.
No new page, redesign or deployment is authorized.

## Authoritative accepted checkpoint - 2026-12-09

This section supersedes conflicting historical coverage entries.

### Accepted implementation

- Batch 04F-R6: LOCAL PASS.
- Flutter analyzer: zero issues.
- Full Flutter regression: 3106 passed, 6 skipped, zero failures.
- Focused regression: 166 passed.
- Protected source files: 801 unchanged during Batch 04F-R6.
- User visual and functional acceptance: 18/18 passed.
- User feedback: None.
- Item Details, Add Item, Edit Item, catalog photo selection,
  category fallback and dynamic photo label are approved and locked.
- Archived Items Page, Notification History Page and the legacy
  Notification Page have been physically removed.
- No production route references to those three pages remain.
- Remove Item preserves history and requires zero stock.
- Dashboard bell displays active inventory alert conditions.
- Bell navigation opens the existing Alerts Page.
- Alerts open the existing Item Details Page.
- Production OS notification delivery is disabled.
- Existing Profile Photo, Ingredient Suggestions and Stock Selection
  are explicitly retained without redesign.

### Additional approved scope reductions - not yet implemented

- Merge generated and saved Recipe Details into one canonical page.
- Integrate AI loading into Discover AI.
- Integrate Staff Details into Team Management using a bottom sheet.
- Integrate Invite Staff into Team Management using a bottom sheet.
- Remove remaining obsolete Notification Settings implementation.

All existing core functionality and workspace security remain protected.

Separate AI Recipe History removal has not been approved.
Retain existing AI caching and saved recipe functionality.

### Deferred cleanup

- Audit remaining user-facing Restore Item paths.
- Remove unused notification settings code after dependency clearance.
- Remove obsolete OS notification service and plugin dependencies
  after qualification.
- Internal transaction reconciliation is not the canceled 30-day
  recovery feature and must remain protected.
- Shared Camera and Gallery upload remains deferred pending
  authorized workspace storage integration.

### Execution order

1. Save the accepted source checkpoint to GitHub origin/main.
2. Implement Lightweight Batch Management.
3. Implement FEFO and exact fractional quantity support.
4. Complete Discover AI and inline loading.
5. Complete shared Recipe Details, Saved Recipes and Cook Now.
6. Complete single-page Alerts and remaining cleanup.
7. Complete Team Management with approved bottom sheets.
8. Qualify responsive layouts, Light/Dark themes and transitions.
9. Perform final codebase cleanup and optimization.
10. Complete security, backend and functional qualification.
11. Build and verify the final Android release APK.
12. Complete UAT, survey and FYP presentation.

Feature Freeze and Design Freeze remain active.
No additional feature or redesign is authorized.

The checkpoint is a source-code save, not a live deployment.
Physical-device and live backend qualification remain separate.

## Final FYP Scope Simplification

### Delivery priority
- Finish actual application functionality before additional architecture work.
- Preserve every previously approved and locked UI/UX decision.
- No new standalone pages or optional features.

### Retain
- Lightweight batch management and automatic FEFO.
- Exact fractional quantities.
- Existing inventory CRUD and stock movements.
- Item History and Global Activity.
- Workspace isolation and atomic transactions.
- Idempotency and essential lost-response recovery.
- Read-only offline functionality.
- Gemini and Groq with recipe caching.
- Saved Recipes, Cook Now and integrated restock suggestions.

### Proposed cancellation
- Automatic bulk legacy inventory migration.
- Advanced manual batch administration.
- Advanced automatic unit conversion.
- Separate AI Recipe History Page, if not locked.
- Additional standalone recovery pages, if not locked.
- Manual AI provider settings.
- Advanced forecasting and personalization.
- Additional optional infrastructure expansion.

### Deferred
- Shared Camera and Gallery upload.
- Tablet-specific optimization and physical acceptance.
- Advanced offline synchronization.

### Implementation safeguards
- Retain existing inventory data.
- Preserve necessary legacy compatibility.
- Do not remove security or transaction integrity mechanisms.
- Do not delete existing implementation without dependency verification.
- Do not activate unqualified V2 production writes.
- No automatic GitHub push or deployment.
- Previously locked decisions override scope reduction.

### Remaining delivery roadmap
1. Complete simplified Inventory functionality.
2. Complete Discover AI and Recipes.
3. Complete Alerts and Team Management.
4. Global responsive layout and UI polish.
5. Final cleanup, security and regression qualification.
6. GitHub checkpoint.
7. Release APK and physical mobile acceptance.
8. UAT, survey and FYP completion.

## Final Inventory Offline Recovery Scope

- Remove the Inventory recovery icon and manual recovery sheet.
- Remove user-facing manual outcome checks and reload actions.
- Retain read-only cached inventory when available.
- Inventory mutations require verified online authority.
- Retain atomic transactions and duplicate prevention.
- Retain essential internal receipt observation and existing durable holds.
- Never automatically replay uncertain inventory mutations.
- Preserve existing inventory journals and historical records.
- Preserve Business Setup and staff invitation safeguards.
- Cancel advanced offline recovery as a standalone delivery milestone.
- Preserve every unrelated approved and locked UI/UX decision.

## Final Lightweight Batch Cancellation

This decision supersedes earlier plans requiring Batch V2.

- Cancel Lightweight Batch Management.
- Cancel multiple expiry batches within an inventory record.
- Cancel automatic allocation and FEFO between batches.
- Cancel Batch V2 persistence and migration.
- Retain the existing inventory persistence architecture.
- Retain one expiry date per inventory record.
- Retain expiry monitoring and smart alerts.
- Retain existing stock operations and historical records.
- Retain Fractional Quantity as a separate requirement.
- Preserve existing quantity conversion foundations.
- Preserve AI expiry prioritization.
- Preserve all unrelated locked UI/UX.
- Do not overwrite existing expiry dates silently.
- No production database migration or deletion.

## Permanent Approved Component Lock

Every explicitly user-approved design, functionality and
scope decision is LOCKED unless the user authorizes a change.

### Authentication and Business Setup — LOCKED
- Splash Screen and Animation
- Welcome Page
- Login Page
- Sign Up Page
- Email Verification
- Forgot Password
- Business Setup
- Join Workspace

### Dashboard and Navigation — LOCKED
- Dashboard
- Global Activity
- Bottom Navigation

### Inventory UI and UX — LOCKED
- Inventory Page
- Inventory Filter and Chips
- Item Details
- Item Details Overflow Menu
- Add Item
- Edit Item
- Ingredient Suggestions
- Catalog Photo Picker
- Category Icon Fallback
- Dynamic Photo Label
- Stock In
- Stock Out
- Item History
- Stock Selection
- Remove Item Confirmation

### Profile and Settings — LOCKED
- Profile and Settings
- Edit Profile
- Profile Photo
- Business Information
- Appearance and Language
- App Information
- Sign Out

### Locked project decisions
- Cinnamon branding and pure white Light Mode background.
- Dark charcoal Light Mode text and Dark Mode support.
- No green branding.
- Compact typography and responsive layout requirements.
- Owner and Staff permissions and workspace isolation.
- Historical inventory records must be preserved.
- Remove Item requires zero remaining stock.
- Manual GitHub checkpoint approval.
- Mobile-first FYP delivery.
- Lightweight Batch Management cancellation.
- Manual Offline Recovery UI removal.
- Previously approved merge and cancellation decisions.

### Protection policy
- Do not redesign locked pages.
- Do not restore obsolete UI implementations.
- Do not reactivate cancelled features.
- Automated test success is LOCAL PASS, not user approval.
- Implementation changes to locked functionality require
  explicit approval.
- Necessary input and validation integration must preserve
  the approved visual layout and receive user acceptance.
- Actual mobile acceptance remains separately qualified.

## Batch 06F — Inventory Finalization

### Implemented scope
- Existing integer inventory storage remains canonical.
- Fractional Add Item input supports kg and L through exact
  normalization to grams and millilitres where needed.
- Whole-number input retains its selected storage unit.
- Fractional stock adjustment works for compatible base-unit
  inventory records.
- Existing kg/L records retain their original quantity and unit.
- Non-representable legacy stock adjustments are rejected
  without rounding or silently changing inventory units.
- Low-stock attention uses equivalent physical thresholds:
  5 kg = 5000 g, 5 L = 5000 ml, and 5 pcs.
- Low-stock thresholds remain internal and are not exposed
  through Add Item or Edit Item forms.
- Existing single-expiry inventory model remains canonical.
- Existing movement history and transaction contracts remain
  unchanged.

### Scope protection
- Lightweight Batch Management remains CANCELLED.
- Multiple expiry batches remain CANCELLED.
- Automatic batch allocation remains CANCELLED.
- Manual Offline Recovery UI remains REMOVED.
- The 33 previously approved UI/UX components remain LOCKED.
- No approved page has been redesigned.

### Remaining qualification
- Existing kg/L fractional adjustment limitation is retained
  pending explicit user acceptance of the simplified scope.
- Cook Now compatibility belongs to Discover AI qualification.
- Single-expiry behaviour requires functional acceptance.
- Physical Android acceptance remains pending.
- Automated regression success is LOCAL PASS, not LOCKED.

### Chrome functional acceptance

- The user reported 22/22 Inventory checks passed in the actual Chrome app,
  including fractional Add Item, normalized Stock In and Stock Out, and
  unit-aware low-stock behaviour.

## Batch 06H — Historical Activity Identity and Removal

- Recent Activity and Global Activity prefer the recorded name, including
  existing update metadata. Older entries without a recorded name can use
  the retained item document in the same verified workspace, including
  after removal. A missing name is shown as unavailable.
- New stock and removal activities snapshot the item name in the existing
  activity document. Item History shares the removal label and icon with
  both activity feeds. Malay uses **Item Dialih Keluar**.
- The internal soft archive continues to retain inventory and history.
  The 33 previously approved UI/UX components remain LOCKED.
- This correction awaits manual acceptance in the actual Chrome app.
  The updated SDK write contract requires the companion Rules publication
  before signed-in stock and removal acceptance. Existing records require
  no migration.

## Batch 06J — Rules and Worker deployment qualification

- The `velora-73222` Rules candidate compiled with zero issues. The candidate
  retains both verified-email read guards and zero-stock removal, and accepts
  older supported stock and lifecycle writes that omit the activity name.
  Publication and signed-in enforcement are pending.
- The `rest-api` dry-run bundle differs from the verified live Worker only in
  the inventory update, stock and lifecycle activity snapshots. The Discover
  quota module matches live, including the UTC daily ticket and admission
  limits per user and workspace.
- The default backend suite passed 390 checks. The focused suite passed 480,
  including 51 policy matrix and payload design checks. The prior Flutter
  qualification remains the recorded result for the untouched Flutter source.
- Publish Rules first, verify the active release and allow propagation, then
  upload and review the Worker version before moving traffic. No migration,
  index or schema-version change is required.
- Signed-in Chrome acceptance remains open. Older events without a snapshot
  can display the last saved name when a valid retained item is available.
  The 33 approved UI/UX components retain their locks. Batch 06H awaits manual
  acceptance.

## Batch 07 — Approved Discover and Recipes scope

The module uses Discover, shared Recipe Details, and Saved Recipes, with
Cook Now as a bottom sheet. These approval decisions define the scope.
Signed-in Chrome acceptance is required before locking the implementation.

1. Render generated recipe results inline on Discover.
2. Keep generation, loading, cache and failure states on Discover.
3. Fold Restock Suggestions into Discover Inventory Insights.
4. Share one Recipe Details presentation across generated and saved recipes.
5. Use the Cook Now sheet as the confirmation surface.
6. Use compact confirmed feedback for Cook Now success.
7. Remove redundant navigation after verifying the canonical replacements.

The production Discover entry no longer opens the separate Recipe History
page. The underlying history client, standalone fixture routes and legacy
recipe widgets remain available for Batch 10 caller review. Batch 08 covers
the approved Team Management UI refinement and simplified Alerts bottom
sheet.

The Cook Now sheet currently previews exact requirements and remaining stock.
Stock deduction requires a trusted atomic multi-item write with a durable
group receipt and observation support. The shipped per-item stock operations
and their recovery records cannot provide that outcome. Quantity previews
reject unsupported fractional deductions from whole-unit kg/L stock.

Local verification passed 160 focused Flutter checks and 3,155 full-suite
checks with six skips and zero failures. Flutter analysis reported zero
issues. The 243 focused backend checks covered quota enforcement, secure
generation and provider routing. Signed-in Chrome acceptance remains open.

### Batch 07R1 — Discover Chrome repair

- Discovery and Saved Recipes use independent build opt-ins. The opted-in
  Chrome origin is exactly `http://localhost:58561`. The browser origin gate
  applies only to the existing AI and Saved Recipes endpoints used by this
  flow. Verified workspace, request authorization and quota checks still
  govern operations.
- Discover uses the approved recipe-first hierarchy, a Saved bookmark
  action, an ingredient count aligned with View all, and compact Inventory
  Insights rows. A neutral landscape panel replaces the ingredient crop
  until a suitable prepared-food landscape asset is available.
- Manual Worker publication and signed-in Chrome acceptance are pending.
  Cook Now remains a stock preview. The existing 33 approved component
  locks still apply.
- Local verification passed 402 focused Flutter checks, 3,156 full-suite
  checks with six skips and zero failures, and 306 focused backend checks.
  Flutter analysis found zero issues. The dry-run Worker differs from the
  verified deployed baseline only in the browser origin policy.

## Batch 06K - Final Activity Acceptance (LOCKED)

- User-reported signed-in Chrome acceptance: 17/17 passed.
- Previous Inventory acceptance: 22/22 passed.
- Combined accepted scenarios: 39/39.
- Historical item identity and Item Removed terminology: LOCKED.
- Recent Activity and Global Activity consistency: LOCKED.
- Authorized Owner/Staff access and workspace isolation: accepted.
- Historical records remain available after refresh and item removal.
- Firestore Rules publication: successful.
- Qualified Rules SHA-256:
  613E679FC41EED5DDED76522CA0A70A890AD68DF99E1FAF8F177CA2262C9AD9D
- Active Worker version:
  edd906cf-2f09-4a9f-9177-4dab0dc755d3 (100% traffic).
- Flutter regression: 3152 passed, 6 skipped, 0 failed.
- Backend regression: 390 passed.
- Focused regression: 480 passed.
- All 33 previously approved UI/UX components remain LOCKED.
- Older events without name snapshots may show the last saved name.
- Independent live Rules source hash readback is not recorded here.
- Existing whole-unit kg/L fractional adjustment limitation remains outside accepted scope.
- Next module: Discover AI and Recipes mobile visual review before implementation.


## Batch 07R3B - Discover Hero Replacement Option B

User-approved design direction: LOCKED.

- Replace the large decorative hero and redundant subtitle
  with the official theme-aware VELORA symbol.
- Compact functional generation header and responsive button.
- Responsive horizontal ingredient photos and consistent sizing.
- Preserve real inventory quantities and existing catalog fallback.
- Compact generated recipe rows opening shared Recipe Details.
- Bookmark management remains accessible within Recipe Details.
- Flat expandable inventory insights.
- Preserve AI generation, cache, workspace permissions and quotas.
- Preserve all 33 previous UI/UX locks.
- No new food image assets or fabricated recipe metadata.
- Actual signed-in visual acceptance remains pending.
- AI unknown-outcome diagnosis remains unresolved.
- Atomic Cook Now deduction remains pending.


### Batch 07R3B-R4 - Regression reconciliation

- Preserve canonical inventory ingredient identity.
- Preserve actual ingredient quantity and unit summaries
  within compact generated recipe rows.
- Retain stock revalidation regression coverage.
- Align English and Malay decorative subtitle assertions
  with the approved Option B removal.
- Actual signed-in visual acceptance remains pending.


### Batch 07R3B-R5 - Canonical recipe interaction

- Generated recipes open through their compact clickable rows.
- Replace obsolete View recipe control interaction in the
  canonical regression test.
- Preserve item identity, stock revalidation, unavailable
  ingredient and disabled deduction assertions.
- No security or authorization regression coverage removed.
- Actual signed-in visual acceptance remains pending.


### Discover final compact insight refinement

- Preserve approved official VELORA symbol and Option B.
- Compact header typography and ingredient photos.
- Remove oversized ingredient outlines.
- Preserve real ingredient names, quantities and units.
- Inventory Insights follows user-provided flat three-row reference.
- Use Before Expiry, Expired Stock and Restock Suggestions.
- Thin dividers, semantic icons and right chevrons.
- Proposed detail interaction: read-only bottom sheet.
- No separate insight routes or additional AI calls.
- Actual visual and workspace-boundary acceptance pending.
- AI generation failure remains unresolved.


### Batch 07R6 - Shared Recipe Details compact redesign

- Generated and Saved Recipes continue using WorkspaceRecipeDetails.
- Reference: user-approved Recipe Details design.
- Recipe title 20sp, description and instructions 13sp.
- Section headings 14sp, ingredient names and quantities 13sp.
- Ingredient availability 11sp with semantic status indicators.
- Actual inventory catalog photos at 40dp.
- Inline portion controls with responsive wrapping and 48dp touch targets.
- Existing exact quantity calculation and 1-20 portion multiplier retained.
- Numbered instructions and compact section spacing.
- Full-width Cook Now action and read-only deduction review.
- Existing app-bar bookmark and role permissions retained.
- Approved hero image specification: 2:1, responsive 120-180dp,
  radius 12dp, 12dp bottom spacing.
- Hero image currently omitted because no recipe image field or asset exists.
- Duration, difficulty and base serving metadata are not fabricated.
- Bottom Save Recipe action deferred until shared bookmark state is exposed.
- No recipe schema, backend, inventory or Firestore Rules modifications.
- Stock deduction remains disabled pending grouped atomic transaction.
- Actual visual, accessibility and workspace-boundary acceptance pending.


### Batch 07R8A - REAL AI client execution budget

- REAL HTTPS transport configured for 45 seconds.
- REAL SecureAiService configured for 55 seconds.
- Default transport timeout and TEST limits retained.
- Existing provider timeout remains 15 seconds.
- Existing Gemini to Groq fallback policy retained.
- Unknown-outcome cooldown and duplicate dispatch prevention retained.
- Workspace isolation and quota protections retained.
- No UI redesign, backend deployment or database migration.
- Client timeout mismatch mitigation only.
- Live AI reliability acceptance remains pending.
- Backend deadline and provider response failures remain separate concerns.


### Batch 07R8B - Compact generated recipe row

- Canonical Discover results use compact clickable rows.
- 64dp thumbnail slot with neutral temporary fallback.
- Recipe title limited to two lines.
- Ingredient preview limited to two names and remaining count.
- Readiness and near-expiry status retained.
- Adaptive row height and theme-aware typography.
- Shared Recipe Details navigation preserved.
- Full ingredient list remains available in Recipe Details.
- Existing noncanonical and demo presentation unchanged.
- Real recipe photo integration remains pending.
- Live visual acceptance remains pending.
- No AI transport, quota, database or backend changes.
