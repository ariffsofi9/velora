## Current checkpoint - V40 Smart Menu refinement

- V38 remains the physically accepted FULL LOCK baseline.
- V39 APK was built and its package, version, signature and SHA256 verified.
- Historical V39 activation reached 100%; its module baseline was reconciled before V40 upload.
- V39 physical acceptance is partial: 10/15 checks passed. The remaining five checks are not all confirmed defects.
- V40 is the production release candidate pending physical acceptance; V38 remains the accepted FULL LOCK baseline.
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
- STATUS: V40 production release candidate verified; physical acceptance pending.
- Worker version: e82ef89d-76bf-4b41-8c29-074433587f9e.
- Previous Worker: 2fda16c1-219d-4a3d-b37f-af5cddd46644.
- Worker module SHA256: 04ACCAC7D7B78A4A118210888F15610B6195F4BB755A05E4A9A8238567EC7139.
- Production traffic: 100 percent verified.
- V39 baseline module reconciled before V40 upload.
- Uploaded and post-activation remote module hashes match the qualified V40 candidate.
- APK: VELORA-V40.apk; package com.example.velora; version 1.0.0+40; size 70.24 MB.
- APK SHA256: E496CCDCF0DB908B9A7A3E8975A6E4F750666AF00A13C036EEB49D2BAF3F39DB.
- APK signer SHA256: D34D110BA42EB61D5A3643A9E8A9AC49E148E0074AB13268401564498ABB403D.
- Existing Android Debug signing identity retained for FYP testing.
- APK identity, signature and armeabi-v7a, arm64-v8a and x86_64 ABIs verified during original build.
- Local qualification: 465 distinct passing tests retained.
- Protected source: 985 files verified unchanged.
- KEEP: Previous V38 and V39 APKs, existing UI/UX, security, Firebase data, quota and receipt history.
- Release recovery reused the qualified APK and uploaded Worker without rebuilding or uploading again.
- No direct Firebase mutation or cleanup performed.
- NEXT: V40 physical acceptance, application source synchronization and FULL LOCK.
- Pending production evidence: actual Groq ingredient accuracy, live pending recovery, missing-ingredient mapping on Android and final acceptance.
- Empty workspace behavior remains unchanged; expansion is not yet implemented.
- Historical pre-release checkpoint superseded by verified V40 release evidence. Firebase cleanup remains unperformed.
- Application source remains local until physical acceptance and FULL LOCK.
- Ingredient Cost and Profit Intelligence, Dataset Import, AI Model Training and final release remain subsequent milestones.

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

Historical checkpoint (superseded): V38 was FULL LOCKED when V39 local development began. See the current V40 checkpoint above.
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
