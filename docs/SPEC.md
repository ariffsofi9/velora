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

Historical checkpoint (superseded): V38 was FULL LOCKED when V39 local development began. See the current V40 checkpoint above.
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
