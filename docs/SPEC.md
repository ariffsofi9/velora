## Approved follow-on presentation and import scope

V42 adapts ZUS Coffee App design principles to VELORA inventory and business management. Retain actual VELORA branding, typography, languages, themes, responsive layouts and existing permissions.

Proposed presentation includes compact navigation, Inventory/Menu segmented switching, category navigation, contextual search and contextual AI. Exact navigation and page designs are not yet individually approved.

V43 supports planned Excel/CSV ingredient, menu and ingredient-requirement import with validation, duplicate prevention, preview and authorized confirmation. Retain manual Add Item and Add Menu. No customer ordering features or additional AI provider are authorized.

## V41 Smart Menu requirements

- A verified Owner with an active workspace and a valid menu name can auto-fill ingredients with zero, some or all rows matched. The provider returns one to ten requirements per serving with positive, exactly convertible quantities in g, kg, ml, L or pcs. Stock and inventory references stay outside the provider request.
- Display matched and unresolved rows with quantities and units. Require an explicit mapping to a compatible item or use the existing confirmed Add Item workflow. Preserve the draft through that workflow. Block Save Menu until all requirements are valid. Zero stock is valid for registration.
- Use the existing localized editor with **Auto-Fill Ingredients** and **Isi Bahan Automatik**. Require confirmation before replacing draft ingredients. Expose pending recovery and prevent concurrent requests. Manual setup, Discover Add to Menu and Cook Now retain their own workflows.
- Recover the existing ticket. Only an authenticated issued state permits a same-ticket generation attempt through atomic admission. Completed recovery uses the receipt and the shared fixed 24-hour allowance remains 20 successes per workspace.

## Historical checkpoint - V39 Unified Workspace Menu requirements

- Owners can create and edit menus manually, ask Groq to suggest ingredients for a selected menu name, or transfer a generated recipe from Discover. Staff retain authorized viewing and preparation.
- The editor requires exact active inventory IDs, matching units, positive supported quantities per serving, a yield from 1?20 and manually entered selling price. Disclose missing ingredients and require explicit links before saving. Current stock readiness does not gate registration.
- Review and Save Menu are explicit. A transfer has no AI generation, quota consumption or stock operation. Cooking requires sufficient eligible stock and preserves atomic deduction and receipt recovery.
- Keep catalog selection and matching, generated instructions, Smart Cache, menu lifecycle and historical links. Remove standalone Saved Recipes and Save/Unsave actions from active UI. Registered menus display ingredients directly.
- Find Match shares the Groq limit of 20 successful generations per workspace per fixed 24-hour window. Recovery reads the bound receipt and never replays generation.

<!-- VELORA-V38-ACCEPTED BEGIN -->
## V38 accepted checkpoint

APPROVED / LOCKED: Inventory Ingredients and Menu tabs, Owner Menu management, Staff authorized viewing, Business Insights, Sales and Cook Now.

Cook Now deducts ingredients. Record Sale does not deduct them again. Preserve role authorization, workspace isolation, atomic mutations and recovery.

Future refinements are restricted to explicitly approved components. Dataset Import remains approved scope but is not implemented.

<!-- VELORA-V38-ACCEPTED END -->

# VELORA product specification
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


## Detailed retained requirements

| Area | Functional requirements |
| --- | --- |
| Account | Provide Splash, registration, login, individual accounts, email verification and password reset. Resolve Owner or Staff access through verified business membership. Owner and Staff must verify their email before workspace access. Staff must verify the email bound to the invitation.  |
| Business setup | Display the F&B category as **Workspace** and the individual name as **Business Name**. Give each independent business a private scope and allow multiple Owners to create separate businesses in the same category. Each account has one active business membership. Multi-branch management and category-wide sharing are outside scope. |
| Dashboard and inventory | Display a business-scoped summary, recent activity, low-stock and expiry indicators. Allow active verified Owners and Staff to add, edit, archive and restore items, perform Stock In and Stock Out, and inspect Stock History and Activity History. Support search, filters and sorting. |
| Profile and settings | Display account and current business information. Allow personal profile management and Owner-defined business preferences during setup. |
| Team Management | Display verified members and pending invitations. An Owner enters one Staff email address and selects **Send Invitation**. The confirmed issue clears the field so the Owner can invite another Staff member immediately. Each invite has an independent 24-hour credential, verified recipient binding and single-use redemption. Enforce one active invitation per email and business. |
| Invitation lifecycle | Attempt Brevo transactional email after confirmed issuance. Distinguish issuance, provider acceptance, inbox delivery and redemption. Offer private manual sharing if sending fails, is unavailable or is uncertain. Pending invitations expose **Revoke** and active Staff expose **Remove**. Staff join through their own verified accounts and gain ordinary inventory access. Removal ends protected access. |
| Limited Offline Mode and recovery | Show previously confirmed data for the verified session, an offline indicator and the last data sync when available. Require online verification at cold start and before protected mutations. Revalidate membership on reconnect and reconcile uncertain operations by their original journal records without automatic mutation replay. |
| Presentation | Use the locked cinnamon design, Plus Jakarta Sans, Light and Dark Mode, and English and Bahasa Melayu on responsive smartphone and tablet layouts. |

The nine categories are Café, Restaurant, Bakery, Beverage Shop, Catering, Food Stall / Kiosk, Food Truck, Cloud Kitchen and Other F&B Business.

Inventory item lifecycle is distinct from Menu Active/Inactive terminology. Menu management is Owner-only; Staff may view and prepare authorized active menus. Historical Saved Recipe references and receipt access remain governed by their existing authorization.

## Non-functional and design contracts

The application must be usable across form factors, protect business data, and provide consistent behavior across supported platforms. Stock, movement and activity record writes must be atomic. Offline reads must respect the verified session and recovery must preserve ambiguous outcomes. Keep performance and maintainability suitable for normal F&B workflows. Target RM0 within free-tier quotas and verify enough REAL workflows to support UAT, survey evaluation and FYP delivery.

The signed-in workspace uses a fixed, full-width bottom navigation surface on Android at supported smartphone and tablet sizes. Home, Inventory, Add, Discover and Profile stay in that order. The item group is centered and capped at 520 logical pixels, with touch targets of at least 48 by 48 logical pixels. The shell respects system insets and gives scrollable content its own space above the bar. Page content continues to adapt to available width, and full-screen flows keep their dedicated navigation.

### Iconography and list density

Use the existing Flutter Material icon family for functional controls. Prefer simple, front-facing outlines with consistent visual weight. Matching filled icons may indicate the selected navigation destination. Use the shared 20 and 24 logical-pixel icon sizes and retain targets of at least 48 by 48 logical pixels. Review rendered bounds and optical alignment in both themes. Give icon-only controls accessible names and tooltips, and use semantic colors for meaningful states. Keep the Notched V as brand artwork.

Keep inventory, team, activity and recipe lists compact and readable. The Dashboard shows up to five latest activities and View All opens the complete history. Progressive loading must be justified by data volume. Prefer existing cursor-based Firestore pagination where appropriate and preserve search, filtering, stable sorting, authorization and offline behavior. Stored activity and record counts retain their original meaning.

### Application states, interactions and forms

- Show static, theme-aware, layout-matched skeletons only while initial authorized data is pending. Keep usable authorized cached content visible during refresh or Limited Offline Mode. Keep submission progress compact and prevent duplicate dispatch. Respect reduced-motion preferences and avoid artificial delays.
- Use shared in-app feedback for confirmed success, inline field errors for invalid inputs, and actionable failures with legitimate retry paths. Keep offline, session-blocked and uncertain-operation feedback visible. Recovery checks the original operation ID and never automatically replays an uncertain mutation. In-app feedback is separate from Smart Notifications.
- Distinguish empty inventory, no search matches, no archived items, no activity, no pending invitations, no saved recipes and no alerts. Use a meaningful icon, concise heading and explanation, and an authorized action where useful. Keep failures and incomplete reads distinct from empty results.
- Keep the workspace bottom bar and central Add action. Within the workspace, use that action instead of a floating Add duplicate. Retain 48-by-48 logical-pixel targets.
- Use bounded confirmation dialogs with explicit actions, clear consequences and Cancel. Keep controls usable with keyboard focus, scrolling and text scaling. Use destructive color only for destructive actions.
- Keep input labels visible and left aligned. Use placeholders for examples, appropriate keyboard and autofill hints, accessible inline validation, locale-aware dates and existing numeric formats. Preserve values and editing behavior after errors. Use searchable dropdowns where option count warrants them. Keep existing authentication and invitation formats.

### Spacing, padding and visual rhythm

Use the existing Flutter spacing tokens for 4, 8, 12, 16, 24, 32, 40 and 48 logical pixels. Use available layout width and page-specific caps to set margins. Prefer 12 on narrow phones, 16 on standard phones, 24 in both tablet orientations. Reserve exceptions for content, optical alignment and accessibility.

- Use 4 to 8 between headings and descriptions, 12 to 16 from section headings to content, 8 to 12 between stacked cards, 12 to 16 between grid columns and 4 to 8 between related chips.
- Separate sections by 24 and major sections by 32 to 40. Use 12 to 16 for standard card padding.
- Use 4 to 8 from form labels to inputs and before validation messages, 12 to 16 between field groups and inside inputs horizontally, and about 24 before primary form actions. Keep input heights at least 48 where practical and allow fields to grow.
- Prefer 48-pixel mobile buttons and touch targets, 16 to 24 horizontal button padding, 8 between icons and labels, 20 or 24 for icons, and 8 to 12 for radii. Where appropriate, use 8 to 12 vertical and 12 to 16 horizontal tab padding. Allow content and text scaling to drive height.
- Keep the bottom navigation group capped at 520 and its central Add target at 48 by 48. Use system insets through SafeArea and compact icon-to-label spacing.

