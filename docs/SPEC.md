# VELORA product specification

**Project title:** AI Smart Inventory Management Mobile Application for F&B Businesses.

VELORA is an inventory and AI recipe recommendation mobile application for independent F&B businesses and authorized Staff. Android smartphones are the primary platform. Android tablets are an approved supported target with physical acceptance pending. iOS is cancelled. Web is excluded from FYP deliverables. Chrome is for internal development preview and testing only. See [Roadmap](ROADMAP.md), [Project Status](PROJECT_STATUS.md) and [Architecture](ARCHITECTURE.md).

## Implemented workflows

| Area | Functional requirements |
| --- | --- |
| Account | Provide Splash, registration, login, individual accounts, email verification and password reset. Resolve Owner or Staff access through verified business membership. An Owner accesses their canonical workspace without a mandatory email verification step; Staff must verify the email bound to the invitation. |
| Business setup | Display the F&B category as **Workspace** and the individual name as **Business Name**. Give each independent business a private scope and allow multiple Owners to create separate businesses in the same category. Each account has one active business membership. Multi-branch management and category-wide sharing are outside scope. |
| Dashboard and inventory | Display a business-scoped summary, recent activity, low-stock and expiry indicators. Allow active verified Owners and Staff to add, edit, archive and restore items, perform Stock In and Stock Out, and inspect Stock History and Activity History. Support search, filters and sorting. |
| Profile and settings | Display account and current business information. Allow personal profile management and Owner-defined business preferences during setup. |
| Team Management | Display verified members and pending invitations. An Owner enters one Staff email address and selects **Send Invitation**. The confirmed issue clears the field so the Owner can invite another Staff member immediately. Each invite has an independent 24-hour credential, verified recipient binding and single-use redemption. Enforce one active invitation per email and business. |
| Invitation lifecycle | Attempt Brevo transactional email after confirmed issuance. Distinguish issuance, provider acceptance, inbox delivery and redemption. Offer private manual sharing if sending fails, is unavailable or is uncertain. Pending invitations expose **Revoke** and active Staff expose **Remove**. Staff join through their own verified accounts and gain ordinary inventory access. Removal ends protected access. |
| Limited Offline Mode and recovery | Show previously confirmed data for the verified session, an offline indicator and the last data sync when available. Require online verification at cold start and before protected mutations. Revalidate membership on reconnect and reconcile uncertain operations by their original journal records without automatic mutation replay. |
| Presentation | Use the locked cinnamon design, Plus Jakarta Sans, Light and Dark Mode, and English and Bahasa Melayu on responsive smartphone and tablet layouts. |

The nine categories are Café, Restaurant, Bakery, Beverage Shop, Catering, Food Stall / Kiosk, Food Truck, Cloud Kitchen and Other F&B Business.

Each business has private membership, inventory, history, recipe context and settings. Protected reads and operations follow canonical Owner/Staff membership. Owner-only actions include issuing and revoking invitations and removing Staff.

## Discover, recipes and alerts

- **Discover AI.** Authorized members can request up to one, two or three recipes with Groq `openai/gpt-oss-20b`. Recommendations use scoped, expiry-aware stock context, structured validation, Smart Cache, recipe history and local photo matching. Integrated Restock Suggestions do not mutate stock.
- **Shared Saved Recipes.** Members can view, search and explicitly save to the shared compact list. Owners control archive and restore. A shared Recipe Details presentation opens generated and saved results.
- **Cook Now.** The single bottom sheet shows servings, ingredients and available stock. Qualified confirmation deducts valid, available ingredients atomically, with an audit trail and journal recovery. Legacy recipes with invalid structured data remain viewable and ineligible for deduction.
- **Alerts.** The foreground Alerts sheet shows stock and expiry notices. Background push delivery remains unverified.
- **Limited Offline Mode.** Previously confirmed data is read-only. SQLite journals protect pending operations; Cloud Firestore holds authoritative inventory. Automatic reconciliation checks the original outcome after authority returns. The dedicated manual Inventory Recovery sheet has been removed.

V23-B preserves familiar Malay and recognizable international dish names across both locales. Request the selected language for descriptions, instructions and missing ingredient names. Verified catalog labels use the existing locale-aware ingredient renderer. Preserve custom inventory labels and canonical identities. New localized generation declares one serving or one individual beverage. Owners and Staff share 20 admitted attempts per workspace, resetting at 00:00 Malaysia time. Eligible cache reuse and receipt recovery spend zero additional attempts. Changes use the existing pages, services, tests and asset catalog. Persistent previews expire after 12 hours. The existing catalog and neutral photo fallback remain in use. A rollback candidate must preserve the shared Malaysia-day quota and receipt handling. V23-D1 verified locally that the legacy 30-attempt UTC policy cannot enforce this contract. V23-D2 preserves these requirements in the local rollback candidate. Only locale-less provider yield wording reverts. V23-D3 verified the shared quota and receipt integration on both versions offline. Deploy the compatible Worker before releasing the locale-sending APK. V23-F verified the existing Worker configuration. Inactive candidate upload remains blocked pending authorized live quota and receipt verification. V23-F1 requires a verified admission barrier and original-ticket recovery across cutover. V23-F2 manual evidence and V23-F3 local tests establish a historical snapshot and local barrier behavior. Production activation requires authorized operator control of the project-wide barrier and fresh verification after closure. V23-I implements the AI-only transactional admission decision locally. V23-K verified the setter through an isolated adapter fixture. A supported, authorized production Firestore transaction path remains pending. Complex cutover is deferred. The previous V23-L tooling approval is superseded. Google Cloud CLI installation, Google ADC setup and additional Firestore SDK operator tooling are canceled and excluded from approved requirements. They were neither installed nor used during V23 simplified finalization. Keep existing admission safeguards and require backend compatibility before any APK rebuild. Exact photo aliases support paired quotation marks and unmatched titles retain the neutral fallback. Existing protected non-AI routes, cache and recovery retain their contracts. Existing authorized recovery, cache reuse and non-AI routes must remain available. The scoped cleanup removed an unreferenced Dashboard style helper. Approved design, routes, functionality and recovery behavior are locked. Production AI acceptance is deferred. The current production Worker metadata matches the prior deployment. V23 locale, one-serving output and Malaysia-day quota require compatible backend evidence before a V23 APK. Cutover, physical acceptance and final release remain on hold. Any opening-day quota reduction or closure requires separate approval. See the [architecture](ARCHITECTURE.md) for the current accounting and [roadmap](ROADMAP.md) for future milestones.


Prioritize production completion, final APK, physical acceptance and handover before resuming FYP Report Writing. The report remains open. APK work remains gated by backend compatibility.

## Non-functional requirements

Permanent FULL LOCK applies to approved UI/UX, functionality and architecture. Preserve layouts, themes, locales, navigation, animation, security, permissions and data integrity. Final system verification used existing local tests and left source, configuration and screenshot references unchanged. Release acceptance still requires separately authorized production and physical verification.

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
