## Current milestone order - approved direction

1. CURRENT: V41 Smart Menu release qualification, selective GitHub synchronization, Worker deployment, APK verification and physical acceptance.
2. V42: ZUS-inspired unified UI/UX. Approve individual pages and preserve existing global setup and unrelated functionality.
3. V43: Dataset preparation and import. Resolve required ingredient costing, menu costing and persistence contracts before implementation.
4. Final business AI integration: Profit Intelligence, forecasting, promotion, Smart Restock, recipe accuracy, quota and cache qualification.
5. Final regression, security, approved cleanup, smartphone/tablet acceptance, documentation, GitHub synchronization and FYP release.

The previous active milestone order is superseded where sequencing differs. Previously approved feature scope remains retained. Exact costing implementation scope and scheduling require reconciliation before development.

## Current milestone order

1. Unified Smart Menu in V41. Dish-name-only auto-fill, deterministic matching and Owner-confirmed missing-ingredient resolution are implemented locally. V40 recorded 8 PASS, 1 FAIL and 6 PENDING. Qualify V41 production and Android after release approval.
2. Ingredient Cost & Profit Intelligence, including Dashboard UI/UX Redesign.
3. Dataset Preparation & Import.
4. AI Model Training & Business Intelligence.
5. Final AI Verification, Cleanup & Acceptance.

V38 remains the accepted FULL LOCK baseline. V41 deployment, APK build, physical acceptance and FULL LOCK are pending.

## Approved Business-Centric AI Master Plan

### Product direction

- REPLACE: Recipe-centric primary direction with
  business-centric inventory and decision support.
- ADD: Ingredient Cost, Menu Costing, Profit Optimization,
  AI Model Training and Evaluation.
- KEEP: Existing recipe generation, inventory,
  sales, Business Insights, alerts and Cook Now.
- LOCK: All unrelated approved UI/UX and functionality.

### Workspace Menu scope

- CANCEL: Cooking Instructions for registered Workspace Menu.
- CANCEL: Proposed Menu Instructions editor, optional backend
  field, persistence contract and AI instruction generation.
- REMOVE: Registered Menu preparation tabs; implemented locally.
- KEEP: Instructions for AI-generated recipes and historic recipe content.
- V41 Smart Menu determines per-serving requirements from the dish name and matches active inventory after generation.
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

1. Qualify V39 Unified Workspace Menu on approved Android hardware and production after release authorization.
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

<!-- VELORA-V38-ACCEPTED BEGIN -->
## V38 accepted checkpoint

1. COMPLETED / LOCKED: V38 Workspace Menu, Business Insights, Sales and Cook Now.
2. CURRENT: V38 documentation and GitHub synchronization.
3. NEXT: User-approved screenshot-based V39 refinements.
4. ON HOLD: Controlled Moka Cafe workspace reset, pending separate deletion approval.
5. APPROVED / NOT IMPLEMENTED: Dataset Import using Moka Cafe Dataset.
6. PENDING: Dashboard Business Overview and Business-First Discover AI integration.
7. PENDING: Demand Forecasting integration, promotion production qualification and Smart Restock.
8. PENDING: Final AI accuracy, freshness, photo matching, quota and cache qualification.
9. PENDING: Final regression, recovery, security, smartphone/tablet acceptance and final lock.
10. DEFERRED: Approved cleanup, final documentation, GitHub, FYP APK and handover.

FYP report writing remains open.

<!-- VELORA-V38-ACCEPTED END -->

# VELORA roadmap
## Current checkpoint — 25 December 2026

Historical checkpoint (superseded): V38 was FULL LOCKED when V39 local development began. See the current V41 checkpoint above.
## Release dependencies

- V38 remains the physically accepted release. V39 requires local verification, an approved Android candidate, backend compatibility and phone/tablet acceptance.
- Promotion Data Access previously returned HTTP 503 for a valid insufficient-sales request. Resolve that checkpoint before integrated promotion work.
- Final FYP handover and Firebase cleanup remain subject to their separate requirements and approvals.

## Evidence and precedence

Current sections supersede historical decisions. Full original section evidence is retained in [PROGRESS.md](../PROGRESS.md) under the historical evidence registry. Historical records are not active instructions. Consult actual source for unresolved contracts.