### Dark Mode and accessibility

Use the shared Material color scheme with warm charcoal page, standard, elevated and selected surfaces. Use warm-neutral text, readable semantic colors and labels or icons that convey status independently of color. Reserve elevated tones for overlays and use subtle dividers for grouping. Use visible focus and input boundaries with at least 3:1 contrast where required, and at least 4.5:1 for normal text. Preserve font scaling, 48-by-48 logical-pixel touch targets and the universal bottom bar. Light, Dark and System use the existing persisted preference. Review both themes for each remaining screen and its forms, overlays, feedback, loading, empty, offline and recovery states.

## Evidence and precedence

Current sections supersede historical decisions. Full original section evidence is retained in [PROGRESS.md](../PROGRESS.md) under the historical evidence registry. Historical records are not active instructions. Consult actual source for unresolved contracts.

Existing Menu operations reject stale sessions, cross-workspace cursors, inactive Staff reads and unauthorized Staff create, update, archive and restore requests before dispatch.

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

### Approved requirements
Dashboard: AI briefing, demand forecast, Prepare, Promote, Restock, Explore, business performance and recent activity.
Inventory/Menu: compact segmented management, category navigation, costing and ingredient auto-fill.
Discover/Insights: consolidate existing business and recipe AI without duplicate pages.
Forecasting: chronological evaluation of Moving Average and Linear Regression with MAE, RMSE and applicable MAPE; honest insufficient-data states.
Global visual refinement applies to all existing pages without unrelated functionality changes.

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

## V42 AI foundation and global presentation

- Owner menu creation accepts a name, serving yield, explicit MYR price and one to ten positive per-serving requirements. Saving creates a registered menu independently of cooking availability. The editor requires an explicit inventory link for each missing ingredient and retains Owner-entered values during matching.
- Auto-Fill Ingredients starts from a menu name. Links require deterministic compatible inventory matches or a deliberate Owner selection. Stock deduction remains an explicit Cook Now action. No quota is spent on manual creation or receipt observation.
- CANCEL expiry-driven recommendation selection, prompts and ranking. KEEP expiry tracking, alerts, expired ingredient exclusion and stock safety validation. Eligible recommendations prefer recipe coherence, readiness and relevance to the available business data.
- The Dashboard provides compact workspace summaries, a briefing based on verified stock, contextual Discover access, existing business performance and a three-entry activity preview. Forecast and profit require adequate underlying records. Preserve active workspace authorization, English/Malay, light/dark and responsive layouts.
- The global palette uses Deep Teal `#146B70`, Soft Teal `#DCEFF0` and Champagne Gold `#BCA47C` with compact controls and approximately 48dp touch targets. Preserve existing typography and VELORA branding. Unrelated structural changes remain locked.

## Inventory and Menu requirements through V43E-A.1

The Inventory heading displays the current count. Permanent contextual search sits above the underline tabs. Ingredients Add shares the Filters and Sort by row. Owner Menu Add precedes overflow beside the tabs. Preserve existing search, sorting, filters and authorization.

- Inventory remains the bottom navigation destination. Its heading includes contextual search. Ingredients and Menu occupy the tab strip beneath the heading. Contextual Add and the existing Ingredient filters, expiry indicators, stock actions and history remain available.
- Menu uses a responsive catalog with the existing circular photos and sidebar. The sidebar follows the visible section and supports tap-to-section. Group loaded records by verified linked ingredient categories and preserve search by name and category with the authorized cursor.
- Active is the default Menu filter. Owners can switch to Inactive in Menu options. The catalog shows the photo, name and selling price when one serving is possible. Show red **Out of stock / Kehabisan stok** when a required usable ingredient is missing, depleted or insufficient for one serving. Show **Stock unavailable** when the result cannot be reliably determined. A short batch alone does not produce a catalog warning.
- Menu Details opens full-screen with explicit Back, a centered hero/name, a compact title after the main name scrolls out of view and a fixed selling price. Present quantity, unit and availability per ingredient with a responsive flat grid. Retain configured serving yield and batch readiness. Offer Check Stock & Prepare only for active menus and deduct stock only through confirmed Cook Now.
- Keep Owner-only creation, active-menu editing, activation/deactivation, recovery and name-first Auto-Fill Ingredients. Management actions live in the Details top bar and require current authority. Keep production cost, estimated gross profit and margin labeled unavailable until an authorized ingredient cost, price and rounding contract exists.

## Dashboard target

The approved V43D target includes the personalized greeting, workspace name, bell, summaries, forecast, recommendations, business performance and recent activity. Home, Inventory, Insights and Account occupy the four-destination bar. The target retains authorized data, existing typography and theme, with unavailable states for insufficient data. V43E-B refines Dashboard presentation and floating navigation within this scope.

## V43E-B Dashboard and floating navigation

**Latest V43E-B.1 decision:** The latest Dashboard requirement supersedes individual section cards: two main content cards, Business Overview First, local light backgrounds #F6FAFA and #EDF5F5, local 12dp radius, responsive two-column recommendations with narrow/large-text fallback, and flat latest-three activity. Preserve existing localized values, unavailable states and navigation.

The Dashboard uses a compact 16sp semibold greeting, 12sp workspace label and unified cards for the existing sections. Floating navigation retains four destinations with 14dp side margins, 6dp plus SafeArea below, 520dp maximum width and 28dp radius.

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

### Accepted Scope and Requirements

- Android smartphones and tablets are supported target platforms.
- V43E-C changed UI/UX scope passed physical acceptance on both.
- Preserve accepted Dashboard, Inventory, Menu and navigation layouts.
- Preserve unrelated UI/UX, functionality and security requirements.
- AI accuracy, ingredient matching, demand forecasting, dataset import,
  costing and business intelligence require separate qualification.
- Planned functionality must not be described as implemented.
- iOS remains cancelled; Web remains excluded from FYP release scope.
- Chrome remains an internal preview environment only.

## Smart Menu matching requirement

Automatic ingredient linking must never substitute a different product (fresh versus condensed milk, coffee beans versus instant coffee, cocoa powder versus chocolate syrup). Acceptance criterion: zero false-positive automatic matches on the labelled fixtures; uncertain matches go to Owner review.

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
- Qualified existing forecast behavior without changing requirements.
- Missing days are not automatically zero-demand observations.
- Invalid or incomplete sales history must fail closed.
- Forecast predictions must remain non-negative.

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
- Forecast evaluation must use identical chronological validation targets.
- Compare MAE and RMSE with a naive baseline.
- MAPE is reported only for mathematically valid positive actual values.
- Evaluation results do not change production requirements.
## AI Batch 04B - Smart Prepare

Smart Prepare must distinguish forecast demand from stock-supported preparation. Round positive forecast demand upward to whole servings and cap by validated stock capacity. Exclude zero-demand forecast candidates. Retain configured-batch eligibility and no-forecast fallback. Missing, expired or unsupported stock must not qualify. Recommendations do not mutate stock.

Verification: 00:05 +123: All tests passed!
Rollback: C:\Users\23000\AppData\Local\Temp\VELORA-AI-BATCH04B-20261225-230921-929
Limitations: synthetic evidence only; no multi-menu allocation, production deployment or device acceptance.

## AI Batch 05B - Smart Restock

Smart Restock shall aggregate qualified next-day menu requirements, subtract usable stock once per ingredient, and present additional quantities in existing units. Invalid planning data falls back to the existing threshold recommendation. No automatic purchase or inventory mutation.

## AI Batch 06B - Recipe Accuracy

A fresh generated recipe explicitly named spaghetti shall include a recognized spaghetti pasta identity among its required ingredients. Sauce or squash alone does not qualify. Required missing spaghetti remains eligible under existing missing-ingredient rules.

## AI Batch 06C - Complete Recipe Generation

Generated recipes should include every essential ingredient, realistic quantities, coherent preparation and natural naming. Simple recipes remain valid. Missing ingredients must follow existing limits. Culinary completeness is prompt guidance, not a deterministic guarantee.

## AI Batch 07C - Bilingual Photo Matching

Recipe photo matching uses exact normalized catalog identities and reviewed aliases. Unknown or ambiguous dishes retain the existing fallback.

## AI Batch 08E - Memory Preview Validity

Discover cache restoration must reject future timestamps and previews aged 12 hours or more. Restoration must not renew the original timestamp. Existing read-only offline behavior is preserved.

## AI Batch 08F - Candidate Qualification

Cached candidate reuse requires compatible ingredient identity and current availability. Unknown inventory must not qualify a fresh candidate reuse.

## AI Batch 08G - Rotation Lifecycle

Qualified rotated previews must retain their original validity and must not receive a renewed 12-hour lifetime merely through reuse.

## AI Batch 08H - Fresh Preview Integrity

Expired previous previews must not prevent fresh generation retention or acquire renewed cache validity. Current recipe browsing remains available under existing authorization.

## AI Batch 09 - Quota and recovery qualification

The workspace allowance is 20 committed successes shared by Discover, Smart Menu and Smart Promote. The first persisted success starts the server-timed 24-hour window. Independent provider and ticket safeguards remain in force. Count one valid committed operation, even if the client loses the response. Cache reuse, empty or rejected results and receipt reads do not consume success quota.

## V43F - Menu category and costing

Use stable Food/Beverage IDs and display Unclassified for absent legacy categories, without inferred backfill. Owner purchase rates are integer MYR sen per a positive, exact compatible purchase quantity, with explicit zero distinct from unknown. Menu ingredients are per serving. Round exact serving and batch cost independently to the nearest sen, half up. Missing or incompatible rates leave total costs unavailable. Confirmed per-serving selling price supports batch revenue, per-serving and batch gross profit, and margin to two decimal places. Zero price leaves margin unavailable; negative estimated gross profit remains valid. Preserve legacy price basis, recorded sales snapshots, Stock/Cook Now behavior and read-only offline mode.

