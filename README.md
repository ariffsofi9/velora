## Current release direction

V41 Smart Menu is a locally qualified release candidate awaiting production and physical acceptance. The owner authorized consolidated release qualification.

The planned V42 UI/UX refinement adapts ZUS Coffee App layout and interaction to VELORA inventory and business management. Existing branding and functionality are preserved. V43 Dataset Import remains planned, not available as an implemented feature.

## Smart Menu in V41 local development

Open **Inventory → Menu** as a verified Owner. Enter a dish name, then select **Auto-Fill Ingredients** or **Isi Bahan Automatik**. Review the proposed amount and unit for each ingredient. Map unresolved rows to a compatible item or open **Register Inventory Item** and complete the existing confirmation flow. The draft stays open while registering an item. Enter the selling price, review the serving yield and select **Save Menu**. Stock readiness applies when preparing the menu.

Use **Recover Ingredients** when a request remains pending. Manual setup and Discover **Add to Menu** remain available. V40 was partially accepted with 8 PASS, 1 FAIL and 6 PENDING. V38 remains the accepted APK. V41 deployment, APK build and Android acceptance are pending.

## Development controls

Use Codex when quota is available or native PowerShell in VS Code as the fallback. Follow the same project controls with either method. See [AGENTS.md](AGENTS.md) for the development policy and [TASKS.md](TASKS.md) for release gates.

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

## Setup and build

Use installed Flutter SDK, resolved dependencies and existing Android Gradle toolchain. REAL Firebase project `velora-73222`; package `com.example.velora`. Keep credentials in Worker bindings. Consult accepted build evidence before any rebuild; no new build authorized by this document. See docs/ARCHITECTURE.md and docs/PROJECT_STATUS.md.

## Historical build reference (not a new build authorization)

The V30 recorded command used `flutter build apk --release --no-pub --build-name=1.0.0 --build-number=30 --target-platform=android-arm,android-arm64,android-x64 --dart-define=VELORA_FIREBASE_PROJECT=velora-73222 --dart-define=VELORA_FIRESTORE_INVENTORY=true --dart-define=VELORA_COOK_NOW_QUALIFICATION=production`. Do not reuse its build number for a new release; inspect the accepted V36 configuration first. Preserve app data and SQLite journals.

## Evidence and precedence

Current sections supersede historical decisions. Full original section evidence is retained in [PROGRESS.md](PROGRESS.md) under the historical evidence registry. Historical records are not active instructions. Consult actual source for unresolved contracts.

## Current approved checkpoint - 2026-12-25

### Release status
- Qualified V41 source: 92a2909efefc347da25dcef2c0735353f763a452.
- V41 inactive Worker candidate: 24a71769-9b3c-4db8-9f7f-87cd39b8f2ac.
- Production is V41: 24a71769-9b3c-4db8-9f7f-87cd39b8f2ac at 100%.
- Remote module and configuration qualification completed.
- V41 APK build completed; physical acceptance remains pending.
- No production promotion or Firebase mutation in this batch.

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
- Complete V41 release and physical acceptance before new implementation.
- Update all eight project documents after every verified batch.

### Product direction
VELORA is an Android business-first smart inventory application. The approved next refinement integrates existing AI capabilities into a compact business dashboard and contextual inventory/menu workflows.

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
- Begin the next implementation milestone after V41 physical acceptance.
