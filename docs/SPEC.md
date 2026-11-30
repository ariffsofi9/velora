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