## V44A - Read-only dataset preview

Accept UTF-8 CSV with exact compatible quantities, ISO expiry dates and bounded input. Resolve ingredients and menus conservatively and flag duplicates, conflicts and missing relationships. Only verified Owners can view the import preview. Menu category IDs are food or beverage, with unconfirmed values Unclassified. Missing purchase costs remain unavailable and imported price basis requires explicit per-serving confirmation. No file data is sent to Groq and no database write is permitted in V44A.

V44B.1 qualifies plans only when every source row can be resolved safely. It reports blocking rows by source number, preserves optional purchase rates and exact stock quantities, requires confirmed per-serving menu prices, and rejects duplicate resolved ingredient IDs within a menu. New dependencies must resolve through creation receipts. Existing records are never overwritten. V44B.2 binds each import row to verified Owner authority, the workspace membership episode and canonical validated manifest. Canonical identity excludes filenames, source row position and request timestamps. Registration uses at most 500 rows and a 64 KiB encoded request. The separate CSV preview retains its 256 KiB file limit. This alignment repairs the five import failures caused by the shared HTTP factory rejecting the previous request ceiling. Each row admits and commits independently. Recover uncertain rows by observing server receipts. Keep unrelated rows eligible after partial failure and block dependent Menu creation until ingredients commit. Identical canonical manifests are deduplicated within a workspace. Different manifests and manual operations have no global name uniqueness guarantee. V44B.3 exposes confirmation and progress for qualified plans. XLSX requires an approved reader dependency. Groq-assisted dataset mapping requires an approved secure contract.

External dataset candidates are for training and evaluation qualification only. Notebook files serve as methodology references. Licensing, cleaning and evaluation remain pending. User workspaces require explicit Owner import.

Registration requires explicit confirmation of an eligible plan. Show pending, receipt-verified, committed, rejected, blocked and unknown outcomes. Saved import checks observe receipts only. Do not start a dependent import by splitting away its new ingredient rows.

Import UI qualification covers valid, invalid and oversized inputs, confirmation cancellation, in-flight action gating, partial and unknown results, receipt observation, access restrictions and refresh. Use English and Malay fixtures with light smartphone and dark tablet layouts.

Tablet preview qualification checks the visible Material card within the viewport and the existing 560 logical pixel scroll body. The AlertDialog wrapper may occupy the viewport.

V44A and V44B.1 through V44B.3 are locally qualified and locked under these limits and authority rules. Final automated widget qualification passed 52/52. Physical Android and production acceptance are separate.

V45 uses up to two complete adjacent snapshots from the same workspace early in the current Malaysia business month. Missing sales dates stay unobserved. Current-day sales are excluded and valid full reversals are removed. Model selection retains rolling one-step chronological MAE and RMSE. Separate seven-day synthetic evaluation uses identical holdouts for both models and a test-only Naive baseline. MAPE is omitted for zero actuals. Tomorrow Prepare and Restock use day-keyed forecasts and stock eligibility for that target date.

Synthetic decreases used as recorded sales must contain positive event quantities. V45-R1 preserves three chronological origins, seven-day horizons and 21 shared targets per model. The initial run passed 156/157, and the corrected positive decreasing series passed its targeted rerun. V45 is locally qualified and locked. Preserve the production models, validation and existing recommendation surfaces. External dataset evaluation requires suitable files, verified provenance and permitted use.

## V45A historical sales import gate

Historical import requires explicit verified Owner confirmation, original Malaysia business dates, a stable source transaction identity and an exact existing menu link. Preserve recorded amounts and unknown costs. Reject future dates, ambiguous identities and revenue that cannot be represented exactly under the approved ledger contract. Use atomic per-row admission and receipt-only recovery. Imported sales must never deduct or restore inventory. Prevent duplicate imports and overlap with normal sales through the shared period guard. V45 eligibility and the seven-day forecast horizon remain locked.

Historical period dates are inclusive and validated against Malaysia business dates. Only an authenticated active Owner can confirm a historical import. Overlapping reservations, pre-existing ledger sales and conflicting source transaction payloads are rejected. First accepted sale and period reservation commit atomically, and protected periods survive partial completion. Normal sales outside the period retain their ledger contract. Imported sales preserve price, amount and date with unknown cost, participate in existing analytics, and do not alter stock. V45 eligibility, coverage and production models remain locked.

V45A is locally qualified. Historical import supports established F&B businesses, and workspaces without sales retain the existing unavailable forecast state until sufficient eligible observations exist. The shared AI engine uses isolated workspace data. Prepare schema-validated datasets before final physical acceptance. Cafe-only quantitative findings do not establish general F&B accuracy.

V46 excludes unusable stock from preparation and promotion. Expiry breaks only exact demand ties among batch-ready forecast candidates using the existing three-day threshold. Near-expiry evidence calls for human condition review. Financial evidence uses existing recorded revenue and known profit, with unknown costs preserved and private rates Owner-only. No advice on prices, discounts or margins is introduced.

V46 retains full-batch readiness, seven-day and target-day demand ordering, exact-tie expiry preference through day three, and deterministic menu ID ordering. Financial evidence is read-only. Cold-start stock guidance requires verified stock. Promotion requires recorded sales and current full-batch readiness.

Revenue evidence compares exact consecutive completed business dates with recorded integer revenue under complete sales coverage. UTC calendar construction preserves adjacency independently of the device timezone. Existing expiry ranking and financial evidence-only rules are unchanged.

Retain distinct forecast shortage and stock-threshold evidence. Withhold unsupported forecast results when ingredient links or usable stock are unavailable. Archived stock remains excluded. The R1.1 fixture exercises these existing contracts.

V46 recommends preparation only for qualified stock and reports evidence for forecast shortages, threshold reminders, missing links and unusable stock. Near-expiry preference applies only after exact demand ties within the existing today-through-day-three window. This is not a food-safety determination. Promote uses recorded sales and current stock. Cold-start workspaces receive verified stock guidance without fabricated sales. Financial recommendations remain evidence-only.

## Groq Business AI advisory requirements

An active verified Owner explicitly requests a recommendation online. The Worker selects eligible registered-menu candidates from trusted current-month evidence. The client sends no forecast, purchase rate, stock or sales values in that request. The lifecycle validates response structure and candidate identity before settlement. The output is advisory and cannot trigger inventory, preparation, price, sales or promotion mutations. Authorized Staff retain operational views and receive HTTP 403 for valid promotion issue, generate and status requests. Completed recovery observes only the bound receipt. Keep the shared fixed 24-hour workspace allowance at 20 committed successes and preserve provider safeguards.

Deterministic seven-day forecasting uses Moving Average and Linear Regression with chronological validation and insufficient-data handling. Missing observations remain missing. Prepare uses verified stock and exact demand ordering with near-expiry preference only for qualified exact ties. Keep expired-stock exclusion and expiry alerts. Restock distinguishes forecast shortage evidence from threshold reminders. Promotion uses recorded sales and current readiness. Unknown cost remains unknown. Preserve Owner-only purchase rates, confirmed per-serving prices, secure ingredient and menu CSV registration and ledger-only historical sales import under the shared period guard.

Preserve English and Malay, smartphone and tablet layouts, Discover Smart Cache and read-only Limited Offline Mode. Pricing assistance, unpriced recommendation candidates and multi-menu allocation remain deferred. The integration is locally qualified and locked.

## Pre-training baseline APK and Worker compatibility

The APK artifact and the server evaluation baseline have separate acceptance criteria. Require the existing authenticated ingredient/Menu and ledger-only historical sales row/status routes, monthly Insights contract and Owner-only promotion issue/generate/status with bound receipts, validation and the fixed 20-success workspace window. Build signature and local tests establish artifact and local qualification. Production qualification requires the compatible deployed bundle. Final release requires separate device evidence.

## Qualified Real Cloud Worker preparation

Keep controlled evaluation and provenance requirements for the pre-training baseline. Baseline APK review is informal. Final smartphone and tablet acceptance remains mandatory. For the compatible Worker, preserve the Owner-only direct get for private purchase rates and the server-side transaction and receipt contracts.

## Firestore Rules readback and deployment readiness

The qualified private purchase-rate rule grants `get` only to the verified canonical Owner of the queried workspace. Staff, outsiders and cross-workspace users are denied. Deny list, create, update and delete from clients. The active release lacks this match and therefore denies the required Owner get. The remaining Rules, including membership generation and workspace isolation conditions, match the qualified source.

## Qualified Firestore Rules and REAL Worker release preparation

The Rules release gate requires byte-equivalent readback of the qualified canonical Owner purchase-rate get and client write denial. Worker promotion requires remote module equivalence and runtime parity. Non-mutating CORS preflights establish route registration only. Positive-path production behavior remains separate.

## Release Integrity Guard Repair

Keep the release guard fail-closed for both raw-byte integrity and committed configuration provenance. Resuming after the Rules stage requires a fresh authenticated read of the exact approved active ruleset and rollback source. All Worker digest, runtime parity and traffic gates still apply.

## Worker Upload Reconciliation

Worker release requires authorization to upload a version of the existing Worker, remote candidate digest and runtime parity, and a fresh production traffic guard. Keep the completed Rules release and its rollback checkpoint. A denied upload does not qualify a candidate.

## Rules Readback Reliability Repair

Each Rules readback must verify both active and rollback source hashes and preserve previous evidence. Post-promotion verification for the already-active version must exclude release mutations.

## Final Production Evidence Reconciliation

