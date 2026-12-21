# VELORA project status

## Current V22 checkpoint

- V22 source: `80e7e7cbe3ee4b56ffe745d08aa37b80db7dd749`, `ariffsofi9/velora` main. The application checkpoint was previously synchronized.
- Core workflows are implemented. Global UI/UX and the V22 Invite Staff refinement are approved and locked.
- Recorded V22 results: **6/6 physical Android acceptance checks** and **271 regression tests passed**. These are existing checkpoint records.
- The FYP technical reference audit, platform decision and SQLite source dependency audit are complete.
- Foreground Alerts are implemented; background push and deployed source parity remain unverified. Cook Now deductions require client and Worker production qualification.
- V22 is frozen. FYP Report Writing remains open. V23-A is the completed source audit. V23-B is the current local AI repair checkpoint. Deployment, physical acceptance and release remain pending. [Roadmap](ROADMAP.md) records the remaining final-release work.

Android smartphones are the primary platform. Android tablets are an approved supported target with physical acceptance pending. iOS is cancelled. Web is excluded from FYP deliverables. Chrome is for internal development preview and testing only.

Accepted APK record: `VELORA-V22.apk`, `com.example.velora`, version `1.0.0`, build `22`, SHA-256 `F96FD9A7AA3CB63C87CE8D53F5C84C4D5A687FBA68E21D5A5DD08A0DF8E04D30`. The documentation reconciliation did not reverify APK bytes, signer or embedded build flags.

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

The workspace, Staff and Team emulator deletions predate this pass. Linked AI1, AI1 Mock and Recipe Connectivity harness files await manual retirement. Flutter uses explicit transport injection for retained offline adapter tests. The Flutter callable plugin and the Node Rules emulator test dependency have been removed from the tracked package graphs. The legacy Node callable entry point still has SDK and test consumers. See the [roadmap](ROADMAP.md#earlier-repository-maintenance-plan).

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
