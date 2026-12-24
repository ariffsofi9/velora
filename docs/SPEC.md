## V39 - Unified Workspace Menu decision

APPROVED CURRENT SCOPE

- REMOVE standalone Saved Recipes UI and Save Recipe action.
- REPLACE Save Recipe with Owner-only Add to Menu.
- CANCEL Saved Recipe matching as Smart Menu prerequisite.
- REMOVE unused findActiveMenuRecipe foundation.
- KEEP Workspace Menu as the registered business menu store.
- KEEP manual menu creation and Groq Smart Menu Find Match.
- KEEP generated recipe details and instructions.
- KEEP shared Cook Now, quota, Smart Cache and recovery.
- KEEP existing Smart Menu provider and quota foundations.
- ADD AI suggestion transfer into the existing Menu Editor.
- Owner must review ingredients, quantities and selling price.
- No automatic save, stock deduction or additional AI call
  when transferring an existing suggestion.
- Preserve existing menu references and historical receipts.
- No Firebase data deletion or production deployment approved.
- Retire remaining Saved Recipes source only after confirming
  that no required consumers remain.
- Supersedes earlier Saved Recipe-first matching decisions.

STATUS: Local V39 Smart Menu backend lifecycle and HTTP route implemented; targeted lifecycle, quota, provider and application tests passed on the local repository. Not deployed. GitHub application source and accepted APK remain V38. Standalone Saved Recipes UI removal, Add to Menu and Smart Menu client integration remain pending.
Documentation policy: reconcile existing sections after verified changes; documentation-only commits may be pushed automatically. Application source requires physical acceptance before synchronization.

## Approved V39 Smart Menu Setup

- MODIFY: Find Match uses Groq ingredient suggestions for the selected menu; Saved Recipe-first matching is superseded.
- KEEP: Existing catalog photo matching and manual setup.
- ADD: Ingredient-only AI fallback for a specific menu name.
- KEEP: Exact inventory IDs, units, positive quantities,
  supported precision and existing workspace isolation.
- REUSE: Existing AI transport, authorization, quota,
  provider configuration and receipt recovery.
- QUOTA: Saved Recipe reuse consumes no generation quota.
  Successful Groq setup shares the existing workspace
  limit of 20 successful generations per fixed 24-hour window.
- MODIFY: Menu registration is independent of current stock
  readiness. Existing inventory references must remain valid.
- KEEP: Cook Now requires sufficient eligible stock and
  preserves atomic stock deduction and recovery.
- AI: Suggest ingredients and quantities per serving.
  Missing ingredients must be explicitly identified.
  Never invent inventory IDs or silently omit essential items.
- DETERMINISTIC: Saved Recipe matching, exact ID mapping,
  unit validation, quantity validation and readiness.
- REVIEW: Owner must review suggestions and confirm Save Menu.
  No automatic inventory creation, menu save, price change
  or stock deduction.
- CANCEL: Instructions generation and storage for registered
  Workspace Menu. Generated and Saved Recipe instructions stay.
- LOCK: All unrelated approved UI/UX and functionality.
- KEEP: Existing Groq-only architecture.
- No new provider, dependency, page or infrastructure approved.

### Implementation checkpoint

- APPROVED: Smart Menu Setup design and business rules.
- IMPLEMENTED LOCALLY: Previous V39 menu presentation,
  catalog name auto-fill and registered Menu tab removal.
- PENDING: Saved Recipe matching integration, ingredient-only
  Groq fallback, shared quota completion and recovery,
  common Inventory header and dedicated regression tests.
- PENDING: Ingredient Cost, Menu Costing, Dataset Import,
  forecasting training and Profit Optimization.
- No production deployment, Firebase mutation or APK rebuild.

## Approved Business-Centric AI Master Plan

### Product direction

- REPLACE: Recipe-centric primary direction with
  business-centric inventory and decision support.
- ADD: Ingredient Cost, Menu Costing, Profit Optimization,
  AI Model Training and Evaluation.
- KEEP: Existing recipe generation, Saved Recipes, inventory,
  sales, Business Insights, alerts and Cook Now.
- LOCK: All unrelated approved UI/UX and functionality.

### Workspace Menu scope

- CANCEL: Cooking Instructions for registered Workspace Menu.
- CANCEL: Proposed Menu Instructions editor, optional backend
  field, persistence contract and AI instruction generation.
- REMOVE: Registered Menu preparation tabs; implemented locally.
- KEEP: Instructions for AI Generated Recipe and Saved Recipes.
- MODIFY: Smart Menu Setup focuses on ingredient matching,
  suggested quantities and exact inventory units per serving.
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

1. Complete V39 Workspace Menu presentation and smart setup.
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

### Current checkpoint

- V38: Physically accepted, FULL LOCK, GitHub synchronized.
- V39 presentation: Implemented locally; 60 tests passed.
- V39 pending: Common page header, smart ingredient setup
  and dedicated new-feature tests.
- Registered Menu Instructions implementation cancelled
  before any verified implementation.
- Costing, profit optimization and model training approved
  but not yet implemented or evaluated.