The frozen baseline links APK 1.0.0+44, qualified source, deployed Worker module and active Rules with the existing Groq prompts, parameters, validators, stock matching, quantity conversion, shared quota, cache, receipt recovery and deterministic forecasting. CORS OPTIONS establishes route registration. Authenticated behavior and performance require separate evidence.

## Dataset Requirements and Preparation

### Dataset import contracts

CSV headers below are accepted English spellings from `DatasetPreview._headers` and `readHistoricalSales` in `lib/logic/dataset_preview.dart`. The parsers also define Malay aliases. Tables use these source anchors: **P** = `DatasetPreview.read` and `_ImportDraft.identify`; **I** = `validateIngredient`, `InventoryQuantityCodec.parse/normalizeNewQuantity` and `functions/src/inventory-create.js:validateInput`; **M** = `validateMenu`, `DatasetPreview.read`, `_qualifyPlan` and `functions/src/sales.js:menuConfiguration`; **S** = `readHistoricalSales` and `functions/src/sales.js:historicalPeriod/validateHistoricalSale/importHistoricalSale`.

Use UTF-8 comma-delimited CSV with optional BOM, up to 256 KiB, 500 data rows, 24 columns and 4096 characters per cell. The parser rejects malformed CSV, unsafe controls and formula-prefixed values. Historical CSV rejects unknown or duplicate mapped headers. Ingredient/Menu preview rejects duplicate mapped fields and needs a recognized identity header. Unknown Ingredient/Menu columns do not become write fields. Rows need a verified online canonical Owner and the active workspace episode. Preview and explicit confirmation precede transactional row submission. Worker encoded request limit is 64 KiB, including the manifest and envelope.

| Ingredient CSV header | Type and requirement | Valid example and limits | Reject or dependency | Source |
|---|---|---|---|---|
| `ingredient` / `item name` / `name` | Text, required identity | `Milk`, 1?100 characters | Mixed identity, ambiguous, archived or conflicting record. Exact normalized name or unique bilingual canonical catalog identity. Broad aliases require review. | P, I |
| `type` | Optional text | `ingredient` | Must agree with inferred kind. A generic name needs unambiguous kind evidence. | P |
| `ingredient category` / `category` | Required text | `Dairy`, 1?60 characters | Blank or invalid text. Import category is bounded text. | I |
| `quantity` / `stock quantity` | Required nonnegative decimal text | `1.250` kg ? 1250 g | Max exact base units 9007199254740991, numeric input ?32 characters. Up to three meaningful decimals in kg/L, integral g/ml/pcs. No silent rounding. | I |
| `unit` | Required unit | `L` | Canonical kg, g, L, ml, pcs plus parser aliases. No mass/volume/piece interchange. | I |
| `expiry date` / `expiry` | Required calendar date | `2027-01-31` | Require valid YYYY-MM-DD; preserve expiry for readiness and safety. | I |
| `purchase cost`, `purchase quantity`, `purchase unit` | Optional all-or-none MYR decimal, positive exact quantity, compatible unit | `6.50`, `1`, `L` | At most two money decimals; partial, unsafe, zero purchase quantity or incompatible unit rejected. Omitted cost stays unknown. Private Owner read. | I |
| Stock threshold | No CSV field | Configure or observe via existing workflows | A source threshold column cannot set an import threshold. | P, Worker validator |

| Menu CSV header | Type and requirement | Valid example and limits | Reject or dependency | Source |
|---|---|---|---|---|
| `menu` / `menu name` / `name` | Required text | `Milk Tea`, 1?120 characters | Duplicate or existing Menu blocks registration. No overwrite. | P, M |
| `type` | Optional text | `menu` | Conflict with other row evidence blocks. | P |
| `ingredient requirements` / `ingredients` | Required list in one cell | `Milk:200:ml;Tea:2:g`, 1?10 distinct links | Format is name:quantity:unit per serving. Missing, ambiguous, archived, incompatible or repeated resolved link blocks. Existing scoped item or confirmed new ingredient receipt required. | M |
| `serving yield` / `servings` | Required integer | `4`, 1?20 | Batch requirements are exact per-serving amounts ? yield, within base-unit limit. | M |
| `selling price` | Required MYR decimal | `8.50` ? 850 sen | No more than two decimals; Worker bound 0?100000000 sen. | M |
| `price basis` | Required for registration | `per serving` or `setiap hidangan` | Missing or unsupported basis leaves registration unconfirmed. | M |
| `menu category` / `category` | Optional text | `beverage` | Food/makanan, beverage/minuman, or blank/unclassified/tiada kategori; other labels need review. | M |

| Historical sales CSV header or input | Type and requirement | Valid example and limits | Reject or dependency | Source |
|---|---|---|---|---|
| `source transaction id` | Required stable text | `POS-00041` | 1?100 characters, alphanumeric start, then alphanumeric/dot/underscore/colon/hyphen. Duplicate or conflicting identity blocks. Preserve source grain and namespace. | S |
| `business date` | Required Malaysia business date | `2026-11-10` | Valid YYYY-MM-DD, no future date and within the Owner-confirmed inclusive period. Convert genuine timestamps using Malaysia business-date policy before CSV. | S |
| `menu id`, `menu name` | At least one identity | Exact registered workspace ID or `Milk Tea` | Name-only must resolve uniquely. If both supplied they must agree. | S |
| `quantity` | Required positive integer | `3`, 1?100000 | Zero, negative and fractional transaction quantities rejected. | S |
| `unit price`, `revenue` | At least one MYR decimal | `8.50`, `25.50` | Exact sen, no more than two decimals; revenue must equal unit sen ? quantity. Revenue-only input must divide exactly. Unit cap 100000000 sen. | S |
| Historical cost | No CSV or historical row request field | `unitCostSen` and `grossProfitSen` are null in the stored event | Legacy cost evidence stays separate; no inferred zero. | S |
| Period source, start, end | Required Owner confirmation outside CSV | `pos-a`, `2026-11-01` to `2026-11-30` | Source has 1?64 lowercase alphanumeric/dot/underscore/hyphen characters, alphanumeric start. Reject overlap and conflicting backdated ordinary sales. | S |

### REST and storage boundaries

`/dataset-import/row` uses the workspace episode, `manifest`, `row`, `datasetId` and `operationKey`. `/dataset-import/status` uses the workspace episode, `manifest` and `row`. The ingredient manifest uses `name, category, quantity, unit, expiryDate` and optional `purchaseCost` with `amountSen, quantity, unit`. Menu uses `menuName, servingYield, sellingPriceSen, sellingPriceBasis, categoryId, ingredientRequirements`; links use either `ingredientName` or `itemId/itemName/itemUnit` together with exact `quantity/unit`. Historical uses `historicalSales` and `period`; rows have `sourceId, menuId, businessDate, quantity, unitPriceSen`. These are request fields, not CSV headers. The Worker writes validated inventory/menu data, private purchase rates, or sales events and durable receipts under Owner authority. Historical import and historical correction are ledger-only. Partial reservations and committed rows survive uncertain outcomes. Use status recovery, not replay. No stock deduction is applied to historical rows.

### Controlled evaluation requirements

Existing-business cafe primary case: use linked inventory, normalized ingredient requirements, per-serving prices, batch yields, optional authorized costs and enough observed sales per menu. Cover seasonal/trending/stable/sparse demand as available, near-expiry, expired, usable and insufficient stock, and dates across month boundaries. Production eligibility starts at 14 observed days per menu and also requires recency and coverage. A one-origin seven-day evaluation needs at least 14 eligible training observations plus up to seven verified target days. Proposed practical starting cohort is 3?4 menus, 20?28 eligible training days and three chronological seven-day holdouts where feasible, plus roughly 25?50 ingredients. Keep actual snapshots complete under 120 events per month. Select smaller legitimate workspace/menu cohorts or use an offline methodology subset and label the distinction. Do not discard observed events just to pass production coverage. Keep actual zero-demand dates in a separately verified evaluation calendar because historical CSV cannot encode a zero transaction. Unobserved dates remain missing.

New-business cafe: propose 8?15 ingredients and 3?5 menus, no historical sales. Compare manual and supported import flows offline, complete and unresolved links, stock thresholds and readiness, unknown costs, English/Malay, and withholding of unmet forecasts and advisory evidence. Optional restaurant, bakery and beverage cases use the same contracts and cover respectively shared ingredients, batch-yield conversions, and liquid/piece units. Cafe results do not establish equal performance in other domains.

## Dataset Qualification, Transformation and Ground Truth Preparation

The prepared CSVs satisfy source-grounded static header, duplicate, expiry, exact quantity, money, confirmed price basis and logical link checks. Monthly synthetic event totals are 110 for February and 56 for March 2026. Historical CSV excludes a synthetic observed-zero target and an unknown calendar cell. Maximum-envelope estimates are 5230, 2661 and 38609 bytes for existing cafe configuration, cold start and history. These estimates use conservative identity lengths and do not establish actual authenticated request or import acceptance.

## Unified Dataset Preparation and Offline Validation

### Current import and future unified design

Current uploads use supported ingredient, menu and historical sales CSV. A single master workbook per scenario is an external preparation artifact. Direct XLSX parsing, one upload, dependency-aware processing and automatic verified catalog image resolution are future refinements. Existing Owner authority, confirmation, transactional validation, partial import, period guard and receipt recovery remain authoritative.

### Natural naming and developer-controlled images

Future naming preserves culinary identity in both language settings. Keep Nasi Lemak, Nasi Goreng Kampung, Char Kuey Teow, Roti Canai, Chicken Chop and Iced Latte recognizable. Do not translate Nasi Lemak to Coconut Rice or add that alias. Do not silently translate Owner menu names. Preserve bilingual ingredient support and locale-specific UI, explanations and cooking instructions. No baseline prompt or matcher changed.

