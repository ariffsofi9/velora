## Current authorized V41 release tasks

- Complete selective source and documentation synchronization.
- Qualify the REAL Worker bundle and verify production baseline and rollback compatibility.
- Upload an inactive Worker version; independently verify remote module and configuration before promotion.
- Build and verify V41 APK using qualified production configuration and retained signing identity.
- Stop for smartphone/tablet physical acceptance and explicit FULL LOCK.
- Keep V42 UI/UX and V43 Dataset Import implementation on hold.
- Retain costing, forecasting, business AI, unresolved regression and final cleanup tasks.

## V41 release and acceptance gates

- Record V40 physical acceptance as 8 PASS, 1 FAIL and 6 PENDING. Preserve the eight passed workflows in [PROGRESS.md](PROGRESS.md).
- Await separate approval for the V41 Worker deployment and Android APK build. Verify remote module identity, configuration, traffic, package, version, signer and APK hash.
- On approved phone and tablet hardware, verify ingredient relevance, per-serving amounts and units, unresolved mapping, incomplete-save protection, registration at insufficient stock and same-ticket recovery. Recheck the locked V40 workflows and verify English/Malay and Light/Dark presentation.
- Obtain physical acceptance and FULL LOCK before application source synchronization. Follow the [milestone order](docs/ROADMAP.md) for all subsequent work.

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

Historical checkpoint (superseded): V38 was FULL LOCKED when V39 local development began. See the current V41 checkpoint above.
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

### Active task checklist
- [x] Actual source and dependency audit
- [x] Verified backup
- [x] V41 source synchronization
- [x] Identify inactive V41 Worker candidate
- [x] Verify remote candidate module and configuration
- [x] Promote qualified candidate
- [x] Build and verify V41 APK
- [ ] Physical acceptance
- [ ] Global theme and scoped Dashboard implementation
- [ ] Inventory/Menu refinement and costing
- [ ] Dataset import and forecasting evaluation
- [ ] Discover/Insights and full AI integration
- [ ] Final qualification and release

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
