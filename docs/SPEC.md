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
- Registered Menu uses linked ingredients, batch yield, stored catalog photoId, live readiness and maximum servings. Cook Now uses confirmed portions and atomic deduction; no automatic revenue. Record Sale does not deduct stock again.
- Shared Recipe Details, Groq generation, existing Smart Cache and photo catalog retained. Fixed 24-hour successful-generation allowance of 20 per workspace, separate provider safeguards; final integrated qualification remains pending.
- Business Insights V36 locked; deterministic seven-day demand forecasting implemented locally with Moving Average, Linear Regression, chronological evaluation, MAE/RMSE/applicable MAPE and insufficient-data handling.
- Business-First Discover AI: Prepare, Promote, Restock and existing Explore New Recipes; trusted business context and integrated presentation pending. Near-expiry prioritization cancelled as strategy; source/production removal pending. Keep expiry safety and expired ingredient exclusion.
- Dataset Import approved by project owner, not supervisor approval: Excel/CSV inventory and Menu, proposed standard template, validation, preview, duplicate detection and confirmation. Manual Add Item/Menu retained. Exact permissions, formats and persistence require design qualification. No live population authorized.
- Custom Gallery upload approved but blocked by secure shared storage. No local path or public URL workaround.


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
- GITHUB: Local acceptance documentation updated; synchronization pending.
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