Keep existing auto-matching and shared assets. Refine only the developer-managed Global Menu & Ingredient Image Catalog in a separately approved change. Use verified name mappings and bilingual ingredient equivalents. Nasi Lemak and Nasi Lemak Ayam Goreng need independently verified mapping. Keep fallback when no suitable image exists. Replace an approved outdated asset after rights and consumer checks and outside backup, retaining its filename where appropriate. Remove obsolete assets only after dependency verification, retain actively shared assets and verify updated build presentation. Cancel proposed Change Image, alternative images, Restore Default, and gallery/camera additions for this refinement. Existing unrelated gallery and camera features remain in scope unchanged. Exclude external search, AI image generation, extra storage and Groq quota use for deterministic matching.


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

Retain recognizable culinary identity regardless of UI locale, unchanged Owner-defined Menu names, reviewed bilingual ingredient equivalents and verified developer-controlled image fallback. Naming examples are reviewer guidance and not new held-out cases. Keep deterministic validation separate from human reviewer ratings and authenticated runtime acceptance. Undefined metric denominators and zero-sensitive production MAPE remain unavailable.

## Live Evaluation Dataset Alignment and Documentation Synchronization Preparation

The aligned derivative retains 28 ingredients, four Menus and 16 links for the existing cafe, and ten ingredients, three Menus and ten links for cold start. Preserve stock and financial fields exactly. The zero and unknown cells remain calendar-only. Seven and three rows respectively remain near expiry. No baseline stock row was expired, so expiry rejection is tested with an isolated boundary case. Date-qualified inputs do not confer authorization.

## AI Baseline Evaluation

Compare identical chronological targets with no leakage. Report unrounded predictions, actuals, MAE, RMSE, applicable MAPE and exclusions. Count matcher TP/FP/FN only for eligible links; report abstention separately. The retained SM02 overlay gives 1 TP, 0 FP, 0 FN and 3/3 correct abstentions. This result does not measure provider semantic quality.

### Remaining baseline qualification

The pilot uses one outstanding generation across both workspaces. Check canonical Owner, episode, snapshot, Malaysia business date, stock, sales, cache, budget and telemetry before admission. Reconcile actual dispatch and terminal outcome, validations, receipts and quota before continuing. Stop on uncertainty, and use status-only receipt recovery. Reserve for the maximum verified dispatch count, including any transport-level retries if present.

### Minimal provider observability

Never log credentials, raw prompts or output, user identity, or financial and stock records. Deduplicate dispatch and terminal records by attempt reference and event category. Expect exactly one of each per observed transport invocation. A local dispatch is not proof of provider receipt. Pause on missing or inconsistent records, including an absent terminal event. Reconcile application outcome, receipt and quota before the next request. No retry or replay of uncertain generation.

### Qualified production telemetry release

Keep one pilot request outstanding, reconcile actual dispatch and terminal observations with receipts and quota, and stop on uncertain or missing evidence.

### Historical sales Android acceptance

Historical preview requires a stable lowercase source identifier and ISO dates within the Malaysia business-date boundary. Retain registered-menu resolution, exact historical revenue, unknown costs, explicit confirmation, atomic period protection and ledger-only recovery without stock deduction.

### Historical sales partial import

Pending can describe a row awaiting processing in the active run or a row without a receipt or local dispatch marker on recovery. Treat dispatched rows without receipts as uncertain. Keep Owner and workspace checks, receipt-only recovery, exact revenue, stable identity, atomic period protection and ledger-only effects.

### Historical sales recovery readiness

Historical acceptance requires 166 receipt-backed transactions in the original reservation, with 66 November sales at RM5,384.00, 100 December sales at RM9,302.50 and RM14,686.50 combined. Verify original stock quantities and four retained menus. Stop continuation on an unidentified entry, incomplete status read, unknown outcome, rejected row or identity drift.

### Interrupted import dismissal

Preserve active import navigation guards and receipt-only recovery. An interrupted display does not classify every remaining row as never dispatched.

### Dataset import reliability investigation

Proposed import controls require an explicit Cancel confirmation, no new mutation dispatch after cancellation, receipt-only observation for an uncertain in-flight row, and no reversal of committed sales. Hide and Reopen must share the same workspace session and retain the import lock. Existing behavior remains in place pending approval of session ownership.

### Dataset import session and status optimization

Cancel Import requires confirmation and prevents future mutation dispatch. It neither reverses committed transactions nor retries uncertain ones. Hide dismisses the UI only. Inventory can reopen the same authorized session and retains the terminal result until Close. App process termination requires existing receipt-only recovery.

### Dataset Import production deployment

Dataset Import controls and canonical request validation retain the approved contracts. Local benchmarking measured approximately 49.9% preprocessing CPU reduction and 65.0% validation-phase wall-time reduction for the tested fixture. The measurement ends at transaction entry. Production CPU behavior and physical controls require separate qualification.

### Consolidated AI evaluation readiness

Preserve the original cases, split, locale, snapshot and review criteria. Near-expiry prioritization stays cancelled in Discover. Retain expiry safety. Keep one outstanding pilot generation, separate the application dispatch from committed quota, and stop on missing telemetry, receipt uncertainty, authority drift or exhausted budget.

### Discover retirement and Insights consolidation

Insights presents Sales, Forecast and Business AI with no standalone recipe generation action. Forecast shows eligible recorded observations and seven-day estimates without fabricating missing demand. Sales retains existing history, correction, period controls and unknown costs. Advisory remains Owner-only and explicit, with status-only recovery and shared quota. Legacy client routes are retained under existing protections.

### Smart Menu baseline HTTP failure

Smart Menu transport telemetry distinguishes upstream HTTP failure, application validation rejection and committed success. The existing log records the upstream outcome but omits the HTTP status and recovery result. Do not infer quota exhaustion or a specific provider cause from a Worker 503.

### Groq request compatibility diagnosis

Before and after diagnostic instrumentation, use Groq Chat Completions with GPT-OSS 20B, temperature 0.2, low reasoning effort, include_reasoning false and JSON object mode. Completion caps remain 1024 for Smart Menu and Business AI and 4096 for retained recipe generation. Omit reasoning_format. Preserve original permissions, strict validators, atomic success and status recovery.

### Controlled Groq compatibility repair

Smart Menu and Business AI V2 use GPT-OSS 20B at temperature 0.2, low reasoning effort, include_reasoning false and a 1024 completion cap. Their previous JSON Object Mode field is omitted. Strict JSON, ingredient and recommendation validation still apply. The retained recipe cap is 4096 and legacy JSON Object Mode remains.

### Groq compatibility production release

Worker 75 (9696384f-2344-4981-a3d8-d8282741463c) serves 100% under deployment ccc5a841-25fe-468a-acf6-db204c4bcdf9. Source checkpoint is 05fcc665f7f1f79b1729d5480a0560eecef380c3 and module SHA256 is 11C9C41AC97319B1C5A7B77177520004ADBD37E27405F9F6D2DF4CD5922AD900. Runtime parity, Firestore Rules readbacks and route preflights passed. Smart Menu and Business AI V2 omit response_format and retain strict output validation. Targeted backend qualification remains 42/42. Live application qualification remains pending within milestone 6 of the existing 12-milestone Master Plan. Release evidence: C:\Users\23000\AppData\Local\Temp\VELORA-Groq-Production-Handoff-05fcc665\evidence\Deploy-20261227-005917-611.

### Worker 75 Smart Menu delivery diagnosis

A transport response status is distinct from provider response, validated output and atomic settlement. A post-dispatch authentication error must not be treated as evidence that no result committed. Receipt lookup requires valid authorization.

### Smart Menu secure recovery and preparation terminology

Use Menu Details, No menu photo, Prepare, Prepare Menu, Ready to prepare, Confirm & Prepare and ingredient quantity wording for registered workspace menus. Preserve shared recipe wording and layout dimensions. A post-dispatch authentication error retains the ticket for authorized status-only receipt recovery.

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


Requirements:
Post-dispatch HTTP 401 must not trigger generation replay.
Authorized status-only recovery must preserve original
result identity and prevent additional quota consumption.
Registered-menu preparation terminology must not alter
stock calculation, permissions or component dimensions.

ROLLBACK:
- Implementation backup: C:\Users\23000\AppData\Local\Temp\VELORA-SmartMenu-Recovery-20261227-011201-215
- Release preparation backup: C:\Users\23000\AppData\Local\Temp\VELORA-Consolidated-Release-20261227-012610-940
- Restore only the relevant verified scope.
- Never force-push or rewrite published history.

For the qualified release candidate, authenticated status-only recovery uses the original ticket and does not dispatch generation or settle additional quota. Final account authorization, workspace isolation and receipt ownership continue to apply. Live verification remains pending.

Required release artifact metadata is `com.example.velora` version `1.0.0+45`, built with the existing production endpoint configuration and signer. Technical artifact checks and physical acceptance are separate. The latter is deferred.

Smart Menu stores requirements per serving. The configured batch yield scales requirements for readiness and preparation. Insufficient inventory does not shrink the required amounts. Missing or ambiguous identities remain subject to Owner review. The authored Chicken Toast fixture checks 2 pcs bread, 100 g chicken and 20 g lettuce per serving with mocked output.

Selected unresolved rows require linking. Deselected rows are omitted on save. Empty selection is invalid. Derive batch shortages from verified usable stock and preserve unknown stock.

Owner subsets must be nonempty canonical ingredient selections from the current registered menu and use its configured yield. The server validates stock and deductions. The cost shown is an estimate from verified Owner rates, and unknown rates remain unknown.

