# VELORA

VELORA is an Android inventory and business decision-support app for food and beverage workspaces. It supports smartphones and tablets, English and Malay, and Light and Dark Mode.

## Purpose and boundaries

VELORA addresses the work of keeping ingredient stock, registered menu requirements and sales information consistent in an F&B workspace. Its existing objectives are to support stock and menu operations, protect shared records through workspace permissions, and help Owners interpret sales, demand and existing AI recommendations. Staff use authorized operational workflows. Forecasts are estimates, AI output requires review, and secure startup requires online workspace verification.

## Verified technology stack

| Category | Current evidence |
|---|---|
| Frontend and languages | Flutter with Dart, Kotlin for Android integration, and JavaScript for the Worker |
| Backend and API | Cloudflare Workers runtime and authenticated HTTPS REST |
| Identity and primary database | Firebase Authentication and Cloud Firestore |
| Local data | SQLite operation journal and Shared Preferences |
| AI and email | Groq and Brevo |
| IDE and development environment | VS Code repository configuration on Windows |
| SDKs and build | Installed Flutter 3.41.7 and Dart 3.11.5, Android SDK, Gradle wrapper 8.14, Android Gradle Plugin 8.11.1 and Kotlin plugin 2.2.20 |
| Java | Source and JVM target 17. Local Java command reports Temurin 21.0.13. |
| Version control and repository | Git and [VELORA on GitHub](https://github.com/ariffsofi9/velora) |
| Platform and distribution | Android smartphone and tablet, APK |

## Existing workflows

- Verified Owner and Staff access with workspace isolation and role-based management.
- Inventory items, stock movements, expiry tracking, and ingredient catalog image matching.
- Registered Menu with linked ingredients, yield, selling price, optional private custom photos, readiness and Cook Now.
- Smart Menu ingredient Auto-Fill, inventory matching and Owner review before registration.
- Sales History, Sales Summary, Demand Forecast and Business AI in Business Insights.
- Read-only Limited Offline Mode during an existing eligible session, with SQLite transaction and receipt recovery.

- Owner registration and email verification use the existing signup and verification screens. Workspace access requires verified canonical membership.
- Owners manage Staff invitations through the existing invitation screen. Staff redeem an invitation using the existing verified account flow.
- Dashboard shows workspace overview, recent activity and available recommendations. Profile and Account support display name and avatar editing and sign-out.

## Setup and release

Use the existing Flutter SDK, resolved dependencies, Android SDK and Gradle toolchain on Windows. The approved project is `velora-73222` and the package is `com.example.velora`. Keep provider credentials in Worker bindings. Flutter/Dart and Kotlin/Gradle power Android, with Firebase Auth and Firestore, Cloudflare Workers REST, Groq, Brevo, SQLite and Shared Preferences.

For an approved APK assembly, reuse the existing Gradle release workflow, signing identity and target ABIs. Confirm the next build number from release evidence. Preserve existing APKs and install candidates manually over the existing app without clearing app data.

The approved release defines are `VELORA_FIREBASE_PROJECT=velora-73222`, `VELORA_FIRESTORE_INVENTORY=true`, `VELORA_COOK_NOW_QUALIFICATION=production` and `VELORA_BUSINESS_INSIGHTS_ENABLED=true`.

## Project references

- [Development rules and decisions](AGENTS.md)
- [Architecture and data contracts](docs/ARCHITECTURE.md)
- [Verified progress and APK evidence](docs/PROJECT_STATUS.md)
- [Six-phase Master Plan](docs/ROADMAP.md)
- [Active specification](docs/SPEC.md)

Data & Business Intelligence is current. The revised sales candidate is locally validated and production maintenance remains gated. Existing application security follows the [practical security policy](AGENTS.md#practical-security-policy). Build 55 remains physically accepted. Builds 56 and 57 are retained candidates. See project status for current production prerequisites.

## Documentation policy

Follow the [current-state documentation and FYP policy](AGENTS.md#current-state-documentation-and-fyp-accuracy).

P2.2 plan approval is recorded in [project status](docs/PROJECT_STATUS.md). Production reduction remains blocked on maintenance method and safety gates.

Apply the [FYP-level practical security policy](AGENTS.md#practical-security-policy). Reuse existing controls and verified evidence, and keep production maintenance checks proportionate to the approved operation.

P2.2 now has developer IAM permission evidence and a local typed restoration round trip. Live ledger verification and guarded batch execution remain pending. See [project status](docs/PROJECT_STATUS.md).

P2.2 execution stopped at the live ledger count check before any mutation. See [project status](docs/PROJECT_STATUS.md).

P2.2 read-only reconciliation confirmed missing sales identities and stopped the approved reduction. See Project Status for evidence.

Phase 3 is Final AI & Functional Lock: acceptance and lock of existing functionality only, with separate scope approval for confirmed defect repairs. Phase 4 remains existing UI/UX and branding refinement only.

The proposed 435-delete sales plan uses the verified 1,035-record snapshot. The prior 585-delete plan is non-executable against that state. Await explicit approval and fresh maintenance safeguards. See [project status](docs/PROJECT_STATUS.md).

P2.2 is completed and production verified. The approved 435-delete plan retained 600 Moka Cafe simulated sales (310 November, 290 December). The superseded 585-delete plan remains historical. December Insights still reports incomplete sales coverage, and P2.3 remains pending. See [project status](docs/PROJECT_STATUS.md).

P2.3 reproduced the deployed Worker 81 sales page cap and verified complete monthly totals with the existing local implementation. Production repair awaits qualified backend rollout approval. See [project status](docs/PROJECT_STATUS.md).

P2.3A stopped before deployment because the available runtime tree includes a Business AI validator change outside the pagination rollout. See [project status](docs/PROJECT_STATUS.md).

Worker 82 supersedes the earlier deployment guard checkpoint. It serves the approved monthly sales and Business AI snapshot capacity changes. Phase 2 is completed and documentation locked. The Owner confirmed 6/6 smartphone and 6/6 tablet checks for December 2026 Moka Cafe Business Insights on Build 57 with Worker 82. See [project status](docs/PROJECT_STATUS.md).

Phase 3 uses Moka Cafe as the sole acceptance workspace. Build 57 is the retained compatibility reference. See the [acceptance checklist](docs/PROJECT_STATUS.md#phase-3-manual-ai-acceptance) for the shared allowance and prerequisites.

P3.1 manual AI acceptance remains pending. See [the preflight findings](docs/PROJECT_STATUS.md#essential-ai-preflight) before generating on either device.

## P3.1 - Moka Cafe Sole AI Acceptance Workspace

<!-- VELORA-P31-MOKA-ONLY-20261229 -->

Latest approved checkpoint: 29 December 2026.

This checkpoint supersedes earlier P3.1 guidance requiring
VELORA Evaluation or a separate Evaluation Owner context.

- REPLACE: Use Moka Cafe for both Smart Menu and Business AI.
- REMOVE: Superseded Evaluation workspace acceptance requirement.
- KEEP: Existing Firebase Authentication, Owner authorization,
  workspace isolation, AI quota, Smart Cache and recovery.
- LOCK: Phase 1 and Phase 2 accepted functionality.
- Phase 3 is acceptance and lock only, not new development.
- Phase 4 remains deferred until final functional lock.

The user confirms Moka Cafe is the only existing workspace
and that in-app Owner access is available.

No production workspace deletion is authorized or implied.

Retained evidence:
- Build 57 APK.
- Worker 82 deployment.
- Groq openai/gpt-oss-20b release bundle.
- 645/645 local AI test passes.
- 12/12 December Business Intelligence physical checks.
- 50 ingredients, 35 menus and 157 menu-ingredient links.
- 600 locked simulated historical sales records.

Firestore Usage screenshot, December 29-30:
- Spark Plan, RM0/month.
- Approximately 13,000 reads.
- 36 writes and 435 deletes.
- Estimated remaining reads: approximately 37,000.
- Dashboard usage is not exact billed-operation accounting.

Existing approved-run evidence records zero fresh dispatches
and zero committed successes. The user recalls no additional
generation, but exact previous usage remains unconfirmed.

Maximum acceptance allowance remains four fresh dispatches
and four committed successes, shared across both devices
and both workflows, less confirmed prior usage.

The existing 20-success workspace quota is unchanged.

Manual acceptance requires confirmation of remaining
allowance, existing in-app quota and suitable inventory.
No repeated external authentication is required for
normal in-app usage.

No fresh AI generation is authorized by this documentation
command. Live readiness and physical AI acceptance remain
pending.
Current milestone:
Phase 2 completed and documentation locked.
Phase 3 existing AI acceptance is current.
Build 57 remains the retained testing APK.

### Business AI refinement

Approved Option A replaces predefined strategy selection for the refined Business AI client. On eligible Owner tab entry, the app checks for an existing result before requesting Groq advice grounded in recorded sales and stock. It presents a qualitative outlook for the following calendar month alongside recorded evidence. The existing Demand Forecast continues to estimate the next seven days. Groq remains the sole provider and requires no model training. Worker rollout and Android physical acceptance remain pending.

### Business AI release status

The refined Business AI remains locally implemented. Production still serves Worker 82 and Build 57 remains the accepted Android artifact. P3.1C stopped at the Owner preflight because the retained session credential expired. Live advice, cache and recovery qualification, the new APK, and physical acceptance remain pending.

P3.1C-R1 awaits one local Owner sign-in. Worker 82 and Build 57 remain the production and Android references. The contextual Business AI release is locally qualified.

P3.1C-R2 corrected the local Owner helper. A local sign-in is still required before rollout can resume.

The Moka Cafe Owner session is live verified. Production rollout and the new APK remain pending while the existing workspace AI lock is reconciled. Worker 82 and Build 57 remain the release references.

Production release remains paused at an expired Business AI admission. The original receipt contains no committed result. The supported reconciliation requires an approved production write through the existing issuance flow.

Release remains paused at ticket compatibility. Worker 82 can reconcile the expired admission through its existing issue action, but the replacement would use the legacy Business AI contract. No replacement was issued.

### Business AI rollout and recovery

The refined Worker successfully reconciled the expired admission and issued a locale-bound ticket. The live generation request stopped with HTTP 503 before provider dispatch. Production is back on Worker 82. Build 57 remains the Android reference, with a replacement build and physical acceptance pending.

The refined Business AI rollout remains paused. The retained Worker trace confirms the HTTP 503 occurred before the recorded Groq lifecycle, and the precise cause is still unconfirmed. Worker 82 and Build 57 remain the release references.

Business AI now has narrowly scoped pre-dispatch diagnostics verified locally. Production remains on Worker 82. The refined rollout and replacement APK remain pending.

The diagnostic rollout verified expired-admission recovery, but Business AI advice qualification returned HTTP 503 again. The diagnostic identified the trusted context read as the failing stage. Production is back on Worker 82. Build 57 remains the Android reference.

December Business AI context qualified independently with the live registered menus and linked stock. The earlier in-invocation read failure remains unresolved. Worker 82 and Build 57 remain the release references.

The contextual Business AI lifecycle completed in a cumulative local replay with mocked services and retained December data. Injected transport and request-budget failures demonstrated the diagnostic paths. Production remains on Worker 82 pending a confirmed failure cause and an approved repair.

The Free Plan simplification prototype reduced Business AI calls but exceeded the 40-call qualification target at both representative and maximum capacities. Runtime changes were restored. The existing contextual Groq behavior remains local and deployment is pending.

### Business AI on Workers Free

The locally qualified flow issues an authorized ticket, generates contextual Groq advice once, and automatically settles it after revalidating business facts. Worker 82 serves production after the Worker 85 qualification rejected a live Groq response. Build 57 is preserved. Android 1.0.0 Build 58 passed local APK qualification and remains a candidate. The approved dispatch was used and no successful charge or reusable advice was recorded. Local Business AI diagnostics now distinguish malformed or incomplete provider output from invalid advice and unknown menu references. The exact Worker 85 rejection remains unconfirmed. The shorter prompt and GPT-OSS 20B strict output schema preserve the Build 58 response contract. Groq accepted the Worker 87 request, but VELORA rejected the returned advice at schema validation. Worker 82 was restored. The run produced no reusable advice. Phone and tablet acceptance remain pending.

### Permanent FYP Completion Standard (2026-12-30)

VELORA prioritizes approved FYP requirements, functional reliability,
essential security, data integrity, usable AI, clean responsive UI,
demonstration readiness and maintainability. Accepted functionality
is locked. Further optimization requires a confirmed defect affecting
functionality, security, data integrity or FYP demonstration.
Avoid enterprise overengineering, repeated audits and feature expansion.
Existing essential safeguards remain mandatory.

### Practical Business AI validation qualification (2026-12-30)

Worker 87 accepted the strict Groq JSON Schema request but VELORA
rejected its response as schema-invalid. The historical rejecting
rule remains unknown. Worker 82 remains the retained production baseline.

The inspected validator rejected tabs and line breaks even in otherwise
usable advisory prose. The revised Business AI validator normalizes
these whitespace characters and trims surrounding whitespace before
applying the existing limits. Required properties are checked explicitly.

The six-field strict schema, public 220/160 character limits, one-to-three
action and reference bounds, numeric restrictions, remaining control
character restrictions and canonical reference validation are preserved.

Targeted mocked handler and native integration tests passed.
This is local qualification, not proof of historical root-cause repair.
No live provider dispatch, deployment, Firebase operation or APK rebuild
occurred. Build 58 physical acceptance remains pending.

The provider request path, bounded lifecycle, quota, Smart Cache,
original-ticket recovery and unrelated functionality are unchanged.
The previous live dispatch allowance remains exhausted.

Scoped source:
- functions/src/secure-groq-handler.js
- functions/test/secure-groq-handler.test.js

Remaining work: targeted rule-level diagnostic qualification if needed,
separately approved live qualification, physical acceptance,
functionality lock, final UI/UX, final APK and FYP handover.


### Permanent Balanced Security Standard

VELORA adopts practical FYP-level security. Preserve essential
authentication, authorization, workspace isolation, transaction
integrity, quota and recovery. Avoid unnecessary security layers,
redundant checks and restrictive validation that obstructs legitimate
access or normal processing. Simplification requires evidence and
must preserve essential safeguards.

### Business AI rule-level diagnostic qualification

The existing Business AI validator retains whitespace normalization,
strict JSON Schema, public text and collection bounds, numeric
restrictions and canonical menu-reference validation.

Generic schema rejection is refined into fixed internal categories:
schema-fields, schema-text-type, schema-text-empty, schema-text-length,
schema-text-numeric, schema-text-control, schema-actions and
schema-references. Existing menu-reference-invalid is preserved.

No raw provider response, private advice or credentials are added
to telemetry. Public client errors and validation semantics remain
unchanged. No additional network or database calls are introduced.

Targeted handler and mocked native Business AI regressions passed.
Worker 87 historical rejection remains unknown. Worker 82 remains
the retained production baseline. Live qualification is pending.
One approved fresh dispatch remains unused by this local batch.

Build 58 is preserved. No APK rebuild, ADB, production deployment,
live Firebase operation or Git push occurred.


## Business AI production status

Worker 82 is active after the Worker 88 qualification failed at the Business AI actions validator. Groq remains the sole provider. The run produced no saved English advice for Moka Cafe. Build 58 remains a locally qualified Android candidate with smartphone and tablet acceptance pending. See [Project Status](docs/PROJECT_STATUS.md).


## Business AI actions repair

The local Groq-only Business AI implementation normalizes single strings and lists to the client-compatible action array. Blank strings are skipped and the first three validated actions are retained. Mocked qualification delivered and recovered settled advice through the existing lifecycle. Worker 82 remains the production baseline pending live qualification. Smart Menu is completed and locked. The Stability-First Standard preserves accepted behavior and limits changes to confirmed defects. Dedicated cleanup is cancelled and the cross-version quota display discrepancy is deferred.


## Business AI final live verification

The repaired Groq flow delivered and recovered committed advice in production. Promotion wording no longer needs an explicit stock-readiness condition in every recommendation. The factual and inventory checks still apply. The existing advice asserted steady customer flow from quantities sold, so Worker 89 remains inactive and Worker 82 serves production. Smartphone and tablet acceptance remains pending. Stability-First keeps Smart Menu completed and locked, dedicated cleanup cancelled and the cross-version quota display discrepancy deferred. See [Project Status](docs/PROJECT_STATUS.md).


## Business AI prompt refinement

The Groq prompt now describes sales using recorded quantities and avoids factual claims about customer counts, visits or behavior without data. It permits creative promotions and proposed purchases without requiring a recorded shortage. Existing inventory safety and recommendation delivery remain in place. Targeted mocked verification passed. Production qualification and Build 58 physical acceptance remain pending.


## Business AI practical live acceptance

Worker 90 sent the revised prompt to Groq, but the existing numeric-text validator rejected the returned advice before settlement. Worker 82 was restored. The run used one dispatch and charged zero successful generations. Business AI practical acceptance and smartphone and tablet verification remain pending. The acceptance criteria still allow proposed purchases and promotions without a recorded shortage or mandatory readiness wording.


## Business AI numeric advice

Business AI locally accepts quantities, durations, dates, percentages, proposed discounts and numbered actions. The Groq prompt distinguishes suggested figures from recorded business figures. The mocked numeric advice settled and recovered successfully. Worker 82 remains the retained production baseline and live qualification is pending.


## Business AI numeric repair rollout

The numeric repair reached production on Worker 91. The prior-ticket preflight returned HTTP 400 before Groq generation. Worker 82 was restored at 100%, with zero fresh dispatches and zero successful charges. Numeric text remains locally qualified. Production recommendation delivery and Build 58 device acceptance remain pending.


## Worker 91 simplified live qualification

The simplified preflight reuses retained terminal receipt evidence for historical tickets and preserves recovery for an unresolved or current ticket. Worker 91 reached Groq, then rejected the output at the existing advisory text-length check. Worker 82 was restored with one dispatch and zero successful charges. No new advice was delivered for physical acceptance.


## Business AI flexible advice

Business AI locally accepts complete longer prose, numerical suggestions, supported list variants and usable advice with some sections omitted. Optional sections use the existing layout and are hidden when empty. Canonical menu facts still come from the workspace. The revised backend and Flutter code passed local mocked checks. Build 58 still applies its earlier contract, so production requires a coordinated Worker and qualified Android APK release. Worker 82 remains the retained baseline and physical acceptance is pending.


## Build 59 offline release preparation

Build 59 is available at `C:/Users/23000/Downloads/Velora 1.0 - Build 59.apk`. The locally verified Android release is `com.example.velora` version `1.0.0`, code `59`, signed consistently with Builds 57 and 58. The matching REAL Worker package and bundle are prepared locally. Build 58 still enforces the earlier Business AI contract, so release requires a coordinated transition. Worker 82 is the last verified production baseline. Physical and live qualification remain pending. See [Project Status](docs/PROJECT_STATUS.md).


## Build 59 rollout checkpoint

Worker 92 is an inactive uploaded candidate for the verified Build 59 APK. Its module matches the offline bundle, and its production binding names and types and runtime metadata match Worker 82. Worker 82 remains active. Prepare Build 59 on the intended smartphone and tablet before activation and keep Business AI closed until the non-generating retrieval path is established. Live and physical acceptance remain pending.


## Build 59 live qualification result

Worker 92 reached production following the Owner-confirmed Build 59 transition. The single Groq dispatch returned HTTP 400. No recommendation was committed and Worker 82 was restored. Build 59 remains locally qualified. Live delivery and physical acceptance remain pending.


## Groq provider rejection diagnosis

Worker 92's HTTP 400 was confirmed in retained telemetry. Its exact provider message and rejected parameter were not retained. Offline comparison with Workers 89–91 found unchanged model, structured schema and request settings, with different system prompt text. No repair or new rollout was performed. The proposed next step is bounded diagnostic capture under separate approval. Build 59 remains locally qualified and physical Business AI acceptance remains pending.
### Business AI R3 offline release checkpoint

Checkpoint: 2026-12-30 03:36:05 +08:00.

- Business AI uses Groq-generated recommendations with flexible JSON responses.
- Build 59 remains the matching Android release candidate.
- R3 backend qualification: 37 targeted offline tests passed.
- Production qualification and physical acceptance remain pending.

### R3.4 - Business AI inactive release checkpoint

- Status: Executable prepared offline; candidate uploaded but inactive.
- Qualified tests: 37/37 reused without rerunning.
- Wrangler: 4.171.0.
- Local executable SHA256: 7195FEBAF3C779FAD71CFFB25434FE53E27CC348697C54BA35E7275A36755518.
- Candidate version: 545dd2f5-1e15-410c-a56c-32f4b34162f3.
- Rollback version: 730df096-a4c9-4ef9-b6db-f165c2a2da37.
- Worker 82 remained at 100 percent after upload.
- Remote candidate and rollback version identities verified.
- All 18 returned binding records and script runtime metadata match.
- Remote executable byte verification and fresh Firestore quota monitoring remain pending.
- No activation, live Groq dispatch or APK rebuild in this checkpoint.
- Builds 57-59 retained. Unrelated functionality remains locked.
- Original Worker 92 HTTP 400 cause remains unknown.
- Live qualification and physical acceptance remain pending.
- GitHub synchronization remains pending.

## R3.4O-R1 - Controlled Business AI activation

- Checkpoint UTC: 2026-12-29T20:06:59.4019188Z
- Historical status at activation: Worker 93 served 100% for controlled APK qualification. Superseded by the rollback and manual-generation checkpoint.
- MODIFY: Production Worker allocation from Worker 82 to Worker 93.
- Candidate: 545dd2f5-1e15-410c-a56c-32f4b34162f3
- KEEP: Worker 82 rollback baseline (730df096-a4c9-4ef9-b6db-f165c2a2da37).
- KEEP: Builds 57-59, existing architecture, security and unrelated functionality.
- Verification: Retained remote module integrity and 37/37 offline tests reused.
- Firestore monitoring: 42169 reads, 202 writes, 435 deletes.
- Estimated remaining headroom: 7831 reads, 19798 writes, 19565 deletes.
- Monitoring is delayed and does not establish exact remaining quota.
- No new upload, APK rebuild, source modification or direct Firestore operation.
- Zero Groq dispatches from activation command.
- Live qualification pending: maximum one controlled smartphone Business AI entry using Build 59.
- Tablet Business AI remains closed.
- Physical acceptance, live result, quota, receipt and cache verification remain pending.
- GitHub synchronization pending approval.
- Rollback: Restore Worker 82 at 100% if qualification fails.
- Evidence: C:\Users\23000\AppData\Local\Temp\VELORA-BusinessAI-R3-OfflineRelease-20261230-033605-395\apk-live-qualification

### Business AI manual generation

In Insights ? Business AI, the Owner can view a context-matched recommendation or select Generate recommendation. Generate again uses the same cache, quota and ticket checks. Pending results use the existing Check recommendation status control. Opening Business AI and loading Insights no longer start fresh generation. This supersedes the previous automatic-entry design and reduces unintended requests. The refinement is locally verified. Android 1.0.0 Build 60 is the signed offline release candidate. Live qualification and phone and tablet acceptance remain pending. See Project Status for the Worker 93 qualification outcome and Worker 82 rollback.

### Build 60 Business AI compatibility

Build 60's manual Business AI needs a backend that accepts locale-bound promotion requests. The retained Worker 82 baseline rejects that request. The inactive Worker 93 supports the request and flexible Groq result contract. A local backend fix prevents a stale cache check from creating a ticket. Build 60 remains the signed offline candidate. Controlled live delivery and physical acceptance are pending. See Project Status.

### Corrected Business AI Worker candidate

The corrected Worker is bundled offline for the existing Build 60 request and response contract. It includes the locally verified stale-cache fix. Cloudflare Worker 94 `5098b2ee-8d4f-42c2-ba56-7e171a2ee75c` is uploaded and verified at zero production traffic. Worker 82 remains at 100%. Controlled qualification is pending. Build 60 remains the signed Android candidate. The false-pending display after a failed cache check is a separate unresolved Flutter defect.

### Worker 94 on-device qualification

Worker 94 is active for controlled Build 60 qualification. Preflight uses the existing signed-in Moka Cafe Owner on one Android smartphone and opens Insights ? Business AI before any Generate tap. On the controlled smartphone, Build 60 showed the neutral Generate state and 18/20 remaining. The entry trace and ledger confirmed no unintended issuance or dispatch. One manual Build 60 tap on Worker 94 delivered all recommendation sections on the controlled Android smartphone. The verified settlement charged one success and the display moved from 18/20 to 17/20. Cache reuse and broader physical acceptance remain pending. See Project Status for the verified allocation and rollback target.

The delivered advice showed past action dates, a December outlook where January 2027 was expected, confusion between cumulative sales and per-record serving limits, potentially unsupported staffing and margin assumptions, and question-mark separators and dense formatting. See Project Status.

### Business AI recommendation quality

Worker 94 and Build 60 completed one live Android recommendation with a settled receipt and one quota charge. The locally qualified prompt refinement gives Groq the current Malaysia business date, reporting cutoff and next calendar planning month, and clarifies how to interpret sales, batch yield and usable stock. It asks for concise observations and specific actions in English or Malay. Live quality and cache reuse remain pending. The false-pending Flutter defect is deferred. Business AI presentation and Splash Screen redesign are Phase 4 work.

### Phase 4A local candidate

Business AI now presents recommendation sections as flat, spaced paragraphs and distinct action rows with corrected sales separators. The Splash Screen uses the existing dark teal palette and dark brand assets. A failed read-only Business AI cache probe now shows the retryable unavailable state. The app still recovers original tickets through its existing flow. Owner physical acceptance, live recommendation quality, live cache reuse and final release are pending. GitHub synchronization is blocked by unpublished dependencies. See Project Status.

### Source synchronization status

The local Business AI and Phase 4A checkpoint remains verified. The sync review confirmed the missing settlement dependency and Flutter fixture. GitHub publication remains on hold because required files also carry working-tree changes outside the authorized functionality. See Project Status for the conflict and dependency evidence.

### Consolidated source checkpoint

This source snapshot combines the retained Build 55 Menu classification, Build 56 Dataset Import retirement and test fixture, accepted Business Insights and observed-operating-day Forecast, verified Business AI dependencies and quality refinement, and locally verified Phase 4A presentation and splash. Canonical online startup and recovery use the qualified pre-lease source. Worker 94 and Build 60 remain the successful live baseline. Live quality, cache reuse, Owner physical acceptance of Phase 4A and final release remain pending.

### Build 61 release preparation

Build 61 and its matching Worker package are pending preparation from the verified Phase 4A source baseline. Build 60 and Worker 94 remain the live references. See Project Status for the source and release verification gates.

### Matching Worker verification and Build 61 blocker

The matching REAL Worker package is ready offline. Build 61 remains blocked because AAPT rejects the splash drawable color literal. The build produced no APK. Build 60 remains the retained Android artifact.

### Corrected Android splash and verified Build 61

Android 1.0.0 Build 61 is the signed offline candidate. The corrected splash passed native linking. APK SHA-256 `629193084008C62C4E944B1F32E82E0565A439F1E4070DA908E7ED41014D68F7`. The prior matching Worker bundle remains valid. Physical acceptance and final release are pending.

### Build 61 startup diagnosis hold

Build 61 remains the verified signed APK, with a reported blank startup and physical acceptance on hold. Build 62 has not been built. See Project Status for the exact diagnostic gate.

### Build 61 runtime diagnosis interrupted

Build 61 startup acceptance remains blocked. The test device disconnected before the installed version could be verified or the startup trace captured. Build 62 remains unbuilt.

### Build 62 visual lock and restoration hold

Build 62 is on hold under the dark teal splash visual lock. The earlier isolated light-splash candidate was withheld. Build 61 and the accepted earlier APKs remain preserved. See Project Status for the exact startup evidence gap.

### Build 62 dark teal diagnostic candidate

Build 62 reconstructs the dark teal Splash Screen while retaining startup and routing behavior. The signed offline APK SHA-256 is `B4CF12F48BC72769927167DE0CDAFC0E03CB41DB0AC9F0C82CBD904676EAE1E8`. Device validation of startup and appearance remains pending.

### Build 63 native launch isolation

Build 63 is the signed offline native launch isolation candidate. It uses the retained Build 60 Android launch resources and unchanged Build 62 Flutter splash. APK SHA-256 `397DEAD543C31F804C9B59241FE0CBDC8C38364FC80156D3E5011028CCDA6AA0`. Owner physical startup verification is pending.

### Build 63 failure and Build 60 recovery gate

Startup recovery is the current priority. Owner testing found Build 60 usable and Builds 61?63 blank. Native launch isolation and Flutter splash reconstruction did not resolve the issue. Build 64 was held while the Build 60 source provenance and remaining dependency boundary are reconciled.

### Build 60 source provenance recovery

Build 60 is the Owner-confirmed working APK. The later isolated Builds 61?63 omit the generated Android plugin registrant class present in Build 60. Startup recovery now has a concrete packaging dependency to qualify. The next build requires approval and physical verification.

### Build 64 startup qualification candidate

Build 64 restores Flutter's standard generated Android plugin registration. The release verifies the generated Java in native compilation and its registrant class in the APK. APK SHA-256 `5B5443F8681614BBD6D16BF3C50EBD812435C5588CF1B9BAC8E9CA13DE821FEF`. Owner physical startup verification remains pending. Prepare isolated Android releases using Flutter offline locked dependency resolution before Gradle and check the packaged registrant before export.

The current plan is Startup Recovery ? Final UI/UX Refinement ? Simplified Profit Costing ? Final Business AI Acceptance ? UAT ? Final Release.

### Phase 4C Dashboard design checkpoint

Phase 4C implements the final Dashboard layout locally. The compact branded header retains notifications and Account access. Business Overview compares available periods, and inventory, Tomorrow's Demand and activity use flat sections. Build 64 remains the Owner-accepted startup baseline. The revised Dashboard has not been packaged or physically accepted.


### Phase 4C.2 Menu categories and combined Build 65

The combined Phase 4C checkpoint includes the Dashboard design refinement and shorter English/Malay Menu category headings, with additional categories preserved. Build 65 is locally qualified and exported to C:\Users\23000/Downloads/Velora 1.0 - Build 65.apk. Package com.example.velora, version 1.0.0, build 65, non-debuggable. APK SHA-256 81439CB1532E5A5350BA443C5D0D3F399F6877C8A858B6BFC0DEFBBAEDCB7440. The v2 signature and Build 64 signer continuity were verified (signer SHA-256 D34D110BA42EB61D5A3643A9E8A9AC49E148E0074AB13268401564498ABB403D). The generated Android plugin registrant, registerWith and all six native registrations were verified in DEX. Owner physical acceptance is pending.


### Phase 4C.3 Insights and Build 66

Insights presents the financial overview, weekly Sales chart for the chosen month, consolidated Menu Performance, flatter Sales History and Forecast rows, and numbered Business AI actions. Dashboard and Insights use approximated whole-serving display without changing forecast calculations. Build 66 was locally qualified and exported to C:\Users\23000/Downloads/Velora 1.0 - Build 66.apk. Package com.example.velora, version 1.0.0, build 66, non-debuggable release. APK SHA-256 DF0A2BA93F5D4DA1F0C7F4DB099B0A6BC6E53F0DA97B8D9F2D6625DE61BA60F9. Verified the v2 signature, continuity with Build 64 (signer D34D110BA42EB61D5A3643A9E8A9AC49E148E0074AB13268401564498ABB403D), ZIP CRC, Java compiler output and all six native plugin registrations in the packaged registrant. Builds 57 through 65 matched their retained hashes. Owner physical acceptance is pending.

### Add Menu Save and Build 66 reconciliation

Build 66 is locally qualified, signed and exported. Owner physical acceptance is pending. Build 66 SHA-256 is DF0A2BA93F5D4DA1F0C7F4DB099B0A6BC6E53F0DA97B8D9F2D6625DE61BA60F9. The reported Save Menu failure is the current functional priority. An offline widget fixture confirmed that a token refresh failure before request dispatch left the create journal claimed. The coordinator then attempted receipt observation for a request that had never been sent and the editor treated the draft as unresolved. The actual Build 66 incident remains unverified. The Menu Details ZUS-inspired refinement and main-ingredient hero simplification are deferred. Firestore usage remains constrained based on the latest retained Owner report of approximately 49,000 of 50,000 daily reads. No fresh usage measurement was made. Live AI recommendation quality and cache reuse remain pending.

### Build 67 Save Menu release checkpoint

Build 67 is locally qualified, signed and exported to C:\Users\23000/Downloads/Velora 1.0 - Build 67.apk. Package com.example.velora, version 1.0.0, build 67, non-debuggable release. SHA-256 3868C701554768C977D4AEED6DE69251E7FD075C586A918479EEEC3F833FDA59. Owner physical acceptance is pending. Build 67 includes the Save Menu repair for a confirmed pre-dispatch failure. The AI-assisted Save Menu fixture verified a matched ingredient, one create, receipt-confirmed success and unchanged stock.

### Flutter Splash branding colour correction

The local Flutter Splash colour correction uses the existing dark-theme teal logo tint and text-coloured wordmark. Build 67 remains the signed, exported candidate and predates this colour correction. Android physical acceptance is pending.

### 2026-12-30 - Splash dual-tone correction

Splash branding uses the original symbol with a scoped teal-and-cream colour transformation. Existing assets and global theme are retained.


### Build 69A Dashboard and Insights

Build 69A locally qualifies Dashboard and Insights presentation. Dashboard and Insights share the Monthly Sales weekly bar renderer. Business AI displays one outlined report using the existing validated response. No intermediate APK was built.


### Build 69B Menu Details and Add Menu

Build 69B locally qualifies compact Menu Details and Add Menu updates. Menu Details previews three ingredients with full-list access. Add Menu explains blocked saves and uses the existing receipt-confirmed create flow. No intermediate APK was built.


### Build 69C and consolidated Android candidate

Build 69 is locally qualified, signed and exported to C:\Users\23000/Downloads/Velora 1.0 - Build 69.apk. Package com.example.velora, version 1.0.0, build 69, non-debuggable. SHA-256 4D5EE2471D16E522A28087706F31EA3A37A7B49999D616B3CBADAD79BDEE0928, 78396685 bytes. Owner physical acceptance is pending. Build 69 combines Dashboard and Insights, Menu Details and Add Menu, and the approved teal Invite Staff action. Current ingredient prices are not applied to historical sales.


### Build 70A Dashboard refinement

Build 70A locally qualifies the compact Dashboard Business Overview, soft outlined inventory cards and four equally sized recommendation cards. The signed Build 69 APK is retained and Android physical acceptance remains pending.

### Consolidated Build 70

Build 70 is locally qualified and exported to C:\Users\23000/Downloads/Velora 1.0 - Build 70.apk. Package com.example.velora, version 1.0.0, build 70, non-debuggable. SHA-256 8280D4998D74760A3620B641D5413985DBEC852960DC62F456CCC2E75C56EFA5, 78396685 bytes. Owner smartphone and tablet acceptance is pending. Insights aligns financial presentation with Dashboard. Menu Details keeps its circular hero, adds the flat Menu Overview, retains available costing through expansion and preserves its existing preparation review.


### Build 70 Dashboard physical feedback refinement

The local Dashboard feedback refinement keeps four equal cards with shorter localized recommendation copy. Build 70 remains the existing signed APK and predates this refinement.


### Build 71 Dashboard sizing and Android candidate

Build 71 is locally qualified and exported to C:\Users\23000/Downloads/Velora 1.0 - Build 71.apk. Package com.example.velora, version 1.0.0, build 71, non-debuggable. SHA-256 412D63FF300B1D485039F008D5FEBB5DC37FF4F588C46B713E19064FEF9B9D13, 78396685 bytes. Owner physical acceptance is pending. Build 71 includes the qualified compact Dashboard feedback refinement. The app-font fixtures measured 117 dp on the English phone and 95 dp on the Malay tablet at 1.2x text scale.

### Build 71 Owner physical UI/UX acceptance

The Owner confirmed 9/9 submitted physical UI/UX checks for Build 71, including smartphone and tablet responsiveness. Accepted APK: C:/Users/23000/Downloads/Velora 1.0 - Build 71.apk. SHA-256: 412D63FF300B1D485039F008D5FEBB5DC37FF4F588C46B713E19064FEF9B9D13.

### Forecast final refinement

Forecast now offers Tomorrow and Weekly demand in one compact period card, with matching menu rows and expandable history. Build 71 predates this local change. Monthly Forecast is deferred.


### Build 72 Forecast and Dashboard outlines

Build 72 is locally qualified and exported to C:\Users\23000/Downloads/Velora 1.0 - Build 72.apk. Package com.example.velora, version 1.0.0, build 72, non-debuggable. SHA-256 F9513748476BF2BF76B2EB9CD15EC5E82FF16A6F99811897F43453EB1707712E, 78462221 bytes. Owner physical acceptance is pending. Includes the qualified Tomorrow and Weekly Forecast presentation and a balanced Dashboard card outline. Monthly Forecast is CANCELLED by Owner decision, superseding the prior deferral. Tomorrow and Weekly Forecast remain active. Monthly Sales remains active.


## Post-Build 72 Forecast presentation

The locally qualified Forecast presentation shows a compact Tomorrow or Weekly demand overview and up to five menus per page. Open a menu for forecast context and preparation guidance. Weekly shows seven dated estimates. Expand Forecast Performance for MAE and RMSE. Monthly Forecast remains cancelled and Monthly Sales remains active. The changes are pending physical acceptance and packaging.


## Business AI point formatting

Business AI advice is presented as compact bullet points, with numbered Suggested Actions in English and Malay. Earlier advice remains readable in the same report.

### Business AI flat layout R2 - 20261230-204725-527

- STATUS: Locally qualified; physical acceptance pending.
- MODIFY: Flat Business AI report, centered Total Sales,
  balanced 1dp dividers and aligned supporting sales data.
- REMOVE: Outer report card and redundant internal padding.
- REPLACE: Combined supporting sales text with separate
  menu-name and quantity widgets preserving existing values.
- TEST: Updated the existing presentation assertion to
  verify separate values, row alignment and flat report.
- PREVIOUS R1: 81 tests passed; one obsolete combined-text
  expectation failed. Source and documentation rolled back.
- R2 VERIFICATION: Scoped analysis and focused V47 Business
  AI widget qualification passed. Protected hashes matched.
- KEEP: Qualified bullet and number renderer, cached data,
  Forecast, backend, Groq prompt, security and all unrelated
  functionality.
- ADD / CANCEL / MERGE: No additional feature changes.
- SOURCE: lib\screens\suggestions\business_insights_page.dart
- TEST FILE: test\ai_insights_scoped_test.dart
- PRODUCTION: No production requests or Firestore operations.
- APK / GITHUB: Unchanged.
- RISKS: Physical layout and live AI output acceptance pending.
- ROLLBACK: C:\Users\23000\AppData\Local\Temp\VELORA-BusinessAI-Flat-R2-20261230-204725-527

### Build 73 - Consolidated offline APK - 20261230-205544-306

- STATUS: Locally packaged and verified; physical acceptance pending.
- MODIFY: Temporary Android build version only; restored after build.
- ADD: Build 73 APK in Downloads.
- KEEP: All qualified application source, backend, tests, assets,
  existing APKs, security and architecture.
- REMOVE / CANCEL / REPLACE / MERGE: None.
- INCLUDED: Build 72 Dashboard baseline, qualified Forecast compact
  refinement, Business AI point formatting and flat report R2.
- VERIFICATION: Existing qualified test evidence reused. No repeated
  regression suite. APK package, version, signature, archive and
  three compiled Flutter architectures verified.
- APK: C:\Users\23000\Downloads\Velora 1.0 - Build 73.apk
- PACKAGE: com.example.velora
- VERSION: 1.0.0
- VERSION CODE: 73
- SHA256: 1CAAF1C3BB8A2718C1B3A925C77B381E546B8899C862D9AC0C473BF4B83D5ABB
- SIZE: 72367373 bytes
- SIGNER: D34D110BA42EB61D5A3643A9E8A9AC49E148E0074AB13268401564498ABB403D
- SIGNING: Existing evaluation signer, not final production signing.
- FIREBASE / BACKEND: No production operations or deployment.
- GROQ: Locally qualified prompt remains pending Worker deployment
  and live output qualification.
- CHROME: Temporary preview deferred; network isolation not verified.
- GITHUB: No commit or push; source reconciliation remains pending.
- RISKS: Physical phone/tablet acceptance and live AI qualification
  remain pending. Final release not approved.
- ROLLBACK: C:\Users\23000\AppData\Local\Temp\VELORA-Build73-20261230-205544-306


## Post-Build 73 Menu initial loading

Inventory Menu loads the complete registered collection before showing its count. Scroll, category navigation and search reuse the loaded collection. A failed load offers Retry.


## Add Item and Edit Item purchase-cost gate

The proposed Add Item and Edit Item purchase-cost simplification is pending. Existing purchase-cost entry is Owner-only and Staff stock workflows continue under current authorization.


## Owner-only ingredient purchase information

Owners enter total purchase price when adding ingredients. Initial stock quantity and unit are used by default, with a separate purchase quantity option. Edit Item keeps the saved purchase data separate from read-only stock. Staff continue existing ingredient creation and metadata editing.


## Linked Menu costing verification

When an Owner reopens a linked Menu, the existing costing view reads the current purchase rates again. Missing purchase rates leave costing unavailable.


## Menu Details and preparation quantity

Registered Menu Details centers the menu photo and selling price, shows up to three ingredients initially, and provides serving controls beside estimated revenue. Owner costing displays estimates for the selected quantity and marks missing values with a dash.


## Final UI/UX checkpoint and costing guidance

When ingredient costing is incomplete, Owner Menu Details directs the user to Edit Item. The costing shortcut is cancelled. Existing Ingredient Details, Edit Item and automatic costing remain available. Build 74 is on hold pending separate approval. Physical acceptance remains pending.


## Final Insights Sales presentation

Insights Sales groups Financial Overview and Monthly Sales inside one outlined card. It shows centered financial metrics and full RM chart ticks. Menu Performance stays flat with Best-selling and Slow-moving views. Existing sales actions remain available. Sell Menu and Activity History are pending separate implementation. Build 74 is on hold.


## Sell Menu contract gate

Sell Menu is pending an Owner workflow decision. Existing preparation, Record Sale, Sales History and Reverse Sale remain available. Activity History integration is pending.


## Dual Sell Menu financial snapshot gate

The approved Sell Menu design retains Prepare Menu. Already prepared would record sales only, based on the user declaration. Prepare & sell would deduct ingredients and record the sale atomically. Implementation is pending a compatible financial snapshot decision. No prepared-stock tracking is planned.


## Option B and financial visibility gate

The approved dual Sell Menu design retains standalone preparation and financial-only reversal. Option B preserves rounded per-serving ledger arithmetic. Implementation awaits a financial visibility decision. Existing workflows remain available.


## Dual Sell Menu and financial visibility

Registered menus with per-serving pricing support Sell Menu and standalone Prepare Menu. Choose Already prepared to record a sale without a further stock deduction, or Prepare & sell to deduct ingredients atomically. Staff keep authorized sales and stock information while costs and profit remain Owner-only.


## Activity integration contract gate

Recent Activity and Activity History integration is pending. Existing inventory activity, Insights Sales History, Record Sale and Reverse Sale remain available.


## Chronological sales activity read

Activity integration is in progress. A bounded sales activity read is implemented locally. Existing inventory activity and Insights sales actions remain available.


## Unified activity Flutter checkpoint

Activity combines chronological sales and inventory for supported workspaces. Recent Activity requests five entries. Insights remains the compatibility path for monthly Sales History and reversal.


## Activity Details and reversal access

Unified Activity opens recorded sale and inventory details in a bottom sheet. Eligible Owners can reverse sales there. Insights retains historical sales access and recovery. No stock is restored by sales reversal.


## Global Teal theme checkpoint

Light branding uses #146B70 and #88D1D1. Dark branding keeps #E8D9C9 cream with #88D1D1 teal and the existing #FAF7F2 wordmark. Source-level checks are retained. Visual acceptance is pending.


## Activity History qualification and Teal reconciliation

Recent Activity shows up to five logical records and preserves View All. Insights retains monthly Sales History, Reverse Sale and Record Sale for historical coverage and recovery. The Global Teal checkpoint remains source-qualified and visual acceptance is pending.


## Initial monthly read reuse

Dashboard and Insights can reuse an in-flight initial month request. The app still fetches fresh results for refresh, reporting period changes and successful mutations.


## Build 74 availability and compatibility gate

Build 74 local diagnostics passed for mocked Menu and Insights. Build 73 production unavailability remains unconfirmed. Build 74 was withheld because the retained Worker 94 executable lacks the latest chronological Activity and registered-sale contracts. Visual preview is cancelled.


## Build 74 coordinated release checkpoint

Build 74 remains blocked before Gradle. The matching Worker was prepared offline. The five retained Menu and Insights checks are local evidence. Build 73 production Menu and Insights unavailability remains undiagnosed. Build 74 physical acceptance is pending.


## Build 74 rollout and APK checkpoint

Build 74 is signed and exported at C:\Users\23000/Downloads/Velora 1.0 - Build 74.apk. Package com.example.velora, version 1.0.0, code 74. SHA-256 618749E8479609A7D57C722461150326A75AE3A5E6A36845DB8D88C4932907A6. Worker 95 is deployed and the Activity index is ready. Owner physical acceptance and live feature acceptance remain pending.

## Build 74 - Owner Acceptance and FULL LOCK

Decision date: 2026-12-31.

- STATUS: Build 74 is Owner-accepted and FULL LOCK.
- LOCK: All approved UI/UX, functionality, security,
  branding, localization and AI implementation.
- KEEP: Groq, Smart Menu, Recipe Suggestions, Business AI,
  Forecast, Smart Cache, validation, quota and recovery.
- DEFER: Final AI Generation Refinement is removed from
  the active roadmap by explicit Owner decision.
- CANCEL: Unnecessary APK rebuilds, repeated development,
  unrelated cleanup and redesign.
- KEEP: Dataset Import remains cancelled.
  Download Dataset remains active and locked.
- KEEP: Android smartphone and tablet scope.
  iOS remains cancelled.
- KEEP: Worker 95 production baseline.
- ADD: Accepted APK publication through GitHub Releases.
- MERGE: Remaining Android release administration into
  FYP handover.
- KEEP: Web deployment is for UAT only, subject to
  compatibility, security and Owner approval.
  Production Web remains outside original FYP scope.
- KEEP: Primary-only changes remain preserved separately.
  They are not represented as accepted Build 74 source.
- VERIFICATION: Owner acceptance is distinct from
  automated tests and live production qualification.
  Unverified requirements are not marked as passed.
- RISKS: Previous Firestore availability problems were
  suspected to involve quota; root cause was not confirmed.
- SOURCE: The isolated release snapshot is selected for
  publication. Complete independent source-to-APK
  provenance has not been established.
- GITHUB: Publication status must be verified separately.
- ROLLBACK: Preserve original workspaces, scoped backups,
  accepted APK and existing Worker rollback evidence.

### Accepted Android artifact

Package: com.example.velora
Version: 1.0.0
Version code: 74
File: Velora 1.0 - Build 74.apk
Bytes: 79007225
SHA256:
618749E8479609A7D57C722461150326A75AE3A5E6A36845DB8D88C4932907A6

Existing Android evaluation signing is retained.
This is not a claim of Play Store readiness.

### Backend baseline

Worker: 95
Version ID: 3cfd1031-2689-497e-a398-e1b5eb856754

### Active Master Plan

1. Android development and Owner acceptance:
   COMPLETED / FULL LOCK.
2. AI development:
   OWNER ACCEPTED / FULL LOCK.
3. GitHub synchronization and accepted APK release:
   CURRENT.
4. Web App deployment for UAT:
   PENDING compatibility and security qualification.
5. FYP handover:
   PENDING.

This checkpoint supersedes conflicting historical plans.
No new application development or production operation
is authorized by this documentation update.
