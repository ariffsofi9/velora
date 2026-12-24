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

V38 APPROVED AND FULL LOCKED. All 12 physical acceptance checks passed by explicit user confirmation.

Accepted APK: VELORA-V38.apk
Version: 1.0.0+38
SHA256: 089138BF9B34100441F8047A55A3A07561BE5A394A8420A138DF09230C876F87
Size: 70.5 MB
Production Worker: 02778d8a-1b3b-40f7-abfe-ab3326fe88b7
Remote module SHA256: 8A8790854FAEBC76F12C7ACBF8D152D2EAF5F4BDA215715D50F7A885B9A63A2E

Package, signature, three ABI compiled feature anchors and protected source integrity passed during V38 build verification.

V37 failed acceptance due to an omitted build flag and is superseded. V36 and V37 remain preserved.

Interrupted SQLite recovery qualification and final release regression remain pending. Final release is not declared complete.

<!-- VELORA-V38-ACCEPTED END -->

# VELORA project status
## Current checkpoint — 25 December 2026

V36 is physically accepted and locked. V37 development is active; no V37 APK or production acceptance is established. Local changes await GitHub synchronization. The latest explicit decisions supersede historical records. See [PROGRESS.md](../PROGRESS.md) for evidence and [TASKS.md](../TASKS.md) for remaining work.
## Verified status

- Accepted V36: `C:\Users\23000\Downloads\VELORA-V36.apk`; SHA256 `5B5939E2AA8C3994A85D3BD260A4BDEDFEEC4CBB4BBCC2AC19ADA76E83E72EF6`.
- Local HEAD recorded: `d39b8debdcb96e6c6ef5b87e308722e5cd3e5d57`; working tree contains approved local changes; remote synchronization pending.
- Full-batch readiness: 4 dedicated passed, 32 Cook Now tests passed (includes 4), earlier broader regression 381 passed; no failures/skips.
- Menu presentation: 3 dedicated passed, 117 regression passed, 1 intentional screenshot skip; static analysis passed.
- Normal modal lifecycle and authority-loss stale confirmation: 2 dedicated passed, 370 regression passed (includes 2), no failures/skips; static analysis passed. Direct tree removal with open modal and in-flight disposal remain unqualified.
- Promotion Data Access: seven rejection tests previously passed; valid insufficient-sales request HTTP 503; diagnostic candidate rolled back. No live provider call or deployment from that batch.
- R1 documentation reconciliation passed; R2/R4 no reduction; R3 read-only. R5 candidate is not applied or verified on local repository.
- Historical broad backend run: nine unresolved failures involving Windows DPAPI and Rules payload fixtures; separate Flutter inventory mutation failure reproduced against previous baseline. Do not label all as pre-existing or resolved.

## Evidence and precedence

Current sections supersede historical decisions. Full original section evidence is retained in [PROGRESS.md](../PROGRESS.md) under the historical evidence registry. Historical records are not active instructions. Consult actual source for unresolved contracts.

V37 Menu authorization qualification: six read-boundary tests and four Staff mutation tests passed; journal regression passed. Staff retrieval and Owner Menu editor opening, ingredient readiness and cancellation are locally qualified using synthetic responses. Home Page Scaffold host confirmed by source inspection. Owner create, update, deactivate and activate UI submissions are locally qualified with synthetic committed receipts. Real-project integration is current. A production-configured synthetic Menu test dispatched one request with the expected Menu identity, version and portions, but refresh after the synthetic receipt failed. The candidate test was rolled back. Actual deduction, receipt handling, backend compatibility and physical acceptance remain pending.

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