Forecasts require 14 observed days and a latest observation within seven days. Exclude unfinished today and validated reversals, and leave missing dates unfilled. Groq selects valid references only. Revenue and cost estimates do not establish actual profit.

Preserve exact and reviewed bilingual ingredient matching, no fuzzy substitution, expired-stock exclusion, and near-expiry preference only for exact ties among eligible batch-ready Prepare recommendations. Business AI accepts verified references only.

The quota is a maximum of 20 committed successes in a server-timed fixed 24-hour window anchored at first success. Smart Menu and the promotion purpose used by Business AI V2 share it with retained recipe routes. A separate Malaysia-day cap of 20 admitted provider attempts and issuance fences can block generation before the success counter is exhausted. Status-only recovery does not charge another success.

Run the two gated cases serially with at most one provider attempt each. Verify actual identity, eligible stock, receipt and quota state before each dispatch. BA01 also requires authoritative historical-sales coverage.

Fresh live AI evaluation and comparative optimization are deferred. Preserve the pinned SM01 and BA01 inputs, authored ground truth, frozen configuration and approved protocol.

Proposed workbook joins use stable ingredient and menu source IDs and per-serving decimal quantities. Sales require stable source transaction IDs, ISO business dates, positive units and exact MYR amounts. Duplicate unchanged rows skip, changed identities conflict, and absent rows never delete. Existing menu categoryId remains food or beverage until a workspace-owned category contract is approved.

Proposed XLSX limits are 1 MiB compressed, 8 MiB total expanded, 128 ZIP entries, four supported worksheets, 500 data rows per sheet, 24 columns and 4096 characters per cell. Retain the current 256 KiB CSV preview and 64 KiB Worker envelope. Reject formulas, external relationships, unsafe paths and unsupported structures before decoding.

Use the existing catalog matcher for newly imported menus and preserve existing assignments. Reject invalid photo references and keep the no-photo fallback.

Keep the proposed 1 MiB compressed, 8 MiB expanded, 128 entries, four sheets, 500 data rows per sheet, 24 columns and 4096 characters per cell as provisional caps. Reject formulas, external relationships, macros, unsafe paths and unsupported structure before decoding. Keep 256 KiB CSV and 64 KiB Worker request limits.

Keep 1 MiB compressed, 8 MiB expanded, 128 entries, four worksheets, 500 rows per sheet, 24 columns and 4096 characters per cell as candidate limits. A 90-day sales cohort must be partitioned when row or 64 KiB request bounds would be exceeded. Preserve the reservation guard.

Use workspace-scoped source identity keyed by namespace, kind and external ID. Compare immutable normalized import fingerprints, not current operational stock. ADD absent keys, SKIP identical, REVIEW changed, CONFLICT ambiguous, and KEEP omitted records.

Durable dataset identity must bind workspace, source namespace, kind and external ID with immutable normalized content. Current receipt IDs also bind the whole manifest and cannot substitute for durable row identity across workbook revisions. Preserve historical period reservations until a compatible extension is qualified.

Use a stable lowercase source namespace and explicit external IDs. New keys add, identical keys reuse the canonical record, changed fingerprints need review, and omitted records stay. Conflicting or invalid bindings fail closed. Stock and image changes on the live record do not redefine source content.

Retain the candidate XLSX limits. Verify relationship targets for every part, complete typed cell and catalog-reference validation, and reject a whole workbook before writes if its sales section cannot fit the existing envelope.

Historical batches retain the same exact source and inclusive period and are bounded by the 500-row and 64 KiB encoded limits. Planning does not create or extend a reservation. Mixed payloads must fail closed until the admission contract is qualified.

Preserve the 20-success fixed 24-hour workspace window, attempt safeguards, exact units, stock eligibility and selected-only Flexible Prepare contract.

The pilot allows one actual provider attempt per case, serially. Verify Owner, workspace, stock, expiry, quota, attempts, receipt and cache state first. Use original-ticket recovery on uncertainty.

One actual provider attempt per case, serially, after separate live approval. Screenshots establish visible UI state; use backend evidence for receipts, attempt counts and settlement.

Record the actual validated output, receipt, terminal result, quota delta, application response time and provider transport duration for each approved pilot case. Evaluate matching coverage separately from culinary accuracy and calculate batch readiness from validated output and current eligible stock.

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

Count workspace provider-attempt headroom from the Malaysia-day budget. A charged or reserved slot is distinct from an observed provider request. Preserve original-ticket recovery and verify historical month coverage from receipts tied to the canonical workspace.

Unexpired issued tickets without receipts are the only resumable Smart Menu tickets. Completed successful receipts stay available until retention expires. The approved pilot recovery requires exact original-ticket correlation, verified dispatch prevention and zero additional provider attempts or success usage.

The approved single-tap protocol waives exact pre-tap ticket identity. It requires an unchanged pending draft, Owner session and recovery button, a full five-minute window without AI actions, fresh zero-resumable-ticket evidence, captured counters and available telemetry. Count any observed lifecycle separately from a fresh baseline.

A Business AI baseline requires complete receipt-backed coverage of the approved evaluation dataset and separate dispatch approval. Score actual generated advice against verified sales, deterministic forecast, inventory and costs. Preserve the distinction between estimated preparation margin and actual profit.

Freeze the baseline prompt, model and evaluation inputs before optimization. Compare equivalent verified cases with the existing independent rubric and separate inventory matching coverage from culinary accuracy. Check Business AI advice against deterministic sales, forecast, stock and estimated costs. Report provider transport and end-to-end application time separately, with receipt and quota evidence. Comparative improvement requires actual matched results.

Mixed-workbook preflight must make no writes and validate Owner scope, the complete dependency graph, stable identities, exact units and prices, historical period and source, merge decisions and encoded limits before execution. Retain the 64 KiB request ceiling. Oversized graphs stay blocked pending an approved bounded admission contract. Existing child writes revalidate mutable conditions and use original receipts for uncertain dispatch.

Mixed preflight validates the complete graph without writes, including canonical scope, durable identity fingerprints, compatible units and prices, and historical reservation and receipt integrity. Within 64 KiB, bound the mixed graph to 100 total rows and 100 distinct canonical references. REVIEW blocks execution and absent records remain unchanged. Existing row transactions are atomic individually. Resume only children with no prior mutation dispatch and reconcile sent children through their original receipts.

The proposed capacity contract caps the complete graph at 210 combined rows, 120 catalog rows, 90 historical sales rows and 120 canonical references. Preserve the 64 KiB encoded envelope, whole-graph preflight before dispatch, Owner scope, per-row atomic revalidation and receipt-only recovery. Reject oversized input as one graph. Do not use separate admissions to divide dependencies.

Use the independent synthetic Moka Cafe workbook for this reference scenario, with 70 ingredients, 50 menus, 228 links and 445 sale rows covering 90 completed calendar days. Ingredient categories use the six existing labels. Menu groups are planning metadata mapped to food or beverage. Relationships are per serving, prices are MYR and sales remain ledger-only. The workbook does not change the current or proposed capacity contracts.

Compact admission expands losslessly before validating at most 565 combined rows, 120 catalog rows, 445 sales rows, 228 recipe links and 120 canonical references. Limits include 64 KiB per encoded request or response and 128 KiB decoded graph size. Keep complete graph admission, atomic child writes, original receipt recovery and ADD/SKIP/REVIEW/KEEP. Missing production sales dates remain unobserved; the synthetic workbook closure schedule is evaluation evidence only.

The current Moka reference uses 50 ingredients, 35 menus, 157 per-serving links and 276 synthetic sales rows. Its 90-day window retains 68 full, five reduced and 17 closed days. Preserve 565 combined rows, 120 catalog rows, 445 sales rows, 228 links and 120 canonical references under the 64 KiB request ceiling and 100-document batch limit.

XLSX input allows up to 1 MiB compressed, 8 MiB expanded, 128 ZIP entries, four worksheets, 500 data rows per worksheet, 24 columns and 4,096 characters per cell. Support Ingredients alone, Menus with Menu Ingredients, Sales History alone, and valid combinations with catalog and sales. Preserve textual source IDs including leading zeros, quantity and date semantics, and exact MYR cents. References outside the workbook must resolve to explicit canonical IDs in the active workspace. Reject invalid or empty combinations, formulas, duplicate package parts, external relationships, executable and embedded content and unsupported cell types. Preserve 565 combined rows, 120 catalog rows, 445 sales rows, 228 links, 120 canonical references, the 64 KiB wire ceiling and 100-document Firestore batches. ADD creates new source identities, SKIP reuses verified identical records, REVIEW blocks changed records and KEEP preserves omitted records. Historical sales leave stock unchanged.

Production XLSX Export requires complete verified-Owner reads for the active workspace and Malaysia calendar dates for All Time, This Month, Last Month and Custom. Before implementation, approve how the workbook preserves canonical and original source identities, current and initial quantities, archived status, and original sales and reversals. The existing import contract cannot represent these fields or accept an empty declared Sales History sheet. Legacy source IDs require verified provenance for direct re-import. Export size and import eligibility must be reported separately.

The V2 export uses four sheets with a common workspace and Malaysia date range marker. Current stock is distinct from verified original import values and fingerprints. Archived rows and linked reversals are retained with their original identities and available reasons. Unknown original identifiers remain blank and explicitly reporting-only. Read-only V2 verification in the same workspace reports SKIP, REVIEW and KEEP without restoring, creating, overwriting, deleting or deducting stock. New verified identities continue through the existing ADD flow for CSV and unversioned XLSX. A complete workbook that exceeds the qualified worksheet or package limits fails before file save.
<!-- END VELORA-SM01-CANDIDATE-BINDING -->


### Unified Dataset Interface Refinement - 2026-12-28

