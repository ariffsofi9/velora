# VELORA product specification

**Project title:** AI Smart Inventory Management Mobile Application for F&B Businesses.

VELORA serves Owners of independent food and beverage businesses and their authorized inventory Staff. Android smartphones, Android tablets and HTTPS Web browsers are release targets. iOS is optional and requires separate approval. See the [roadmap](ROADMAP.md) for sequencing, [project status](PROJECT_STATUS.md) for verification and [architecture](ARCHITECTURE.md) for implementation boundaries.

## Implemented workflows

| Area | Functional requirements |
| --- | --- |
| Account | Provide Splash, registration, login, individual accounts, email verification and password reset. Resolve Owner or Staff access through verified business membership. |
| Business setup | Display the F&B category as **Workspace** and the individual name as **Business Name**. Give each independent business a private scope and allow multiple Owners to create separate businesses in the same category. Each account has one active business membership. Multi-branch management and category-wide sharing are outside scope. |
| Dashboard and inventory | Display a business-scoped summary, recent activity, low-stock and expiry indicators. Allow active verified Owners and Staff to add, edit, archive and restore items, perform Stock In and Stock Out, and inspect Stock History and Activity History. Support search, filters and sorting, and retain existing inventory CSV export where supported. |
| Profile and settings | Display account and current business information. Allow personal profile management and Owner-defined business preferences during setup. |
| Team Management | Display verified members and pending invitations. An Owner enters one Staff email address and selects **Send Invitation**. The confirmed issue clears the field so the Owner can invite another Staff member immediately. Each invite has an independent 24-hour credential, verified recipient binding and single-use redemption. Enforce one active invitation per email and business. |
| Invitation lifecycle | Attempt Brevo transactional email after confirmed issuance. Distinguish issuance, provider acceptance, inbox delivery and redemption. Offer private manual sharing if sending fails, is unavailable or is uncertain. Pending invitations expose **Revoke** and active Staff expose **Remove**. Staff join through their own verified accounts and gain ordinary inventory access. Removal ends protected access. |
| Limited Offline Mode and recovery | Show previously confirmed data for the verified session, an offline indicator and the last data sync when available. Require online verification at cold start and before protected mutations. Revalidate membership on reconnect and reconcile uncertain operations by their original journal records without automatic mutation replay. |
| Presentation | Use responsive layouts and the current botanical Light theme across supported targets. |

The nine categories are Café, Restaurant, Bakery, Beverage Shop, Catering, Food Stall / Kiosk, Food Truck, Cloud Kitchen and Other F&B Business.

Each business has private membership, inventory, history and settings. AI context and Shared Saved Recipes must follow the same boundary when activated.

## Planned release capabilities

- **Business settings.** Any post-setup changes to shared business settings require verified Owner authorization. Confirm the supported editing workflow and persistence across release targets.
- **Groq AI Recipe Suggestions.** Generate suggestions from the verified business inventory and context. Account for ingredient quantities, missing ingredients and safe use of near-expiry stock. Exclude expired and unsafe ingredients. Display cost estimates only when reliable inventory cost data supports them.
- **Shared Saved Recipes.** Active verified Owners and Staff can view and save recipes in their business library. Owners control archive and restore. Saving is independent of stock deduction. Cook Now requires a separately approved implementation.
- **Smart Notifications.** Support low stock, out of stock, near expiry, expired items, Staff invitation acceptance and Staff removal where appropriate. Use Firebase Cloud Messaging and device-local notifications where relevant. Support closed-app delivery where the platform permits it. Force-stop, denied permissions and OS restrictions can prevent delivery.
- **HTTPS Web and design finalization.** Finalize responsive Android phone and tablet layouts and approved HTTPS Web hosting. Deliver the Hallmark UI/UX redesign and Dark Mode after the core workflows are accepted.

## Non-functional requirements

The application must be usable across form factors, protect business data, and provide consistent behavior across supported platforms. Stock, movement and activity record writes must be atomic. Offline reads must respect the verified session and recovery must preserve ambiguous outcomes. Keep performance and maintainability suitable for normal F&B workflows. Target RM0 within free-tier quotas and verify enough REAL workflows to support UAT, survey evaluation and FYP delivery.

The signed-in workspace uses a fixed, full-width bottom navigation surface on Android and Web at every supported window size. Home, Inventory, Add, Discover and Profile stay in that order. The item group is centered and capped at 520 logical pixels, with touch targets of at least 48 by 48 logical pixels. The shell respects system insets and gives scrollable content its own space above the bar. Page content continues to adapt to available width, and full-screen flows keep their dedicated navigation.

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

Use the existing Flutter spacing tokens for 4, 8, 12, 16, 24, 32, 40 and 48 logical pixels. Use available layout width and page-specific caps to set margins. Prefer 12 on narrow phones, 16 on standard phones, 24 in both tablet orientations, 32 on desktop and 32 to 48 on large desktop. Reserve exceptions for content, optical alignment and accessibility.

- Use 4 to 8 between headings and descriptions, 12 to 16 from section headings to content, 8 to 12 between stacked cards, 12 to 16 between grid columns and 4 to 8 between related chips.
- Separate sections by 24 and major sections by 32 to 40. Use 12 to 16 for standard card padding.
- Use 4 to 8 from form labels to inputs and before validation messages, 12 to 16 between field groups and inside inputs horizontally, and about 24 before primary form actions. Keep input heights at least 48 where practical and allow fields to grow.
- Prefer 48-pixel mobile buttons and touch targets, 16 to 24 horizontal button padding, 8 between icons and labels, 20 or 24 for icons, and 8 to 12 for radii. Where appropriate, use 8 to 12 vertical and 12 to 16 horizontal tab padding. Allow content and text scaling to drive height.
- Keep the bottom navigation group capped at 520 and its central Add target at 48 by 48. Use system insets through SafeArea and compact icon-to-label spacing.

### Dark Mode and accessibility

Use the shared Material color scheme with warm charcoal page, standard, elevated and selected surfaces. Use warm-neutral text, readable semantic colors and labels or icons that convey status independently of color. Reserve elevated tones for overlays and use subtle dividers for grouping. Use visible focus and input boundaries with at least 3:1 contrast where required, and at least 4.5:1 for normal text. Preserve font scaling, 48-by-48 logical-pixel touch targets and the universal bottom bar. Light, Dark and System use the existing persisted preference. Review both themes for each remaining screen and its forms, overlays, feedback, loading, empty, offline and recovery states.
