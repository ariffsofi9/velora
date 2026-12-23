# VELORA project status

## Current verified checkpoint

On 23 December 2026, the project owner confirmed that V31 passed physical Android acceptance. V31 is the latest accepted APK baseline (version `1.0.0+31`). The Team Management alignment is **COMPLETED, PHYSICALLY ACCEPTED, APPROVED and FULL LOCK**. V30 is the previous accepted APK, with **13/13 owner-reported physical checks passed**, including smartphone and tablet layout, Cook Now and Owner/Staff permissions. All existing non-AI modules are **COMPLETED, APPROVED and FULL LOCK**, including their UI/UX, functionality, architecture, security and permissions.

- APK: `VELORA-V30.apk`, `com.example.velora`, version `1.0.0+30`, SHA-256 `3FCB7FD8BFAE9B5A38C3FFA72EF9B0C8D56E7D8D25B6A61EFE7CE70F2B90AF23`. Local bytes matched. The archived build record reports Android min SDK 24, target SDK 36 and a verified signature. Physical results are user-confirmed.
- Production control-plane readback confirmed Worker V66 `0e99fdb5-c6cd-4345-b7de-f09b9bd1cad9` at 100% on deployment `7c0a7655-0b0d-4b85-adb0-bbe82378c4ba`. Discover is enabled, Cook Now is set to production and all 18 binding records are present. The previous exact remote module SHA-256 is recorded under [production activation](#ai-diversity-and-reliability---production-activation). The active Ruleset is `51da4051-3d8a-4b76-9f2c-04150f9751cc`. Its source hash was rechecked. Older deployment metadata remains historical.
- FC03-R4 is verified complete. Firestore went from **1,231 to 317** documents after **914/914** approved deletions. All 317 retained records, including the four additional records, were unchanged. Workspace roots went from **15 to 1** through removal of the 14 approved testing roots. At the FC03-R4 checkpoint, Moka Cafe was the sole remaining workspace and all **50 inventory items** were preserved. Auth went from **5 to 2** accounts, with A003, A004 and A005 deleted and A001 Owner and A002 Staff unchanged. Ten guarded Firestore commits and three Auth delete requests were verified. No uncertain outcomes remain.
- Preserve the accepted Moka Cafe and Wood & Fire Restaurant demo setups, with 50 verified inventory ingredients per workspace (100 total) and owner-reported Staff and demo acceptance.
- V31 Team Management alignment is implemented, tested, built, technically verified and physically accepted by the project owner. **DEFER** Final Architecture & Obsolete Cleanup and standalone Final Security & Regression Verification. Both are outside the immediate execution roadmap and remain incomplete. Retain targeted testing for future approved AI changes. FC03-R4 testing-data cleanup remains a separate verified completion. GitHub synchronization, final release and handover remain separately gated.
- Readback, an offline test, a signed APK and operator-reported physical acceptance are separate evidence. Existing test suites were reused for documentation. Background push delivery and physical inspection of the Android recovery database remain unverified.

### Team Management alignment verification

Previously, rows without a Remove action omitted the trailing widget and shifted the role label. The local source now reserves the existing 48-logical-pixel action width with an empty slot. The Remove button, confirmation flow, invitation flow and workspace permissions retain their existing implementation.

Offline verification passed targeted Dart formatting and analysis and 271 Team Management and Staff Invitation tests. Responsive widget cases cover phone and tablet widths, both themes, both locales and 1x and 2x text scale. The accepted V30 APK and protected repository files matched their pre-edit hashes. The owner confirmed physical acceptance on 23 December 2026.

Rollback uses the seven pre-edit copies under `C:/Users/23000/AppData/Local/Temp/velora-team-alignment-_cuqsro4`. Restore only this batch's files when there are no later edits, then compare their SHA-256 values with `baseline.json`. The copies include the prior local Restaurant Demo documentation.

### V31 Team Management APK

V31 was built and technically verified for the Team Management alignment, with 271/271 targeted offline passes recorded before the build. The project owner subsequently confirmed physical acceptance on 23 December 2026. This supersedes the original build record's pending status. V31 is the latest accepted APK and V30 is the previous accepted APK.

- Artifact: `C:/Users/23000/Downloads/VELORA-V31.apk` (72,590,485 bytes). SHA-256 `B993101732541B206D113D1E649201ABAF117C26B30F56E747AB15DB7E4E7D5F`.
- Package `com.example.velora`, version name `1.0.0`, version code `31`, min SDK 24, target SDK 36, compile SDK 36. The APK contains the Flutter runtime and AOT app for `armeabi-v7a`, `arm64-v8a` and `x86_64`.
- The manifest matched V30 apart from version code and had debugging disabled. APK Signature Scheme v2 verified and the single signing certificate matched V30, SHA-256 `D34D110BA42EB61D5A3643A9E8A9AC49E148E0074AB13268401564498ABB403D`. This is the existing Android Debug signing identity used for release-build installation compatibility. Final signing review remains pending.
- Flutter release used the archived V30 arguments with build number 31. It used `VELORA_FIREBASE_PROJECT=velora-73222`, `VELORA_FIRESTORE_INVENTORY=true` and `VELORA_COOK_NOW_QUALIFICATION=production`. Packaged Firebase resources identify `velora-73222`. Diagnostic, demo, staging, emulator and pilot overrides were omitted. Build arguments and source defaults establish the configuration. The build checks established package configuration. Physical acceptance is separately attributed to the project owner.
- Reused the recorded 271 offline test passes after matching protected hashes and checking the approved one-line source diff at `881fbe8`. All 980 protected repository files and 8 previous APKs matched pre-build hashes. Only the six documentation files changed during the recorded build batch.
- Recovery evidence and verified pre-build copies are under `C:/Users/23000/AppData/Local/Temp/velora-v31-build-x9f12tnr`. Restore the six documents from `before` for this batch's documentation rollback and confirm hashes using `baseline.json`. Prior APKs are preserved. Android may reject an in-place downgrade from V31 to V30. Protect application data and pending operations during device recovery.

## Supervisor decision and remaining work - 23 December 2026

AI enhancement is the sole remaining feature-development focus. The supervisor directed VELORA to go beyond inventory management by helping F&B businesses use available ingredients to produce commercially relevant food products and pursue profitability. Keep inventory-based recipe generation, with future emphasis on ingredient freshness, suitability and business relevance.

**CANCEL** near-expiry ingredient prioritization as a future recommendation strategy. This supersedes the earlier preference for suitable near-expiry stock. Removal from source and production is pending. Preserve inventory expiry tracking, expiry alerts, stock management and existing safety validation, including exclusion of expired ingredients.

Implementation awaits the project owner's complete supervisor feedback list and explicit approval. The direction authorizes no additional features, database fields, APIs, pricing models or architecture changes. Keep Groq as the sole AI provider, production Worker V66, Firestore, Firebase Authentication, SQLite recovery, Smart Cache, fixed 24-hour successful-generation quota enforcement and existing security contracts.

## Development history at a glance

| Phase | Recorded change and evidence |
| --- | --- |
| Core development and V22 | Workspace isolation, inventory and locked UI were established. V22 Git checkpoint, 6/6 physical checks and 271 regression passes are recorded below. |
| V23?V26 | Successive naming, quantity, photo and compatibility repairs retained existing catalogs and recovery. Proposed provider fallback and tooling expansion were cancelled. Preview or offline evidence belongs to its own checkpoint. |
| V27 | Owner verification and canonical Rules were deployed with paired 200/401 Owner controls, scoped temporary cleanup and authenticated cross-workspace 403. The coordinated rollout initially held Discover paused, then reopened on V63. |
| V28?V30 | Later Cook Now and recipe refinements, V30 artifact qualification and the separately verified V66 diversity rollout are recorded in the dated sections. Final V30 user acceptance supersedes earlier acceptance holds. |
| FC01?FC03-R3 | Read-only classification and reconciliation qualified the exact cleanup baseline. The failed earlier execution stopped before mutation. FC03-R2 found four additional retained records and FC03-R3 locked the execution baseline. |

The dated sections below preserve what was true at each milestone. Pending statements in earlier versions are historical.

## Historical V22 checkpoint (superseded as current baseline)

- V22 source: `80e7e7cbe3ee4b56ffe745d08aa37b80db7dd749`, `ariffsofi9/velora` main. The application checkpoint was previously synchronized.
- Core workflows are implemented. Global UI/UX and the V22 Invite Staff refinement are approved and locked.
- Recorded V22 results: **6/6 physical Android acceptance checks** and **271 regression tests passed**. These are existing checkpoint records.
- The FYP technical reference audit, platform decision and SQLite source dependency audit are complete.
- Foreground Alerts are implemented; background push and deployed source parity remain unverified. Cook Now deductions require client and Worker production qualification.
- V22 is frozen. FYP Report Writing remains open. V23-A is the completed source audit. V23-B is the current local AI repair checkpoint. Deployment, physical acceptance and release remain pending. [Roadmap](ROADMAP.md) records the remaining final-release work.

Android smartphones are the primary platform. Android tablets are an approved supported target with physical acceptance pending. iOS is cancelled. Web is excluded from FYP deliverables. Chrome is for internal development preview and testing only.

Accepted APK record: `VELORA-V22.apk`, `com.example.velora`, version `1.0.0`, build `22`, SHA-256 `F96FD9A7AA3CB63C87CE8D53F5C84C4D5A687FBA68E21D5A5DD08A0DF8E04D30`. The documentation reconciliation did not reverify APK bytes, signer or embedded build flags.

## V22 final release candidate verification

- Verified `C:/Users/23000/Downloads/VELORA-V22.apk` against the accepted SHA-256 above. Android build-tools 36.1.0 `aapt` reported package `com.example.velora`, version `1.0.0`, code `22`, min SDK 24 and target SDK 36. `apksigner` verified v2 and signer SHA-256 `d34d110ba42eb61d5a3643a9e8a9ac49e148e0074ab13268401564498abb403d`, matching the build record. Embedded runtime flags remain unverified.
- Historical V22 evidence is 6/6 physical Android acceptance checks, 271 regression passes and a separately user-confirmed 10/10 inventory/offline consistency result. No current device or production runtime check ran.
- Before final release, qualify the exact APK on a designated smartphone against the existing production backend and complete physical tablet acceptance. Verify the approved V22 AI, Saved Recipes and qualified Cook Now behavior, session and workspace security, and inventory/offline recovery. Document APK build flags and source provenance in the handover. Preserve prior smartphone acceptance as historical evidence.

## V23-A source audit

- Local main and the locally recorded origin/main both resolve to `9311e05029115e2c9c97a17cfa80d513d0f028bc`. A live remote ref query was blocked by connectivity.
- Groq-only Worker routing, expiry-aware candidate selection, structured ingredient checks, independent sibling validation and separate quota counters were traced in source.
- Confirmed gaps include absent generation locale, a language-dependent Banana Bread/Roti Pisang display rewrite, title-only duplicate comparison and no structured base yield. The exact cause of any previously observed generated title requires the original response or a reproducible example.
- The naming direction is approved. Repairs, quota policy selection, focused regression and live Worker/Android acceptance remain pending. V22 acceptance evidence below remains historical.

## V23-B local AI repair

- Groq remains the sole active provider. Locale is bound from Discover through ticket generation, receipt lookup and cache. Stored titles display consistently. New localized provider output must declare one base serving, while saved recipe quantities retain their historical representation.
- The canonical Worker meters 20 admitted attempts per workspace per Malaysia day. Owner and Staff share that counter. Valid admission survives provider failure without refund, and duplicate submissions, receipt recovery and cache reuse avoid additional charges. No Firebase migration was executed.
- Focused Node verification passed 407/407, including expiry ordering, stock rejection before admission, locale binding, partial results, lifetime of a shared quota and settlement and recovery across Malaysia midnight. Focused Flutter verification passed 306/306, including the existing three-minute recovery cooldown, with zero final failures or skips across 713 tests. Focused Dart analysis reported no issues. Earlier runs exposed stale title expectations and a transport test fixture type error, both corrected before the final pass.
- Source inspection and fake tests establish local behavior. GitHub ref verification was blocked by connectivity. Worker deployment, provider output quality, accepted APK and physical device behavior remain unverified in V23-B.
- The implementation uses existing source, tests, documentation and asset catalog. Additional source, APIs, dependencies and architectural layers require separate approval. No photos were downloaded, renamed or added. Protected hashes matched for 903 files, all 20 changed files matched their pre-edit external backups, and the Git-visible file inventory was unchanged. Diff whitespace and the added-line credential-pattern scan passed.

## V23-C publication and V23-D deployment guard

- GitHub main was independently verified at `851b4c219a60481eaa13b2239888b6977613ad62`.
- V23-D stopped before deployment. Cloudflare confirmed deployment `b8e9dfd0-b2ad-4eb2-a6b2-8ee21721fcfc` at 100% on version `1c72699d-347b-4e7b-85ce-eb83314f1596`. A code-only rollback to the legacy quota writer could reopen spent attempts.
- Focused Node checks passed 21/21. Live Groq, actual quota state, deployment bundle validation and physical Android acceptance remain pending. No production quota was consumed.

## V23-D1 rollback compatibility

- The offline fixture reproduced excess admissions after mirroring 20 V23 attempts into the legacy counter, both before and after the legacy UTC reset. Returning to the V23 admission path still showed an exhausted Malaysia-day balance.
- Focused Node verification passed 258/258 with zero failures or skips. The production quota writer was left unchanged. Earlier V23-B and V23-D evidence is preserved.
- Deployment remains blocked. A separately approved rollback candidate must share the Malaysia-day guard and preserve in-flight receipt handling. Live AI and physical APK acceptance remain pending.

## V23-D2 local rollback candidate

- External prompt-only candidate prepared from published V23-C. Focused candidate and transition tests passed 393/393. The simulated shared-state switch covered concurrent admission, receipt lookup, continued spending and both quota boundaries.
- The broader shared-application suite returned 151 passes and seven failures on both the canonical checkout and the candidate. These failures remain open for production qualification. Wrangler 4.173.1 dry-run and candidate syntax check passed. No upload, deployment or live quota use occurred.
- The external candidate and manifests are at `C:/Users/23000/AppData/Local/Temp/velora-v23d2-f651053c-9a17-4f90-93d3-1d9d379ecdf8`. Production rollback readiness, live AI and physical acceptance remain pending.

## V23-D3 local integration qualification

- Canonical shared-application suite passed 158/158. The external rollback candidate passed the same 158 checks plus 393 focused quota, HTTP, handler, Saved Recipes and transition checks. Final candidate total was 551/551 with zero failures or skips.
- Seven failures recorded in V23-D2 were test-only. Four read a legacy counter, one expected UTC midnight and two seeded per-user usage. The production source and rollback runtime patch are byte-identical to their incoming versions. Syntax and local Wrangler dry-run validation passed.
- Artifacts, checksums and pre-edit backups are in `C:/Users/23000/AppData/Local/Temp/velora-v23d3-eb075641-e877-4aa7-9402-b85ae01c1035`. Production upload, deployment, live AI, opening-day quota approval and physical acceptance remain pending.

## V23-E publication checkpoint

V23-E publication of all eight approved files was verified on GitHub main at `930fcc693b5a591cde3989e7e0bfd8b03442e608`. The previous V23-D1 run passed 258 focused tests. V23-D3 passed 158/158 canonical integration checks and 551/551 candidate checks, comprising 158 integration and 393 focused and transition checks. Final runs had zero failures or skips. V23-E verified artifact and regression-file hashes and preserved the evidence without rerunning the suites. Production readiness and physical acceptance remain pending.

## V23-F production candidate qualification

- GitHub and durable candidate artifacts passed identity checks. Cloudflare readback confirmed the existing Worker version at 100% with its expected production bindings.
- Upload stopped before mutation because live quota, tickets, leases and receipts could not be inspected through a verified read-only path. Exact opening-day capacity remains unknown. No candidate version was created and no production quota was spent.
- Local regression evidence from V23-D3 remains historical. Activation, live AI quality and physical acceptance remain pending.

## V23-F1 read-only access resolution

- Verified the published baseline and inspected Firestore Rules, quota/status contracts, token-source RPCs and the private Durable Object drain source. The redacted Cloudflare namespace object listing exposed metadata only. No supported read-only production Firestore path or authorized drain operator route was established.
- No quota values, tickets, leases, receipt states or active permit counts were verified. No production state was modified or quota consumed. Inactive upload and activation remain pending. Approved UI/UX, unrelated functionality and the accepted APK remain locked.

## V23-F2 user-supplied manual Firestore evidence

On 21 December 2026, the authorized operator inspected the default Firestore database in `velora-73222` through Firebase Console. Workspace usage, generation requests and tickets were inspected. User usage was visible without inspection of individual records. No credential, permission, Rules or data changes were reported. These are user-supplied screenshots, not independently executed production queries.

| Workspace label | admitted | day | issued | lock |
| --- | ---: | ---: | ---: | --- |
| 1 | 2 | 20801 | 2 | null |
| 2 | 1 | 20800 | 1 | present |
| 3 | 20 | 20803 | 20 | null |
| 4 | 7 | 20793 | 7 | present |
| 5 | 2 | 20792 | 2 | null |

All five showed schemaVersion 1. No malaysiaAttempts field was visible. Record 3 showed successful 13. Totals of 32 admitted and 32 issued span historical days. Locks 2 and 4 expired before inspection at 1797180468112 and 1796542115150 respectively. Keep them for normal recovery.

The unfiltered request query returned 89 documents at limit 100. Visible outcomes included success, unknown and invalid-output. Visible summaries identified Groq with zero to three recipes. Some records showed providerCalls. Historical unknowns do not establish active work or complete settlement.

All filtered queries used numeric comparisons, limit 100 and returned zero matches:

- `ai_generation_requests` with `admittedAt >= 1797782400000` and `admittedAt < 1797868800000`. This is 21 December 00:00 MYT through before 22 December 00:00 MYT, or 20 December 16:00 UTC through before 21 December 16:00 UTC. Legacy UTC buckets are 20807 and 20808. None of the five visible workspace records used them.
- `ai_generation_requests` with `leaseUntil > 1797847802239` (21 December 18:10:02.239 MYT).
- `ai_generation_tickets` with `expiresAt > 1797847912952` (21 December 18:11:52.952 MYT).

The screenshots do not establish exact opening-day balance, complete collection coverage, complete receipt settlement, Durable Object quiescence or future inactivity.

## V23-F3 local admission barrier qualification

Seven targeted fake-state Node tests passed, including private route absence, reservation and attribution fencing, restart persistence and both OAuth drain race orders. The operator and production qualification gate remains blocked. No production query was executed for the screenshot data, no barrier was invoked and no quota was consumed.

## V23-G documentation synchronization

V23-G consolidates the V23-F through V23-F3 evidence in the six existing documents. V23-F3 recorded seven focused Node passes with zero failures or skips and 917 matching protected hashes. The Firebase Console counts and filters above remain user-supplied point-in-time evidence. There has been no production drain activation or candidate upload. GitHub main verification completed at `0c3b5bafdc65d65d50f48ca5785cde5c3b9f20d5`. AI-only barrier feasibility is proposed. FYP Report Writing remains open and final release is on hold.

## V23-H AI-only admission barrier feasibility

- No supported AI-only barrier was found. The existing feature flag removes recovery routes and the shared drain affects locked non-AI functionality. A Firestore transaction-level admission gate is proposed. The current legacy Worker does not honor such a gate.
- Eight existing focused Node tests passed with zero failures or skips. They cover current races, expiry, rollback counterexamples and midnight settlement. No proposed barrier was implemented or tested. Production cutover and final release remain on hold.

## V23-I local backend completion

- Canonical backend regression passed 776/776. The separate three-version fake-store transition test passed 1/1. All three Wrangler 4.173.1 dry-run builds passed. Syntax checks passed. The initial request-budget failure was resolved by including the control in the existing batch read.
- `functions/test/ai-quota.test.js` covers invalid control state, atomic closure, generation fencing, reopening and legacy overlap. `functions/test/shared-application.test.mjs` verifies zero charge and dispatch on closure, original result recovery and continued Saved Recipes and Staff access.
- V23-I GitHub publication was verified at `0682ade206337f0dabab08e078a561e5d1deec36`. No production control record, operator route, upload or deployment was created. FYP Report Writing remains open and final release remains on hold.

## V23-J production cutover checkpoint

- Repository and external artifacts verified. Production metadata readback matched the existing deployment and its 100 percent allocation.
- Task 03 blocked. No supported production operator invocation for the generation-checked setter was established. Control state, generation and fresh opening-day quota remain unknown. Tasks 04 through 13 were not executed. No production quota was consumed.
- V23-J documentation publication was independently verified at `596f949e0f689f91c9bd04e51f80dc20759a2f22`. Production cutover, physical acceptance and final release remain on hold.

## V23-K operator resolution checkpoint

- All three V23-I artifact hashes, input files and provenance manifests matched. The credential-free external adapter fixture and two focused Node tests passed. Existing production metadata matched V23-J.
- No verified Google IAM server identity or production Firestore transaction path was established. The provided brief ended during Task 07. No production control read, mutation, upload, activation or quota consumption occurred. The production operator and full execution scope remain unresolved.

## V23 simplified AI finalization

- The user canceled Google Cloud CLI installation, ADC setup and extra Firestore SDK tooling and deferred complex cutover. Existing security controls, candidate artifacts and production configuration are preserved.
- Fixed exact photo matching for titles enclosed in straight or curly single quotes. Existing catalog assets and neutral fallback were preserved. Focused Flutter verification passed 212/212 and targeted Node verification passed 8/8 with zero failures or skips. Focused Dart analysis reported no issues.
- Local source and fixtures cover stable titles, selected locale, one-serving declarations, inventory and expiry, shared quota, cache and duplicate handling, Saved Recipes and Cook Now quantity consistency. Live Groq English/Malay quality, culinary accuracy, production quota and physical Android acceptance remain pending. No deployment, production quota spend or APK rebuild occurred.

## V23 final documentation and GitHub checkpoint

- The previous V23-L tooling approval is superseded. Google Cloud CLI installation, Google ADC setup and additional Firestore SDK operator tooling are canceled. They were neither installed nor used during V23 simplified finalization and are excluded from approved requirements. Complex cutover is deferred.
- Prior evidence remains 212 Flutter passes, eight Node passes, clean targeted Dart analysis and 915 matching protected hashes. The exact photo matcher accepts quoted catalog titles. Existing assets, layout and the accepted V22 APK are preserved. The shared 20-attempt Malaysia-midnight quota remains locally verified. Production quota, live recipe quality, backend compatibility and physical acceptance remain pending.
- Publication of the two verified Dart files and six documents awaits remote verification. FYP Report Writing remains open and final release remains on hold.

## Scoped final architecture and cleanup

- Removed only `lib/widgets/dashboard/dashboard_style.dart` after checking its path and sole symbol across tracked files. Focused Dashboard, premium Dashboard and avatar tests passed 65/65, and targeted Dart analysis reported no issues.
- Git-visible working-tree files present went from 923 to 922. Tracked asset files stayed at 225. Direct Flutter dependencies stayed at 10 runtime and three development entries, root Node dependencies at zero, and the nested Worker feasibility package at three development dependencies. Android dependency declarations and all manifests and lockfiles were preserved.
- Existing UI, routes, assets, production source and recovery contracts were preserved. Production AI acceptance remains deferred, FYP Report Writing remains open and final release remains on hold.

## Final system verification

- Verified source checkpoint `ac294924a8518f21498f3da36285359ff3f8821a`. Flutter analysis found zero errors, warnings or informational findings. The selected Flutter suite passed 1134 tests with zero failures and 4 opt-in screenshot skips. The backend suite passed 1,294 tests with zero failures or skips.
- Local coverage included authentication and sessions, workspace isolation and staff invitations, inventory lifecycle and stock history, journal recovery and offline restrictions, V23 AI and quota, Saved Recipes and Cook Now, and responsive UI, themes and locales. No defect was reproduced by these checks.
- Existing V22 physical acceptance and the previously reported ten inventory/offline checks remain historical evidence. No device or live verification was executed in this batch. Production AI acceptance is deferred. FYP Report Writing is open and final release remains on hold.
- Exact commands and logs are in `C:/Users/23000/AppData/Local/Temp/velora-final-verification-4100f613-7add-4bd4-8f12-c2348db80077`. Source, tests, assets, configuration and golden references remain under permanent full lock.

## Production AI compatibility readback

- GitHub and local baseline matched `46d9e972061db013412fa20b6f9677b9506d3bd1`. Cloudflare deployment, settings and version metadata confirmed the prior version and 100 percent traffic allocation, without source or module hash parity evidence.
- V22 historical and V23 source contracts differ for locale handling and quota. V23 APK readiness remains blocked. Neither deployed recipe quality nor deployed recovery and quota behavior was independently exercised.
- Reused final verification evidence: 2,428 passes, four screenshot skips, zero failures and clean Flutter analysis. No suites were rerun. No production quota was consumed. FYP Report Writing is open and final release is on hold.

## Lightweight production readiness

The existing setter remains a trusted library function without a newly identified authorized production caller or committed-state readback. Prior verification evidence was reused. Prioritize production completion, final APK, physical acceptance and handover before resuming FYP Report Writing. The report remains open.

## Existing runtime authorization checkpoint

User-confirmed IAM roles support backend Firestore access. No authorized production setter and committed-state readback caller was identified. Production execution remains blocked. The role evidence was supplied by the user. No production state was read or changed in this batch.

## AI and Cook Now repair checkpoint

- Confirmed inconsistent readiness for exact mixed-unit quantities. Recipe Details and Cook Now now match Discover. The local Flutter widget confirms Flour is ready while deduction remains disabled without transport. Exact reported Flour and Salad balances were verified with local fixtures. The accepted V22 APK SHA-256 still matches.
- Focused Flutter tests passed 267/267, Node tests passed 9/9 and Dart analysis was clean. The historical V22 build command did not record Cook Now qualification. Embedded flag, production route compatibility and physical deduction remain unverified. Complete Banana Pancake balances require the original ingredient quantities and starting stock. No accurate catalog image was identified for either reported recipe.
- Active development remains on main with a V22-compatible readiness patch. The approved external V22 backport was applied and verified against the two reviewed files. The qualified build is complete. Physical acceptance remains pending. V23 deployment stays deferred and administrative proposals stay canceled.

## V22 Cook Now backport evidence

- External workspace: `C:/Users/23000/AppData/Local/Temp/velora-v22-backport-6a5c4a49-ac93-4716-9f21-ac97b9600615`. Patch SHA-256 `6ffe899c777768b1507fec855ab72867935273a94fd87ca29ec6ad5f41d6d136`. Application to the V22 checkpoint and source comparison passed. Reused prior 267 Flutter and nine Node passes without reruns.
- Production metadata confirmed deployment `b8e9dfd0-b2ad-4eb2-a6b2-8ee21721fcfc`, active version `1c72699d-347b-4e7b-85ce-eb83314f1596` at 100 percent and the Cook Now production flag. No live route call was made. Accepted V22 APK hash matched, while the recorded build command omits client qualification. Embedded flag remains unverified.

## Qualified V22-based build 23 evidence

- Output `C:/Users/23000/Downloads/VELORA-V23.apk`. SHA-256 `1846635dacea68399624ed099039b6cb7a6be0dfe32a3befecac8b8aed6bfec8`. The exported copy matches the release output.
- Verified package `com.example.velora`, version `1.0.0`, build `23` and APK Signature Scheme v2. The existing Android Debug certificate matches accepted V22 signer SHA-256 `d34d110ba42eb61d5a3643a9e8a9ac49e148e0074ab13268401564498abb403d`. The accepted V22 APK still matches its recorded hash.
- Build used the isolated V22 source and verified backport described above. REAL build flags included Cook Now production qualification. Prior offline test results were reused. Live compatibility and physical acceptance remain pending.

## User-confirmed physical Android inventory and offline test

The user confirmed **10 passed, 0 failed** for the physical Android Inventory Persistence & Limited Offline Consistency Test. Login succeeded. The user added 10 pcs, recorded one Stock History transaction for Stock Out of 2 pcs, and confirmed a final balance of 8 pcs. The app restarted successfully and still showed 8 pcs. Limited Offline Mode and internet reconnection worked, and inventory and history remained consistent. This evidence covers persistence and offline consistency. Direct SQLite inspection and interrupted transaction recovery remain unverified.

## Dated historical records

The following results relate to earlier checkpoints and artifacts. They preserve earlier requirements, implementation and verification history. The current V22 scope, APK identity and acceptance appear above.

## Module 08 global typography, 2026-12-13 MYT

Plus Jakarta Sans is the global application font in Light and Dark Mode. Flutter bundles the original Regular (400), Medium (500) and Semibold (600) TrueType files and their SIL Open Font License 1.1 copyright notice. The files come from the [pinned Tokotype upstream source](https://github.com/tokotype/PlusJakartaSans/tree/163c006ff169bbb932757276b98a26f36a1409d8).

Manual Chrome acceptance covers English and Malay, mobile widths, enlarged text, keyboard insets, dialogs and bottom sheets, and the signed-in Owner and Staff paths. Cook Now confirmation remains disabled pending live qualification.

## Historical checkpoint, 2026-12-03 MYT

| Checkpoint | Observed state |
| --- | --- |
| Repository | The cleanup started on `main` at `d6267006ca053f13d4014ebd1a9468fe0c0a6b2d`, with an empty staging area and pending source cleanup. Live GitHub HEAD was not checked. |
| REAL project and package | Firebase `velora-73222`, Android `com.example.velora`. |
| Production Worker | Historical read-back recorded `rest-api` version `190ca9e2-9609-4e64-8175-021355af9d71` at 100% in deployment `a3d6226d-1bad-4a87-926b-0eead0c5b42a`. Live status was not checked during reconciliation. |
| REAL Android smartphone | Functional acceptance passed according to the user. The [local APK](../.dart_tool/mobile-acceptance/20261203-054739-965/velora-real-profile-workspace-repaired.apk) matches the recorded SHA-256 `B3E0A1F06C2DEE0058CCD9D6A644B44240F04F4506DBCE0D0A82F2515B8A5A42`. Final release acceptance remains pending. Tablet acceptance is deferred. iOS and Web are optional release targets. |
| Firestore Rules | The tracked local source uses the recorded `3ed9aa40-01b6-42d4-b490-5be6bf509376` candidate plus verified-email checks for general workspace reads and membership-mapping reads. Owner bootstrap remains on the Worker. Local source SHA-256 `D6B3E0EE56AE314B39E6EA2E6ABF7487AFDD980663262CA3AB437551676E6702`. Production parity requires separately approved publication and acceptance. |
| Current and next milestones | Complete manual legacy retirement and offline source verification, then save the cleanup checkpoint to GitHub. Groq, DeepSeek, Shared Saved Recipes, Smart Notifications and final smartphone acceptance remain separate milestones. |

The [master roadmap](ROADMAP.md#on-hold) records the release order and deferred platforms.

The shared Flutter app uses Firebase Authentication, business-scoped Firestore and SDK inventory transactions. It includes setup, dashboard, inventory search, filters and sorting, stock and activity histories, profile, verified Team Management and Limited Offline Mode. The Worker handles protected provisioning and Staff operations, Brevo sends transactional invitations, and journals preserve uncertain outcomes. See the [architecture](ARCHITECTURE.md), [specification](SPEC.md) and [roadmap](ROADMAP.md).

Version `1733924d-addf-4749-b534-8691d130e971` remains the recorded Worker rollback checkpoint.

The user reported completing Brevo sender verification, key generation and Dashboard configuration. Active version metadata confirms the bindings `BREVO_API_KEY`, `BREVO_SENDER_EMAIL` and `BREVO_SENDER_NAME`. The user subsequently confirmed REAL Brevo inbox receipt. The user manages provider credentials manually, including the planned Groq key before activation.

## Legacy source cleanup, 2026-12-03 MYT

The supported startup rejects retired Firebase Emulator and demo settings before initialization. Business Setup uses the protected Worker for REAL workspace creation. Offline recipe tests use injected fixtures and the app retains a static sample preview. The indexed journal and the direct Firestore inventory path remain part of the shared application.

The workspace, Staff and Team emulator deletions predate this pass. Linked AI1, AI1 Mock and Recipe Connectivity harness files await manual retirement. Flutter uses explicit transport injection for retained offline adapter tests. The Flutter callable plugin and the Node Rules emulator test dependency have been removed from the tracked package graphs. That historical checkpoint retained the Node callable entry point for SDK and test consumers. The current checkout has retired the entry point and retains the offline adapters. See the [roadmap](ROADMAP.md#earlier-repository-maintenance-plan).

Strict Flutter Analyze passed. The affected Flutter regression passed 1,806 tests with zero failures and zero skips. The default offline Node regression passed 387 tests, and the targeted Worker and HTTP regression passed 545 tests. Both Node runs had zero failures and zero skips. These results cover the local source. A fresh Android release build and final smartphone acceptance remain pending.

## Session Stability and Staff Removal, 2026-12-01 MYT

- **REAL Web, user-reported.** 8 PASS, 0 FAIL, 1 NOT VERIFIED on the [corrected Web build](../.dart_tool/staff-removal-journal-fix/web/index.html). The roster refreshed, online Staff lost access, relogin granted no former workspace access, Owner inventory was preserved and exactly one Brevo removal email reached the Staff inbox. The report did not map the remaining result to a specific check. Consumed-invitation and offline Staff revocation evidence remain open.
- **Android build verified locally.** The [REAL APK](../.dart_tool/staff-removal-journal-fix/velora-real-staff-removal-journal-fix.apk) includes the same Staff Removal journal fix. Package, prior signer, Firebase project, REST endpoint and direct Firestore inventory configuration passed verification. Install in place with `adb install -r` to retain local app data and recovery journals. See the [verification record](../.dart_tool/staff-removal-journal-fix/android-build-verification.json).

- **LOCAL PASS.** An SDK-shaped Auth stream regression dispatched only the first roster request. Team operations now request fresh subscriptions. Workspace startup authority timeouts display a connection retry. A confirmed Staff tombstone clears the workspace session and routes to Login with **Workspace access removed**. The intermittent device symptom and the previously attempted REAL removal remain **NOT VERIFIED**.
- **LOCAL PASS.** The Owner flow journals the removal before dispatch. **Remove** on the same target episode checks the original receipt after an unconfirmed outcome. A missing receipt leaves the journal pending. The Worker uses the new canonical removal receipt to permit a single post-commit Brevo attempt. Provider acceptance, rejection and an unknown response have distinct log outcomes. Inbox delivery requires its own check. If the commit acknowledgement is lost before dispatch, later observation can confirm removal and leaves email delivery unattempted.
- **LOCAL PASS.** Matching REAL artifacts are recorded in the [release manifest](../.dart_tool/session-removal-release/build-manifest.json). The [Android APK](../.dart_tool/session-removal-release/velora-real-session-removal.apk) uses the existing package and signer. The [acceptance Web build](../.dart_tool/session-removal-release/web/index.html) allows the approved localhost origin. Direct Firestore inventory is enabled on both. Earlier user-reported onboarding, synchronization and offline-read results remain historical evidence.
- **LOCAL PASS.** Final checks passed 396 focused Flutter tests, 348 focused backend tests and 405 standard backend tests. The backend counts cover separate invocations. Dart analysis found no issues in the changed files.
- **Worker deployed.** The [deployment readback](../.dart_tool/session-removal-release/worker/deployment-readback.json) records the candidate digest, deployment and rollback version. The journal fix is client-side.
- **REAL acceptance pending.** On Android phone and physical tablet, verify cold start, restored login, background and resume, cached inventory, and reconnect. Recover any pending stock operation by checking its original result. Verify that the original consumed invitation cannot grant access. Use a separately approved active Staff account for an offline revocation test. Open inventory online, disconnect Staff, confirm one removal from the Owner session, then reconnect Staff and verify return to Login and denial of former workspace access.

## Team Management and Brevo, 2026-11-29 MYT

- **REAL failure, user-reported.** Chrome at `http://localhost:58561` showed the generic invitation error for the Café business `adasda`. The email field stayed populated and the pending list was empty. Read-only Firestore found one matching active business, with zero invitations and zero issuance receipts. Cloudflare served version `f96b9bf2-0aa0-440f-8b95-69af207c8130` at 100%. Retained Worker events showed roster requests and did not identify the reported create attempt.
- **LOCAL PASS for the pre-dispatch fix.** The user later reported no observed OPTIONS or POST for invitation creation. The client regression reproduced the same generic failure after the initial invitation list. Firebase Auth closes the reused stream when the list's last listener cancels. The next Send interpreted the closed stream as a session change before recovery preparation or HTTP. Each invitation operation now opens its own Auth stream. Genuine session changes before dispatch receive specific guidance. The fixed regression passed the initial list plus two explicit sends, and the focused Flutter suites passed 224 tests with 29 skips. Signed-in REAL testing of the corrected build and inbox delivery remain open.
- **Corrected builds.** The [Android APK](../.dart_tool/team-invitations-auth-stream/velora-real-team-invitations-auth-stream.apk) and [localhost Web release](../.dart_tool/team-invitations-auth-stream/web/index.html) use the same source snapshot in the [updated build manifest](../.dart_tool/team-invitations-auth-stream/build-manifest.json). The APK retains package and signer compatibility. A local-only headless Chrome probe reproduced the stream cancellation and verified fresh subscriptions. The Flutter Chrome test launcher stalled before the test body. Backend deployment and REAL acceptance remain distinct.
- **REAL, user-reported.** One verified Owner opened Team Management and saw the Owner entry, `Verified Members (1)` and Invite Staff. A different verified Owner could open Profile and the existing business but saw “Team members unavailable” and “The team service is busy.” The user also observed a pending, email-bound invitation record in REAL Firestore. That record establishes issuance only.
- **DEPLOYED baseline.** Cloudflare confirmed `rest-api` version `0c8cb4cb-2a6b-4241-ace6-a7044df28995` at 100% in deployment `00381562-7142-4524-b789-203992b12df0`. Matching trace IDs tie three Staff roster calls at 23:14:52, 23:15:54 and 23:19:57 MYT on 2026-11-28 to per-account admission denials. When denied, two attributed permits were over a minute past their replay window. Shared project and pre-authentication counts were below their limits. The server returns HTTP 429 for that admission denial. The Owner account and reason those permits were left open remain unverified.
- **LOCAL implementation.** The Worker reclaims attributed capacity two minutes after the existing 30-second replay window. It retains the existing project, pre-authentication and account limits, the pre-authentication repair and tracked OAuth settlement. The shared Flutter app presents the verified business and category, active membership and pending invitations. Owners use one email field and Send Invitation. Each pending entry can be revoked after confirmation, and a Staff entry can be removed after confirmation.
- **LOCAL email integration.** A committed invitation is eligible for one Brevo request. The Worker reports provider acceptance, rejection, uncertainty or unavailable configuration separately from issuance. After any confirmed issuance the email field clears. When sending is unavailable, rejected or uncertain, the page offers private code sharing. A matching active address in the same business is rejected transactionally. Each invitation keeps its own 24-hour expiry, hashed credential and single-use redemption. The existing journal still prevents automatic replay when issuance is uncertain.
- **LOCAL PASS.** Focused checks passed 535 backend and 351 Flutter tests, with 29 Flutter skips. The Android APK and local REAL Web artifact built from the same application snapshot. Android package `com.example.velora` retains the previous signer. The Worker candidate passed Wrangler dry-run.
- **DEPLOYED AND VERIFIED.** On 2026-11-29 at 01:52:23 MYT, `rest-api` version `f96b9bf2-0aa0-440f-8b95-69af207c8130` took 100% of traffic in deployment `7cda638c-9642-430e-906a-c4ab23cbca49`. The downloaded module matched the approved SHA-256 `6EA681F57DAB107DCF19A49CD9DC79042475B12B552E7A4BBB1DBBEF5AE79906`. The candidate inherited the Brevo secret from undeployed Dashboard Save version `f38fa676-75ff-4cd1-b90f-85181bd8fe55`; both sender values matched. The existing limits, namespace, migration tag, token-source binding, runtime and observability matched baseline. The rollback version is `0c8cb4cb-2a6b-4241-ace6-a7044df28995`.
- **HTTP PASS.** Localhost preflights returned 204 and GETs returned 405 for `/staff/list`, `/staff/create` and `/workspace/create`. An external-origin Staff preflight returned 403.
- **REAL Chrome issuance PASS for Cafe D Mana.** The corrected client cleared the email field and showed the pending invitation, code and expiration. Read-only Firestore confirmed one pending invitation and matching issuance receipt at 02:31:05 MYT on 2026-11-29. The invitation expires at 02:31:05 MYT on 2026-11-30. The UI reported uncertain email status. The recipient did not receive the email, and the user reported zero Brevo transactional logs for the window.
- **Brevo root cause confirmed.** The deployed module used `redirect: "error"`. Native Workers fetch throws a TypeError before HTTP dispatch, which the adapter classified as uncertain. Cloudflare retained a nearby roster event. Per-invocation logging and traces were disabled, so there is no retained create or outbound trace for the attempt. Workerd reproduced the deployed behavior with zero outbound requests. [Cloudflare Workers Request API](https://developers.cloudflare.com/workers/runtime-apis/request/)
- **LOCAL fix verified.** The adapter uses `redirect: "manual"`. Workerd reached the simulated Brevo endpoint once and treated a redirect as uncertain without following it. All 214 focused tests passed. The [Worker candidate](../.dart_tool/team-invitations-brevo-redirect/build-manifest.json) passed Wrangler dry-run and changes only the redirect setting and its comment. The corrected Android and Web artifacts are reused.
- **BREVO FIX DEPLOYED AND VERIFIED.** At 02:44:52 MYT on 2026-11-29, version `1733924d-addf-4749-b534-8691d130e971` took 100% of traffic in deployment `e745e2c0-682d-42e3-bc00-c7e228239005`. The downloaded module SHA-256 matches the approved `a2b2612962d218e30d6a7f8dcaaa1327132873dabafb02de18f4b0ad6d58845c`. Cloudflare readback confirmed the same secret binding, sender and runtime variables, service binding, Durable Object namespace, migration tag, admission limits and observability settings. The rollback checkpoint is version `f96b9bf2-0aa0-440f-8b95-69af207c8130` from deployment `7cda638c-9642-430e-906a-c4ab23cbca49`.
- **REAL Brevo inbox delivery PASS, user-confirmed.** The user confirmed actual delivery following deployment. REAL signed-in roster reliability and Staff lifecycle acceptance remain open.

## Staff account onboarding, 2026-12-01 MYT

- **Root cause.** The Login invitation action called password sign-in before opening redemption. Registration was available only through the Owner flow.
- **Shared Flutter fix.** **Join with an Invitation** opens the shared registration form with an invited email and code. Existing invitees can choose **Log in to join**. The existing Firebase registration flow sends verification and requires sign-in. The code stays in memory through verification and is available for explicit redemption. After an app restart, re-enter it from the original invitation. After redemption, the canonical workspace gate resolves Staff membership and opens the invited business. Normal **Log In** still resolves Owner or Staff membership from email and password.
- **Matching REAL builds.** The [Android APK](../.dart_tool/staff-onboarding-release/velora-real-staff-onboarding.apk) and [localhost Web artifact](../.dart_tool/staff-onboarding-release/web/index.html) share the same application snapshot. The APK retains package `com.example.velora` and the prior signer. Details are in the [build manifest](../.dart_tool/staff-onboarding-release/build-manifest.json).
- **Focused verification.** The new registration and post-redemption routing regressions passed. Across the selected Flutter tests, 329 passed and 29 skipped. One Stock Out recovery assertion failed and reproduced with the pre-onboarding gate. The 166 invitation and Staff backend tests and seven offline inventory Rules source checks passed.
- **REAL acceptance pending.** Use the corrected clients to register with a fresh private invitation, verify the email, and redeem. Check the Dashboard business name and category, ordinary inventory access, password-only relogin, and access denial after removal. Record Web, Android phone and physical tablet separately.

## Platform priorities and prior cross-platform evidence

The REAL Android smartphone is the first release and UAT target. Tablet acceptance is deferred. iOS and Web are optional. Keep shared behavior in Flutter and use platform adapters for storage, lifecycle and notifications. Record build checks and REAL functional acceptance separately for each target that is exercised.

The following records document prior Android and Web work.

The REAL Chrome profiles explicitly opt in to Workspace and Staff access from `http://localhost:58561`. Production builds keep that opt-in off. Workspace creation uses the existing IndexedDB recovery journal on Web and SQLite on Android. Both use the same authenticated Worker provisioning path and direct Firestore inventory. Journals stay in their original device or browser origin.

The consolidated recovery APK and Web output were built from source snapshot `01FDB0F57E02F09D89DA1C43FA4A7368C0E6A82251F2D5F1AE0FB5079E07D638`. The Chrome IndexedDB probe and Worker preflights passed. The Flutter Chrome journal suite stalled before executing cases. The prior REAL Android inventory, history, dashboard and restart readbacks remain accepted.

### REAL Android and Web functional acceptance

The user reported **PASS** for installing the latest recovery APK, signing in as Owner, opening an existing workspace, saving a fresh uniquely named item, seeing Stock History and Activity History update, minimizing and resuming, temporarily disconnecting, viewing cached data offline and restoring internet connectivity. The earlier Android Add failure did not recur in this independent submission.

The user also reported **PASS** for Inventory Recovery **Check outcome** and Android–Web inventory data synchronization. Earlier Chrome inventory passes still stand.

The user reported that the Android offline notification clears automatically within several seconds of internet restoration. Automatic recovery of workspace authorization remains unverified. The existing Chrome workspace can be used now for Settings persistence, reconnection, and Staff lifecycle acceptance while Android Workspace Creation remains open. See the [REAL acceptance record](../.dart_tool/cross-platform-recovery/acceptance.md).

Verified active Owners and Staff share ordinary inventory access in their workspace through the deployed Rules. Protected workspace administration and team mutations remain Owner-only. A pending Add protects the same normalized item name and its deterministic document, while other pending inventory changes protect their item document. An overlap rejected before dispatch leaves the new form editable and preserves the original recovery record.

### Workspace category and business identity

In the shared Flutter app, **Workspace** displays the verified F&B category and **Business Name** displays the individual business name in Profile. Setup and its summary use the Workspace category label. Dashboard, Team Management, and the Owner invitation screen display the current business and its category from the verified session when available. Existing businesses and legacy category values display without a Firestore migration.

Different verified Owner accounts can each create a business in the same category. The creation transaction checks the account's canonical membership and creates a unique business ID and Owner membership. The category is a display classification. Inventory, histories, Staff access, and recovery remain scoped to the unique business ID. An account retains one active business membership.

Local verification passed 353 Flutter checks with 29 skipped and 169 backend cases. It covered all nine categories, legacy aliases, Owner and Staff identity display, separate same-category businesses, scoped inventory operations, invitation and removal behavior, and recovery. REAL category display, same-category creation, and the remaining Staff lifecycle are tracked in the [acceptance record](../.dart_tool/cross-platform-recovery/acceptance.md#workspace-category-and-multiple-business-acceptance).

## Local inventory milestone, 2026-11-28

The Firebase-first inventory implementation uses the existing verified workspace, durable journal and deterministic operation addresses. Direct Firestore is the REAL client's default for Add, metadata edit, archive, restore and stock adjustments. `VELORA_FIRESTORE_INVENTORY=false` retains the REST rollback build and original recovery path. Deployed Rules authorize verified active Owners and Staff in their own workspace.

VELORA applies High Security to authentication, account protection, workspace privacy and membership integrity. Standard Security covers inventory, history and normal workspace operations, including Owner-only staff administration. Basic Security covers local search, filters and preferences. Critical Security covers API keys, backend credentials and privileged service identities. These are project design classifications.

The user reported all seven REAL Chrome Add checks passed. Read-only Firestore verification found exactly one item, one initial stock movement and one creation activity for the accepted `milk` operation at 3 kg. Full membership ruleset `87a5470a-6169-4049-9afe-2996fc4bf923` is active in `velora-73222`. Its verified source hash is `028B08BC09CE0492BF7EE26EB46C065C173C0E821A166D25E583B9C6C4C7244F`, which passed the compiler and all 52 mocked semantic cases. The restricted Add ruleset `7416287f-a465-4260-80c9-8e8351a91ca3` is the preserved rollback.

The user reported REAL Owner acceptance for Add, Edit, Stock In, Stock Out, both histories, Archive, Restore, Dashboard and reload persistence. The test item was renamed to Fresh Milk and ended at 4 kg. Substring search and its empty state passed. Prior coverage for category, stock and expiry filters and sorting remains unconfirmed.

Workspace creation remains on the protected Worker. Setup waits for durable recovery before enabling submission. A definite existing-membership response switches setup to canonical access recheck. The historical Rembayang attempt returned HTTP 429 and read-only reconciliation found no exact-name workspace or canonical membership for that account. Its rejecting layer remains unknown.

The fresh Android Workspace Creation attempt on 2026-11-28 MYT failed with “Workspace setup is busy. Wait a moment, then try again.” Its exact time, HTTP status and request correlation are unverified. Read-only application logs from `rest-api` revision `0300dec2-a99d-4ce5-9e40-b1d7692475d3` show `shared-pre-auth-limit` at 19:14:37.767 and 20:21:46.873 MYT. Both events showed two of two pre-authentication slots occupied. All four running permits were at least a minute past the replay window. The configured project limit of eight and per-account limit of two were not the rejecting checks in those events.

The Worker repair uses the existing 30-second permit window to recover expired unattributed slots and fences late attribution before protected dispatch. Attributed work remains held until settlement. The current checkout also retains tracked OAuth work awaiting settlement. The targeted offline admission and Workspace Creation suites passed 95 cases.

On 2026-11-28 at 20:41:09 MYT, the approved `rest-api` version `6fdc4d69-90b4-4566-a751-17c51610014c` went active at 100% under deployment `7873f5b9-d4d2-4906-990d-8f6a379dd51a`. The downloaded module matched SHA-256 `516FAE5875D522412D9CC15A71F599A5A788E9A4DB81DCA5828AB37136F86E27`. Runtime, bindings, Durable Object namespace and migration tag, and logging settings matched baseline. The Chrome CORS preflight returned 204 and GET returned the expected 405. Rollback version `0300dec2-a99d-4ce5-9e40-b1d7692475d3` remains available.

The user reported **REAL PASS** for Chrome Workspace Creation on 2026-11-28 MYT after the Worker repair. The exact submission time was not recorded. Original automatic Dashboard routing, Owner access after reload, and Business Settings and inventory preference persistence remain **NOT VERIFIED**. Android Workspace Creation after the repair and its Dashboard and persistence checks are **NOT VERIFIED**. The [REAL acceptance record](../.dart_tool/cross-platform-recovery/acceptance.md) lists the remaining checks for each platform.

The user later reported a separate **REAL FAIL** for the Catering Adi creation attempt in Chrome. Its timestamp, response, and account eligibility were unavailable. An offline execution of the previously deployed provisioning function reproduced the matching `invalid-argument` when the account had no membership. The first validator accepted Catering, then a second allowlist permitted only Café, Restaurant, and Bakery for new workspaces. The first validator also omitted Beverage Shop, Food Stall / Kiosk, and Food Truck. The reported preferences and an omitted or blank address passed validation. Workspace eligibility is checked by canonical user mapping, with no app-wide workspace count check.

The validation repair replaces the two allowlists with one canonical list and adds optional field feedback for updated clients. Existing clients retain the same HTTP status and JSON response contract. On 2026-11-28 at 22:45:48 MYT, Cloudflare activated Worker version `0c8cb4cb-2a6b-4241-ace6-a7044df28995` at 100% under deployment `00381562-7142-4524-b789-203992b12df0`. The deployed module matched SHA-256 `4C7CEC18374F44D61853FF41F78BE7A1A9B5C7C59D17014710C78A5091614D38`. The admission coordinator, bindings, Durable Object namespace and migration tag, runtime, and logging matched the baseline. Read-only Workspace Creation OPTIONS and GET returned 204 and 405 respectively. Version `6fdc4d69-90b4-4566-a751-17c51610014c` is available for rollback. REAL Catering creation, Dashboard routing and persistence on Chrome and Android remain open.

The user also reported **REAL PASS** for opening the Owner Staff Invitation page, creating an invitation, and seeing a one-time code and expiry in Chrome. Redemption, revocation and denied redemption, removal and access denial, and Android parity are **NOT VERIFIED**. Revoke the invitation whose code appeared in a screenshot before issuing a replacement.

Normal workspace sessions preserve access across minimize and resume. Reverification shares one in-flight check and uses bounded recovery for transient network interruptions. Direct Firestore inventory now checks original receipts automatically after an uncertain acknowledgement and sweeps pending records on verified reconnect or resume. Add can close automatically when its original receipt is found. Other open forms retain their manual fallback if acknowledgement arrives after their submission returns. The original Android chicken operation remains unresolved pending journal-based verification. The updated Android and Web builds passed locally and require REAL reliability acceptance.

Exact historical results for `chicken`, `ikan` and `agagag` have not been supplied. Their outcomes remain unknown. Preserve the existing recovery records.

Limited Offline Mode retains confirmed inventory, history, activity and available recipe reads in the same verified session. Mutations require online authority and a successful Firebase server preflight. Reconnection refreshes Auth claims and resolves canonical membership. A new outage invalidates earlier pending verification results. Read cache is bounded in memory and cleared when that session is invalidated. Durable journals retain unresolved operations across restart.

Local verification during resumption passed 2,683 Flutter tests with 92 skips, 126 final focused Flutter regressions, 401 standard backend tests and 242 additional backend contracts. The focused and broad counts overlap. Final Dart analysis reports zero errors, zero warnings and five existing informational lints. Offline Android release and local REAL Web release builds passed. APK identity, checksum and exact commands are recorded in the inventory runbook. The Rules checks exercise source contracts. Rules compilation, deployed enforcement, live reconciliation and Android/HTTPS Web acceptance require the owner's controlled review.

At that checkpoint, the repository was on `main` at `bdb49275d672a598af60a9ae0f18762c8359a6d8` with existing uncommitted work. The manual cutover procedure covers deployed baseline preservation, prior uncertain operations, older clients and rollback. [Inventory deployment and acceptance runbook](firebase/inventory-cutover.md)

## Historical source and verification snapshot, 2026-11-02 MYT

Earlier source and acceptance evidence follows. Current behavior and rollout evidence are above.

### Checkpoint

- Branch: `main`.
- HEAD: `03e853ad54960e022568d3e8647d34f73ff06d18` (`03e853a`), `fix: improve inventory integrity and expiry consistency` (Phase 2.4C).
- Locally recorded `origin/main` matches HEAD; no remote fetch was performed.
- Working tree was clean before this documentation task. Current next phase: **2.4D**, not started by this task.

### Implemented in source at that checkpoint

#### Workspace and trusted backend

Firebase Auth feeds `WorkspaceGate` and a read-only transactional resolver. Missing membership routes to business setup; invalid or unavailable membership fails closed. `createWorkspace` atomically creates cafe, owner membership and account-to-cafe mapping, with verified retry behavior. Mapping, member, cafe and owner consistency determine access; a personal profile role is not authority. Owner and staff inventory operations are supported for valid memberships.

Four callable exports in `functions/src/index.js` run in `asia-southeast1`: `createWorkspace`, `createInventoryItem`, `updateInventoryItem`, `adjustInventoryStock`. Backend transactions derive the actor from Auth and resolve the cafe server-side rather than accepting client authority fields.

#### Inventory and stock

- Scoped reads use `cafes/{cafeId}/inventory`. Home passes a verified session/repository to Inventory, Dashboard, Alerts and AI Insights.
- Add Item supports name, category, integer quantity, unit and expiry date through the create callable. Creation atomically writes the item, an `initial_stock` movement and an activity event, with request/payload-based idempotency.
- Item Details supports metadata editing, Stock In, Stock Out and Stock History. Metadata updates reject quantity changes, check expected version and atomically record activity, including no-op outcomes.
- Stock adjustments require positive safe-integer amounts, reject insufficient stock/overflow and stale versions, and atomically update quantity/version plus movement and activity. Unchanged retries reuse idempotency keys; conflicting payloads are rejected. The UI provides explicit Confirm Stock In/Out submission, prevents duplicate submission and provides stale-stock reload handling.
- Stock History is read-only and item/cafe scoped. It validates movement data and arithmetic, orders newest first, pages 20 records using document cursors, and supports loading, empty, retry and load-more error states. The emulator index draft includes `itemId` plus descending `createdAt` for movements.
- Low-stock presentation currently uses the shared fallback threshold **quantity <= 5**.

History evidence: `b956b00` introduced secure cafe inventory operations; `9fa2456` fixed stock confirmation; `f1606b2` added Stock History; `531ce1d` hardened history validation/pagination. This does not imply secure deletion/archive is implemented.

#### Phase 2.4B: containment (`d5308c8`)

Removed legacy Cook Now stock mutation paths. The older `CookNowService` throws before mutation; `CookNowDeductionService.isSupported` is false and returns an unavailable result. Recipe detail handling guards the workflow. Containment tests cover these entry points.

#### Phase 2.4C: inventory integrity (`03e853a`)

- Strict required-field/schema parsing replaces fabricated defaults for malformed inventory; repository parsing failures become safe errors. Supported absent legacy unit/version fields default to `pcs`/`1`; schema version may be absent, but unsupported explicit versions fail.
- Firestore expiry timestamps preserve canonical UTC date components. Shared calendar-day classification/labels apply across Inventory, Dashboard, Alerts and relevant suggestion helpers: near expiry is **today through day 3 inclusive**, excluding expired items.
- Add Item photo and purchase-price inputs were removed because they were not supported by that UI's create workflow.
- Added integrity and safe-error tests and updated presentation fixtures/expectations.

### Verification record at that checkpoint

| Evidence | Status as of 2026-11-02 |
| --- | --- |
| Phase 2.4C automated result | **303 passed, 5 skipped, 0 failed**, based on the previous Codex report, as confirmed by the user. Not rerun during documentation setup. Original execution date, exact command and full output were not independently checked in this task. Do not extend this result to backend/rules/integration suites. |
| Test source inspected | Flutter workspace, inventory, stock/history, integrity, AI-scoping and Cook Now containment coverage; backend unit, rules and callable emulator integration tests exist. Five visual test files have opt-in screenshot skip flags; the historical skip reasons were not independently verified. |
| Phase 2.4C manual Chrome acceptance | **User-reported PASS** across all eight previously agreed checklist sections: Inventory; Near Expiry; Dashboard & Alerts; AI Insights; Item Details; Add Item; Stock In/Out; Reload. The user confirms this was reported before commit `03e853a`. Codex did not independently verify the browser results during documentation setup. |
| Documentation checks | Run `git diff --check` and inspect final status for this task; no app or emulator execution required. |

### Limits, risks and review gaps at that checkpoint

- AI Insights displays scoped near-expiry items (up to four) and local restock suggestions. AI generation, quota, cache and saved recipes remain unavailable; secure Recipe Details and Cook Now deduction are not complete.
- Inventory list search is case-insensitive **prefix** search on name/category, with All Items/Low Stock/Near Expiry filters and fixed expiry ordering. Contains-search, a dedicated category filter, user-selectable sorting and list error retry are Phase 2.4D work; current list errors show a generic message.
- Backend cafe activity events exist, but a secure cafe activity feed is not implemented. Legacy `ActivityService` still targets global `activities`; do not treat it as a scoped feed. Archive/delete lifecycle, invitations, member removal and ownership transfer are not implemented secure backend workflows.
- `docs/firebase/workspace.firestore.rules` is an emulator-wired deny-by-default draft: members can read scoped inventory/movements, client writes are denied, and ungranted paths (including activities/AI and legacy global collections) are denied. `firebase.json` configures Functions but no Firestore deployment. **Production Firebase deployment state is unverified**: deployed rules, indexes, Functions and production state were not inspected. Do not assume deployed code matches the repository.
- Emulator ports: Auth 9099, Firestore 8080, Functions 5001, UI 4000. Flutter needs `USE_FIREBASE_EMULATORS=true`; `.vscode/launch.json` omits this flag. Without it the app uses its configured Firebase target. Never assume an IDE Chrome launch is isolated.
- Rules tests call `clearFirestore()` before each test; integration tests create emulator records. Neither may run against working emulator data. No emulator suites were run for this task.
- README is Flutter boilerplate. Older foundation documentation may contain stale claims: `docs/firebase/workspace-foundation.md` and the resolver's integration comment contain historical claims contradicted by current routing, rules and indexes. Treat the current implementation and verified Git history as authoritative for repository status; preserve the older document as historical context pending a separate update.
- User-reported Chrome acceptance does not establish production readiness or independently verify complete auth-token/revocation UI lifecycle behavior. Deployment status and that lifecycle behavior require separate verification. Do not migrate/repair legacy ownership from this snapshot.

## Architecture and maintainability checkpoint, 2026-12-03 MYT

### Verified local progress

- Unused source, asset and dependency retirement completed within reviewed scope.
- Firebase Emulator and Cloud Functions SDK retired.
- Direct Firestore inventory and Cloudflare Workers REST retained.
- Edit Item pending-operation recovery repaired.
- Business Setup theme repaired; 52 focused tests passed.
- Offline wording and root banner layout repaired.
- Workspace and offline regression: 146 tests passed.
- Full Flutter regression: 2,895 passed, 0 failed, 5 skipped.
- Enabled Profile regression: 48 tests passed.
- Android release build succeeded with all four canonical flags.
- Desktop APK copy verified by SHA256.
- Architecture review completed.
- Recipe Parser moved to lib/logic/recipe_parser.dart without changing its content.
- Five parser consumers updated.
- Recipe and inventory focused regression: 21 tests passed.
- Strict Flutter analysis passed.
- Maintenance and troubleshooting guide created.

The full Flutter regression and latest APK precede the parser relocation.
Focused test counts may overlap the full regression.

### Verified APK

Filename: VELORA-Final-20261203-140709.apk

SHA256: 45538A4369A00DA53C9B54AFA2A3F6DB15C34C3036460A62A78E509ED3ECD495

Reported size: 69.79 MiB.

### Remaining milestones

- Manual GitHub checkpoint and obsolete branch review.
- AI Discover integration using the approved Groq and DeepSeek design.
- Shared Saved Recipes production activation.
- Smart Notifications implementation and acceptance.
- Final architecture, maintainability and source cleanup.
- Final Flutter and backend regression.
- Physical smartphone acceptance, including deferred theme and offline checks.
- Production Firestore Rules parity verification.
- Final GitHub synchronization.
- Computer and development artifact cleanup after verified recovery checkpoints.
- UAT, survey and FYP demonstration.

Codex is discontinued. Development continues manually through VS Code
and PowerShell.

Android smartphones remain the primary release target.
Tablet acceptance is deferred. Web and iOS remain optional.

Functionality First, Clean Architecture Second, Maintainability Always.


### Inventory export retirement

The optional CSV export feature was retired from the application
because its download implementation supported Web only, while
Android smartphones are the primary VELORA delivery target.
Inventory management, stock and activity histories, archived items,
workspace isolation, and recovery functionality remain supported.


## V24 Controlled Recovery Checkpoint

- Date: 2026-12-22
- STATUS: Recovery APK built; physical acceptance pending.
- Source baseline: 80e7e7cbe3ee4b56ffe745d08aa37b80db7dd749.
- KEEP: Verified Cook Now quantity/readiness backport.
- RESTORE: Exact V22 recipe catalog in isolated source only.
- Catalog Git blob: ce8f09429a89a11f55e4082aa9625fb3427ca579.
- KEEP: REAL Firebase, existing REST contract and dependencies.
- BUILD: Clean release, version 1.0.0+24.
- Cook Now qualification: production.
- LOCK: All unrelated UI/UX, functionality and architecture.
- V23 startup root cause remains unverified.
- V23 production deployment remains deferred.
- V24 is a recovery candidate, not a final accepted release.
- Previous regression evidence retained; tests not rerun.
- APK package and signature verified.
- APK SHA256: ACEE97358DD22D065ADB1C27F54A3A051B3C10047C104C980DFAA3B3AE4B2492
- Pending smartphone/tablet acceptance and live Cook Now verification.
- Workflow: PowerShell builds and GitHub synchronization.
- No ADB, Codex, new dependencies or production deployment.
- Planned FYP demo: Cafe and Restaurant workspaces, each with one Owner and one Staff.
- User creates demo accounts; ingredient dataset preparation pending.
- Existing test workspace cleanup requires separate approval and backup.
- No Firebase cleanup or account creation performed.
- GitHub commit/push requires separate approval.
- Rollback: Preserve V22 and V23 APKs and documentation backups.

## V24-compatible consolidated AI and Cook Now repair

The user reported V24 smartphone startup 6/6 passed. Reported symptoms include invalid generation, previous recipes beside the error, oil alias mismatch, missing Salt stock/photo, and Char Kuey Teow using Yellow Noodles with quantities that appeared equal to stock. No sanitized response or failing stock transaction status was available. The mixed-unit Banana Pancake device confirmation failed after green readiness and an enabled button. The existing offline HTTP fixture now verifies 100 g Flour from 2 kg, 2 pcs Banana from 23, 2 pcs Eggs from 30, and 200 ml Fresh Milk from 9.2 L, with balances 1.9 kg, 21 pcs, 28 pcs and 9 L. It verifies rollback, journal receipt observation, history and duplicate protection alongside Flutter transport and recovery fixtures. The production failure stage remains unknown.

The isolated repair uses commit `80e7e7cbe3ee4b56ffe745d08aa37b80db7dd749`, the verified Cook Now backport and the exact V22 catalog. Existing recipe photos remain available for verified matches. Banana Pancake and Tomato Cucumber Salad retain the neutral fallback. The legacy backend source allows 30 workspace and 20 user attempts per UTC day. The shared workspace target of 20 requires separately qualified production changes. No release build or deployment was executed.

- Isolated source changes: `functions/src/recipe-validation.js`, `functions/src/secure-groq-handler.js`, `functions/test/inventory-http.test.mjs`, `functions/test/secure-groq-handler.test.js`, `lib/logic/recipe_stock_preview.dart`, `lib/screens/suggestions/saved_recipes_page.dart`, `lib/screens/suggestions/widgets_suggestions/discover_recipe_thumbnail.dart`, `lib/screens/suggestions/widgets_suggestions/secure_ai_suggestions.dart`, `lib/screens/suggestions/workspace_recipe_details.dart`, `test/discover_recipe_thumbnail_test.dart`, `test/secure_ai_suggestions_test.dart`.
- Offline checks: 275 Node passes, 320 Flutter transport/recovery/stock/photo checks, 82 Flutter Discover/photo passes after the final edits, and 19 photo passes against the exact catalog bytes. The photo suite overlaps across runs. Targeted Dart analysis was clean.
- Review patch: `C:/Users/23000/AppData/Local/Temp/velora-final-ai-99f8a680-f700-457e-940d-af5433410bed/v24-final-ai.patch`. Apply only to the verified V24 source snapshot. Existing docs are backed up in the same directory and original scoped release files are in `original/`. Roll back by using the original V24 source or restoring those scoped originals. Keep all accepted APKs and recovery backups.

### Complete inventory-aware recipe generation

Blocked at the recipe format approval gate. One focused offline regression in functions/test/saved-recipe-service.test.js passed: the V24 saved recipe parser rejects unversioned fields for optional items and culinary roles on matched or missing ingredients. The combined review patch passed an application check against the V24 recovery source. Earlier offline and device results retain their original scope.

### Final AI verification follow-up

The affected localization suite passed 4 tests, including 2 added fixtures in test/lightweight_localization_test.dart. Salt, Garam and Table Salt resolve the same bundled photo and an unrelated label falls back. Established dish titles are verified for both locales at the display boundary. Live model wording remains unverified. The prior Banana Pancake transaction passed offline. The device report supplies the generic confirmation failure only. The missing evidence is the original attempt timestamp and role, redacted client stage/code/dispatched/unknown flags, HTTP status and safe Worker code if dispatched, plus matching Worker version and receipt or journal outcome. Earlier Worker metadata recorded `rest-api` version `1c72699d-347b-4e7b-85ce-eb83314f1596` under deployment `b8e9dfd0-b2ad-4eb2-a6b2-8ee21721fcfc` at 100 percent with production Cook Now qualification. It had no comparable module hash or transaction trace. The client transport, journal serialization, Worker inventory route, stock/recovery handlers and Firestore adapter match the V24 recovery source byte for byte. Classified preview can resolve required seasoning identities. The stock plan still uses only required linked rows and rejects declared missing rows. In the V24 source, the reported wording is shared by failures the client marked definite, including some before dispatch and explicit Worker rejection. An unknown outcome has separate confirmation feedback. The original report lacks a redacted operation correlation and enough evidence to identify the failure stage or establish the final receipt state.

### Versioned recipe compatibility result

Three focused Node checks passed in functions/test/saved-recipe-service.test.js and functions/test/secure-groq-handler.test.js. The old AI issue route rejects a format selector before admission. Saved Recipes rejects format selectors and an extended record causes legacy get, list and reconcile to fail. Restoring the original record preserves the original saved ID and receipt. No application contract changes were applied.

### Current classified recipe and quota decision

The classified contract passed offline checks. The REAL Groq 429 fixture returned the provider-rejected 424 response, settled one existing admission and made one provider call. VELORA quota remains a separate 429 reason. Offline tests verified the fixed single-recipe request, absence of the former 1/2/3 selector and its label, and **Generate Recipe / Jana Resipi** in isolated V24-compatible source. Options 2 and 3 are removed from the final FYP scope. Deployment and inclusion in a new APK remain pending. Cached reuse and cache round trips passed. An original V24 Saved Recipes service instance read and listed a newly classified recipe, replayed its legacy receipt and archived it. The updated service still read its classification. Existing English/Malay naming and Salt / Garam photo checks retain their prior evidence. User-reported V24 Owner physical Cook Now verification **PASSED (4/4)**. Confirmation, success feedback, accurate single stock deduction and Item History passed. The earlier failure remains undiagnosed. Intermittency is suspected and unconfirmed. No source repair was performed during diagnosis. The user also confirmed a successful live V24 Cook Now deduction using a Staff account. Exact Staff deduction quantity and Item History verification remain pending confirmation, along with final release acceptance. The user explicitly approved locking Cook Now and Stock Deduction UI/UX and functionality. The lock preserves the pending Staff checks and final release regression and physical acceptance requirements. The original failed attempt still requires redacted error stage, status and receipt evidence.

The current V24 release retains the existing 30-workspace and 20-user legacy UTC-day quota and its authorization, atomic counters, tickets, leases, receipts and recovery. Shared workspace 20 and the Malaysia-midnight reset are deferred and excluded from current release acceptance. Additional quota infrastructure is canceled. Historical V23 quota targets and cutover evidence remain historical.

- Verification: 513 Node checks, 216 Flutter Discover/cache/transport checks, 304 Flutter transport/Saved Recipes checks and three final focused recipe checks passed. Test groups overlap. Targeted Dart analysis was clean.

- Exact consolidated isolated paths: `functions/backend/http-policy.mjs`, `functions/https/ai-http.mjs`, `functions/https/authenticated-json-http.mjs`, `functions/src/recipe-validation.js`, `functions/src/saved-recipe-model.js`, `functions/src/saved-recipe-service.js`, `functions/src/secure-groq-handler.js`, `functions/test/inventory-http.test.mjs`, `functions/test/saved-recipe-service.test.js`, `functions/test/secure-groq-handler.test.js`, `functions/test/shared-application.test.mjs`, `lib/logic/recipe_stock_preview.dart`, `lib/models/saved_recipe.dart`, `lib/screens/home/home_page.dart`, `lib/screens/suggestions/saved_recipes_page.dart`, `lib/screens/suggestions/widgets_suggestions/discover_recipe_thumbnail.dart`, `lib/screens/suggestions/widgets_suggestions/secure_ai_suggestions.dart`, `lib/screens/suggestions/workspace_recipe_details.dart`, `lib/services/saved_recipe_https.dart`, `lib/services/secure_ai_https_transport.dart`, `lib/services/secure_ai_service.dart`, `test/discover_recipe_thumbnail_test.dart`, `test/discover_stock_availability_test.dart`, `test/lightweight_localization_test.dart`, `test/secure_ai_https_transport_test.dart`, `test/secure_ai_service_test.dart`, `test/secure_ai_suggestions_test.dart`.

- Review patch: `C:/Users/23000/AppData/Local/Temp/velora-final-ai-99f8a680-f700-457e-940d-af5433410bed/v24-final-ai-classified.patch`. Main documentation backup: `C:/Users/23000/AppData/Local/Temp/velora-classified-quota-deferral-r1fyzr5t`. The prior review patch and isolated source originals are retained.

### Lightweight final cleanup reconciliation

Local `main` at `16eca1eb77f38a768b3ca42739c61ac815ccb5c5` retained the incoming changes. The remaining retired-feature references had active compatibility or offline test consumers, so the cleanup removed no files. The previously removed Dashboard helper remains historical. The approved isolated patch passed an application check against the V24 recovery source. Cook Now stays locked, with exact Staff quantity, Item History and final release acceptance still pending. The earlier failure remains undiagnosed.

### Recipe names and photo aliases

V25 physically showed no Chicken Fried Noodles photo. The preview and accepted V24 source contained the same catalog bytes and the existing Mee Goreng image. The title lacked an alias. The isolated repair adds exact matching aliases and preserves all previous mappings and all 38 photo hashes. The focused photo suite passed 20 tests. Node syntax validation passed for the Groq prompt change. V24 previously showed the Char Kuey Teow photo under title matching even when the generated ingredients were wrong. The current rule keeps the existing image for verified flat rice noodles and rejects known yellow-noodle substitutions. Physical acceptance of this repair and live naming remain pending.

### Discover Restock header spacing

The combined isolated photo, naming and Discover patch now includes the compact Restock Suggestions header. Two focused widget tests passed. Measurements at five existing viewport widths confirmed 12 dp top and bottom padding, 4 dp between the title row and subtitle, and a tap target of at least 48 dp. English/Malay, Light/Dark and expansion behavior passed the affected regression. The verification-only assertions were temporary. The production change is confined to lib/screens/suggestions/suggestions_page.dart.

## V26 PREVIEW

- Verified `VELORA-V26.apk` as `com.example.velora` version `1.0.0+26`, min SDK 24, target and compile SDK 36, and arm64-v8a, armeabi-v7a and x86_64. SDKs and ABIs match accepted V24. APK Signature Scheme v2 passed with the same Android Debug certificate, SHA-256 `D34D110BA42EB61D5A3643A9E8A9AC49E148E0074AB13268401564498ABB403D`.
- The APK is 69,758,364 bytes. The supplied build duration was 143.7 seconds. Downloads and the isolated build output matched SHA-256 `1C6E2A0669E309A69F55D25E625A1F34F797187AF1DC034053FDB6F95A39D020`. Source `C:/Users/23000/AppData/Local/Temp/velora-v26-preview-7b1f999e-5bf5-4b89-be61-7abebd6e0eea`. Approved patch SHA-256 `FDF1F9A655DCCDED92D2FC06795FE186619D5E57D41A441916F168970CEEA688`.
- Photo matching and the compact Restock Suggestions header are in the client candidate. Authentic Malaysian naming is in the paired backend source. Physical acceptance and production backend qualification remain pending. V23 through V26 APK hashes were preserved. V22 was absent from its documented Downloads path during this verification, so its current hash remains unverified.


## V26 isolated AI follow-up

- User-reported V26 physical preview was 7/9 PASS. Mee Goreng photo matching, compact Restock Suggestions spacing and expand/collapse passed. Findings included a missing Saved Char Kuey Teow photo, limited catalog coverage, generic English names for Malaysian dishes, previous Discover results disappearing on success and intermittent invalid responses during repeated generation. The user reported that generation worked again after restarting the app.
- The isolated V26 source confirmed that successful responses replaced the existing display and Saved summaries supplied no ingredient evidence to the photo guard. The follow-up retains unique recipes in the workspace preview and verifies guarded photos from full recipe evidence. All 38 catalog paths and attribution entries were checked. Dishes outside verified catalog coverage use the neutral fallback.
- OFFLINE PASS. Twelve targeted Flutter checks and five backend checks passed, including sequential valid/invalid/valid results, timeout and rate-limit recovery, duplicate prevention, stock-checked Smart Cache rotation, saved flat-rice versus yellow-noodle photos and the existing Malaysian naming prompt. Fake Worker checks used one provider call and one quota admission per settled failure. Physical verification of the follow-up is pending.
- BLOCKED for production conclusions. The paired prompt already directs both language modes to use authentic names where the recipe supports them. A redacted failed request trace with timestamp, HTTP status and safe failure classification, the receipt outcome, a valid/failed/valid sequence from the same verified session and active Worker version or source provenance are needed to diagnose the intermittent production report and confirm naming parity. Physical photo acceptance needs the affected saved recipe and its noodle evidence.
- Downloads V23 through V26 APK hashes were read. The accepted V22 APK is absent from the previously documented `C:/Users/23000/Downloads/VELORA-V22.apk` path. Its current location and hash remain unverified. The V26 preview binary predates the follow-up.


## Final source integration gate

- BLOCKED at `16eca1e`. The approved patch replay matched all 30 isolated paths after newline normalization. Main and the approved repair have different REAL quota and receipt contracts. The protected source and configuration hashes matched the scoped pre-integration backup at the stop point.
- The earlier 12 Flutter and 5 backend offline checks apply to the isolated V26 repair. Integrated Worker build, production readiness, live naming and platform acceptance remain pending. Wrangler 4.100.0 help confirmed the planned command syntax.
- V23 through V26 APK SHA-256 values matched the preceding verification. V22 is still absent from `C:/Users/23000/Downloads/VELORA-V22.apk`. Current location and hash remain unresolved.
- The existing eight-recipe workspace-session bound remains provisional pending user confirmation.


## Final quota reconciliation and local integration

Final release keeps exactly 20 generation attempts shared by Owner and Staff per workspace per Malaysia calendar day. This supersedes the earlier deferral and legacy UTC quota decision. Owner and Staff account deletion and automatic workspace deletion are excluded. Existing Remove Staff Access is retained. The eight-recipe session bound remains provisional pending user confirmation.

- Integrated locally. All 30 approved paths were compared with the isolated repair and reconciled against `16eca1e`. The existing quota engine, REAL Worker configuration, Cook Now quantity fixture and pre-existing Wrangler cache matched their backup hashes.
- OFFLINE PASS. 33 targeted Flutter and 24 backend tests passed. Checks covered Owner/Staff shared quota, Malaysia midnight, concurrent admission, duplicate dispatch, Smart Cache rotation, locale and classified recoveries, legacy projection, corrupted classification evidence, provider failures and Cook Now atomic stock and receipt behavior.
- OFFLINE PASS. Wrangler 4.100.0 REAL dry run produced module SHA-256 `426A92AAFB22332178E8E0FF81DB37420DDF1DE2FD473649984054D9A5F2AA09`. The approved V26 APK predates this source integration. Production quota/admission state, rollback version, and live and physical acceptance remain pending.
- Downloads V23 through V26 APK hashes still match. V22 remains missing at the previously documented Downloads path and its current location and hash remain unresolved.


## Final catalog expansion and production qualification

Discover retains eight unique recipes per workspace session and requests one recipe per generation. The shared quota remains 20 attempts per workspace per Malaysia calendar day. Owner and Staff account deletion, workspace deactivation and automatic workspace deletion are excluded. Remove Staff Access remains approved.

The Café and Restaurant plans each cover 50 of 50 ingredient photos. Recipe coverage is 33 of 50 for Café and 23 of 50 for Restaurant. Nineteen shared ingredients and six shared dishes reuse the same photo across workspaces. Café reused 43 existing ingredient and 22 existing recipe photos. Restaurant reused 49 existing ingredient and 15 existing recipe photos. The plans reuse 73 distinct existing ingredient assets and 32 distinct existing recipe assets in total. Seventeen Café and 27 Restaurant recipe targets use fallback, including one shared target.

OFFLINE PASS. Twenty-three existing Flutter catalog and thumbnail checks passed. The full local catalog check verified 239 image assets, the 38 original recipe entries, old image hashes, exact names and aliases, compatible ingredient IDs, and unique file content. The 26 WebP images add 934,420 bytes. Catalog and attribution changes add 11,272 bytes, for 945,692 bytes of additional uncompressed asset payload. APK file-size impact remains unmeasured.

Cloudflare readback on 22 December 2026 confirmed rest-api deployment b8e9dfd0-b2ad-4eb2-a6b2-8ee21721fcfc at 100 percent on version 1c72699d-347b-4e7b-85ce-eb83314f1596. Deployed content showed legacy UTC and successful-quota markers. The shared Malaysia counter, transactional Firestore admission-control path and classified receipt markers were absent. Version readback confirmed the ADMISSION Durable Object, Google Token Source service, Firebase project velora-73222, Groq and Brevo secret bindings, Discover and Saved Recipes v1 flags and Cook Now production qualification. Historical Gemini and DeepSeek secret binding names were present. Binding names alone do not establish routing.

Promotion remains blocked. The Cloudflare connection could not read Firestore admission-control state, overlapping UTC and Malaysia-day counters, or outstanding tickets, leases and receipts. No shared-quota and classified-receipt-compatible rollback version was qualified. The active legacy UTC Worker is unsafe to roll back to after shared-quota traffic. Use the existing conditional procedure after authorized Firestore readback, a supported barrier and drain, rollback qualification and explicit approval.

V23 through V26 APK hashes match the preceding readback. V22 remains missing from its documented Downloads location. Its current path and hash are unresolved.


## Remaining problem resolution

Both demo plans now have verified ingredient and recipe photo coverage of 50/50 each. The Restaurant Nasi Lemak row keeps its original verified photo. The workspaces share 19 ingredient photos and nine recipe photos. Café uses 35 prior recipe photos and Restaurant uses 25. The 38 additions have verified Commons credits and licenses; 21 target substitutions are listed in the specification.

OFFLINE PASS. Six existing Flutter catalog tests passed. Local checks decoded the 38 new WebP files, checked the planned stock and exact photo matches, proved there were no duplicate asset hashes, and matched all 239 prior photo hashes and the protected source hashes. The 38 new recipe WebP images add 1,730,192 bytes. Recipe catalog and credit edits add 20,896 bytes. The uncompressed asset payload increase is 1,751,088 bytes. APK file-size impact remains unmeasured.

The last verified production readback remains the release evidence. Active rest-api version 1c72699d-347b-4e7b-85ce-eb83314f1596 uses the legacy quota contract. The established manual Firebase Console operator can collect read-only state, as in the earlier recorded inspection. The connected Cloudflare tooling does not provide that Firestore readback. The deployed legacy Worker does not honor the local transactional AI gate. There is no established production caller for the generation-checked setter or an approved AI-only barrier for that legacy version. The shared drain would also affect non-AI requests. No verified deployed rollback target preserves both shared quota and classified receipt recovery. The legacy UTC Worker is unsafe to roll back to after shared-quota traffic.

The minimum operator handoff is a timestamped, redacted Firebase Console read for the default velora-73222 database. Include ai_admission_control/current existence, schema, generation and closed state; the affected ai_usage_workspaces and ai_usage_users counters and locks for both UTC dates intersecting the target Malaysia day; Malaysia-day counters if present; and outstanding ai_generation_tickets and ai_generation_requests states with expiry, lease, settlement outcome and receipt availability. Pseudonymize identifiers consistently. A snapshot alone does not establish quiescence. Before requesting promotion, identify an existing authorized barrier and drain that the active legacy writer actually honors, and a separately verified rollback Worker version that preserves quota accounting and classified receipts.

V23 through V26 APKs matched the earlier readback. V22 remains absent from its documented Downloads path. Its current location and hash remain unresolved.


## Final production cutover handoff

Production cutover remains blocked. The currently verified legacy Worker does not enforce the transactional AI gate. Cloudflare supports a path-specific Access policy in principle, but the current API reports Access is not enabled and the connection lacks organization read scope. No authorized AI-only barrier, verifiable drain or compatible production rollback is available in the approved configuration.

Reused the verified production metadata and deployed-content markers for active Worker 1c72699d-347b-4e7b-85ce-eb83314f1596. The two read-only Cloudflare Access checks returned HTTP 403. The applications endpoint explicitly returned access.api.error.not_enabled. The archived shared-quota rollback hash matched its record, and its bundle lacked the current classified AI and Saved Recipes receipt contracts. Firebase state readback, edge fence verification, drain and a compatible production rollback remain pending. The catalog and prior application checks were reused without rerunning tests. Downloads V23 through V26 APK hashes matched the previous verification. V22 remains absent at its documented Downloads path; current location and hash are unresolved.

Development remains frozen. Preserve the completed demo catalogs, eight-result retention, the one-recipe request, the shared Malaysia-day quota, SQLite recovery and all other approved functionality. Account deletion, workspace deactivation and automatic workspace deletion remain excluded. GitHub synchronization stays on hold until the final APK passes physical smartphone and tablet acceptance.


## Final controlled cutover qualification

Production remains blocked. The prior Access application read returned HTTP 403 with access.api.error.not_enabled; the organization read was scope-denied. The current billing/subscription read also returned HTTP 403 and requires Billing Read or equivalent dashboard access. Neither an eligible active account plan nor a qualified production fence is established. No compatible production rollback version has been identified.

Read-only qualification reused the established Worker inventory and prior build and receipt evidence. Current Cloudflare API metadata confirms supported Access application and policy permissions, but those capabilities were not exercised. The billing subscription lookup was denied. Public Free and pay-as-you-go pricing is separate from VELORA account eligibility. No setup, payment, role, policy or production state was changed. No additional source or catalog tests ran. The final APK and physical smartphone and tablet acceptance remain pending; the V22 path discrepancy remains unresolved.

Final AI acceptance requires prioritizing relevant near-expiry ingredients when they fit the dish and sufficient usable stock exists. Do not require every near-expiry item to appear in a recipe. Preserve authentic dish identity, realistic quantities and culinary accuracy. Expired ingredients are ineligible.


## Final architecture simplification and deployment resolution

Cloudflare Zero Trust, Access policies and additional operator infrastructure are canceled. Their earlier procedures are historical. Keep the existing Cloudflare Workers, Firebase Spark and Groq architecture without paid services or additional security layers.

The verified legacy Worker `1c72699d-347b-4e7b-85ce-eb83314f1596` uses UTC quota accounting and ignores the transactional admission gate. The integrated release still requires fresh control and quota readback, a proven legacy drain, and a rollback version compatible with shared quota and classified receipts.

The simplest existing control to qualify is the `VELORA_DISCOVER_AI` flag for a short AI-wide maintenance pause. This also suspends AI status, quota and history routes and requires separate approval for that outage. It does not prove a drain or provide a compatible rollback. Prior evidence was reused. This review made no source, asset, APK or production changes. The V22 location discrepancy remains unresolved.


## Consolidated Firebase evidence and deployment preparation

### Manual Firebase baseline and limitations

User-reported manual Console evidence. Five workspace quota documents and seven user quota documents were inspected. Workspace and user admitted/issued totals each equal 26/26 across stored records. These are separate views over historical buckets, not a current daily allowance and not additive.

| Stored workspace UTC day | Admitted | Issued |
| --- | ---: | ---: |
| 20801 | 2 | 2 |
| 20800 | 1 | 1 |
| 20808 | 14 | 14 |
| 20793 | 7 | 7 |
| 20792 | 2 | 2 |

All seven user locks and three workspace locks were null. Two historical workspace locks showed numeric until values 1797180468112 and 1796542115150. Related request candidates matched visible ticket, workspace and fence prefixes and had matching lease timestamps. Their visible state was quarantined and outcome unknown. Full identifier equality was not independently verified. Preserve both locks and receipt evidence; no settlement or replay authorization follows from these observations.

The unexpired-ticket and live-lease queries returned zero results in the manual inspection. Exact query timestamps were not retained, so their results are neither fresh drain evidence nor proof that all accepted executions had finished. The operator did not locate the ai_admission_control collection. This is a user-supplied observation, not independent proof of document absence. No Firebase records were modified or deleted.

Production remains blocked. The manual readback did not locate ai_admission_control. The integrated REAL Worker fails closed for new admissions if its control record is absent. The trusted generation-checked setter exists locally, but no authorized production caller has been established. The existing Discover flag can pause AI after separate approval. A verified legacy drain and independent rollback compatible with shared quota and classified receipts are still required. No production mutation, source change or new test execution occurred. The V22 location discrepancy remains unresolved.


## Final AI admission control simplification review

PROPOSED, pending source approval. Remove the release Worker dependency on the separate ai_admission_control/current document and retire its unused generation-checked setter. Use the existing Discover feature flag for an explicitly approved AI-wide maintenance pause. Keep transactional quota, identity, workspace isolation, locks, dispatch fences, duplicate protection and receipt replay. This proposal supersedes the initializer recommendation only if approved and implemented. Current source still fails closed when the control document is missing. No Firebase edit or operator mechanism is needed for the proposed change.

Existing Firebase Console evidence was reused. No source edits, tests, Firebase calls or deployments were performed. Drain and compatible rollback remain pending.


## Implemented AI admission control simplification

- REMOVE the mandatory ai_admission_control/current read, the transactional maintenance check and the unused generation-checked setter. The REAL Worker no longer requires document initialization.
- REPLACE that maintenance mechanism with the existing VELORA_DISCOVER_AI flag. A separately approved pause also suspends AI status, quota and history. It does not drain previously accepted requests.
- KEEP 20 shared attempts per workspace per Malaysia calendar day, canonical identity and authority, ticket and payload binding, atomic admission, workspace leases, dispatch fences, duplicate prevention and original-receipt recovery.
- LOCK the existing UI/UX, 277 catalog images, dependencies, Saved Recipes, Cool Now, stock deduction, SQLite recovery and accepted APKs. Keep Zero Trust, Access and additional operator infrastructure canceled.

OFFLINE PASS. Consumer trace found only the approved runtime and test consumers. Fifty-eight targeted Node tests passed. REAL fake-runtime tests admitted and recovered an AI result without the control document. During the Discover pause, issue, generate, status, quota and history returned 404 without provider or data calls, and the Staff route remained usable. Workspace concurrency charged only once and duplicate receipt observation made no additional writes. Wrangler 4.100.0 REAL dry run passed. Module SHA-256 `29B03B7A9374D062D0773D3C9B0DD8719131FD09F39C2B29C5EEAE8A966031F5`. No Worker upload or production mutation occurred.

The earlier requirement to initialize or reopen the Firestore control document is superseded for this candidate. Remaining gates are explicit approval for a temporary AI-wide outage, fresh scoped post-pause proof of a legacy drain and quota/receipt reconciliation, and an independently qualified rollback compatible with shared quota and classified AI and Saved Recipes receipts. The UTC Worker and archived pre-classification candidate remain unsafe after incompatible writes. A same-code copy or a paused version provides no independent code rollback. Keep original receipts and SQLite evidence, and do not replay unresolved operations. Use the documented maintenance sequence with the initialization prerequisite removed. Final physical APK acceptance and GitHub synchronization remain pending.

The V22 APK location remains unresolved.


## Approved production deployment stop point

Production deployment was approved subject to prerequisites. Execution stopped before Discover maintenance because no independently retained rollback was qualified for shared Malaysia-day quota and classified AI and Saved Recipes receipts. The current reviewed candidate remains offline-qualified. GitHub synchronization remains on hold through final APK physical acceptance.

Cloudflare readback at 2026-12-22 08:26:26 UTC confirmed rest-api deployment b8e9dfd0-b2ad-4eb2-a6b2-8ee21721fcfc at 100 percent on version 1c72699d-347b-4e7b-85ce-eb83314f1596 (version 55). Discover and Saved Recipes remain v1, Cook Now remains production, and the Firebase project remains velora-73222. The Durable Object, Google token-source service, and Groq and Brevo binding names were confirmed. The latest 15 versions listed in the readback were version 55 and earlier. No newly deployed compatible rollback was identified. This was control-plane evidence. No application route was called.

Identify and provide the version ID or immutable source and bundle provenance of an independent approved rollback with shared quota, classified AI and Saved Recipes receipts, and viable live configuration. If none exists, defer production. Once it is qualified, follow the approved existing Discover-flag maintenance sequence. Prove convergence and drain, collect fresh quota and receipt reconciliation, preserve quarantined records, then promote and verify before reopening Discover. No maintenance, upload, deployment, live generation or Firebase mutation occurred in this batch. V27 production build remains on hold pending backend qualification. The V22 download discrepancy remains unresolved.


## Final deployment forward recovery review

PROPOSED, pending explicit approval. Replace the independent compatible rollback prerequisite with controlled forward recovery. Keep the simplified Worker, shared Malaysia-day quota and classified receipt contracts. After incompatible writes, never restore the legacy UTC producer. This changes the recovery decision only. It does not approve a production action or relax the legacy-drain gate.

The approved bundle hash is `29B03B7A9374D062D0773D3C9B0DD8719131FD09F39C2B29C5EEAE8A966031F5`. The locally retained, read-only snapshot `C:/Users/23000/AppData/Local/Temp/velora-final-ai-99f8a680-f700-457e-940d-af5433410bed/main-integration-16eca1e/shared-quota-integration/catalog-expansion/remaining-resolution/admission-simplification/forward-recovery-candidate-29b03b7a9374.zip` has SHA-256 `2662D912BC46AD3630C7A2876639ABD740774AA544171AC26E6141BC0A79E376`. It contains the bundle, source map, 48 repository modules matched to the bundle's embedded sources after newline normalization, the production configuration and existing Wrangler dependency manifests. Its manifest records the prior production readback. The ZIP is hash-pinned local evidence, not a deployed version or a storage immutability guarantee. The last verified production Worker was `1c72699d-347b-4e7b-85ce-eb83314f1596` under deployment `b8e9dfd0-b2ad-4eb2-a6b2-8ee21721fcfc` at 100 percent. No new live readback was needed for this review.

The existing Discover flag contains new AI traffic after settings convergence. It also suspends AI status, quota and recipe history. Already accepted requests still need to settle. The flag cannot contain shared authentication, Worker startup, routing, inventory, Cook Now or other non-AI defects. A configuration-only fault can be recovered by restoring known-good settings on the same compatible Worker when that path is available. A code fault needs a focused compatible correction and a new deployment. There is no immediate code rollback or guaranteed restoration time for shared-route faults after incompatible writes. Proceed only if the release owner accepts that outage risk and a named operator can deliver, verify and deploy an authorized fix. Otherwise defer. No source, Firebase, deployed settings, APKs or repository history changed. The V22 location discrepancy remains unresolved.


## Approved controlled forward recovery deployment hold

The release owner approved controlled forward recovery in place of the independent rollback prerequisite and accepted the temporary AI outage and shared-route repair delay risk. Conditional production deployment is approved. Never restore the legacy UTC Worker after incompatible writes.

Execution stopped before the Discover maintenance flag change. The supplied deployment operator and repair maintainer values are placeholders. The actual authorized roles were not identified. The named operator must also confirm access to authoritative evidence for the legacy drain and quota and receipt reconciliation. Do not initiate the outage while those prerequisites are unresolved.

The retained source snapshot still matches SHA-256 2662D912BC46AD3630C7A2876639ABD740774AA544171AC26E6141BC0A79E376. The approved module still matches SHA-256 29B03B7A9374D062D0773D3C9B0DD8719131FD09F39C2B29C5EEAE8A966031F5. Reused 58 focused test passes and the prior REAL dry run. No tests were rerun. The last verified production readback remains version 1c72699d-347b-4e7b-85ce-eb83314f1596 at 100 percent with Discover enabled. No new readback, maintenance change, Worker upload, deployment or Firebase mutation was made in this batch.

Supply the actual authorized deployment operator and repair maintainer names and identify who can provide the fresh read-only Firebase and legacy drain evidence. Once prerequisites are established, follow the approved forward-recovery sequence. Pause legacy Discover, verify convergence and drain, reconcile quota and receipts, deploy paused, verify unaffected routes, then restore Discover. Keep all original receipts, historical quarantine and recovery journals. V27 production APK readiness remains on hold until deployed Worker verification. No GitHub synchronization or APK build occurred.


## Named operator and free-tier deployment preflight

ARIFF SOFIYULLAH BIN AZIZAN is the sole deployment operator, repair maintainer and Firebase evidence operator. Controlled forward recovery and the temporary Discover outage are approved. Independent rollback is no longer a prerequisite. Stay within existing free-tier services and existing credentials. No paid service, new account, upgrade or operator infrastructure is authorized.

Wrangler 4.100.0 reported an authenticated session and Worker and Worker Scripts write scopes. Cloudflare read-only metadata confirmed rest-api deployment b8e9dfd0-b2ad-4e2b-a6b2-8ee21721fcfc at 100 percent on version 1c72699d-347b-4e7b-85ce-eb83314f1596, with Discover v1. Persisted invocation logs were enabled with sampling configured at 1. A bounded, non-persisting observability query for rest-api was accepted. This proves query access and configuration, not complete execution accounting or drain. No Firestore read connector is available in this session. The earlier manual Console evidence supports prior developer read access but lacks current timestamped drain and reconciliation evidence.

Production remains on hold before the settings change until the named developer confirms that their authorized Firebase Console session is available for a coordinated fresh readback. Do not start an outage without that handoff. No further maintenance or forward-recovery approval is required. If existing access requires payment or a plan upgrade, stop. Preserve the historical quarantined requests.

V27 production APK readiness stays on hold through deployed Worker verification. The approved snapshot, 58 focused passes and REAL dry-run evidence were reused without reruns. GitHub synchronization remains on hold through physical APK acceptance.


## Production cutover maintenance checkpoint

Production `rest-api` is paused for Discover under deployment `f8a5f568-0069-4f0f-aae0-afdee19adfd0`, created 2026-12-22 08:48:33 UTC (16:48:33 MYT). The Cloudflare control plane reported 100 percent traffic on paused legacy version `6a88143b-c1e8-4f79-927b-feefc356c623`. Existing Wrangler authorization applied the same `VELORA_DISCOVER_AI` binding as a temporary secret-text override with value `off`. The other 17 bindings and runtime configuration matched the previous version. The original legacy version `1c72699d-347b-4e7b-85ce-eb83314f1596` is retained. No paid capability was enabled.

The production AI issue, generate, status, quota and recipe history probes returned 404 during maintenance. Unsigned Staff list, Cook Now and Saved Recipes probes returned 401. These verify the maintenance and authentication gates on the tested ingress. Authenticated functional verification remains pending. The bounded Cloudflare query on the primary ingress returned only the paused 404 issue and generate probes in its cutover interval. Cloudflare telemetry and historical Firebase aggregates leave drain and quota reconciliation unresolved.

The authorized operator confirmed Firestore Console access. Fresh timestamped readback is pending for tickets, leases, active receipt states, overlapping workspace quota, and the two historical quarantined locks. Preserve the historical records. See the minimum Firebase Console evidence in docs/ARCHITECTURE.md. Keep Discover paused and the compatible candidate unpromoted until drain and quota reconciliation are established. The 58 focused tests, REAL dry run, approved bundle SHA-256 `29B03B7A9374D062D0773D3C9B0DD8719131FD09F39C2B29C5EEAE8A966031F5` and retained snapshot remain the release evidence. No candidate upload, Firebase mutation, Groq call or GitHub synchronization occurred in this checkpoint.

After the evidence gate passes, deploy the compatible Worker with Discover paused. Verify traffic convergence, bindings, authenticated protected routes and contract evidence before reopening. For a subsequent AI fault, pause Discover and preserve all quota, classified recipes, receipts and recovery records. Deploy a verified compatible correction while paused and reopen after verification. Shared-route faults require compatible configuration recovery or a corrective deployment. Never restore the legacy UTC contract after incompatible writes. V27 APK readiness remains on hold. Preserve V23?V26 APKs and the unresolved V22 location discrepancy.


## Consolidated Firebase cutover evidence

Operator-reported Console inspection covered all five workspace usage documents. Each showed schemaVersion 1 and neither Malaysia-day field was visible.

| Workspace | Stored UTC day | Admitted | Issued | Successful reported | Lock |
| --- | ---: | ---: | ---: | ---: | --- |
| W1 | 20801 | 2 | 2 | ? | Null |
| W2 | 20800 | 1 | 1 | ? | Expired, until 1797180468112 |
| W3 | 20808 | 14 | 14 | 10 | Null |
| W4 | 20793 | 7 | 7 | ? | Expired, until 1796542115150 |
| W5 | 20792 | 2 | 2 | ? | Null |

The stored totals are 26 admitted and 26 issued across multiple UTC days. The earlier seven user documents showed the same aggregate totals and null user locks. The two historical candidate receipts are quarantined with unknown outcomes and matching visible prefixes and lease times. Full identifier matching and capture time remain unverified. Preserve both records. Earlier zero-result expiry queries lack a capture timestamp. The retired admission-control document needs no further check or initialization.

Keep Discover paused and promotion on hold. Reuse the workspace inspection and prior authentication-gate and invocation evidence. Obtain only the following missing readback from Firestore Database > Data > (default) in velora-73222:

1. Record one UTC/MYT capture time and its epoch milliseconds. In ai_generation_tickets query numeric expiresAt greater than capture time and report counts by state, including issued. In ai_generation_requests query numeric leaseUntil greater than capture time, and separately query state equal to admitted and dispatched to catch expired unresolved work. Report counts, pagination coverage and pseudonymized exceptions. Privately verify the full ticket, workspace and fence matches for the two historical quarantined candidates and report match or mismatch only. If a query or identifier cannot be verified, record that limitation.
2. In ai_generation_requests read numeric admittedAt from 1797811200000 inclusive to 1797984000000 exclusive, covering UTC buckets 20808 and 20809. Include any admissions at or after pause time 1797929313030, including later admissions if the capture is outside that window. Summarize by affected workspace and UTC bucket, and separately count the Malaysia-day slice from 1797868800000 inclusive to 1797955200000 exclusive. Include states and outcomes for unresolved exceptions. Compare receipts representing actual admissions with the stored counters where comparable and explain missing history. Only inspect individual workspace or user records if a new affected workspace, unexpected later write or mismatch requires follow-up. Keep raw identifiers and payloads private.

For W3, if the supplied day-20808 document is still applicable and the candidate opens in Malaysia day 20809, existing source carries the 14 legacy admissions into that day's budget and reports six attempts remaining. The receipt slice is evidence for reconciliation. It does not override the conservative source calculation. For a legacy document whose UTC day equals the current Malaysia day, the existing source closes capacity for that day. Apply the rule to the actual opening time and evidence. No counter edits or resets are authorized.

The compatible Worker remains unpromoted and V27 readiness remains on hold. Once drain and quota reconciliation pass, follow the approved paused promotion, protected-route verification and reopening sequence. After incompatible writes, use controlled forward recovery and preserve all historical records. Keep the free-tier restriction, FULL LOCK, V23?V26 APK preservation and the unresolved V22 location discrepancy.


## Timestamped Firebase cutover reconciliation

The authorized operator reported a Firebase Console capture at 2026-12-22 18:04:40 MYT, epoch 1797933880625 (10:04:40.625 UTC). Reported counts were zero unexpired tickets, zero unexpired leases, zero admitted requests, zero dispatched requests and zero post-maintenance admissions. There were 14 visible receipts across UTC buckets 20808 and 20809, with 13 in the precise Malaysia-day window. W3 showed UTC day 20808, 14 admitted, 14 issued, 10 successful and no lock. The two historical quarantined candidates have matching visible prefixes and lease timestamps with unknown outcomes. Full identifier equality remains unverified. The earlier inspection across five workspace documents and seven user documents remains historical context.

Independent checks confirmed the epoch conversion and current candidate quota logic. A bounded Cloudflare invocation read from 1797927513030 through the capture returned one event on each of the primary issue and generate paths, both HTTP 404 on paused legacy version 6a88143b-c1e8-4f79-927b-feefc356c623. This corroborates the maintenance probes for the checked ingress and interval. Firestore counts and receipt identity were operator-reported. No direct Firestore read was performed.

Three parts of the same operator evidence check remain. Confirm that the reported zero expiry results used numeric expiresAt and leaseUntil greater than 1797933880625, and that admitted and dispatched were separate unbounded state queries in ai_generation_requests. Confirm that numeric admittedAt covered [1797811200000, 1797984000000), with a Malaysia-day slice [1797868800000, 1797955200000), and that the post-maintenance check covered [1797929313030, 1797933880625] with no truncation or omitted pages. Report the receipt counts by pseudonymized cafeId and UTC day, including the Malaysia-day subset. Compare the two historical locks privately with their receipt and ticket records using the full ticketId, workspace identity, fence and lease timestamp. Return match or mismatch per lock and flag any unexpected active work. Do not send identifiers or payloads. Reuse the reported results wherever the filters and complete result coverage can be confirmed.

Count similarity alone cannot assign the 14 receipts to W3 and UTC day 20808. If that attribution is confirmed, the subset of 13 can coexist with the 14-count legacy bucket. The existing conservative carryover uses the stored legacy admitted count if that is the previous UTC bucket for the actual Malaysia opening day. For W3 during Malaysia day 20809 this would leave six of 20 attempts. A same-number legacy day without Malaysia counters closes capacity for that day. Apply the rule against the opening time and confirmed records. Do not edit or reset quota.

Promotion remains blocked on the evidence confirmation above. Keep Discover paused, preserve all records, and recheck pause convergence at promotion. Use controlled forward recovery after incompatible writes. No promotion, production data mutation, paid services, APK build or GitHub synchronization occurred. V27 remains on hold.


## W3 settlement and legacy drain follow-up

The authorized Firebase operator confirmed full ticket IDs, workspace identities, lock and request fences, and lease timestamps match for W2 and W4. Both associated requests and tickets are quarantined and expired. This resolves the historical association check on operator evidence. Preserve the records and their original outcomes.

The operator attributed 14 visible receipts to W3, 13 within the Malaysia-day window, and reported nine successful receipts. W3's legacy UTC bucket 20808 contains 14 admitted, 14 issued, 10 successful and a null lock. The 14 admitted and 14 visible receipts agree in total. Confirm per-UTC-day attribution before treating the receipt count as a bucket match. The Malaysia-day slice and legacy UTC bucket have different boundaries. In Malaysia day 20809 the unchanged candidate conservatively carries the stored 14 admissions and leaves six of 20 attempts when that W3 record applies.

Source review found that legacy successful usage sums persisted recipe results, not receipt documents marked success. functions/src/ai-quota.js permits settlement of up to three results for a completed success or quarantined partial-unknown receipt. functions/src/secure-groq-handler.js passes the persisted summary count into settlement and writes resultSummary in the transaction. Nine success receipts can therefore produce a successful counter of ten, but the actual cause is unverified. The minimum readback is the aggregate resultSummary.count for W3 receipts admitted in UTC bucket 20808, with separate success and partial-unknown totals and counts of missing summaries. Confirm the number of W3 receipts in each overlapping UTC bucket and the Malaysia-day subset. Share aggregates only. No counter edits are authorized.

Cloudflare independently confirmed the same maintenance deployment f8a5f568-0069-4f0f-aae0-afdee19adfd0 at 100 percent on paused legacy version 6a88143b-c1e8-4f79-927b-feefc356c623. The bounded primary-ingress invocation read returned zero issue and generate events from the operator capture epoch 1797933880625 through 1797935113748. This corroborates maintenance continuity on the inspected ingress. The operator-reported zero outstanding and post-maintenance counts are reused. Exact Firestore filter and pagination confirmation has not yet been supplied. Confirm the previous numeric expiry, state and receipt filters and complete result coverage from existing query views if available. See the preceding reconciliation checkpoint for exact bounds.

Promotion and V27 readiness remain on hold pending that Console confirmation and W3 settlement reconciliation. Keep Discover paused. Once the evidence passes, use the approved paused promotion and verification sequence, with controlled forward recovery after incompatible writes. No promotion, reopening, Firebase mutation, source change, billing change, APK build or GitHub synchronization occurred.


## Final W3 receipt reconciliation and promotion gate

The operator reported these findings from existing Firebase Console screenshots. W3 has 14 visible receipts in UTC day 20808 and zero in 20809. Thirteen fall in Malaysia day 20809. All 14 show one provider call. Nine success receipts contain ten persisted recipes, one with resultSummary.count of two and eight with a count of one. Five invalid-output receipts have no resultSummary and there are zero partial-unknown receipts. This reconciles the reported W3 legacy counters of 14 admitted and 10 successful. The 14 issued counter is the separate legacy ticket count. W2 and W4 historical quarantine matching is complete on operator evidence. Preserve all records.

These are operator-reported screenshot findings. The screenshots themselves were not supplied for independent inspection in this handoff. The separate drain counts remain operator-reported. Reuse the independently verified Cloudflare maintenance deployment and bounded invocation telemetry already recorded. Its last verified paused legacy version was 6a88143b-c1e8-4f79-927b-feefc356c623 at 100 percent and the telemetry window after the Console capture through epoch 1797935113748 had zero issue or generate events on the inspected primary ingress.

The only outstanding Console evidence is operator confirmation of the exact filters and complete result coverage for the already reported queries. Confirm numeric expiresAt and leaseUntil greater than 1797933880625, separate admitted and dispatched state queries without an expiry restriction, the numeric admittedAt receipt window [1797811200000, 1797984000000), the Malaysia-day subset [1797868800000, 1797955200000), and post-pause coverage from 1797929313030 through 1797933880625. Confirm that all results were covered with no omitted pages or truncation. Reuse existing query views and screenshots where possible. No additional receipt or historical lock investigation is needed. If any query coverage is incomplete, identify only that gap.

Promotion remains on hold pending this evidence. Keep Discover paused and recheck maintenance convergence before the approved paused promotion sequence. Apply the existing shared 20-attempt Malaysia-day rule at the actual opening time. Preserve controlled forward recovery, security, SQLite recovery, source, assets and FULL LOCK. No production, billing, APK or GitHub action occurred. V27 remains on hold.


## Final release execution handoff

The release remains at the paused production evidence gate. Reuse the reconciled W3 quota, matched W2 and W4 quarantine, 58 focused test passes, REAL dry run and previous Cloudflare maintenance readback. The current session has no authorized direct Firestore query path. The remaining operator action is a single confirmation of the exact filters and complete result coverage in the preceding checkpoint. No counters, receipts or historical locks need another audit.

After the evidence gate passes, recheck Cloudflare maintenance convergence, promote the hash-pinned compatible Worker while paused, and verify production version, bindings, authentication, workspace isolation, unaffected routes, shared quota and receipt recovery. Verify the classified single-recipe contract, naming, classification, photo matching, Smart Cache and eight-recipe retention with existing offline evidence and supported non-consuming production checks. Record any behavior requiring separate live or physical acceptance. Restore Discover only after the required checks pass. After incompatible writes, contain AI failures with the Discover flag and deploy a verified compatible correction while preserving all recovery records.

V27 build requires production qualification and explicit build authorization. Preserve previous APKs, including the open V22 location discrepancy. Once authorized, verify package, version, signature and SHA-256. GitHub synchronization remains on hold until smartphone and tablet acceptance and final APK approval. This checkpoint made documentation updates only.


## Minimal release drain evidence decision

Keep completed W3 quota reconciliation, W2 and W4 historical quarantine matching, the retained bundle, 58 focused passes, REAL dry run and prior Cloudflare evidence. Retire repeat workspace and user counter inspection, historical lock matching, the broad overlapping receipt read and separate ticket expiry review for the same continuous maintenance window. Prior Firestore drain counts remain operator-reported with unconfirmed query coverage.

Do not waive the drain gate entirely. Controlled forward recovery addresses defects after promotion and cannot undo a late legacy write against the previous quota and receipt contract. Cloudflare convergence and bounded logs support maintenance but do not account for every accepted invocation's final state. Ticket and lease expiry by themselves do not prove durable settlement.

For the same uninterrupted pause, obtain one read-only drain confirmation in velora-73222, default Firestore, ai_generation_requests. Confirm complete results for separate state equality queries for admitted and dispatched without expiry filters, and a numeric admittedAt lower bound of 1797929313030 inclusive with coverage through the capture. Record the capture time, counts, and whether the result sets were complete. Reuse existing Console results if they document those bounds and coverage. If a result is nonzero, reconcile only that exception. Recheck maintenance convergence before promotion. If pause continuity cannot be confirmed, reassess the affected cutover interval.

If the targeted drain readback passes, promote the verified compatible Worker while Discover is paused, verify traffic, bindings, protected routes, quota and receipt recovery, then reopen. After incompatible writes, preserve all data and use compatible forward recovery. Keep Discover paused while the drain gate remains unresolved. V27 and GitHub remain on hold under the existing release and physical acceptance requirements. Only documentation changed in this review.


## Compatible Worker promoted with Discover paused

The operator confirmed three separately executed read-only Firestore queries in ai_generation_requests. The exact string filters were state equal to admitted and state equal to dispatched. The numeric filter was admittedAt greater than or equal to 1797929313030. Each used limit 100 without other conditions and returned zero matches with no pagination. The screenshots were captured on 22 December 2026 after the earlier 18:04:40 MYT readback. The exact time was not recorded. This is operator evidence, distinct from the earlier timestamp and the independent Cloudflare checks. Reused reconciled W3 usage and W2 and W4 quarantine evidence without another Firebase audit.

Cloudflare independently showed continuous maintenance on the prior paused legacy version at 10:33:58 UTC. A bounded primary-ingress telemetry query from the earlier Firebase capture through 10:34:11 UTC returned zero issue and generate invocations. The retained archive matched SHA-256 2662D912BC46AD3630C7A2876639ABD740774AA544171AC26E6141BC0A79E376 and the exact uploaded module matched SHA-256 29B03B7A9374D062D0773D3C9B0DD8719131FD09F39C2B29C5EEAE8A966031F5. Reused the 58 focused passes and REAL dry run.

Existing Wrangler tooling uploaded and deployed compatible rest-api version 46b9f762-b168-494b-af74-3d1a772e4c3a. Independent readback confirmed 100 percent traffic on deployment aa73d7ec-54bc-4237-9047-21ee1e0cc42e, created 2026-12-22 10:35:33.721689 UTC. The existing Discover flag was verified off. The other 17 bindings and runtime settings matched the paused legacy version. Unsigned issue, generate, status, quota and recipe history returned 404. Unsigned Staff list, Cook Now stock-out, Saved Recipes list and Saved Recipes reconcile returned 401. These establish route gates. Authenticated acceptance, live shared-quota and receipt observation, and targeted AI behavior remain pending.

Keep Discover paused until authenticated protected-route checks pass and the existing release checks can proceed. Then verify the enabled compatible configuration and quota and recovery readback without consuming live provider quota as part of deployment verification. Preserve all data. Use controlled forward recovery, including the retained paused compatible version for containment where applicable and a verified compatible correction for defects. Never restore the legacy UTC contract after incompatible writes. V27 build is explicitly authorized after successful production qualification and has not started. GitHub remains on hold until physical smartphone and tablet acceptance and final APK approval. No Firebase mutation, Groq call, billing change, APK build or GitHub operation occurred during this checkpoint.


## Discover reopened on the compatible Worker

The operator reported six authenticated V26 checks passed for Owner, Staff, workspace, inventory, Team Management and Saved Recipes. Reopened Discover using the same hash-verified bundle and VELORA_DISCOVER_AI v1. The other 17 bindings and runtime configuration matched the paused compatible version. Cloudflare confirmed 100 percent traffic on rest-api version dbbfa7fb-841e-4235-b06f-cc41f41a914e under deployment fb3af81d-cb9d-43f7-86f5-b85103a3792c, created 2026-12-22 10:39:57.060365 UTC.

Unsigned issue, generate and quota returned 401. The first status and history probes returned 404 shortly after promotion and subsequent classified-header probes returned 401. These observations confirm the later unauthenticated gate on the checked ingress. They do not verify an authenticated receipt or quota payload. Existing focused tests and the REAL dry run were reused.

The operator's V26 screenshot description includes a cached recipe and an unknown request outcome. Existing client code restores cached recipes separately from handling an unknown outcome. The screenshot alone cannot tie the message to a historical receipt or demonstrate an active issue. No generation, ticket issue or retry was made with credentials in this batch. Await same-workspace V26 read-only quota and UI observation and original receipt status if available. Do not replay the original request. Targeted live recipe acceptance remains pending.

V27 build is approved after production qualification and has not started. Keep prior APKs, source, assets, locked functionality and all recovery records. The paused compatible version 46b9f762-b168-494b-af74-3d1a772e4c3a is the known containment version for this release. Use it to close Discover if an AI defect requires containment and use a verified compatible correction for recovery. Do not restore the legacy UTC writer after incompatible writes. No Firebase edits, quota resets, live Groq calls, billing changes, APK build or GitHub operations occurred. GitHub remains on hold through physical acceptance and final APK approval.


## Discover validation and successful-generation quota repair

Cloudflare production invocation evidence on enabled version dbbfa7fb-841e-4235-b06f-cc41f41a914e confirmed two HTTP 422 generation failures after the provider response reached recipe validation. The rejection categories were ingredient-classification and recipe-recommendation, each followed by no-valid-recipes and data-loss. A separate HTTP 200 reported provider-empty and does not demonstrate a generated recipe. Raw provider payloads were not inspected. The provider prompt example omitted classification and locale-required baseServings. The repair includes the exact variant fields, requires explicit arrays and a concise recommendation, and normalizes recommendation line breaks before strict validation. Ingredient, stock, expiry, classification and dish checks remain enforced.

The existing workspace usage document now stores malaysiaSuccessful separately from malaysiaAttempts. The same authorized snapshot transaction commits the recipe history, receipt result summary and successful-generation increment. A persisted nonempty result counts once per generation. Failed or empty results, status recovery and cache reuse do not increment it. The user-visible limit is 20 successful generations per workspace per Malaysia day. Owner and Staff share the same workspace value. Existing 20 provider-attempt ceiling, issuance limits, lock, receipt and dispatch safeguards are retained. The provider safeguard can stop issuing even with positive visible successful quota. No production counters were rewritten. For old-format usage in the same window the code retains conservative carryover. Schedule activation at Malaysia midnight after pausing and draining the preceding writer to avoid presenting historical attempts as successes on the first live day. No quota reset or migration is required.

The integrated Flutter transport keeps the original bound ticket eligible for status-only recovery beyond its former client cutoff, leaving expiry decisions to the server. It does not redispatch generation. Existing V26 still uses its installed client recovery behavior. Historical unknown state has not been linked to a particular receipt. Repaired runtime success, shared quota and receipt recovery still require production qualification. Preserve Smart Cache, eight-recipe retention, photo catalogs, Cook Now, Stock Deduction, SQLite recovery and all unrelated locked behavior.

Changed existing source in functions/src/ai-quota.js, functions/src/secure-groq-handler.js, functions/src/recipe-validation.js and lib/services/secure_ai_https_transport.dart, plus focused assertions in functions/test/ai-quota.test.js, functions/test/shared-application.test.mjs and functions/test/secure-groq-handler.test.js. The three Node suites passed 355 tests and the focused classified recovery rerun passed. The two focused Flutter AI transport and service suites passed all 137 tests, including the existing 181-second no-replay cooldown test. The existing REAL dry run completed with bundle SHA-256 8D229E65BA03A45E40CFB669AE90B44B9B3F14CDFF490AE8A68159903E9BE33D. No Worker was uploaded or deployed in this repair checkpoint. Obtain production change approval after reporting readiness, then pause with the retained compatible paused Worker, verify drain, promote the repaired bundle paused, verify and reopen under controlled forward recovery. V27 still follows production acceptance. No Firebase mutation, live Groq call, quota reset, APK build, billing change or GitHub synchronization occurred.


## Malaysia-midnight cutover feedback gate

The operator approved a controlled cutover for 23 December 2026 at Malaysia midnight and requires clear feedback distinguishing workspace provider-attempt exhaustion from successful-generation quota exhaustion. Source inspection found that the hash-verified candidate returns workspace-busy when the provider-attempt cap is exhausted with successful allowance remaining. Flutter uses its existing workspace-busy feedback for that reason. This differs from its quota message but describes temporary workspace contention, not exhaustion of the daily provider-attempt allowance. The existing provider-rate-limited message covers a provider rejection, not this local safeguard.

The feedback prerequisite did not pass. Retain the approved bundle and 492 passing targeted tests as evidence for that candidate. A focused correction can use the existing error response and feedback path, but it requires a new bundle hash and targeted verification before promotion. No production pause, upload, promotion, reopening, quota mutation or V27 build occurred. The existing compatible production version remains the last verified release. Preserve FULL LOCK, all records and GitHub hold pending physical acceptance.


## Final feedback repair and staged midnight cutover

MODIFY the existing quota domain, HTTP error adapter, Flutter AI transport, service and Discover feedback. The daily provider-attempt cap now uses provider-attempts-exhausted in the existing x-velora-ai-failure header on issue and generate. KEEP the HTTP 429 workspace-busy JSON body for V26 compatibility. Updated clients distinguish this daily safeguard from successful-generation quota exhaustion, temporary contention and provider rate limiting. The English and Bahasa Melayu messages use the existing feedback location. No endpoint, file, dependency, service or asset was added.

KEEP Groq-only single-recipe generation, natural naming, classified ingredients, readiness, the shared 20 successful generations per Malaysia day, separate attempt safeguards, receipt recovery, Smart Cache and eight unique recipes per workspace session. KEEP all existing recipe photos, catalog entries, matching and fallback UI. CANCEL further photo expansion and the universal 100 percent recipe-image release requirement. The completed demo catalog coverage remains recorded. Incomplete image coverage for other recipes is an accepted FYP2 limitation and does not block release. Preserve FULL LOCK, Cook Now, stock deduction, authorization, SQLite recovery and existing records.

Source checkpoint is main at 16eca1eb77f38a768b3ca42739c61ac815ccb5c5 plus the retained integrated working-tree changes and this scoped feedback repair. Reuse the 492 earlier targeted passes. The new focused checks passed 10 Node and 5 Flutter tests. The replacement REAL dry-run bundle SHA-256 is 28FD8ECC167C57AF7352ADA033E367289FE8457944D5F43257F8CB744D493875. The verified module was staged as inactive version 192dce47-8818-493f-a39c-d5b0633877c6 with Discover off. Independent Cloudflare readback matched the other 17 bindings and runtime settings. Enabled version dbbfa7fb-841e-4235-b06f-cc41f41a914e remains at 100 percent on deployment fb3af81d-cb9d-43f7-86f5-b85103a3792c. No live traffic changed.

The approved cutover is 23 December 2026 at 00:00 MYT (22 December 16:00 UTC). At the window use the existing compatible pause version and verify 100 percent convergence. Confirm the current writer drained using bounded Worker telemetry and the minimum read-only request receipt evidence for this pause. Use separate admitted and dispatched state filters and a numeric admittedAt lower bound equal to the new pause timestamp when needed. Reuse historical quota and quarantine evidence. Promote the staged Worker while paused, verify bindings and protected routes, then restore Discover on the same verified bundle. Qualify live generation, shared success quota, failed-generation exemption and original-receipt recovery before release. No quota reset or migration. After incompatible writes retain the repaired paused version for containment and recover through a verified compatible correction. Never reactivate a legacy quota writer for rollback.

The operator builds V27 manually only after production qualification. Use the installed Flutter SDK with --release --no-pub --build-name=1.0.0 --build-number=27 and dart-defines VELORA_FIREBASE_PROJECT=velora-73222, VELORA_PUBLIC_ORIGIN=https://rest-api.velora-smart-inventory.workers.dev, VELORA_FIRESTORE_INVENTORY=true, VELORA_PROFILE_AVATAR_UPLOAD=true and VELORA_COOK_NOW_QUALIFICATION=production. Discover and Saved Recipes default true on Android. Gradle sets applicationId com.example.velora and currently assigns the existing debug signing configuration to release. Verify the emitted code, name, package, certificate and SHA-256 against the intended release and prior signer before distribution. Dependency manifests, lockfiles and signing config were unchanged. No APK build, Firebase mutation, live Groq call, billing change or GitHub action occurred. GitHub remains on hold through smartphone and tablet physical acceptance and final APK approval.


## Same-day cutover decision

Keep the approved 23 December 2026 00:00 MYT cutover (22 December 16:00 UTC). The staged worker cannot transition earlier while guaranteeing failed attempts are excluded from successful-generation usage. For an existing current Malaysia-day record without malaysiaSuccessful, workspaceAttempts derives the starting success value from malaysiaAttempts. Its quota read uses that value and issuance can carry it into the workspace record. The existing UTC successful counter measures persisted recipe count in a different time window. The reconciled W3 evidence also shows why this differs from successful generation count: nine success receipts contained ten recipes. Receipt summaries can be evidence for reconstruction, but the staged quota path does not derive its success value from those receipts. No complete production-wide success tally or migration is assumed.

The Malaysia-day rollover naturally excludes the prior day from the new counters without changing historical receipts or usage records. Continue the approved pause, fresh drain verification and staged promotion sequence at that boundary. Preserve the provider-attempt safeguards and controlled forward recovery. No production action, source change, migration, Firebase edit or APK build was performed in this review. FULL LOCK and GitHub hold remain in effect.


## Fixed 24-hour successful-generation quota

REPLACE the planned Malaysia calendar-day success quota with one fixed workspace window. The first persisted nonempty generation establishes successWindowStartedAt on the server. The same authorized transaction writes history, the bound receipt result summary and successWindowCount. Up to 20 successful generations share that deadline across Owner and Staff. At start plus exactly 24 hours the success allowance is eligible again. The next persisted success starts the next window. Settlement assigns a request that crosses a boundary to the window in force when its result is persisted. Invalid, failed, rejected and empty results, Smart Cache reuse and receipt status reads neither start nor increment the window. Preserve receipt recovery, atomicity, duplicate protection and workspace authorization.

KEEP the independent provider-attempt cap and existing Malaysia-day provider and issuance accounting. A cap hit can still prevent new AI work with success capacity remaining. The existing quota response retains dailyLimit for older clients and carries resetAt as epoch milliseconds or null when no success window exists. Flutter displays the server reset with existing locale formatting and removes the midnight-specific attempt-cap message. The existing 429 body and error header support older clients and distinguish transition, temporary contention, provider attempt exhaustion and success quota exhaustion in the updated app.

CANCEL the 23 December Malaysia-midnight deployment schedule. The staged version 192dce47-8818-493f-a39c-d5b0633877c6 is superseded and must not receive production traffic. The current deployed writer records attempts without a reliable success count for the open interval. A safe same-day transition is possible with the replacement's temporary admission hold for workspaces with unexpired old-contract usage. Preserve the recorded attempts and do not synthesize successes or start a new window while that usage remains active. Those workspaces may resume after the preceding accounting window naturally expires. Workspaces without unresolved carryover may start a window on their first persisted success. This is a conservative transition with a possible temporary generation hold. Existing receipts and historical records are retained. No manual reset, edit or backfill is needed.

The three focused backend suites passed 356 tests and the added in-flight boundary test passed separately. Flutter focused transport, quota and Discover tests passed 32 checks and the original-receipt and reset-parsing check passed separately. REAL Worker dry-run SHA-256 C523C0B8C56C6D28BCAEA1EB7110400E29086CCE05A1AE615A70B19FD58A6AE4. The replacement was neither uploaded nor deployed. The production readback at 2026-12-22 12:19:58 UTC confirmed 100 percent traffic on version dbbfa7fb-841e-4235-b06f-cc41f41a914e, deployment fb3af81d-cb9d-43f7-86f5-b85103a3792c.

Immediate production cutover is conditional on approval of the replacement and the temporary transition hold, then a fresh pause and verified drain of the current writer. Promote the verified replacement while paused, verify bindings and protected routes, then reopen and qualify live shared quota, single generation and receipt recovery. After fixed-window writes, preserve records and pause with compatible code for forward recovery. Do not restore any superseded quota writer. Keep FULL LOCK, Groq-only generation, existing photos and fallback, Smart Cache, eight-recipe retention, Cook Now and Stock Deduction. No production mutation, APK build, billing change or GitHub action occurred. V27 remains a manual operator build after live qualification and GitHub stays on hold through final physical acceptance.


## Groq capacity feedback and fixed quota separation

KEEP the authorized fixed 24-hour allowance of 20 persisted successful generations shared by Owner and Staff. Groq capacity and the independent VELORA provider-attempt safety cap remain separate. Failed, invalid, rejected and empty generations, Smart Cache and receipt reads do not increment successful usage or start the success window.

The existing Groq Worker adapter now observes documented response headers from successful responses and HTTP 429. A zero remaining request or token value can establish a hold only with a valid corresponding reset duration. A usable Retry-After on HTTP 429 can also establish a hold. The Worker uses its observation time and the longest applicable reported hold. Missing or malformed hints do not establish a deadline. No Groq remaining count or reset is exposed as workspace quota. See [Groq rate-limit headers](https://console.groq.com/docs/rate-limits#rate-limit-headers).

The trusted handler checks known provider exhaustion before workspace admission and again immediately before sending to Groq. A known pre-admission block uses existing provider rate-limit feedback and does not consume a workspace attempt or success. A block observed after admission follows existing fenced receipt settlement and never increments successful quota. The hold is shared across handlers using the same Worker application instance. Cold starts, other isolates and already in-flight calls do not share that observation. Groq's actual 429 response and existing safeguards remain authoritative for those cases. No cache or receipt lookup is gated by this hold.

Changes are scoped to functions/runtime/discover-groq-dependencies.mjs, functions/backend/application.mjs, functions/https/ai-http.mjs, functions/src/secure-groq-handler.js and existing provider and shared application tests. Existing client responses and feedback are reused. The focused backend suites passed 359 tests. The REAL dry run passed with replacement SHA-256 6273CD920A3233CFBE27B83CBEC16686A8D21FF32E7729FD8E044B3C363EF2F1. Prior fixed-window Flutter evidence is retained. No live Groq calls or production account limits were measured. No deployment, Firebase mutation, APK build or GitHub synchronization occurred. Production cutover remains subject to the documented pause, drain and qualification steps. FULL LOCK and the manual V27 build boundary remain in effect.


### Owner email verification restoration

- APPROVED: Mandatory Owner and Staff email verification.
- SUPERSEDED: Previous Owner verification exemption.
- MODIFY: WorkspaceGate requires verified identity before workspace resolution and navigation.
- REUSE: Existing verification page, Firebase email delivery, token refresh, resume check and resend cooldown.
- KEEP: Existing accounts, workspace records, Staff security and unrelated UI/UX.
- IMPLEMENTED LOCALLY. Owner signup keeps the Firebase session and automatically sends verification through the existing page. After a verified token refresh, existing Owners enter Dashboard and new Owners enter Business Setup. Staff invitation signup retains its existing send and login behavior.
- Workspace provisioning, Worker authorization and tracked Firestore Rules require verified email. Signup retains self-profile access. Canonical membership, receipts and duplicate provisioning safeguards still apply.
- PENDING. Coordinated Worker and Rules deployment, live Firebase email delivery and physical release acceptance require separate authorization.
- OFFLINE PASS. Targeted Flutter analysis reported no issues. 842 Flutter tests and 1,042 backend and Firestore source-contract tests passed. Rules checks covered tracked source and policy fixtures. Firebase runtime and physical acceptance remain pending.
- HOLD: Production deployment, APK rebuild and GitHub synchronization.
- ROLLBACK: Restore scoped verified backup if qualification fails.

### Owner verification production readiness

The integrated REAL Worker passed the Wrangler 4.100.0 dry run and Node syntax check. Module SHA-256 is `14798EA93B29985ED2E303142B6BF2CDE78340C4ABE458A108E5B25E36CDC962`. The existing 842 Flutter and 1,042 backend and Rules source-contract passes, clean targeted analysis and 939 protected-file checks were carried forward. The regressions were not rerun.

Fresh readback showed `rest-api` deployment `374d9cbe-6d9e-4782-86ee-ecf1c57e91e4` at 100 percent on fixed 24-hour quota version `82d39212-e586-4aac-9a0a-1a6b6056f859` (61). Its paused counterpart `59d3d160-0bb8-4545-9012-6adbcbe34359` (60) has the same code ETag, runtime and other bindings. Preserve the 18 live bindings, Groq-only source routing, the 20 persisted successes per workspace per fixed 24-hour window, provider-attempt safeguards, Smart Cache, receipt recovery and Cook Now production qualification. The four existing secret bindings are retained by the approved upload workflow and checked by name on the uploaded version before promotion.

The canonical Rules SHA-256 is `4CC2F341F92A404B4DE00E226525EA7F57DEF9A3489B9D71E5B1240F1A8F31FF`. The Firebase Rules compiler returned HTTP 200 with no issues in a source-only request. Deployed runtime behavior remains pending. The current default Firestore release points to `projects/velora-73222/rulesets/4990dfa8-1088-46ef-991b-e4fa8e593c92`. Its exported source matches the pre-batch Rules SHA-256 `976C63837AB822D2480C532C88D0A1A30C19024852CBF89D86B75FC2C41AFB82`.

Firebase Auth readback confirmed the email provider and verification template configuration, with both Firebase-hosted project domains authorized. The app uses the signed-in user's default Firebase verification action. Production inbox receipt, link completion and refreshed token behavior require separate acceptance. V26 predates the new Owner verification path, so unverified Owners may lose access until they verify and refresh using an accepted verification path. Confirm account access and recovery options before enforcing the change, including for Moka Cafe. Verified Staff must retain their own workspace access even while its Owner is unverified.

Production remains on hold for separate authorization, V26 and Owner transition acceptance, a maintenance window with current drain evidence, readback of the uploaded candidate bindings and deployed Owner/Staff acceptance. See the coordinated procedure in docs/ARCHITECTURE.md. No production changes, emails, APK builds or GitHub operations occurred.

### Final cleanup and V27 build readiness

The fixed 24-hour successful-generation AI cutover is complete. The last verified control-plane state is 100 percent on enabled Worker version `82d39212-e586-4aac-9a0a-1a6b6056f859` (61). Keep the shared allowance of 20 persisted successes per workspace per fixed 24-hour window, Groq-only routing, separate provider safeguards, Smart Cache, Saved Recipes and existing receipts. Owner verification is mandatory in the integrated source. Its qualified Worker and compiler-verified Firestore Rules still require the separately authorized coordinated production rollout and acceptance described in the preceding checkpoint.

The Moka Cafe dataset remains in the existing production workspace. Preserve accounts, membership links, inventory and recovery evidence. Validate workspace continuity with designated accounts during authorized acceptance. This local batch made no Firebase data reads or writes and establishes no new dataset counts.

The raw recipe photo collection moved from `C:/Users/23000/VELORA-RecipePhotoCollection` to the repository-local `RecipeCollection/`. All 225 files matched the verified backup before rebasing the 182 local image paths in `RecipeCollection/photo-review-r4/review-manifest.json`. Git ignores the raw collection and Flutter packages the existing catalog assets through `pubspec.yaml`. Keep all integrated images, mappings, attribution and fallback behavior. Further photo expansion and universal photo coverage are cancelled. No additional unused component qualified for removal. Retain legacy recipe and receipt readers, workspace and membership compatibility, Android SQLite journals, limited offline recovery, and Staff invitation recovery and security checks.

V27 local build-input preflight passed. The configured Android SDK 36, NDK 28.2.13676358, Gradle 8.14 and all 83 resolved Flutter package roots are present. The REAL Android Firebase project and app identity match `velora-73222` and `com.example.velora`. The existing release Gradle configuration uses the debug signer, whose SHA-256 matches the recorded V26 certificate. Preserve the documented `1.0.0+27` manual release command and production defines for Firebase project, Worker origin, Firestore inventory and Cook Now. Discover and Saved Recipes retain their Android defaults. The previously documented profile-avatar define has no active source consumer. At preflight, APK build evidence and runtime acceptance were pending. See the consolidated candidate checkpoint below for direct V27 artifact verification and remaining gates.

The qualified Worker module SHA-256 remains `14798EA93B29985ED2E303142B6BF2CDE78340C4ABE458A108E5B25E36CDC962`. The compiler-verified canonical Rules SHA-256 remains `4CC2F341F92A404B4DE00E226525EA7F57DEF9A3489B9D71E5B1240F1A8F31FF`. Prior Owner verification regression evidence is retained. This batch performed no APK build, deployment, Git synchronization or dependency installation.

### Final Discover reliability and recipe naming repair

Cloudflare telemetry on production Worker version `82d39212-e586-4aac-9a0a-1a6b6056f859` recorded an HTTP 422 on `/ai/generate` at 14:14:36 UTC on 22 December 2026. The correlated stages reported `ingredient-quantity`, `no-valid-recipes` and `data-loss`. The rejected provider payload was unavailable. A nearby HTTP 200 did not establish recipe quality or successful persistence.

The local Groq prompt now gives explicit representable-quantity rules and asks for a final check of each ingredient against its inventory row. Dish identity is selected before naming. Keep familiar Malaysian names and established international names in both locales when the ingredients and method support them. Localized instructions must stay consistent with the stated yield, essential ingredients and their forms. Strict validation, quota, fixed 24-hour reset, Smart Cache, receipt-only recovery and existing photo assets and mappings remain in effect.

Offline verification passed 359 backend checks. The focused regression rejects an over-precision quantity without starting or consuming the success window, then accepts a separate valid request. Live improvement and natural naming on actual outputs remain pending. No provider request, deployment, Firebase mutation, Git synchronization or APK rebuild occurred. The previously qualified Owner verification bundle and compiled Rules are retained. The earlier bundle predates this local prompt change.

### Consolidated production candidate and V27 artifact

Wrangler 4.100.0 REAL dry-run and Node syntax check passed for the integrated Owner verification and Groq quantity, natural naming and recipe accuracy candidate. Module path is `C:/Users/23000/AppData/Local/Temp/velora-final-integrated-113efa18-b04a-4067-9a8f-60cadb40ac6c/worker-entry.js`. SHA-256 is `5189837211E6B7C9EAD0967FA8CC903ADB3B5A86B4BE77441C76795527BCD6A4`. The source maps have the same 49 input modules as the earlier qualified Owner verification Worker. Only `functions/src/secure-groq-handler.js` differs. The earlier Worker module and compiler-verified canonical Firestore Rules retain their recorded hashes. The 842 Flutter, 1,042 backend and Rules, and later 359 focused AI passes were reused. No regression suites were rerun.

Cloudflare readback confirmed deployment `374d9cbe-6d9e-4782-86ee-ecf1c57e91e4` at 100 percent on enabled fixed-quota version `82d39212-e586-4aac-9a0a-1a6b6056f859` (61). Version `59d3d160-0bb8-4545-9012-6adbcbe34359` (60) is its paused counterpart with the same code ETag, runtime settings and other bindings. The local configuration matches the live 12 plain-text values, the existing admission Durable Object class and token-source service target, migration tag, compatibility settings, workers.dev, preview and configured observability settings. Preserve the existing Durable Object namespace and all four live secret bindings at the inactive-upload gate. The dry-run contains no production secrets. Confirm uploaded module identity and all 18 bindings before activation.

V27 artifact verification passed for the existing `C:/Users/23000/Downloads/VELORA-V27.apk`. Package is `com.example.velora`, version name `1.0.0`, version code `27`, minimum SDK 24 and compile and target SDK 36. It contains arm64-v8a, armeabi-v7a and x86_64. Android apksigner verified APK Signature Scheme v2 with certificate SHA-256 `D34D110BA42EB61D5A3643A9E8A9AC49E148E0074AB13268401564498ABB403D`, matching V26. APK SHA-256 is `4BBEF57E171BA0B0263E9434D599F73790E88971CB31442C718377B59540C3C1`. This verifies the existing binary, package and signer. Build command provenance, embedded defines, installed behavior and physical acceptance need separate evidence. No APK was rebuilt.

Pending gates are separate deployment approval, the Owner transition path for V26 and Moka Cafe, a paused and drained activation with exact binding readback, coordinated Rules publication, and designated live verification of Owner and Staff access, email delivery and token refresh. Keep Discover paused until protected checks pass, then verify generation reliability, titles, accuracy, the fixed 24-hour successful-generation quota, Smart Cache and original-receipt recovery. Complete physical V27 acceptance before final release and GitHub synchronization.

For recovery, use version 60 for Discover containment and version 61 for an approved restoration of the prior enabled Worker. Restore the previous Rules release only as needed by repointing the default Firestore release to `projects/velora-73222/rulesets/4990dfa8-1088-46ef-991b-e4fa8e593c92` or republishing the hash-verified export. Verify deployment convergence and Rules propagation. These Worker and Rules recovery targets predate mandatory Owner enforcement. Preserve data, quota counters, receipts and journals. No production deployment, Firebase mutation or GitHub operation occurred in this batch.

### Controlled production activation decision

The release owner authorized controlled activation of the integrated REAL Worker and compiled canonical Firestore Rules. Pre-activation stopped at the affected Owner transition gate. The prior Firebase email configuration readback and existing offline tests do not establish that affected V26 Owners, including the designated Moka Cafe scenario, can verify their email, refresh the Firebase token and regain the existing workspace in the installed client. The available session had no designated signed-in client or redacted acceptance record for that transition. Earlier authenticated V26 checks preceded mandatory Owner enforcement. No live transition test was performed.

Fresh Cloudflare readback confirmed deployment `374d9cbe-6d9e-4782-86ee-ecf1c57e91e4` at 100 percent on version `82d39212-e586-4aac-9a0a-1a6b6056f859` (61), Discover enabled and 18 live bindings. Local SHA-256 readbacks matched the integrated Worker `5189837211E6B7C9EAD0967FA8CC903ADB3B5A86B4BE77441C76795527BCD6A4`, canonical Rules `4CC2F341F92A404B4DE00E226525EA7F57DEF9A3489B9D71E5B1240F1A8F31FF` and V27 APK `4BBEF57E171BA0B0263E9434D599F73790E88971CB31442C718377B59540C3C1`. The inactive upload and its identity and 18-binding readback, pause, drain, coordinated Worker and Rules activation and authenticated protected-route acceptance were not reached. No production Worker, Firebase, APK or GitHub change occurred. No rollback was required.

The Master Plan now records activation authorization with the Owner transition gate outstanding. Obtain redacted designated-device evidence of verification, claim refresh and Dashboard recovery for the affected Owner path, including Moka Cafe continuity, and confirm a verified Staff session is available for post-activation checks. The authorized sequence then resumes at inactive module verification, followed by Discover pause, bounded drain evidence and the documented Worker and Rules activation gates. Use version 60 for Discover containment, version 61 for an approved prior Worker restoration and the captured Firestore ruleset for approved Rules recovery. Preserve accounts, quota, receipts, journals and workspace records. Reopen only after the mandatory activation checks pass.

### Coordinated activation checkpoint

The release owner reported V27 Owner transition acceptance 8/8 PASS. The existing Moka Cafe Owner verified email, refreshed the session, entered the existing Dashboard and retained all 50 inventory ingredients. The operator confirmed verified Staff session availability. This cleared the pre-activation Owner transition gate. Repository baseline was `main` at `16eca1eb77f38a768b3ca42739c61ac815ccb5c5` with the retained integrated working tree. The candidate, compiled Rules source and V27 APK SHA-256 values matched their recorded hashes.

Wrangler uploaded inactive Worker version 62 `57c6e724-050f-40c3-a4ec-84c87157989d` at 14:31:29 UTC on 22 December 2026. Cloudflare content readback matched module SHA-256 `5189837211E6B7C9EAD0967FA8CC903ADB3B5A86B4BE77441C76795527BCD6A4`. Runtime settings and all 18 bindings matched paused version 60, including the four secret binding names, token-source service and existing admission Durable Object namespace `d9cf367bf271497789142a2e80f22801`. Version 61 remained at 100 percent during the inactive verification.

Deployment `363e1e1c-8450-4cfc-969b-dd6259c4b25c` switched to paused version 60 at 100 percent at 14:32:29 UTC. The Discover issue and generate routes returned 404. Bounded Cloudflare ingress telemetry from the pause to 14:33:20 UTC showed zero issue or generate events in that query. Firestore aggregate counts at 14:33:29 UTC independently returned zero admitted, zero dispatched and zero receipts with admittedAt at or after the pause boundary.

Deployment `21246afe-2440-4d54-8e69-a2e20cc80c8a` promoted version 62 to 100 percent at 14:33:49 UTC with Discover off. Unsigned workspace creation, Staff list, Saved Recipes list and Cook Now deduction returned 401. Unsigned Discover issue, generate and quota returned 404. These are ingress and unsigned authorization checks. The authenticated Owner and Staff checks and rejection of an authenticated unverified Owner remain pending for this deployment. The Rules publication gate is held. The existing default Rules release was read back before the pause on `projects/velora-73222/rulesets/4990dfa8-1088-46ef-991b-e4fa8e593c92` and this batch has not changed it.

Master Plan position is paused version 62 awaiting designated authenticated Worker evidence. After that gate passes, publish the exact compiled Rules and verify propagation, Owner and Staff access, workspace isolation and unverified Owner rejection. Reopen Discover only after the required security checks pass. Version 60 remains the containment target and version 61 the prior enabled Worker recovery target. Both predate mandatory Worker Owner enforcement. No rollback was executed. Preserve quota counters, receipts, SQLite journals and workspace records. No APK rebuild, Firebase cleanup, commit or push occurred.

### Unverified Owner production acceptance gate

Live case C remains NOT TESTED. No designated unverified Owner Firebase client session was available. The Firebase CLI administrative login cannot substitute for an end-user Firebase ID token. The existing fake identity and shared application tests cover this policy offline. The historical AI smoke tool is isolated to demo or emulator tooling and is unsuitable for production.

Worker version `57c6e724-050f-40c3-a4ec-84c87157989d` remains at 100 percent on deployment `21246afe-2440-4d54-8e69-a2e20cc80c8a` with Discover off. The verifier requires the email-verified claim before the route can evaluate membership. Its HTTP 401 response is shared with other authentication failures. A live result needs independent proof of token validity, the unverified claim and active canonical Owner links, plus a verified positive control.

The smallest preferred test uses an existing designated unverified Owner and requires no mutation. If none is available, one temporary Auth user and one empty workspace require separate approval before creation, along with approval for the temporary user's verification change and exact cleanup. The paired read-only `POST /staff/list` procedure and cleanup paths are recorded in docs/ARCHITECTURE.md. No account, workspace, verification state, Rules release or Worker deployment changed in this review. The Master Plan remains at the authenticated acceptance gate. Keep Discover paused and Rules publication on hold.

### Temporary Owner case C preflight

The release owner approved one temporary Owner, one empty workspace, the verified HTTP 200 and authenticated unverified HTTP 401 controls, and exact temporary-resource cleanup. The existing Firebase operator login passed a read-only IAM permission check for Auth user get, create, update and delete and Firestore entity get, list and delete. The approved test remains NOT TESTED pending a supplied unused operator-controlled inbox and normal email verification. No account, workspace, token or cleanup target was created. No verification email was sent.

Fresh Cloudflare readback confirmed version 62 `57c6e724-050f-40c3-a4ec-84c87157989d` at 100 percent under deployment `21246afe-2440-4d54-8e69-a2e20cc80c8a` with Discover off. Firebase readback confirmed the default Firestore release still points to `projects/velora-73222/rulesets/4990dfa8-1088-46ef-991b-e4fa8e593c92`. The Master Plan remains at authenticated acceptance. Rules publication and Discover reopening remain held until the authenticated Owner and Staff gates pass and temporary cleanup is verified.

### V27 authenticated live acceptance checkpoint

The release owner reported physical acceptance against Worker version 62. A, verified Owner, passed 3/3. B, verified Staff, passed 3/3. These are operator-reported live results, recorded separately from direct control-plane and unsigned ingress checks. C, authenticated unverified Owner, remains NOT TESTED.

The already-approved temporary Owner case C test and exact cleanup can continue once an unused operator-controlled verification inbox is identified. No temporary account, workspace or email was created or sent in this checkpoint. The Master Plan retains the Rules publication and Discover reopening hold until case C and exact temporary-resource cleanup pass. Preserve all existing account verification states, memberships and workspace data.

### Case C passed and canonical Firestore Rules published

The release owner reported V27 verified Owner and verified Staff acceptance at 3/3 each on Worker version 62. The temporary Owner case C passed on that same version. The two fresh production Firebase client tokens were independently accepted by Firebase account lookup. The verified control returned HTTP 200 on `POST /staff/list` at 15:02:01 UTC, and the unverified control returned HTTP 401 `unauthenticated` at 15:02:03 UTC on 22 December 2026. The test held the temporary UID, cafe, canonical Owner membership document versions, generation and JSON request constant. Cloudflare invocation telemetry confirmed both status codes on version `57c6e724-050f-40c3-a4ec-84c87157989d`.

The initial cleanup attempt received Firebase HTTP 500 after the temporary UID was disabled. Exact readback confirmed the disable and the expected workspace. The follow-up dependency checks found only the Owner member, no extra profile or quota documents and no linked tickets, receipts or invitations. This direct test session created no local journal. The three exact Firestore documents were deleted with update-time preconditions, then the temporary Auth UID was deleted. Both readbacks verified absence at 15:03:27 UTC. No existing account, workspace or inventory data was changed.

The default Firestore release `projects/velora-73222/releases/cloud.firestore` advanced from `projects/velora-73222/rulesets/4990dfa8-1088-46ef-991b-e4fa8e593c92` to `projects/velora-73222/rulesets/51da4051-3d8a-4b76-9f2c-04150f9751cc` at 15:03:58 UTC. Uploaded source readback matched the compiled SHA-256 `4CC2F341F92A404B4DE00E226525EA7F57DEF9A3489B9D71E5B1240F1A8F31FF`. The release pointer readback passed. Post-publication authenticated Rules propagation and workspace isolation acceptance remain pending.

The Master Plan now holds at post-publication Rules acceptance. Integrated Worker version 62 remains at 100 percent with Discover off. Reopen only after the designated online Owner and Staff reads and the designated cross-workspace denial pass. Preserve the fixed 24-hour quota, receipts, journals, Moka Cafe and prior recovery targets. No rollback, APK rebuild or GitHub operation occurred.

### Post-publication V27 security acceptance

The release owner reported V27 verified Owner Inventory access PASS, all 50 Moka Cafe ingredients retained PASS, and verified Staff Inventory access PASS after Rules publication. These are user-confirmed online device results. Cross-workspace isolation remains NOT TESTED. No genuine designated non-member client session was available to this execution. The Firebase operator login is administrative and cannot substitute for that check. No additional test account or workspace was created.

Direct readback confirmed the active default Firestore Ruleset is `projects/velora-73222/rulesets/51da4051-3d8a-4b76-9f2c-04150f9751cc` with SHA-256 `4CC2F341F92A404B4DE00E226525EA7F57DEF9A3489B9D71E5B1240F1A8F31FF`. Case C retained its Cloudflare-confirmed 200/401 results on version 62 and the verified removal of its three temporary Firestore documents. Fresh Firebase Auth lookup confirmed the temporary identity remains absent.

The Master Plan progressed from local integration and compiled Rules through the V27 Owner transition, inactive Worker verification, drained pause, integrated Worker promotion, authenticated Owner and Staff controls, case C with cleanup, and Rules publication. Live verified Owner and Staff reads now pass. Discover stays off on Worker version `57c6e724-050f-40c3-a4ec-84c87157989d` (62) at 100 percent with all 18 paused bindings intact. Resume only after an authenticated non-member is denied an existing designated document using a read-only client request. This review made no production mutation, source change, APK rebuild or GitHub change. The grey pressed-state highlight clipping refinement is deferred under FULL LOCK and remains outside this security batch.

### Existing-session cross-workspace verification hold

The release owner limited the final isolation check to an existing authorized Firebase client session and an existing designated target workspace where that verified Owner or Staff user has no membership. The current session had no access to an eligible signed-in client and no authorized target document was identified. Cross-workspace isolation remains NOT TESTED. No request was sent to another workspace. The existing Firebase operator login is administrative and does not establish a client Rules denial.

Cloudflare readback confirmed deployment `21246afe-2440-4d54-8e69-a2e20cc80c8a` still serves version `57c6e724-050f-40c3-a4ec-84c87157989d` (62) at 100 percent, with 18 bindings and Discover off. The Master Plan remains at the authenticated cross-workspace isolation gate. Keep the published Rules in place and resume Discover only after the designated client read is denied. This checkpoint created no account or workspace, changed no memberships or data, and made no release change.

### Final production security acceptance and Discover reactivation

The final cross-workspace isolation gate passed on 22 December 2026. The existing Moka Cafe target was confirmed by document-name projection. Firebase independently accepted a fresh, normally verified client token for the approved temporary Auth-only account. The account had no workspace mapping or Moka Cafe member record. The single read-only Firestore client request returned HTTP 403 PERMISSION_DENIED at 15:11:00 UTC on the published Rules. No target document contents were returned. The temporary UID was disabled and deleted, and absence was verified by UID and email at 15:11:04 UTC. This isolation test created no workspace, member, Firestore write or client journal.

The Master Plan now records completion of the coordinated production security cutover. It supersedes the earlier Discover hold after integrated local qualification, V27 Owner transition, paused Worker activation and drain, authenticated Owner and Staff acceptance, case C HTTP 200/401 with scoped cleanup, canonical Rules publication, post-publication V27 Inventory acceptance and the final cross-workspace denial. All 50 Moka Cafe ingredients remained visible to the verified Owner in the operator-reported post-publication acceptance.

Cloudflare activated integrated Worker version 63 `dd37ff92-ab60-4899-9bb5-553a38eee898` at 100 percent on deployment `c9bd3d0a-5b04-4a43-b8a4-39065d7553a8` at 15:12:04 UTC. Uploaded module readback matched SHA-256 `5189837211E6B7C9EAD0967FA8CC903ADB3B5A86B4BE77441C76795527BCD6A4`. The paused and enabled integrated versions match runtime settings and all bindings except the Discover flag. Final live readback confirmed 18 bindings, the existing admission Durable Object namespace and Cook Now production qualification. The existing default Firestore release remains on `projects/velora-73222/rulesets/51da4051-3d8a-4b76-9f2c-04150f9751cc`, with readback SHA-256 `4CC2F341F92A404B4DE00E226525EA7F57DEF9A3489B9D71E5B1240F1A8F31FF`.

Discover is enabled. Unsigned issue, generate, status, quota and recipe-history requests reached authenticated routes and returned 401. These availability probes consumed no Groq quota. A post-reopen quota-consuming generation, live recipe quality and receipt exercise, remaining physical and handover milestones, and GitHub synchronization remain separate. The deferred grey pressed-state clipping refinement stays outside FULL LOCK changes. The V27 APK SHA-256 remains `4BBEF57E171BA0B0263E9434D599F73790E88971CB31442C718377B59540C3C1`.

No rollback occurred. Integrated paused version 62 `57c6e724-050f-40c3-a4ec-84c87157989d` is the first Discover containment target and retains mandatory Worker Owner verification. Legacy recovery versions 60 and 61 predate that enforcement and require an explicitly approved compatibility decision before use. Preserve the active Rules, fixed quota, Smart Cache, receipts, SQLite journals, existing accounts and workspace data. No source edit, APK rebuild or GitHub operation occurred.

### V27 physical AI acceptance and scoped repair

The release owner reported physical acceptance 8/10. Natural Recipe Naming and Cook Now remain open. V27 APK SHA-256 matched the retained artifact. Exact build command and source provenance were not independently established. Cloudflare confirmed active Worker version 63 `dd37ff92-ab60-4899-9bb5-553a38eee898` on deployment `c9bd3d0a-5b04-4a43-b8a4-39065d7553a8`.

Moka Cafe recipe history showed both reported Banana Strawberry Espresso titles persisted as Groq outputs. The Latte was generated around 23:26 MYT on 22 December 2026, corroborated by a version 63 generation HTTP 200. The Smoothie history entry predates version 63. Which path displayed the older entry was not established. The prompt provided natural naming guidance, but the validator checked culinary identity only for Char Kuey Teow. Expiry prioritization can put unrelated stock in the same candidate set, and inventory eligibility alone does not establish culinary coherence. The local prompt now selects an established dish before ingredients, quantities, method and title. It uses early expiry only as a tie-breaker, gives nonexclusive menu examples, and keeps familiar names across locales with localized steps. Fresh Groq validation rejects the reported espresso, banana and strawberry beverage combination rather than renaming it. Existing photo matching, cache behavior, stored recipes, receipt recovery and fixed 24-hour quota remain in place. Older cached or saved results may still be visible.

For Cook Now, the user confirmed the real Moka Cafe Owner attempted the Latte at 1x around 23:28 MYT. Firestore showed 100 ml Espresso, 2500 ml Fresh Milk, 10 pcs Banana and 1700 g Strawberries, all still at version 2 with last document writes before the attempt. Complete bounded post-activation queries found no recipe stock receipt, movement or activity. Cloudflare showed no Cook Now deduction or reconciliation invocation in the 23:26 to 23:31 MYT window. No server commit was observed for the reported attempt. Without the original client failure stage or journal state, the cause remains unconfirmed. The generic message can cover definite failures in authority, SDK preflight, Firebase token acquisition, SQLite preparation and other pre-dispatch checks. Do not retry or replay the attempt to gather evidence.

The existing Flutter planner produced the exact deduction plan offline. The fake REAL Worker left balances of 50 ml, 2300 ml, 9 pcs and 1600 g and passed insufficient-stock atomicity, duplicate prevention and receipt-only recovery. No Cook Now production logic changed. The next diagnosis needs the original redacted client stage, failure code and journal or dispatch state, if available, or a separately authorized instrumented non-production reproduction. Targeted analysis was clean. 250 Flutter tests and 361 backend tests passed.

Master Plan position is local naming repair with backend dry-run and authorized deployment still pending. New recipe behavior needs live Owner acceptance, and Cook Now remains open pending a verified cause and final physical confirmation. The naming repair is backend-only. No APK rebuild is required for new generations. No Worker deployment, live Groq call, Firebase mutation, commit or push occurred. Keep the Inventory pressed-state clipping refinement deferred.

### V27 recipe quality and Cook Now qualification

The prior local naming repair meets the scoped prompt requirements. It selects a coherent menu dish before ingredients, amounts, method and natural title, preserves familiar dish names across English and Malay, and prefers near-expiry stock only between independently suitable choices. The examples are illustrative. The fresh-output guard rejects the reported espresso and two-fruit beverage combination while the existing no-suggestions result for an empty provider response consumes no successful-generation quota. Malformed or unsuitable output remains subject to strict rejection. No recipe, cache, photo, quota or runtime source changed in this qualification batch.

Wrangler 4.100.0 REAL dry-run and Node syntax check passed. The external candidate module is `C:/Users/23000/AppData/Local/Temp/velora-v27-quality-qualified-dead2013-86dd-4b99-bf86-78790817f7a9/worker-entry.js`, SHA-256 `CEE242866F20919BE1EBF383E923589D22480C9F856B2FE2CE0BE42906096619`. The 49 bundled source inputs matched the prior integrated production module except for the approved Groq handler and recipe validator changes. Cloudflare confirmed version 63 at 100 percent with 18 bindings. The declared REAL variables, Durable Object class, token source, migration and runtime settings match live configuration. Preserve the existing namespace and four secret bindings and verify them at the future inactive-upload gate. Active Firestore Ruleset `51da4051-3d8a-4b76-9f2c-04150f9751cc` retained its qualified source hash. Version 62 remains the compatible paused containment target and version 63 the prior enabled recovery target. Preserve the active Rules during a naming-only cutover.

Cook Now was traced from the versioned plan and session capture through SDK server preflight, fresh token acquisition, SQLite prepare and dispatch marker, REST dispatch, acknowledgement or receipt recovery, and UI error mapping. The UI's generic definite-failure text can follow multiple pre-dispatch errors. Existing telemetry and Firestore evidence found no Worker invocation or committed mutation for the reported attempt. The exact quantities already passed offline. Available diagnosis artifacts lacked an original V27 device trace and journal state. The retained V27 APK hash matched. Its precise build command, source snapshot and diagnostic flags remain unverified.

Seven existing mocked pre-dispatch cases passed with diagnostics enabled, and targeted Dart analysis passed. The only test edit sets the replacement mock session to unverified so its expected verification-state mismatch is actually exercised. The cases show that session and authority changes can fail before REST dispatch. They do not identify which check failed on the device. The minimum useful evidence is the original redacted VELORA.CookNow line near 23:28 MYT with stage, code, dispatched and outcomeUnknown, plus existing read-only journal state if already available. Do not reproduce against production, reset client data or clear journals. Without contemporaneous evidence a separately authorized instrumented non-production reproduction is needed. No Cook Now fix or APK requirement is established.

Master Plan progression is V27 physical acceptance 8/10, local naming repair and focused regression, then local REAL deployment qualification. The naming repair is backend-only and awaits approved activation and live recipe acceptance. Cook Now remains a diagnosis gate. Keep the Inventory grey pressed-state clipping refinement deferred and preserve full release locks. No deployment, live Groq quota consumption, Firebase mutation, APK rebuild, commit or push occurred.


<!-- VELORA-V64-AI-LOCK-20261223 -->

## Historical checkpoint - V64 AI acceptance and lock (23 December 2026)

This checkpoint supersedes earlier AI deployment and acceptance status where they conflict. Historical decisions remain retained.

- MODIFY / REPLACE: Production rest-api Worker V63 replaced by V64 at 100% traffic on 2026-12-22 16:03:32 UTC.
- Active V64: 55de5a91-4862-488a-855e-1b9ec2a296c1.
- Exact remote module SHA-256: CEE242866F20919BE1EBF383E923589D22480C9F856B2FE2CE0BE42906096619.
- Verified: 18/18 exposed binding records, Durable Object metadata, additional modules and runtime configuration parity.
- User-reported physical AI acceptance: 10/10 PASS using V27 APK and production V64.
- LOCK: AI generation, natural genuine recipe naming, recipe accuracy, ingredient quantities, method, photo/fallback, near-expiry priority, readiness, quota and Smart Cache. The 23 December 2026 supervisor decision supersedes near-expiry priority as a future strategy. Removal remains pending.
- KEEP: Groq-only approved AI architecture, mandatory Owner verification, workspace isolation and existing security controls.
- KEEP: Fixed 24-hour workspace quota of 20 successful generations; existing cache and failed-generation policy.
- KEEP: V27 APK, SHA-256 4BBEF57E171BA0B0263E9434D599F73790E88971CB31442C718377B59540C3C1.
- OBSERVATION: Repeated banana-based suggestions require evidence before any future diversity change. Older recipes may remain in history/cache. No AI change authorized.
- CURRENT: Cook Now stock deduction diagnosis. Root cause remains unconfirmed. Previous production evidence did not establish a dispatched deduction or committed stock mutation.
- DEFER: Discover unsave defect, Inventory Filter pressed-state clipping, Restaurant demo, approved Firebase cleanup and final release acceptance.
- No new application files, dependencies, APIs, assets or infrastructure authorized.
- No Codex, ADB, APK rebuild, Firebase data mutation or GitHub push authorized for the current diagnosis.
- Retained Gemini/DeepSeek binding metadata does not establish active provider use. Cleanup remains separately controlled.
- Risk: Non-versioned Cloudflare settings parity remains unverified. Secret values are not exposed by binding metadata.
- Rollback target: V63 dd37ff92-ab60-4899-9bb5-553a38eee898. No rollback performed.
- Final release remains pending.

Verification: V64 activation and traffic verification passed. User physical AI acceptance passed all ten checks. Cook Now and final smartphone/tablet acceptance remain incomplete. GitHub synchronization remains on hold.

<!-- VELORA-COOK-NOW-DIAGNOSTIC-20261223 -->

## Cook Now diagnostic checkpoint

- APPROVED: Temporary diagnostic Android APK.
- MODIFY: lib/screens/suggestions/workspace_recipe_details.dart.
- Previous: Generic Cook Now failure feedback.
- Current: Existing sanitized diagnostics appended only when VELORA_COOK_NOW_IN_APP_DIAGNOSTICS is enabled.
- KEEP: Normal feedback, secure REST deduction, direct Firestore inventory, server authority, SQLite recovery and duplicate protection.
- LOCK: V64 AI and all unrelated UI/UX and functionality.
- VERIFIED: Targeted analysis and regression suites passed in normal and diagnostic modes.
- LIMITATION: Physical diagnostic rendering and original runtime failure remain unverified.
- CURRENT: Production build qualification and diagnostic APK preparation.
- BLOCKER: Exact V27 embedded build flags remain unverified.
- Previous documentation verification failure caused scoped rollback; implementation was reapplied against the verified backup.
- No backend deployment, Firebase mutation, APK rebuild, ADB, Codex or GitHub push.
- Final release remains pending.

<!-- VELORA-V28-DIAGNOSTIC-BUILD-20261223 -->

## V28 diagnostic APK checkpoint

- STATUS: Temporary diagnostic APK built and statically verified; physical acceptance pending.
- KEEP: V27 APK and production Worker V64 remain protected.
- BUILD: Android release 1.0.0+28, com.example.velora.
- BUILD DEFINES: VELORA_FIREBASE_PROJECT=velora-73222; VELORA_FIRESTORE_INVENTORY=true; VELORA_COOK_NOW_QUALIFICATION=production; VELORA_COOK_NOW_IN_APP_DIAGNOSTICS=true.
- CONFIGURATION: Source-qualified REAL Android configuration; exact historical V27 build flags were not recovered.
- KEEP: No staging, emulator, demo or restricted pilot flags.
- VERIFICATION: Package, version, SDK compatibility, ABI coverage, v2 signature and existing signer verified.
- APK: VELORA-V28-Diagnostic.apk
- SHA256: 8DE0C9E30872A8F9CAFCFA215504F2FDFE2BBBD8E134E69E9EFFEC055AB68399
- SIZE: 69.23 MiB
- LIMITATION: Physical diagnostic rendering and original Cook Now failure cause remain unverified.
- No application source changes in this build batch.
- No Firebase mutation, backend deployment, ADB, Codex or GitHub push.
- Final release remains on hold.
- CURRENT: Physical Cook Now diagnosis using V28. Previous targeted tests passed in both modes.

<!-- VELORA-COOK-AUTH-DIAGNOSIS-20261223 -->

## Cook Now physical authentication diagnosis

- VERIFIED: V28 diagnostic feedback rendered on Android.
- Recipe: Banana Milkshake, one portion.
- Stock plan: Banana 1 pcs from 10 pcs; Fresh Milk 200 ml from 2.5 L.
- Runtime stage: authentication.
- Error code: unauthenticated.
- Dispatched: false.
- Outcome unknown: false.
- FINDING: This deduction request failed before dispatch.
- LIMITATION: Exact token provider or session-binding defect remains unverified.
- APPROVED: Scoped authentication repair and safe simplification using existing code.
- KEEP: Mandatory email verification, Owner and Staff authorization, workspace isolation, server preflight, SQLite recovery and atomic deduction.
- LOCK: V64 AI and all unrelated UI/UX and functionality.
- CURRENT: Inspect token acquisition, refresh, session binding and shared consumers.
- No security bypass, new dependencies, application files, backend deployment, Firebase mutation, Codex, ADB or GitHub push.
- APK rebuild remains gated by verified repair.
- VERIFIED: Physical diagnostic rendering passed; Cook Now deduction failed at authentication.

<!-- VELORA-COOK-AUTH-RECONCILIATION-20261223 -->

## Cook Now authentication and security regression reconciliation

- HISTORY: Previous repair attempt produced 509 passing and two failing tests; scoped rollback was verified.
- BASELINE: Both failures reproduced without the Cook Now patch.
- MODIFY: test/home_saved_recipes_injection_test.dart.
- REPLACE: Unverified Owner authority fixture with verified account fixture.
- REPLACE: Obsolete unverified Owner Notifications authorization expectation with rejection.
- REASON: Align existing tests with mandatory Owner email verification.
- MODIFY: lib/screens/home/home_page.dart, Cook Now token wiring only.
- PREVIOUS: Forced token refresh through provider default.
- CURRENT: Explicit forceRefresh=false, matching existing AI and Saved Recipes token acquisition.
- MODIFY: test/workspace_inventory_firebase_token_provider_test.dart.
- ADD COVERAGE: Normal token acquisition, expired token rejection, unverified user rejection and changed-session rejection.
- KEEP: Shared provider, token claim validation, timeout, server authorization, workspace isolation and mandatory email verification.
- KEEP: SQLite recovery, server preflight, atomic deduction and duplicate protection.
- LOCK: V64 AI and unrelated UI/UX and functionality.
- VERIFIED: Corrected baseline, scoped production diff, static analysis and targeted regression suites.
- LIMITATION: Forced refresh remains a suspected runtime cause; physical repair success is not yet established.
- CURRENT: Source repair candidate verified; qualified APK rebuild and physical acceptance pending.
- KEEP: V27 and V28 APKs.
- No new repository files, dependencies, backend deployment, Firebase mutation, ADB, Codex or GitHub push.
- VERIFIED: Previous failures were baseline failures; corrected baseline and repair regressions passed.


<!-- VELORA-V29-BUILD-20261223 -->

## V29 repaired APK and final release naming

- APPROVED: V29 build using verified V28 configuration.
- BUILD: Flutter release, no-pub, version 1.0.0+29.
- BUILD: Android ARM, ARM64 and x64.
- BUILD: Production Firebase project velora-73222.
- BUILD: Direct Firestore inventory enabled.
- BUILD: Production Cook Now qualification.
- BUILD: Temporary Cook Now diagnostics enabled.
- SOURCE: 20 baseline, 515 authentication and 276 diagnostic test executions passed before build.
- HISTORY: Initial APK verification stopped at signer digest extraction after successful Gradle build.
- VERIFIED: Existing APK recovered without rebuild; package, version, SDK, ABI, v2 signature and signer parity verified.
- APK: VELORA-V29.apk.
- SHA256: D18CD205D86F05C2C690A09090C7591902E6ACCFC4117BE360FB398E7FF89542.
- SIZE: 69.24 MiB.
- SIGNER SHA256: D34D110BA42EB61D5A3643A9E8A9AC49E148E0074AB13268401564498ABB403D.
- KEEP: V27, V28, V64 AI and unrelated UI/UX and functionality.
- APPROVED FINAL RELEASE FILENAME: Velora V01.apk.
- KEEP: Monotonic Android versionCode progression independent of filename.
- DEFER: Final APK naming and publication until final acceptance.
- CURRENT: V29 physical Cook Now acceptance pending.
- LIMITATION: Exact original authentication cause remains unverified.
- No APK rebuild during verification recovery, redundant tests, Codex, ADB, backend deployment, Firebase mutation or GitHub push.
- STATUS: V29 APK verified; physical acceptance pending.


<!-- VELORA-V29-COOK-NOW-LOCK-20261223 -->

## V29 physical Cook Now acceptance and final lock

- APPROVED: User confirmed all 10 V29 physical Cook Now acceptance checks passed.
- VERIFIED BY USER: Installation, Owner workspace access, no pending operation, sufficient stock, single confirmation, successful deduction and synchronized Inventory and Dashboard.
- SOURCE EVIDENCE: 20 baseline, 515 authentication and 276 diagnostic test executions passed before the V29 build.
- APK: VELORA-V29.apk, version 1.0.0+29.
- SHA256: D18CD205D86F05C2C690A09090C7591902E6ACCFC4117BE360FB398E7FF89542.
- LOCK: Cook Now UI/UX, quantity conversion, readiness, authentication, workspace authorization, atomic deduction, duplicate protection and SQLite recovery.
- KEEP: Mandatory email verification and Owner/Staff permissions.
- KEEP: V64 AI functionality under FULL LOCK.
- KEEP: V27, V28 diagnostic and physically accepted V29 APKs unchanged.
- MODIFY BUILD POLICY: Omit VELORA_COOK_NOW_IN_APP_DIAGNOSTICS=true from subsequent normal and final release builds.
- KEEP: Existing compile-time diagnostic mechanism, default false. No source removal or additional abstraction required.
- LIMITATION: Diagnostics remain enabled in the preserved V29 binary. Disabled behavior must be verified in a subsequent APK.
- LIMITATION: Forced refresh was the suspected original authentication cause; exact runtime cause was not independently established.
- HISTORY: Previous documentation attempt stopped before file modification because PowerShell HOME is a reserved read-only variable. Corrected variable naming without application changes.
- NEXT: Scoped Discover AI unsave defect diagnosis, followed by Inventory Filter refinement.
- DEFER: Subsequent APK build until approved development batch verification.
- FINAL RELEASE FILENAME: Velora V01.apk.
- KEEP: Monotonic Android versionCode progression.
- No application source changes, redundant regression tests, APK rebuild, Codex, ADB, backend deployment, Firebase mutation or GitHub push.
- COMPLETED: V29 physical Cook Now acceptance, 10/10 PASS by user confirmation.


<!-- VELORA-DISCOVER-UNSAVE-20261223 -->

### Discover AI quick bookmark repair

- PREVIOUS: The canonical Discover result-list bookmark became disabled after saving. Existing tests expected this limitation.
- MODIFY: secure_ai_suggestions.dart, canonical quick bookmark callback only, plus archive acknowledgement verification.
- REPLACE: Save-only callback with Owner-authorized Save/Unsave behavior using the existing repository lifecycle archive operation.
- MODIFY: secure_ai_suggestions_test.dart to reconcile outdated disabled-bookmark expectations and exercise direct removal dispatch and failure retention.
- SUPERSEDED: Staff previously could not archive saved recipes. Existing membership, workspace binding, expected version, idempotency and SQLite recovery remain intact.
- KEEP: Existing bookmark appearance, generated recipe history, Saved Recipes, V64 AI generation, quota, Smart Cache and accepted Cook Now behavior.
- VERIFY: Targeted static analysis and Discover/Saved Recipes regression suites passed.
- LIMITATION: Direct removal failure and dispatch are covered. Successful physical Discover Unsave remains pending; mocked failure coverage is not live archive acceptance.
- LOCK: All unrelated UI/UX and functionality.
- REMOVE / CANCEL / MERGE: None.
- DEPLOYMENT: No backend deployment, Firebase mutation, APK rebuild or GitHub push.
- APK: Preserve V27, V28 and accepted V29. Omit the temporary diagnostic flag in subsequent normal builds.
- NEXT: Complete targeted acceptance coverage as required, then Inventory Filter pressed-state clipping refinement.
- FINAL RELEASE: Velora V01.apk after final verification and approval.


<!-- VELORA-STAFF-UNSAVE-20261223 -->

### Staff Save and Unsave authorization reconciliation

- APPROVED: Active verified Owner and Staff may Save,
  Unsave, Undo and re-save recipes within their own workspace.
- SUPERSEDED: Previous Owner-only Saved Recipe lifecycle
  authorization, including the earlier Discover Unsave checkpoint.
- MODIFY: Existing Discover AI, Shared Recipe Details,
  Saved Recipes, repository and backend lifecycle authorization.
- KEEP: Existing archive, restore, Undo and re-save mechanisms.
  Unsave does not permanently delete recipes.
- KEEP: Flutter and backend recipe data models, Firestore
  schema and Rules. Archive actor metadata must remain genuine.
- KEEP: Verified identity, active membership, workspace isolation,
  membership generation, expected version, atomic transactions,
  idempotency, receipt reconciliation and SQLite recovery.
- ADD: Independent Staff lifecycle regression, actor validation,
  replay and reconciliation coverage in existing test files.
- KEEP: Original Owner lifecycle version sequence and
  historical replay coverage.
- KEEP: Historical provider fixtures for stored-data compatibility.
  Groq remains the sole active AI provider.
- REMOVE/CANCEL/MERGE: No files, features or infrastructure removed.
- LOCK: AI generation, quota, Smart Cache, Cook Now,
  inventory and unrelated UI/UX and functionality.
- HISTORY: R1 stopped at a regex anchor and rolled back.
  R2 passed static analysis and 163/166 backend tests,
  then rolled back. No R1/R2 implementation was retained.
- VERIFIED: R3 targeted backend and Flutter regression
  suites and scoped static analysis passed locally.
- LIMITATION: Complete Staff UI success-path and dedicated
  lifecycle security acceptance remain pending.
- HOLD: Production Worker deployment, APK rebuild,
  physical acceptance and GitHub synchronization.
- NEXT: Complete remaining success-path and security verification,
  Inventory Filter clipping refinement, backend qualification,
  approved deployment and V30 normal APK acceptance.


<!-- VELORA-STAFF-LIFECYCLE-SECURITY-20261223 -->

### Staff lifecycle security verification

- KEEP: Verified Staff Unsave R3 implementation.
- ADD: Dedicated archive and restore authority regressions
  in the existing saved-recipe service test file.
- VERIFIED: Invalid identity, revoked accounts, revoked
  membership, invalid roles, stale and partial membership
  generations, cross-workspace requests and outsider requests
  rejected without recipe or receipt writes in local tests.
- VERIFIED: Revoked membership cannot replay or reconcile
  previously committed Staff lifecycle receipts.
- KEEP: Production source, Firebase Rules, data models,
  SQLite recovery, V64 AI and V29 Cook Now unchanged.
- LIMITATION: Local fake-store verification is not live
  Firebase or physical Android acceptance.
- PENDING: Staff UI success-path verification, Inventory
  Filter highlight refinement and backend qualification.
- HOLD: Production deployment, APK rebuild and GitHub push.


<!-- VELORA-FINAL-UI-REFINEMENT-20261223 -->

### Final Inventory highlight and Staff UI refinement

- MODIFY: Existing Inventory Filter and Sort by controls.
  Pressed-state feedback is rendered within the existing
  rounded visual container instead of the full touch target.
- KEEP: One interactive InkWell, minimum 48dp touch target,
  minimum 32dp visual surface, 8dp radius, padding, typography,
  menu options and verified workspace guard.
- REPLACE: Outer pressed ink with bounded visual color feedback.
  Physical appearance and interaction acceptance remain pending.
- ADD: Pressed-state and cancellation regression in the
  existing Inventory scoped-read test.
- ADD: Five Staff lifecycle acceptance scenarios covering
  archive, Undo, stale acknowledgement, failure and workspace switch.
- ADD: Staff Discover and shared Recipe Details successful
  removal regression with restoration notification coverage.
- KEEP: Original Owner tests and existing failure fixtures.
- KEEP: Staff lifecycle security verification, 169/169 tests.
- KEEP: V64 AI, V29 Cook Now, backend production source,
  Firestore Rules, SQLite recovery and unrelated UI/UX.
- HISTORY: Initial UI refinement attempt failed at a CRLF
  source anchor and was rolled back without retained changes.
- REMOVE/CANCEL/MERGE: No files, features or infrastructure.
- VERIFIED: R2 scoped static analysis and targeted Flutter
  regression passed locally.
- LIMITATION: Physical Android rendering, actual Discover
  re-save and live backend acceptance remain pending.
- HOLD: Production deployment, APK rebuild and GitHub push.
- NEXT: Backend qualification and remaining acceptance.


<!-- VELORA-STAFF-BACKEND-QUALIFICATION-20261223 -->

### Staff backend local qualification

- STATUS: Local backend candidate qualified for deployment review.
- HISTORY: Initial Wrangler wrapper dry-run failed with Windows
  exit code -1073740791. No source changes were retained.
- RECOVERY: Direct Node v24.15.0 invocation of Wrangler 4.100.0
  completed real-profile dry-run with exit code 0.
- KEEP: Approved Staff Save, Unsave and Restore authorization.
- KEEP: Owner permissions, workspace isolation, membership generation,
  receipt reconciliation, SQLite recovery and security.
- KEEP: V64 AI, V29 Cook Now and unrelated functionality FULL LOCK.
- KEEP: Previous 169/169 backend security and 176/176 Flutter
  regression results; not repeated in this qualification batch.
- VERIFIED: Existing candidate syntax, V64 source-map comparison,
  approved R3 service transformation and additional bundle files.
- VERIFIED: Only saved-recipe-service.js differs among mapped inputs.
- MODIFY: Six existing documentation files only.
- ADD: Qualification evidence outside repository.
- REMOVE/CANCEL/REPLACE/MERGE: No application or backend source changes.
- CANDIDATE BUNDLE SHA256: 30E0D965686C570C4059E749D209413A1AB636FA076EA636E41A7EB146784C3E
- CANDIDATE SOURCE MAP SHA256: 3D9B4C03BDECD74DFF6C40B5B43FBAECB6C028CB0BAFFB04EDC0EA42769945B7
- V64 REFERENCE SHA256: CEE242866F20919BE1EBF383E923589D22480C9F856B2FE2CE0BE42906096619
- CONFIGURATION SHA256: 19F6D77E1985F514953DF716A98CDF0796B35853D0AF85BF0AA774B9F84D055E
- SAVED RECIPE SERVICE SHA256: 76F16E39E03C5AFBC6D10101EF6ADA398DBCD859FDAFC6EF9E884C1BFBA9E12C
- QUALIFIED CANDIDATE: C:\Users\23000\AppData\Local\Temp\VELORA-STAFF-QUALIFIED-68f92d08-a900-40fb-85e3-d93ac31ccb1d\qualified-candidate\worker-entry.js
- BACKUP: C:\Users\23000\AppData\Local\Temp\VELORA-STAFF-QUALIFIED-68f92d08-a900-40fb-85e3-d93ac31ccb1d
- LIMITATION: Current remote configuration, binding metadata,
  deployed version and live behavior remain unverified in this batch.
  Local configuration fingerprint does not establish remote parity.
- ROLLBACK TARGET: V64 version
  55de5a91-4862-488a-855e-1b9ec2a296c1,
  subject to remote verification and pending receipt compatibility.
- HOLD: Production deployment, Firebase mutation, APK rebuild
  and GitHub push until separately approved.
- PENDING: Actual Discover re-save and physical acceptance.
- NEXT: Remote preflight and approved production deployment.


<!-- VELORA-STAFF-PRODUCTION-20261223 -->
## Staff Unsave and Restore - V65 Production Checkpoint

- Status: Production backend activated and infrastructure verified.
- Timestamp UTC: 2026-12-22T17:53:11.7476095Z
- Previous production: V64 / 55de5a91-4862-488a-855e-1b9ec2a296c1
- Active production: V65 / ea93e54d-f893-41b4-b572-160b3ffb66e4
- Production traffic: 100 percent.
- Qualified module SHA256: 30E0D965686C570C4059E749D209413A1AB636FA076EA636E41A7EB146784C3E

### Approved implementation

- MODIFY: Existing saved-recipe authorization permits active,
  authorized Staff to archive and restore workspace recipes.
- KEEP: Owner behavior, workspace isolation, membership
  generation, authorization, version checks, audit metadata,
  receipt recovery and SQLite recovery.
- KEEP: Groq-only AI, existing recipe validation, Smart Cache,
  quota enforcement, photo matching and Cook Now.
- ADD / REMOVE / CANCEL / REPLACE / MERGE: None.
- No new API route, dependency, feature or infrastructure.
- Existing qualified V65 candidate reused without further upload.

### Deployment history and verification

- Initial V65 upload passed exact module and exposed version
  configuration comparison.
- Worker-level settings comparison differed after upload.
  Activation was stopped and V64 traffic was retained.
- Historical pre-upload Worker settings parity could not be
  established from available evidence.
- User explicitly approved current operational settings as the
  accepted baseline, including the historical parity limitation.
- Approved settings backup SHA256: 5E3162AF60DEE228A2FA6A6480B9EA4458963820ABBC407DE45E6A78563A2418
- Previous V65 activation succeeded at 100 percent traffic.
- Previous activation was rolled back successfully because
  the smoke-check command used an unverified GET /ai/status
  route and received HTTP 405.
- No backend defect was established by that verification error.
- Source route declaration was subsequently inspected.
- Corrected production smoke checks:
  POST /ai/issue: HTTP 401.
  POST /ai/generate: HTTP 401.
- Corrected unsigned AI smoke checks: 2/2 PASS.
- Recipe history and other routes were not included in this
  production smoke check.
- Final V65 exact module and exposed version configuration
  parity passed.
- Approved operational settings remained unchanged.
- Secret values are not exposed through remote metadata.
- Previous local qualification and security tests retained.
- Authenticated Staff production functionality and physical
  acceptance remain pending.

### Locks and release control

- V64 AI functionality remains FULL LOCK.
- V29 Cook Now remains FULL LOCK.
- All unrelated approved UI/UX and functionality remain locked.
- Inventory Filter refinement remains locally verified,
  with physical acceptance pending.
- V27, V28 and V29 APKs preserved.
- V30 normal APK requires separate approval.
- Cook Now diagnostic flag remains disabled by default in
  source; normal APK verification remains pending.
- No Firebase cleanup, direct Firebase mutation, GitHub push
  or APK rebuild performed in this batch.
- Final semantic documentation reconciliation remains pending.
- Final release remains on hold pending required acceptance.

### Recovery

- Rollback target: V64 / 55de5a91-4862-488a-855e-1b9ec2a296c1
- Rollback module SHA256: CEE242866F20919BE1EBF383E923589D22480C9F856B2FE2CE0BE42906096619
- V64 traffic restoration and exact module recovery were
  verified in the preceding activation attempt.
- Rollback after Staff use requires pending receipt and
  lifecycle compatibility assessment.
- Operational settings backup retained.
- Previous recovery backup: C:\Users\23000\AppData\Local\Temp\VELORA-STAFF-ACTIVATION-105a0ff2-82d9-4681-ad40-9638adec8a2a
- Current recovery backup: C:\Users\23000\AppData\Local\Temp\VELORA-V65-FINAL-c8260a6e-b64a-4fad-89e7-6b2fdd7a4589


<!-- VELORA-V30-BUILD-20261223 -->
## VELORA V30 - Normal Android APK Checkpoint

- Status: Built and technically verified.
- Physical acceptance: Pending.
- Timestamp UTC: 2026-12-22T17:57:38.7839250Z
- APK: C:\Users\23000\Downloads\VELORA-V30.apk
- Package: com.example.velora
- Version: 1.0.0+30
- APK size: 69.23 MiB
- APK SHA256: 3FCB7FD8BFAE9B5A38C3FFA72EF9B0C8D56E7D8D25B6A61EFE7CE70F2B90AF23
- Signing certificate SHA256: D34D110BA42EB61D5A3643A9E8A9AC49E148E0074AB13268401564498ABB403D
- Signature: APK v2 verified.
- Signing identity matches accepted V29.
- Existing Android Debug signing certificate retained for
  installation compatibility; final signing review pending.
- minSDK: 24.
- targetSDK: 36.
- ABIs: arm64-v8a, armeabi-v7a, x86_64.
- Application manifest not debuggable.

### Approved build scope

- INCLUDE: Previously verified Staff Unsave and Restore,
  existing Undo and re-save functionality.
- INCLUDE: Previously verified Discover bookmark correction.
- INCLUDE: Previously verified Inventory Filter pressed feedback.
- KEEP: Existing Cook Now authentication correction.
- KEEP: Production backend V65 / ea93e54d-f893-41b4-b572-160b3ffb66e4
  from the last verified deployment checkpoint.
- KEEP: All unrelated approved UI/UX and functionality.
- KEEP: Groq AI, Smart Cache, recipe validation, photo matching,
  workspace isolation, authorization and SQLite recovery.
- Cook Now diagnostic define omitted.
- Existing source diagnostic default is false.
- No staging, emulator, mock, demo or pilot flags supplied.
- Normal diagnostic-disabled runtime behavior requires
  physical acceptance.

### Build configuration

- Flutter release APK.
- Build name: 1.0.0.
- Build number: 30.
- Target platforms: android-arm, android-arm64, android-x64.
- VELORA_FIREBASE_PROJECT=velora-73222.
- VELORA_FIRESTORE_INVENTORY=true.
- VELORA_COOK_NOW_QUALIFICATION=production.
- VELORA_COOK_NOW_IN_APP_DIAGNOSTICS omitted.

### Change control and verification

- MODIFY: Six existing documentation files only.
- ADD: V30 APK release artifact outside repository.
- Application source ADD / MODIFY / REMOVE: None.
- CANCEL / REPLACE / MERGE: None.
- Previous local source qualification and security tests retained.
- No redundant source test suite executed in this build batch.
- Protected repository files unchanged: 980.
- V27, V28 and V29 APK hashes preserved.
- No backend deployment or authenticated production API test.
- No Firebase cleanup or direct Firebase mutation.
- No GitHub commit or push.
- Historical pre-upload Worker settings parity limitation
  remains documented and approved.
- V30 physical acceptance remains pending on smartphone
  and tablet.
- Final release remains on hold.
- Final FYP APK filename remains Velora V01.apk.

### Recovery

- Previous accepted APK: V29.
- Existing Android signing identity preserved.
- Downgrade installation may be rejected by Android version
  enforcement; do not uninstall or clear application data
  without recovery and pending-operation assessment.
- Recovery backup: C:\Users\23000\AppData\Local\Temp\VELORA-V30-BUILD-cd0f0e64-9130-49ab-9ca3-7d1b710b624c


<!-- VELORA-AI-DIVERSITY-R3-20261223 -->
## AI Recipe Diversity and Reliability - R3

- Status: Local implementation and targeted regression verified.
- R1: Failed before source write due to exact anchor mismatch.
- R2: Four AI regression cases passed, but three shared application
  tests retained superseded Owner-only lifecycle assertions.
  Scoped rollback completed and protected hashes were preserved.
- MODIFY: functions/src/secure-groq-handler.js.
- MODIFY: functions/test/secure-groq-handler.test.js.
- MODIFY: functions/test/shared-application.test.mjs.
- Previous: banana-heavy examples and expiry-first result ranking.
- Current: balanced advisory diversity across supplied inventory,
  fewer missing required ingredients first, expiry second.
- Previous: exact normalized title comparison.
- Current: additional reordered milkshake and smoothie modifier
  normalization, preserving distinct drink forms and existing aliases.
- ADD: Four AI regression tests within the existing test file.
- REPLACE: Superseded Staff lifecycle denial assertions with
  authorized archive, restore and receipt recovery verification.
- Staff authorization behavior was already approved and deployed
  in V65; this batch changes integration tests, not Staff service.
- KEEP: Unauthorized access rejection, workspace isolation,
  membership generation checks and Free request budget coverage.
- KEEP: Strict ingredient and quantity validation.
- KEEP: Existing inventory selection limit and receipt recovery.
- KEEP: Smart Cache, quota, history and single provider dispatch.
- KEEP: Photo matching, Cook Now, Staff permissions and all
  unrelated approved UI/UX and functionality.
- REMOVE / CANCEL / MERGE: None.
- New repository files, dependencies, assets and APIs: None.
- Targeted test executions passed: 463.
- Protected files unchanged: 977.
- V27 through V30 APK hashes preserved.
- Production V65 remains the last verified active backend.
- No live provider call, quota consumption, deployment,
  APK rebuild, Firebase cleanup or GitHub push.
- DEFER: Broader inventory selection until compatible receipt
  recovery and provider payload handling are established.
- Limitation: Existing 20-item inventory selection bias remains.
- Limitation: Reordered drink matching is conservative lexical
  normalization, not general semantic equivalence.
- Limitation: Mocked-provider regression does not prove live diversity.
- Production qualification and physical acceptance pending.
- Rollback backup: C:\Users\23000\AppData\Local\Temp\VELORA-AI-DIVERSITY-R3-3b2be2ae-58c4-4361-b389-393e6fb362b4


<!-- VELORA-AI-DIVERSITY-R4-20261223 -->
## AI Balanced Inventory Selection - R4

- Status: Local implementation and targeted regression verified.
- MODIFY: functions/src/secure-groq-handler.js.
- MODIFY: functions/test/secure-groq-handler.test.js.
- Previous: fixed earliest twenty eligible inventory items.
- Current: for history-enabled generation above twenty eligible
  items, retain the earliest ten and select ten from the remaining
  eligible inventory using deterministic ticket-based rotation.
- For twenty or fewer eligible items, retain existing expiry order.
- Non-history selection remains unchanged.
- ADD: Internal resultSummary.selectionVersion value 1.
- Existing receipts without a selection version retain legacy
  reconstruction. Unknown versions fail closed.
- Existing response schema and usedCount maximum twenty retained
  for compatibility with the V30 Android parser.
- KEEP: Inventory maximum one hundred records and 32 KiB provider
  request guard.
- KEEP: Inventory digest, result digest, membership authorization,
  expiry checks and strict recipe validation.
- KEEP: R3 naming, readiness ranking and duplicate improvements.
- KEEP: Smart Cache, quota and single provider dispatch.
- KEEP: Cook Now, Staff permissions and all unrelated approved
  UI/UX and functionality.
- ADD: Three regression tests in the existing test file.
- REMOVE / CANCEL / MERGE: None.
- REPLACE: Fixed selection for new history-enabled generations
  with deterministic balanced selection.
- New repository files, dependencies, APIs and assets: None.
- Targeted test executions passed: 466.
- Protected files unchanged: 978.
- All V27 through V30 APK hashes preserved.
- No live generation, quota consumption, Firebase mutation,
  deployment, APK rebuild or GitHub push.
- Production V65 remains active.
- Limitation: Rotation increases potential ingredient coverage
  across generations but does not guarantee unique selections
  or diverse provider output.
- Limitation: Legacy receipt regression uses a small inventory.
  Large legacy receipt and rotation coverage qualification pending.
- Rollback risk: Older Workers do not understand selectionVersion.
  Receipts created after R4 deployment may not recover on V65.
  Deployment and rollback compatibility must be qualified first.
- Local rollback backup: C:\Users\23000\AppData\Local\Temp\VELORA-AI-DIVERSITY-R4-864cfcd0-042c-4432-b529-2623baf55f12


<!-- VELORA-AI-QUALIFICATION-R5-20261223 -->
## Final AI Qualification - R5

- Status: Local regression qualification and Worker dry-run build
  completed. Production deployment remains on hold.
- MODIFY: functions/test/secure-groq-handler.test.js.
- ADD: Five qualification tests within the existing test file.
- ADD: Test-only handler factory injection for legacy comparison.
- KEEP: All R3 and R4 production source unchanged.
- KEEP: V30 response compatibility and twenty-item request limit.
- KEEP: Strict validation, quota, Smart Cache, Cook Now, Staff
  authorization and all unrelated approved locks.
- Verification: 471 targeted tests passed, zero failures,
  skipped or cancelled.
- Rotation: Forty independent mocked tickets tested.
- Maximum inventory: 100 accepted; 101 rejected before dispatch.
- Provider payload: Long-name inventory fixture remains within
  existing 32768-byte request limit.
- Legacy recovery: Pre-R4 large inventory receipt recoverable
  under current handler without another provider dispatch.
- Rollback limitation: Pre-R4 selection implementation cannot
  recover a newly generated receipt requiring rotated stock
  outside its original selection. Recovery fails closed.
- Pre-R4 reference SHA256: E5CD5AAEFB0A8A5B66158A5DB3B084471103F003B205BF3921C71C23ABB15181.
- Reference is R3 source with legacy selection, not execution
  of the exact deployed V65 Worker.
- Local Worker candidate SHA256: 32F99F26E093923778F76378FF8AD07754F5E082331825554C0DD84263B3C07E.
- Candidate source map SHA256: 68B76337E8105526E1BF8958876F276E203F802A56E826FC2D590685B2252863.
- Candidate directory: C:\Users\23000\AppData\Local\Temp\VELORA-AI-QUALIFICATION-R5-a41d74b0-1f4c-49bd-9211-f616ac6e4797\qualified-candidate.
- Protected repository files unchanged: 979.
- V27 through V30 APK hashes preserved.
- REMOVE / CANCEL / REPLACE / MERGE: None.
- No production source change, new repository file,
  dependency, API, Firebase mutation or APK rebuild.
- No live provider request, quota consumption, GitHub push
  or production deployment.
- Production V65 remains the last verified active Worker.
- Deployment approval, rollback risk acceptance, candidate
  source provenance review and physical acceptance pending.
- Rollback backup: C:\Users\23000\AppData\Local\Temp\VELORA-AI-QUALIFICATION-R5-a41d74b0-1f4c-49bd-9211-f616ac6e4797.


<!-- VELORA-AI-PORTABILITY-R7-20261223 -->
## R6 Worker Provenance and R7 Test Portability

- R6 verified all 49 Worker source inputs against qualified V65.
- 48 inputs unchanged; only secure-groq-handler.js differs.
- 48 repository source inputs match the current working tree.
- The remaining node-built-in-modules:node:crypto input is an
  unchanged runtime-generated source map entry, not a missing
  application source file.
- Candidate Worker module syntax passed.
- MODIFY: functions/test/secure-groq-handler.test.js only.
- REPLACE: Temporary legacy backup loading with test-only
  reconstruction of the pre-R4 selection contract.
- Reason: Preserve reproducible regression tests after temporary
  backup deletion or repository transfer.
- Reconstructed normalized source matched the verified pre-R4
  reference during qualification.
- Verification: 471 targeted tests passed without the external
  legacy environment variable; zero failures, skipped or cancelled.
- KEEP: Existing production handler and qualified Worker candidate.
- KEEP: All approved UI/UX, Staff permissions, quota, validation,
  Smart Cache, Cook Now and receipt integrity.
- ADD / REMOVE / CANCEL / MERGE: No production changes.
- No new repository files or dependencies.
- Candidate SHA256:
  32F99F26E093923778F76378FF8AD07754F5E082331825554C0DD84263B3C07E
- Candidate rebuild not required.
- Limitation: Test-only reconstruction represents pre-R4 source,
  not execution of the exact deployed V65 runtime.
- Legacy rollback may leave some new rotated-stock receipts
  unavailable. Recovery remains fail-closed.
- Future changes to selection anchors require test reconciliation.
- Production V65 retained; deployment requires explicit approval.
- No live provider dispatch, quota consumption, Firebase mutation,
  GitHub push or APK rebuild.
- Rollback backup: C:\Users\23000\AppData\Local\Temp\VELORA-AI-PORTABILITY-R7-9bdd25b3-80f6-4695-8e87-87a4962dbf71.


<!-- VELORA-AI-PRODUCTION-20261223 -->
## AI Diversity and Reliability - Production Activation

- STATUS: Qualified R3-R7 Worker activated and verified.
- APPROVED: Production deployment and documented legacy rollback
  receipt limitation accepted by the project owner.
- REPLACE: Active V65 Worker traffic with the qualified AI Worker.
- Active Worker version ID: 0e99fdb5-c6cd-4345-b7de-f09b9bd1cad9.
- Active remote module SHA256: 32F99F26E093923778F76378FF8AD07754F5E082331825554C0DD84263B3C07E.
- KEEP: V65 rollback version ea93e54d-f893-41b4-b572-160b3ffb66e4.
- V65 rollback module SHA256: 30E0D965686C570C4059E749D209413A1AB636FA076EA636E41A7EB146784C3E.
- KEEP: V30 APK and all previously approved UI/UX and functionality.
- KEEP: Existing Worker configuration, 18 binding records,
  authentication safeguards and Staff authorization.
- Verification: 471 local regression tests previously passed.
- Verification: 49 source inputs compared; only the approved AI
  handler changed relative to V65.
- Verification: Exact uploaded remote module matched qualified
  candidate before and after activation.
- Verification: 100 percent traffic on the new Worker version.
- Verification: Historical operational settings matched and
  production settings and binding configuration preserved.
- Verification: Unsigned POST /ai/issue and /ai/generate both
  rejected with HTTP 401.
- No authenticated AI generation or live quota consumption.
- MODIFY: Production deployment and these six project documents.
- ADD / REMOVE / CANCEL / MERGE: No application source changes.
- No Firebase cleanup, APK rebuild, dependency changes or GitHub push.
- Limitation: Legacy rollback may leave some rotated-stock
  receipts unavailable; recovery remains fail-closed.
- Limitation: Secret binding metadata was verified, not secret values.
- Live recipe quality and physical smartphone/tablet acceptance
  remain pending.
- Documentation and deployment evidence backup: C:\Users\23000\AppData\Local\Temp\VELORA-AI-ACTIVATION-2c4ed8db-bea6-4aef-847a-c27b9176e03f.


<!-- VELORA-FINALIZATION-F01-20261223 -->
## V30 Final Physical Acceptance - 23 December 2026

- STATUS: User-confirmed physical acceptance 13/13 PASS.
- REPLACE: V29 with V30 as the latest accepted release candidate.
- KEEP: Earlier APKs and historical verification evidence.
- Accepted APK: VELORA-V30.apk.
- SHA256: 3FCB7FD8BFAE9B5A38C3FFA72EF9B0C8D56E7D8D25B6A61EFE7CE70F2B90AF23.
- Previously verified production Worker:
  0e99fdb5-c6cd-4345-b7de-f09b9bd1cad9.
- Production module SHA256:
  32F99F26E093923778F76378FF8AD07754F5E082331825554C0DD84263B3C07E.
- LOCK: All approved UI/UX and accepted functionality.
- No new feature development without explicit approval or
  authorized confirmed-defect repair.
- Final release remains pending finalization gates.

### Physical Acceptance Evidence

All thirteen user-confirmed checks passed:

1. AI generation without error.
2. Recipe diversity based on available inventory.
3. No near-duplicates caused only by reordered names.
4. Natural and reasonable recipe naming.
5. Accurate ingredients, quantities and cooking steps.
6. Near-expiry priority preserved.
7. Suitable recipe photos or approved fallback.
8. Cook Now preserved.
9. Quota decreases according to successful generation.
10. Save, Unsave, Undo and Re-save.
11. Owner and Staff permissions.
12. Smartphone layout.
13. Tablet layout.

Previous qualification: 471/471 backend tests passed.
No additional tests or live AI generation performed in F01.

### F01 Change Control

MODIFY: Six existing project documents.
ADD: Physical acceptance and local preparation evidence.
REMOVE / CANCEL / MERGE: None.
KEEP: All application source and approved locks.
Restaurant requirements and catalog references captured.
Exact inventory dataset remains pending.
Workspace isolation references captured; no new live test.
No Firebase mutation, production deployment, live AI generation,
APK rebuild, new repository files or GitHub push.
Rollback backup: C:\Users\23000\AppData\Local\Temp\VELORA-FINALIZATION-F01-c628a88d-8f52-4fed-81d6-fcb493ef655d.
Preparation evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FINALIZATION-F01-c628a88d-8f52-4fed-81d6-fcb493ef655d\restaurant-preparation.


<!-- VELORA-FIREBASE-FC02A-20261223 -->
## FC01 / FC02-A-R3 Firebase Cleanup Checkpoint

- FC01 completed: 15 workspaces, 5 Auth accounts,
  22 membership records and 27 mappings.
- APPROVED REMOVE: W001 and W003-W015; A003-A005.
- KEEP: W002 Moka Cafe, A001 Owner and A002 Staff.
- Snapshot captured: 1227 documents across 11 root
  collections; zero missing parents.
- Previous membership verification failed because the
  audit incorrectly required a role in the user mapping.
- Corrected audit follows canonical membership role,
  active links, schemaVersion, ownerUid and generation.
- No Firebase schema, membership or Rules repair required
  by this specific audit mismatch.
- Protected canonical Owner and Staff checks passed
  against the captured snapshot.
- Protected inventory: 50 documents.
- Preliminary subtree manifest: 583.
- External dependency review: 381.
- Backup JSON checksums verified.
- Snapshot is not atomic and restoration is untested.
- Auth metadata is not a complete credential backup.
- No Firebase requests or mutations in R3.
- Destructive execution remains on hold.
- All approved UI/UX, functionality and V30 FULL LOCK.
- All previous cancellation decisions remain in force.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC02A-da264450-807c-44d4-9d44-cc1bfa57c200.

### F01 Catalog Correction

Actual ingredient catalog: 196 entries.
Restaurant-compatible: 84.
Previous count of one was an array enumeration error.
The approved Restaurant stock plan remains 50 ingredients.

FC02-A-R3 corrected the audit-only role comparison.
Local snapshot qualification passed. Preliminary manifest
and backup checksums prepared. External dependencies,
fresh readback and deletion approval remain pending.


<!-- VELORA-FIREBASE-FC02B-20261223 -->
## FC02-B Local Dependency Classification

- Existing qualified snapshot reused: 1227 documents.
- KEEP classification: 263.
- REMOVE CANDIDATE classification: 600.
- REVIEW REQUIRED: 364.
- Possible orphan identities: 26.
- Blocked parent deletions: 0.
- Protected mixed references: 0.
- All snapshot documents classified exactly once.
- Actual field shapes and source context captured.
- Candidate classification does not authorize deletion.
- Opaque keys and indirect references require source-based
  ownership confirmation before destructive execution.
- No Firebase requests, writes or deletions.
- Preserve W002, A001 and A002.
- All approved UI/UX, functionality and V30 FULL LOCK.
- All previous cancellation decisions remain in force.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC02B-fd8df615-aac1-404e-9e90-9ea5ef923bba.

FC02-B local classification completed with checksum
verification. Source-based ownership confirmation and
fresh deletion preconditions remain pending.


<!-- VELORA-FIREBASE-FC02C-20261223 -->
## FC02-C Dependency Reconciliation

- Reused qualified snapshot of 1227 Firestore documents.
- KEEP: 264.
- REMOVE CANDIDATE: 896.
- REVIEW REQUIRED: 67.
- Historical identities linked exclusively to obsolete
  workspaces: 17.
- Opaque records: 25.
- Operational state reviews: 2.
- Blocked parent deletions: 0.
- Explicit workspace, account, ticket, invitation and
  usage-subject relationships evaluated.
- Historical identity candidates require approval before
  inclusion in a destructive manifest.
- Hashed invitation limit keys remain protected until
  actual source formula and ownership are verified.
- Snapshot freshness and operational lock qualification
  remain mandatory before deletion.
- No Firebase requests, writes or deletions.
- No application source, backend or APK changes.
- Preserve W002, A001, A002 and all approved locks.
- All previous cancellations remain in force.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC02C-70c2d1fe-3c06-44fe-8cba-2a1b6feb2e90.

FC02-C relationship reconciliation completed locally.
Evidence checksums verified. Remaining opaque and
operational records require final qualification.


<!-- VELORA-FIREBASE-FC02D-20261223 -->
## FC02-D Final Local Manifest Preparation

- Reused qualified snapshot of 1227 Firestore documents.
- KEEP: 266.
- Approved-scope candidates: 589.
- Additional approval candidates: 323.
- Total proposed removal: 912.
- Retained unresolved: 49.
- Historical identities: 17.
- Invitation limit keys uniquely matched:
  23 of 23.
- Blocked parent deletions: 0.
- Auth deletion candidates: 3.
- Manifest SHA256: 87df61021b7fa6d836187d4ebc8354d7c6aee49af9e9e2d4038cfc70ffc96d42.
- Source-proven SHA-256 invitation limit derivation used.
- Unresolved identities and operational locks retained.
- Additional historical and external dependency candidates
  require explicit scope approval.
- Local manifest is not authorized for destructive execution.
- Fresh Firebase readback, operational qualification and
  deletion approval remain mandatory.
- Snapshot restoration remains untested.
- Auth metadata does not preserve complete credentials.
- No Firebase requests or mutations.
- No application source, backend or APK modifications.
- Preserve W002, A001 and A002.
- All approved UI/UX and functionality FULL LOCK.
- All previous cancellations remain in force.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC02D-bc4d4507-01d5-4dc3-b563-25c0c762586b.

FC02-D local manifest prepared and checksum verified.
Production deletion has not started. Fresh verification
and additional scope approval remain pending.


<!-- VELORA-FIREBASE-FC02E-20261223 -->
## FC02-E Fresh Production Read-Only Verification

- User approved FC02-D scope for fresh verification only.
- Approved manifest SHA256: 87df61021b7fa6d836187d4ebc8354d7c6aee49af9e9e2d4038cfc70ffc96d42.
- Proposed removal: 912 Firestore documents.
- Proposed retention: 315 Firestore documents.
- Additional candidates: 323.
- Linked historical identities: 17.
- Auth removal candidates: 3.
- Fresh Firestore documents: 1227.
- Fresh root collections: 11.
- Fresh Auth accounts: 5.
- Added documents: 0.
- Missing documents: 0.
- Changed documents: 0.
- Auth differences: 0.
- Snapshot unchanged: True.
- Protected issues: 0.
- Retained dependency reviews: 0.
- Parent conflicts: 0.
- Operational locks: 2.
- Operational locks in removal scope:
  0.
- Operational locks preserved pending exact contract qualification.
- Fresh evidence is a sequential read, not an atomic snapshot.
- No Firestore data or Auth mutations.
- No application source, backend or APK modifications.
- No destructive authorization granted.
- Preserve W002, A001 and A002.
- All approved UI/UX and functionality FULL LOCK.
- All previous cancellations remain in force.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC02E-dfa859b8-baa0-44b0-9b0f-fabc452f73ef.

FC02-E fresh readback recorded. Final dependency and
operational qualification remain subject to the evidence.
No destructive execution performed.


<!-- VELORA-FIREBASE-FC02F-20261223 -->
## FC02-F Local Dependency and Execution Gate

- Approved read-only verification scope: 912 documents.
- Retained Firestore records: 315.
- Obsolete Auth targets: A003, A004 and A005.
- Preserve A001, A002 and W002 Moka Cafe.
- Approved manifest SHA256: 87df61021b7fa6d836187d4ebc8354d7c6aee49af9e9e2d4038cfc70ffc96d42.
- Nested dependency hits: 4.
- Protected removal hits: 0.
- Operational locks: 2.
- Operational lock conflicts:
  2.
- Parent conflicts: 0.
- Local reference gate passed:
  False.
- Planned conditional batches: 10.
- Recovery documents: 912.
- Actual operational source semantics captured for review.
- Exact-string dependency checks do not prove all
  indirect or encoded relationships.
- Fresh execution preconditions and separate destructive
  approval remain mandatory.
- Auth deletion must occur after Firestore verification.
- Recovery restoration remains untested.
- No Firebase requests or mutations.
- No application source, backend or APK changes.
- All approved UI/UX and functionality FULL LOCK.
- All previous cancellations remain in force.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC02F-c10d1e85-b0f3-4760-b9c7-72ae47e4e58d.

FC02-F local reference checks and recovery planning
completed. Execution readiness remains unapproved.


<!-- VELORA-FIREBASE-FC02G-20261223 -->
## FC02-G Targeted Operational Lock Resolution

- Original approved read-only scope: 912 documents.
- Two retained AI workspace locks reviewed.
- Ownership qualified: 2 of 2.
- Conditional expiry evidence consistent:
  2 of 2.
- Potential additional removals:
  2.
- Hypothetical removal: 914.
- Hypothetical retention: 313.
- Hypothetical dependency hits:
  0.
- Hypothetical protected hits:
  0.
- Hypothetical parent conflicts:
  0.
- Actual quota implementation captured for semantic review.
- Numeric timestamp interpretation is conditional until
  source semantics are confirmed.
- Original approved manifest remains unchanged.
- Revised manifest is hypothetical and not authorized.
- Auth removal targets remain A003, A004 and A005.
- Preserve W002, A001 and A002.
- Administrative testing data cleanup only.
- KEEP all AI generation tickets and request mechanisms,
  Groq, quota, Smart Cache, recovery and security logic.
- No Firebase requests or mutations.
- No application source, backend, Rules or APK changes.
- All approved UI/UX and functionality FULL LOCK.
- All previous cancellations remain in force.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC02G-4d5349fd-fec7-4eea-98bc-1b607ec365e2.

FC02-G targeted ownership and conditional expiry
evidence collected. Final source semantics and
manifest approval remain pending.


<!-- VELORA-FIREBASE-FC03-BLOCKED-20261223 -->
## FC03 Firebase Cleanup Execution Stopped

- Status: BLOCKED_OR_PARTIAL.
- Approved manifest SHA256: 92ff109c1de5c28263b105261fa31e6507937baf6bc56094e6d3abe18f862f46.
- Verified Firestore removals:
  0.
- Verified Auth removals:
  0.
- Execution stopped on a failed or unknown condition.
- Reason: Production document count changed.
- Actual production state requires reconciliation.
- Do not rerun the destructive command automatically.
- No automatic restoration or further deletion authorized.
- Preserve execution journal and recovery evidence.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC03-e76c6ffd-901b-4b8a-89a3-9626e4c66a26.
- All approved functionality and architecture FULL LOCK.
- All previous cancellations remain in force.



<!-- VELORA-FIREBASE-FC03R2-20261223 -->
## FC03-R2 Production Reconciliation

- Approved removal manifest: 92ff109c1de5c28263b105261fa31e6507937baf6bc56094e6d3abe18f862f46.
- Original baseline: 1227 documents.
- Fresh documents: 1231.
- Added: 4.
- Missing: 0.
- Changed: 0.
- Changed removal targets: 0.
- Missing removal targets: 0.
- Changed retained records: 0.
- Missing retained records: 0.
- Dependency hits: 0.
- Parent conflicts: 0.
- Protected reference hits: 0.
- Protected integrity: True.
- Protected inventory: 50.
- Auth unchanged: True.
- Original targets unchanged: True.
- Local reference gate: True.
- Existing 914-document destructive approval retained.
- No additional deletion targets authorized.
- No Firebase mutations performed.
- All approved UI/UX and functionality FULL LOCK.
- KEEP all existing AI mechanisms and security.
- All previous cancellations retained.
- Production backend and accepted V30 APK unchanged.
- Fresh execution preconditions remain mandatory.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC03R2-7b95b64d-534e-4d9b-82d9-81ab449a346e.

### FC03-R4 execution and verification

FC03-R4 deleted and verified 914 approved Firestore documents and 3 exact Auth users. All 317 retained documents, including the four additional records, remained unchanged. All 14 obsolete workspace roots are absent. The remaining workspace is Moka Cafe, with 50 inventory items and two unchanged protected Auth accounts. Restaurant Demo is the next separate approval gate.

The batch preserves all database mechanisms and application source. Sequential readbacks are not globally atomic. The execution journal and recovery evidence are external to Git. Firestore backups do not restore original server metadata, and Auth metadata cannot restore original credentials or sessions. No automatic restoration is authorized.

Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-FIREBASE-FC03R4-89eedb80-8545-4f4c-b0b2-e06099f737eb.

### VELORA-RESTAURANT-DEMO-2026-12-23

Wood & Fire Restaurant inventory population verified: 0 to 50 items, 50 initial stock movements and 50 creation activities. Moka inventory, movements and activities unchanged. Staff and physical demo acceptance remain separately verified milestones.

Verification: 50/50 authenticated creations; 150 new inventory-related records; protected Moka collections unchanged; V30 APK and protected source hashes unchanged. No backend deployment or GitHub synchronization in this batch.

Recovery: retained local manifest, before/after snapshots and mutation journal. No automatic deletion or rollback of production records.