Owner menu options use Archived Menus and contextual Active Menus, with one Import Dataset, Download Dataset and Import History entry each. Pending-operation recovery must remain accessible until equivalent automatic or contextual recovery is verified.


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
Android UI/UX acceptance requires a qualified release APK and manual smartphone/tablet verification.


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
Recovery access remains available for unresolved or uncertain journal states.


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
Preserve original recovery identities and fail-safe visibility. Live AI evaluation requires genuine measured evidence.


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

Each controlled case requires a frozen Worker, exact request, locale, ground truth, authenticated Owner context and current quota, cache, ticket and telemetry evidence. Report matching precision, recall and F1 only against valid ground truth. Record culinary and naming review, factual grounding, recommendation actionability, validation and receipt outcomes. Separate provider latency from end-to-end latency and fresh generation from cache or receipt recovery. Report comparable sample sizes and keep unmeasured metrics blank.

### Android Insights availability repair

A feature-enabled REAL Android APK must include the Business Insights read and existing Workspace Menu and Dataset paths across all shipped ABIs. Retain the existing authority checks and the unavailable state for real session or read failures. The packaging repair changes no data, AI or UI contracts.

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

The controlled BA01 case requires receipt-backed reporting-month observations qualified against canonical menu identities, distinct from a complete query over a partial imported ledger. Mark unverified original transactions unknown. Evaluate both cases in their pinned English locale. Metrics require a fresh controlled attempt and independent review where the rubric calls for judgment.

### Smart Menu result delivery repair

An uncertain Smart Menu delivery may trigger one bounded read of the original ticket while the same workspace authorization remains valid. It must omit resumeIssued and preserve unresolved tickets for manual recovery. Completed results receive existing strict validation. Genuine missing or ambiguous inventory remains unresolved for Owner review. Generation and receipt recovery do not register or deduct stock.

## Smart Menu Single-Action Simplification

Smart Menu exposes Find Match in English and Cari Padanan in Malay for generation and pending-result continuation.

Existing internal recovery, busy-state protection, replacement confirmation, missing-ingredient resolution, quantity and unit validation, authorization and secure Save Menu behavior remain required.

No new page, API, dependency, provider or storage contract is introduced.

R2 compiled Find Match and Cari Padanan into all three supported ABIs and retained the existing Insights, Menu and Dataset routes. The Owner approved all eight initial R2 physical checks. Final smartphone and tablet release acceptance and controlled live ingredient accuracy, quantity accuracy, Save Menu and quota verification remain open.

Use deterministic fixture quantities only for contract testing. Keep selected unresolved rows blocking Save Menu. During the controlled live run, verify the original ticket, exact per-serving values, configured yield, one success charge and no inventory deduction on save.

Controlled SM01 measures provider dispatch from one matched dispatch and transport terminal pair and verifies settlement against the original receipt and counter deltas. On ambiguous delivery, stop and observe the original ticket through status only with resumeIssued omitted or false. Keep the existing Chicken Toast at yield 3. Save Menu qualification requires a separate approved case.

The approved SM01 action is one Find Match tap on the original English Chicken Toast draft, for generation only. Record observed response latency from the Owner action to usable result, and measure provider transport separately. Compare actual ingredient links, unresolved rows, units, per-serving quantities and yield with the pinned case and record culinary review separately.

## Milestone 06 consolidated baseline

Use the original approved cases and scoring rules. Report authored Smart Menu fixture accuracy, historical provider events, current live results and independent judgments separately. Compare the seven-day forecast models on identical chronological holdouts, leave unknown observations outside the scored set and withhold MAPE when any scored actual is zero. Keep Naive Forecast evaluation-only. Maintain generation-only SM01 and leave any persistence qualification to a separate approved case.

Forecast selection remains Moving Average versus Linear Regression using chronological one-step validation and MAE then RMSE, with Moving Average winning a full tie. Keep the seven-day Malaysia-date forecast, early-month prior coverage, omission of missing days, zero-quantity ledger rejection, reversal reconciliation and finite nonnegative predictions. Naive Forecast is evaluation-only. The independent seven-day candidate stayed offline. Pending live AI and independent human review remain required under the approved workflow.

Milestone 06 closure requires original SM01 settlement and observed metrics, authoritative BA01 coverage and case eligibility or explicit Owner scope resolution, exact scoring decisions on descriptive overlays, and independent review. Compare SM01 inventory using canonical typed records and document versions. Distinguish BA03 Staff denial and Owner insufficient-data withholding from advisory-quality assessment. Leave reviewer scores blank until independent review.

A reported Android recovery instruction is delivery evidence. Require original-ticket and workspace correlation before assigning a provider outcome, and verify the status-only path before recovery. Keep the registered Chicken Toast and the draft preserved.

Smart Menu exposes only Find Match or Cari Padanan with one loading state. When eligible, observe the original ticket once without resuming issuance and apply a valid committed result to the same draft. Keep unresolved operations guarded and allow same-ticket continuation only on the existing explicit authorized path. Keep unresolved selected ingredients subject to Save Menu validation.

Score post-repair Smart Menu against the same frozen Chicken Toast reference in a distinct evaluation. Separate canonical matching, exact amount and unit comparison, missing-ingredient handling, Android delivery and human culinary judgment. An alternative BA01 requires a distinct case identity, frozen authoritative complete evidence and explicit Owner approval. Preserve the original case findings and withheld data semantics.

SM01-R1 uses the frozen Chicken Toast reference under a distinct evaluation identity. Before any live action, verify the candidate hash, Android preflight, compatible Worker, canonical stock, pending-ticket safety and quota headroom. Require separate live approval. Preserve the original SM01, BA01 coverage gate and independent review. Record direct versus automatically reconciled delivery and keep Save Menu outside this case.

A confirmed same-workspace catalog refresh with the same menu identity, version and state preserves authorized Menu Details and editing. A confirmed absent or changed menu and stale or lost authority disable old interactions. Keep Smart Menu single-action receipt reconciliation, Save Menu validation, permission checks and version fencing.

An Android evaluation artifact requires generated native registration and packaged Firebase Core, Firebase Auth and preferences plugins before startup qualification. Preserve normal Firebase initialization, first-frame rendering and authenticated session restoration. Require device launch evidence before controlled Smart Menu evaluation.

For Build 46 SM01-R1, require a current compatible Worker, verified Android continuity, typed canonical stock, safe ticket state and separate explicit approval for one Find Match. Keep Chicken Toast evaluation generation-only and preserve the registered yield-three menu.

SM01-R1 matching qualification requires the original receipt, verified workspace and canonical stock snapshot for the observed action. The eight-row replay is deterministic fixture evidence. Preserve unresolved ingredient handling, stock integrity, workspace isolation and Save Menu validation.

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

- Smart Menu: menu-first ingredient generation, automatic
  matching, quantity/unit auto-fill and missing-item review.
- Functional acceptance in cafe alip does not replace
  formal evaluation using the frozen VELORA Evaluation dataset.
- Save Menu must preserve required-field validation,
  ingredient resolution and secure persistence.
- Business AI remains Owner-only, advisory and grounded
  in qualified sales and inventory evidence.
- No automatic stock, sales or financial mutation from AI advice.
- Forecast remains based on the verified existing selector.
- Original seven evaluation cases and independent review
  requirements remain mandatory.
- No new functional requirements or cancelled features
  introduced by this checkpoint.

Keep same-workspace navigation during a transient authorization pause while withholding protected live Menu and Insights data and preventing mutations. Genuine workspace or account replacement and membership loss retain their existing authority fences. Keep Save Menu validation. Supplementary SM03 fixtures scored three abstentions for collision, absence and incompatible unit. SM04 fixture matched 150 ml to 0.15 L and withheld the pieces mismatch. Original SM03 and SM04 stay BLOCKED pending exact case evidence.

Reset approval requires exact-ID inventory, an ownership and orphan review, verified restorable backups, a restoration drill, pending-operation reconciliation and separate execution authorization. Preserve required historical recipe readers and all frozen evaluation. Original SM03 and SM04 remain blocked with supplementary evidence preserved. BA01 coverage and independent review remain mandatory. Save Menu remains pending physical qualification.

For a full account and workspace reset, require encrypted recoverable Auth and typed Firestore backups, verified isolated restoration, effective writer freeze, a fresh exact-ID manifest, explicit ownership review and pending operation reconciliation. Preserve original SM01 and SM01-R1 evidence, BA01 historical coverage, original SM03/SM04 requirements, independent review and frozen forecasts.

A final reset requires an effective freeze across Worker, direct Firestore, Auth and operator writers. Refresh and reconcile exact IDs and encrypted backups after the freeze, settle pending operations, and preserve held evaluation dependencies. Never treat a local decrypt check as a restore drill. Keep original SM03, SM04, BA01, live evaluation and independent review open.

A compatible inventory item already in the draft may be explicitly linked to an AI unresolved row without adding a duplicate ingredient or replacing the entered quantity. Each draft ingredient can resolve at most one such row. Existing required fields, unit compatibility, selection, authorization, and Save Menu mutation rules continue to apply.

Closure matrix: EASY physical: confirm current Android workspace, tap time and outcome for SM01 reconciliation, plus Malay match label and BA02 withholding wording; no new call for these observations. MODERATE: exact SM03 and SM04 overlay mapping in offline fixtures; BA03 approved Owner explanation with actual evidence. DIFFICULT: correlate SM01/SM01-R1 receipt, latency and quota against frozen stock; establish BA01 authoritative coverage and menu identities before separate live approval; instrument an eligible cache read and preserve recovery/settlement. EXTERNAL: review the seven frozen cases with actual outputs and untouched score fields. These remain closure gates. Preserve evaluation-dependent accounts/workspaces and receipts from reset until settled or explicitly protected. Save Menu physical acceptance is a separate M10 requirement.