- Moka Cafe synthetic dataset must be clearly labelled.
- Synthetic evaluation does not establish real-world accuracy.
- Production deployment and V39 APK remain on hold.

<!-- VELORA-V38-ACCEPTED BEGIN -->
## V38 accepted checkpoint

APPROVED / LOCKED: Inventory Ingredients and Menu tabs, Owner Menu management, Staff authorized viewing, Business Insights, Sales and Cook Now.

Cook Now deducts ingredients. Record Sale does not deduct them again. Preserve role authorization, workspace isolation, atomic mutations and recovery.

Future refinements are restricted to explicitly approved components. Dataset Import remains approved scope but is not implemented.

<!-- VELORA-V38-ACCEPTED END -->

# VELORA product specification
## Current checkpoint — 25 December 2026

V36 is physically accepted and locked. V37 development is active; no V37 APK or production acceptance is established. Local changes await GitHub synchronization. The latest explicit decisions supersede historical records. See [PROGRESS.md](../PROGRESS.md) for evidence and [TASKS.md](../TASKS.md) for remaining work.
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

Inventory item lifecycle is distinct from Menu Active/Inactive terminology. Menu management is Owner-only; Staff may view and prepare authorized active menus. Existing Saved Recipe permissions remain governed by the qualified role contract, not an Owner-only assumption.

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

## V39 - Menu presentation recovery

- APPROVED: Scoped Workspace Menu presentation and smart setup.
- MODIFY: Segmented tabs, Active/Inactive contrast, compact menu
  metadata, serving labels and menu action hierarchy.
- ADD: Verified catalog-title auto-fill for empty menu names.
- KEEP: Existing non-empty menu names, manual editing, menu
  lifecycle, authorization, inventory and Cook Now functionality.
- VERIFIED: Scoped analysis and existing targeted regression tests.
- PENDING: Common page header placement, dedicated new-feature
  tests and smart ingredient setup.
- CANCELLED: Optional registered Menu instructions contract.
- HOLD: Backend deployment, V39 APK and physical acceptance.
- BASELINE: Accepted V38 commit c191a0a9667da0c9fa6dc15dc63c53b3d55858b2.

### V39 - Registered Menu Instructions removal

- REMOVE: Ingredients/Instructions tab presentation from
  registered Menu Preparation.
- MODIFY: Registered Menu Preparation always displays
  ingredient content directly.
- CANCEL: Registered Menu Instructions editor, storage,
  schema and AI instruction generation.
- KEEP: Shared Instructions implementation for generated
  and saved recipes.
- KEEP: Existing readiness, serving calculation, inventory
  validation, Cook Now and stock deduction.
- VERIFIED: Scoped analysis and existing Cook Now tests.
- PENDING: Dedicated presentation tests, common page header
  and smart ingredient setup.
- No backend deployment, Firebase mutation or APK rebuild.

### V39 - Saved Recipe matching foundation

- ADD: Read-only exact-title matching in the existing
  WorkspaceSavedRecipeRepository.
- KEEP: Active recipe filtering, workspace authority,
  pagination and existing session validation.
- Matching ignores case and repeated whitespace.
- Multiple matches or incomplete search coverage are
  reported as unresolved, not silently selected.
- No AI provider call, quota consumption or mutation.
- Repository analysis and existing repository regression
  passed locally.
- PENDING: Dedicated matching tests, Menu Editor wiring,
  Groq fallback, shared quota recovery and physical acceptance.
- No backend deployment or APK rebuild.

### V39 - Smart Menu shared quota foundation

- ADD: Owner-only smart-menu ticket purpose.
- REUSE: Existing workspace attempt budget, fixed 24-hour
  success window, authority, fence and receipt infrastructure.
- MERGE: Promotion and Smart Menu atomic result settlement
  through one internal implementation.
- KEEP: Existing Promotion API, receipt field and recipe
  generation behavior.
- ADD: Separate Smart Menu receipt result and status recovery.
- KEEP: Invalid output does not consume successful quota.
- KEEP: Successful replay does not charge a second time.
- Local quota qualification and Groq regression passed.
- PENDING: Trusted inventory validation, targeted Groq
  generation, HTTP/client integration and Menu Editor wiring.
- No live provider call, Firebase mutation, deployment or APK.

### V39 - Smart Menu Groq provider foundation

- ADD: Target-menu ingredient-only Groq generation.
- REUSE: Existing structured provider request, timeout,
  bounded response and secret protection.
- MERGE: Promotion and Smart Menu transport implementation
  while preserving separate prompts and result validators.
- KEEP: Exact inventory identity, unit and quantity validation.
- Smart Menu configuration does not require sufficient stock.
- Missing ingredients remain explicit names without invented IDs.
- No instructions, automatic menu save or stock deduction.
- Provider tests and existing Groq regression passed locally.
- PENDING: Authoritative active-inventory adapter, ticket lifecycle,
  HTTP/client wiring, Saved Recipe integration and physical acceptance.
- No live provider request, Firebase mutation, deployment or APK.
