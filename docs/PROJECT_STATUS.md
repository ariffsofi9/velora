## V41 release qualification checkpoint

- Repository and remote checkpoint verified at 5ba7a47120bd76b50988a58bb1caa9f6d4879498 before synchronization.
- Verified backup contains 994 files. Protected hashes and diff integrity passed.
- Previous V40 APK hash matched the recorded artifact.
- Existing evidence records 404 backend passes and 96 Flutter passes. Two Add Item catalog failures reproduced against pre-change source remain unresolved.
- Production deployment, remote module verification, V41 APK verification and physical acceptance remain pending.
- V38 remains the accepted FULL LOCK baseline. V40 was partially accepted.
- V42 and V43 implementation remain on hold.

## Current checkpoint - V41 Smart Menu

V41 changes are local. Production remains on the verified V40 candidate and V38 remains the accepted FULL LOCK baseline. The reported V40 physical results were **8 PASS, 1 FAIL, 6 PENDING**. Find Match without preselected ingredients failed for Ayam Penyet with a pending message and no result. Production ticket state and the cause of that observation are unconfirmed.

The local candidate supports dish-name-only ingredient auto-fill, deterministic inventory linking, empty inventory and unresolved draft review. A controlled fixture reproduced the issued-but-undispatched recovery gap and verified same-ticket resumption. Local checks recorded 404 backend passes, 96 Flutter passes and two Add Item catalog failures reproduced with pre-change source. See [PROGRESS.md](../PROGRESS.md) for evidence and the acceptance ledger. V41 deployment, APK build, phone and tablet acceptance, FULL LOCK and application source synchronization remain pending.

## Historical checkpoint - V39 local status

The Smart Menu Worker lifecycle and Flutter client are implemented and locally verified. Prior backend qualification recorded 520/520 passing tests. Across the Flutter suite and targeted reruns, 560 distinct cases passed. The local candidate is ready for an approved APK build and physical testing. A live Find Match test requires the V39 Worker route. See [PROGRESS.md](../PROGRESS.md).

The accepted APK remains V38. V39 production verification, Android acceptance and FULL LOCK are pending. Application source remains local. Verified documentation-only progress can synchronize automatically.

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

Historical checkpoint (superseded): V38 was FULL LOCKED when V39 local development began. See the current V41 checkpoint above.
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

### Verified progress
Source audit, protected backup, V41 source synchronization and inactive candidate discovery completed. Dashboard and global-theme changes are approved but not implemented. Existing forecasting references do not establish completed model training or accuracy.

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
