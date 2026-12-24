<!-- VELORA-V38-ACCEPTED BEGIN -->
## V38 accepted checkpoint

Accepted development baseline: V38 (1.0.0+38), Android.
Workspace Menu, Business Insights, Sales and Cook Now passed physical acceptance.

Recorded V38 build command:

    flutter build apk --release --no-pub --build-name=1.0.0 --build-number=38 --target-platform=android-arm,android-arm64,android-x64 --dart-define=VELORA_FIREBASE_PROJECT=velora-73222 --dart-define=VELORA_FIRESTORE_INVENTORY=true --dart-define=VELORA_COOK_NOW_QUALIFICATION=production --dart-define=VELORA_BUSINESS_INSIGHTS_ENABLED=true

Use a new build number for future candidates. Preserve signing identity, existing app data and SQLite journals.

<!-- VELORA-V38-ACCEPTED END -->

# VELORA

Flutter AI smart inventory application for food and beverage businesses.
## Current checkpoint — 25 December 2026

V36 is physically accepted and locked. V37 development is active; no V37 APK or production acceptance is established. Local changes await GitHub synchronization. The latest explicit decisions supersede historical records. See PROGRESS.md for evidence and TASKS.md for remaining work.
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

## Setup and build

Use installed Flutter SDK, resolved dependencies and existing Android Gradle toolchain. REAL Firebase project `velora-73222`; package `com.example.velora`. Keep credentials in Worker bindings. Consult accepted build evidence before any rebuild; no new build authorized by this document. See docs/ARCHITECTURE.md and docs/PROJECT_STATUS.md.

## Historical build reference (not a new build authorization)

The V30 recorded command used `flutter build apk --release --no-pub --build-name=1.0.0 --build-number=30 --target-platform=android-arm,android-arm64,android-x64 --dart-define=VELORA_FIREBASE_PROJECT=velora-73222 --dart-define=VELORA_FIRESTORE_INVENTORY=true --dart-define=VELORA_COOK_NOW_QUALIFICATION=production`. Do not reuse its build number for a new release; inspect the accepted V36 configuration first. Preserve app data and SQLite journals.

## Evidence and precedence

Current sections supersede historical decisions. Full original section evidence is retained in [PROGRESS.md](PROGRESS.md) under the historical evidence registry. Historical records are not active instructions. Consult actual source for unresolved contracts.