Keep original SM01 and SM01-R1 stock and receipt lineage, BA01 canonical historical evidence and the associated accounts and workspaces on hold. Require portable recovery custody, isolated restore verification, pending-operation reconciliation, effective writer freeze, fresh exact-ID reconciliation and separate destructive approval.

### M10 final Firebase reset gates

Reset scope must exclude all held or unresolved records, seven invitation security counters, shared catalogs, Firebase configuration and infrastructure. A writer freeze must cover direct clients, Worker mutations, Auth sign-ups and administrative writers. Refresh the exact-ID manifest under that freeze. Once separately approved, delete version-matched descendants before parents and Auth after dependent records. Stop on drift or interruption, retain the freeze, and reconcile the exact residual scope before resuming.

Approval of the cleanup objective authorizes no deletion on its own. The final exact-ID scope requires current ownership and version verification under an approved writer freeze, evidence and pending-operation exclusions, portable and rehearsed recovery, and separate destructive approval. This batch permits access only to `velora-73222`.

### M10 Workspace-Only Cleanup

Keep Auth identities, user profiles, profile avatars, user-level AI quota, seven security counters, shared catalogs and infrastructure. Exclude workspace evidence holds, unresolved operation dependencies and records lacking verified workspace linkage. Restore any authorized rollback from the verified typed workspace snapshot through the separately approved recovery plan.

### M10 Selective Cleanup — Retain cafe alip

Keep cafe alip at its original workspace ID with all required Owner and Staff relationships, data, quota and recovery records. Exact-match protection must be rechecked under the approved freeze. Account deletion is eligible only after current proof of no retained dependency and no unresolved hold. Stop on drift, overlap or partial failure.

### M10 Selective Cleanup Phase 1

For this Phase 1 only, the Owner waives portable custody and isolated restore rehearsal. Existing encrypted recovery is locally verified and has no demonstrated portable or isolated restore path. Reconcile changed eligible records against the retained backup after establishing the freeze. No deletion is authorized before approval of the final refreshed scope.

### M10 Temporary Freeze Control Preflight

Temporary freeze controls must preserve exact original settings and verify all client, Worker, Auth and privileged writers, including in-flight work. If the freeze cannot be established within the approved controls, stop before scope approval. If a future freeze fails before deletion, restore exact settings and verify readback. If deletion is partial, keep the freeze until the exact ledger is reconciled.

### M10 Approved Maintenance Downtime

A freeze verification must cover already accepted operations as well as newly submitted calls. Keep the existing encrypted backup and the approved portability and rehearsal waiver. Refresh the exact-ID scope only after verified coverage and request separate destructive approval afterwards.

### M09 current development sequence

M09 replacement scope is the existing inventory and recipe catalog manifests, attribution and photo directories. Keep canonical IDs, title and alias resolution, asset paths, sizing, rounded corners, borders and fallbacks. Use approved photographs with verified redistribution rights and required attribution. Automated Firebase cleanup is cancelled. Preserve historical records, encrypted backups and frozen evaluation evidence for Owner-managed cleanup outside the active development roadmap.

### M08 Dataset Import Compatibility

Keep the current workbook package allowlist, canonical columns, source identity, reference, date and quantity checks. Sales History uses the existing validated historical period and receipt-backed import flow. Legacy sheets, table parts and missing semantic fields require deliberate migration with verified values. Preserve duplicate prevention, workspace authorization and SQLite recovery.

### M08 Dataset Portability and Import Reliability

Portable CSV and unbound XLSX may be imported independently by authorized Owners using destination-local identifiers and deduplication. A versioned export remains workspace-bound and is rejected as a create plan. Before historical sales registration, show the destination, source, period and count and require explicit confirmation. Preserve workbook security, reference validation, exact finance, authorization and receipt-backed recovery.

### Historical M09 image requirements before R6B

Use exact catalog matches and existing placeholders. Menu photos are optional and no manual default selection is required. Preserve photo sizing, clipping, borders and fallback. Custom photos require destination cafe/menu ownership, current Owner mutation authority, authorized member reads, validated content, and atomic publication and recovery of the versioned reference. Portable imports carry catalog defaults only.

### M09 Completion and Build 48 Provenance

New ingredient registration and the Menu Editor provide automatic catalog images without a manual default picker. Unknown ingredients and menus use existing placeholders, and a missing image cannot prevent saving a valid menu. Existing Edit Item photo controls retain their behavior. Release provenance requires stable tracked source through compilation and verification.


<!-- VELORA-B48-R2-CHECKPOINT-20261228 -->
## M09 Image Requirements and Build 48 R2 Scope

Build 48 R2 requirements:

- Automatic ingredient image matching.
- Automatic image matching during Smart Menu ingredient registration.
- No manual photo picker in Add Item registration.
- Existing Edit Item photo controls retained.
- Automatic default menu images.
- Existing placeholder for unmatched menu names.
- Photo optional for otherwise valid menu saves.
- Portable dataset imports use destination-scoped records and automatic catalog defaults.
- Existing workspace-bound export protection remains enforced.

Deferred and unimplemented requirements:

- Owner custom menu photo upload.
- Owner custom menu photo replacement.
- Owner custom menu photo removal.
- Authorized shared private custom image viewing.
- Secure versioned custom image publication and recovery.

These deferred requirements depend on an approved private workspace-scoped storage architecture.

Preserve all existing Dashboard, Inventory/Menu navigation, Smart Menu, Business Insights, Business AI, forecasting, sales, Owner/Staff security, English/Malay, Light/Dark Mode and responsive Android functionality.

Build 48 R2 is the current technically verified test candidate. Physical acceptance is required before final functionality approval.

No iOS or Web release scope is introduced.
<!-- END-VELORA-B48-R2-CHECKPOINT-20261228 -->

### M08B Dataset Import Simplification

An Owner selects a CSV or XLSX file, reviews validated records and confirms import into the active workspace. A workbook may provide Ingredients, Menus, Menu Ingredients and Sales History using supported sheet and column names. Re-selecting the byte-identical portable file derives the same source identity and uses the existing destination-specific duplicate and receipt rules. Cross-workspace references remain restricted to the destination and valid workbook-local links. Require actual quantities, expiry dates and applicable price basis. Leave omitted optional costs absent and never create sales rows from missing data. Historical sales leave stock unchanged.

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

#### Evaluation requirements

Adopt SM03-R and SM04-R under the approved revised evaluation
scope. Retain original case definitions as historical records.
Report exact links, quantities, abstentions and subjective
assessment separately. Do not combine unrelated fixtures
into an unsupported aggregate score.
No functional requirement has been removed or weakened.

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

#### Business AI evaluation requirements

Retain the distinction between offline synthetic
qualification, live production evidence and independent
subjective assessment.

Preserve BA01 original case definition and deferred status.
Retain BA02 and BA03 deterministic results and consolidate
remaining explanation assessment.

No unsupported financial, demand or sales claims.
No weakening of workspace isolation or Owner/Staff
authorization. No functional requirement is removed.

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

#### Reliability and comparative evaluation requirements

Preserve deterministic reliability controls and verified
historical results.

Separate offline matching accuracy, forecast metrics,
historical production telemetry and live measurements.

Report unavailable or deferred measurements explicitly.
Do not claim cache savings, latency improvement, provider
cost reduction or independent reviewer agreement without
supporting evidence.

No AI functionality, security requirement or approved
system capability is removed or weakened.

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

Receipt recovery must preserve committed records and prevent duplicate mutations.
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

Acceptance requirements:
1. Ingredients retain existing automatic images.
2. Registered Menu without custom photo shows placeholder.
3. Owner can upload, replace and remove Menu photo.
4. Staff can view but cannot mutate Menu photo.
5. Menu can be saved without a photo.
6. Failed photo changes preserve confirmed prior state.
7. Cross-workspace and stale-authority access is rejected.
8. Dataset import and Smart Menu remain functional.
9. Existing AI recipe photo consumers remain unchanged.
10. No billing activation or new storage provider.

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

### M09-R6B registered Menu photo requirements

Registered Menus show the confirmed Owner photo when present and the
existing neutral placeholder otherwise. Upload, replacement and removal
operate after Menu registration. Save Menu and dataset registration accept
Menus with no photo. The existing Grid, Details, Editor and preparation sheet
share the same photo policy, and Staff have view-only access to active Menu photos.
Build 52 and REAL Worker 78 are the release candidates for confirming this
contract on Android smartphones and tablets. Device acceptance remains pending.
Private image content and references are excluded from portable datasets.
Historical bundled catalog IDs remain readable for legacy compatibility.

English and Malay feedback covers loading, confirmed changes and failures.
A failed photo change preserves the last confirmed photo. An uncertain
outcome requires explicit receipt reconciliation before another photo
mutation. Workspace membership, expected Menu and photo versions, the
existing account checks and strict thumbnail validation apply. Stock,
ingredients, price, quota and existing operational receipts remain
independent of photos. Ingredient catalog images, Edit Item controls and
AI recipe catalog images remain supported.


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

**Requirements acceptance:** Smartphone checks passed for launch,
workspace access, Dashboard, navigation, Inventory, Menu, ingredient
images, Edit Item controls, preparation, Cook Now, optional custom
Menu photos, Owner and Staff photo permissions, dataset recovery,
Smart Menu, Business Insights, Business AI, English, Malay, Light Mode,
Dark Mode and responsive layout. Tablet requirements remain pending.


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

**Acceptance baseline:** All 34 smartphone checks and all 34 tablet
checks are user-confirmed passed. Android smartphone and tablet
requirements are accepted. Preserve approved requirements and existing
scope exclusions. Research evaluation requirements remain distinct
from functional acceptance.
