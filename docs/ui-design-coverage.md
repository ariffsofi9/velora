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
| `HOME-DASHBOARD` | Option D. The overview uses the workspace name, current date, greeting, avatar, notification bell and scoped counts. Stock In and Stock Out reuse the Inventory list for item selection and open the existing stock adjustment form with the same workspace repository and adapter. The attention row opens Alerts. | VISUAL ACCEPTANCE PENDING. Compare signed-in Light/Dark views, confirm an actual badge and avatar, and check both shortcuts reach the expected form. |
| `HOME-RECENT` | Option D. Shows up to five scoped records. Each row uses the item name, operation and relative time, with signed stock quantities at the trailing edge where width permits. View All keeps the existing route. | VISUAL ACCEPTANCE PENDING. Compare a populated signed-in feed. Narrow layouts move a signed quantity beneath the operation to keep labels readable. |
| `INV-LIST` | Option A. Compact title and count, search, a single filter sheet, five status filters, a divider and compact rows. The existing Stock History shortcut is retained as an accessible row action. Archived Items, recovery and Limited Offline Mode remain available. | VISUAL ACCEPTANCE PENDING. Compare the populated list and filter sheet against the supplied Option A reference and verify both stock and expiry statuses on one item. |
| `INV-ADD` | The supplied Native Structured Form covers empty, filled and validation states. The current Add Item and submission flow remain available. | Batch 06. Reconcile the form and local catalog after 05C acceptance. Verify assets, category/unit mappings and persistence compatibility. |
| `HOME-ACTIVITY` | The existing Activity History route remains available from View All. | HOLD for redesign. |
| `AUTH-SPLASH`, `AUTH-WELCOME`, `AUTH-GET-STARTED`, `AUTH-SELECTION`, `AUTH-LOGIN`, `AUTH-OWNER-REGISTER`, `AUTH-STAFF-REGISTER`, `AUTH-FORGOT`, `AUTH-VERIFY`, `AUTH-WORKSPACE`, `AUTH-BUSINESS-1`, `AUTH-BUSINESS-2`, `AUTH-BUSINESS-3` | REC-02 preserves the existing entry and authority flow. The working tree includes account selection, revised forms and optional Business Setup address. | Verify individual references and online/offline authority states at their own checkpoints. |
| `HOME-NAV`, `NAV-BOTTOM` | Existing five destinations retained, including Profile avatar support. | Signed-in navigation and avatar acceptance pending. |
| `INV-DETAIL`, `INV-EDIT`, `INV-IN`, `INV-OUT`, `INV-HISTORY`, `INV-ARCHIVED`, `INV-RECOVERY`, `INV-LIFECYCLE`, `INV-BATCH-FEFO`, `AI-RESTOCK` | Preserve current inventory paths. REC-03 governs lifecycle wording. REC-04 and REC-05 govern batch, FEFO and restock policy. | Later inventory batches. Batch/FEFO activation depends on separate schema, migration, Rules and transaction qualification. |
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

## Engineering skills

- Hallmark 2.0.0 guided hierarchy, density and use of existing theme tokens. Flutter widget captures and layout assertions cover the Dart UI. [Hallmark upstream](https://github.com/nutlope/hallmark)
- The upstream Ponytail instructions were reviewed. This batch follows the brief's reuse-first principles by reusing the inventory list, scoped repository, stock adjustment form and recovery entry point. Installing the Codex plugin and trusting its hooks are separate environment changes. [Ponytail upstream](https://github.com/DietrichGebert/ponytail)
- The installed Simplify Codebase guidance was used for a focused caller and reuse review. The pass retains existing routes, Rules and recovery paths and introduces no parallel inventory implementation or dependencies.
- Flutter Trim was unavailable in the installed skills. Cleanup remains deferred until the replacement UI is qualified.
