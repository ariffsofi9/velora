## Current checkpoint - V40 Smart Menu refinement

- V38 remains the physically accepted FULL LOCK baseline.
- V39 APK was built and its package, version, signature and SHA256 verified.
- V39 Worker activation reached 100%; post-activation module hash reconciliation remains pending.
- V39 physical acceptance is partial: 10/15 checks passed. The remaining five checks are not all confirmed defects.
- V40 is the active local development batch, not an accepted release.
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
- NEXT: approved V40 production deployment, remote module verification, APK build and physical acceptance.
- Pending production evidence: actual Groq ingredient accuracy, live pending recovery, missing-ingredient mapping on Android and final acceptance.
- Empty workspace behavior remains unchanged; expansion is not yet implemented.
- No V40 production deployment, Firebase cleanup or APK rebuild has occurred.
- Application source remains local until physical acceptance and FULL LOCK.
- Ingredient Cost and Profit Intelligence, Dataset Import, AI Model Training and final release remain subsequent milestones.

## Historical checkpoint - V39 pending release work

- Verify V39 on approved Android phone and tablet hardware after approval to produce a candidate APK.
- Verify the production Smart Menu route, shared quota and recovery after authorization for production qualification.
- Synchronize application source only after physical acceptance and FULL LOCK. Verified documentation-only changes synchronize automatically.
- Defer Ingredient Cost, Menu Costing, Dataset Import, forecasting qualification and Profit Optimization to their approved milestones.

<!-- VELORA-V38-ACCEPTED BEGIN -->
## V38 accepted checkpoint

COMPLETED: V38 build recovery, remote module verification and all 12 physical acceptance checks.
CURRENT: V38 acceptance checkpoint and GitHub synchronization.
NEXT: Await screenshot-based refinement scope for V39.
ON HOLD: Moka Cafe reset and Dataset Import.
PENDING: Integrated business AI, forecasting, promotion, Smart Restock, interrupted recovery and final release regression.

<!-- VELORA-V38-ACCEPTED END -->

# VELORA — Task queue
## Current checkpoint — 25 December 2026

Historical checkpoint (superseded): V38 was FULL LOCKED when V39 local development began. See the current V40 checkpoint above.
## Remaining tasks

- R5 applied and integrity verified; reconcile unresolved technical contracts during relevant development.
- Menu editor permissions and mutation interaction tests completed locally; remaining Cook Now qualification: prioritize actual Menu deduction, receipt handling, refresh and physical SQLite recovery after backend compatibility verification. Additional synthetic modal teardown and in-flight disposal qualification are deferred to final regression.
- Dataset Import design and implementation; validate Cafe Dataset V2 without live population.
- Dashboard Business Overview; integrate existing forecasting and Business-First Discover AI; resolve Promotion Data Access HTTP 503.
- Refine recipe accuracy, naming, photo matching, freshness strategy and integrated quota/cache qualification.
- Custom Gallery blocked by secure shared storage; persistent business AI cache deferred.
- Resolve remaining regression evidence, production verification, phone/tablet acceptance, final cleanup, authorized Firebase cleanup, GitHub synchronization and FYP handover.

## Evidence and precedence

Current sections supersede historical decisions. Full original section evidence is retained in [PROGRESS.md](PROGRESS.md) under the historical evidence registry. Historical records are not active instructions. Consult actual source for unresolved contracts.
