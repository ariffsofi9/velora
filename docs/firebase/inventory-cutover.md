# Inventory cutover and limited offline acceptance

REAL builds default to the Firebase Auth/Firestore SDK. Set `VELORA_FIRESTORE_INVENTORY=false` only for explicit REST rollback or recovery on the original installation or browser origin. Keep the prior builds and journal available until the steps below pass. The owner controls all live steps. The newly composed membership-based Rules require fresh compiler validation. The earlier compiler evidence applies only to its pinned artifact.

## Membership candidate and rollback

The exact candidate and its active-to-candidate and baseline-to-candidate diffs are in `.dart_tool/inventory-membership-final/`. The manifest pins the candidate, previous full candidate, active Add pilot and baseline by SHA-256. The candidate changes only the inventory, movement and activity grants. Verified Owner reads and the activity authorization use three membership lookups. Verified Staff uses five, including both Owner links. The Add and stock activity predicates make four further document access calls. The item and movement predicates each make two. The source therefore has at most nine explicit calls for one write evaluation and thirteen across those three write evaluations, before caching. That count excludes SDK-generated operations and server-specific evaluation behavior. Runtime evaluation is still required.

Authorize compiler evaluation of the pinned candidate first. Review any issues and prepare a separately pinned derivative restricted to the approved identities, workspace and operations for runtime acceptance. Authorize its publication and the exact UI transactions separately. Expand to the full candidate only after the controlled Owner and Staff matrix passes, including isolation, inactive membership denial and atomic receipt checks.

If the widened release fails its acceptance gate, restore the recorded Add-only pilot `a4759f36-43b0-435e-af84-47abd5c95435` with release approval. If the issue also affects Add or requires closing SDK writes, restore baseline `ea892759-ad8e-4442-8e61-d10117d0324f` with release approval. Verify the active release and source hash after either rollback. Preserve every journal and reconcile outstanding operations before using an explicit REST rollback build on the original device or browser origin. Rules rollback does not reverse committed inventory transactions.

## Approval sequence

1. Review the Rules candidate and the Owner/Staff matrix locally. Obtain separate authorization for read-only production inspection. Verify the exact Firebase project `velora-73222`, database and Spark plan, then preserve the deployed Rules and indexes as described below. Compare the complete policy for overlapping grants, including recursive wildcards and non-inventory changes.
2. Match the live Worker release to source and check project/origin bindings, admission occupancy and sanitized rejection classes, credential binding health and relevant provider quota evidence. Use the operation timestamp and route to distinguish local, shared, per-UID and upstream failures. Check binding health without collecting credential values. Groq credential revocation remains unknown and Groq activation is outside this cutover.
3. Obtain separate approval to reconcile the original operations using the original identities and journal partitions. Keep overlapping mutations on hold until reliable evidence resolves them. Confirm invitation record creation and delivery independently. The checked-out Worker invitation route issues a one-time code and does not invoke the email adapter. An invitation receipt proves record creation only.
4. Record the existing compiler pass for the pinned candidate. Obtain separate approval for a server-restricted Add pilot, fixture access and the one live transaction. Canonical generation comparison rejects stale submitted generations. It does not bind a Firebase ID token to a membership generation. Keep REAL rejoin disabled. Before activating rejoin, explicitly validate the removed-token and post-rejoin cases, including an old token with the current generation.
5. After the approved pilot and expanded runtime matrix, approve the final Rules-only change, deploy the reviewed policy and verify its release. Keep REST available. Expand SDK client distribution after Owner and Staff acceptance on Android and HTTPS Web.

## Preserve the baseline

1. Record the current Firebase project, database, active Rules release ID, complete deployed Rules text, and deployed composite indexes in a private rollback location. Use the Firebase Console release history and index list. Record the installed APK package, signer and version, Web origin and browser profile. Save both client builds. Preserve application data and browser site storage.
2. In the original account, device and browser origin, inspect pending operations without resubmitting them. For the uncertain workspace creation, compare the original self mapping, cafe and Owner links. For the original Add Item, use the REST build's explicit **Inventory recovery** observation and compare its item, initial movement and creation activity. For the Staff invitation, use the original invitation journal and authorized receipt observation. Record only status and redacted references. A missing receipt, 429, timeout, or denial leaves the operation unresolved. Keep outstanding holds and admission permits intact.
3. Include every participating device and browser profile in the cutover inventory. SQLite storage is local to the installed app. IndexedDB is local to the exact browser origin and profile. A new site, clean installation, or another user's device cannot discover an earlier device's journal. Keep devices with unresolved overlapping inventory work on the original workflow. Retain read-only access to their original observation mechanism.

| Operation | Evidence to correlate after read-only authorization |
|---|---|
| Historical REST inventory | Original project, identity, cafe/generation, operation and stable key. Use the REST observer for the original payload binding and inspect its corresponding item and audit history. |
| Direct SDK inventory | Use the candidate observer with the original journal entry. Confirm the deterministic activity and, where required, movement and item linkage. A changed current stock count alone cannot resolve an older adjustment. |
| Create Workspace | Recheck the original account's canonical mapping, cafe and Owner member link. Compare against the submitted intent through separately authorized evidence if ownership exists. Current source persists a project/UID-scoped hold before REAL creation and restores **Recheck Workspace** on the original installation or browser origin. The local ID tracks the hold. It is not a server receipt. Missing membership or inaccessible reads leave the hold unresolved. Requests made by earlier builds still need independent reconciliation. |
| Create Staff invitation | Use the original journal and receipt observation. Correlate the invitation record with any separately authorized provider disposition. Provider acceptance and recipient arrival are separate observations. Never resend solely on a missing acknowledgement. |
| Staff removal, if previously uncertain | Check the original target membership generation and server removal evidence under the current Owner's authority. Preserve removal history and avoid retrying with a fresh key. |

A failed preflight before dispatch can be recorded as never submitted. Once dispatch is possible, record `UNKNOWN` until authoritative evidence resolves the original operation. A later rejection describes the later request only.

## Review and prepare the candidate locally

From the repository root in PowerShell, prepare and inspect the candidate:

```powershell
node tool/prepare_inventory_rules.cjs --captured-baseline D8A4DB6665547CEBC781AF2B032223A3E987A31398DD39EE26BEA05A9162C5AF
git diff --no-index -- .dart_tool/real-baseline/deployed-firestore.rules .dart_tool/inventory-membership-final/firestore.rules
Get-FileHash .dart_tool/inventory-membership-final/firestore.rules -Algorithm SHA256
```

The captured-baseline candidate adds the inventory predicates and changes exactly three match blocks under the cafe. It preserves the captured membership read policy and existing denial of client-side Owner bootstrap. The draft-derived output under `.dart_tool/inventory-cutover` is retained as historical evidence and is unsuitable for this cutover. The compiler candidate has no deployment config.

The Stock History query combines `itemId` equality with `createdAt DESC`. The repository declares a collection-scope `inventory_movements` composite index with `itemId ASC` and `createdAt DESC`. The direct mutation migration adds no query shape. The owner reported that the console displayed no manual composite indexes, so confirm the deployed query and any missing index before acceptance. The generated deployment config contains only Rules.

Review the account permissions and operation matrix in a separately authorized Rules evaluation before exposing a writable client. Verify multi-document evaluation with the actual SDK request pattern. Record each RPC, the affected paths, decision, and observed document access counts. The table shows the Staff maximum before caching. For Owner, subtract two calls from each inventory read and each activity authorization.

| Operation | Activity `get` / `exists` / `getAfter` | Companion calls | Write total | SDK reads and separate read-grant calls |
|---|---:|---|---:|---|
| Add | 5 / 2 / 2 | Item and movement each use 1 `exists` and 1 `getAfter` | 13 | Self mapping + activity + movement + item, 0 + 5 + 5 + 5 |
| Edit | 6 / 0 / 1 | Item uses 1 `exists` and 1 `getAfter` | 9 | Self mapping + activity + item, 0 + 5 + 5 |
| No-op edit | 6 / 0 / 1 | None | 7 | Self mapping + activity + item, 0 + 5 + 5 |
| Archive / restore | 6 / 0 / 1 | Item uses 1 `exists` and 1 `getAfter` | 9 | Self mapping + activity + item, 0 + 5 + 5 |
| Stock in / out | 6 / 1 / 2 | Item and movement each use 1 `exists` and 1 `getAfter` | 13 | Self mapping + activity + movement + item, 0 + 5 + 5 + 5 |
| Receipt observation / validated replay | 0 / 0 / 0 | None | 0 | Same reads as the original operation |

For Add and Stock, the app first performs a separate server-only cafe preflight (five calls), then awaits four individual transaction reads. The installed FlutterFire bridges delegate to one-document `Transaction.get` calls. Cached Android Firestore 26.6.0 bytecode and the pinned Firebase JS 12.19.0 sources show one `BatchGetDocuments` RPC per lookup and a later `Commit` RPC. The successful write branch sends three document mutations and a version verification for the self mapping read but left unchanged. Read-only observation may send a verification-only Commit, with zero data mutations.

Accordingly, source evidence budgets `5` on the preflight, `0 / 5 / 5 / 5` on separate lookups and `2 + 2 + 9 = 13` explicit calls in the data-write Rules on Commit. The [documented ceilings](https://firebase.google.com/docs/firestore/security/rules-conditions#access_call_limits) are 10 per operation and 20 per multi-document request. The source totals require no caching. Version verification and internal server accounting remain runtime checks. The SDK grouping follows the [Web single-document lookup](https://github.com/firebase/firebase-js-sdk/blob/firebase%4012.19.0/packages/firestore/src/lite-api/transaction.ts), [transaction implementation](https://github.com/firebase/firebase-js-sdk/blob/firebase%4012.19.0/packages/firestore/src/core/transaction.ts) and locally inspected Android bytecode. Neither a compiler pass nor a successful Commit measures internal Rules document access calls. Use a redacted Web network trace for RPC grouping and existing authorized Android diagnostics if available. Record exact server counts as unavailable when supported tooling does not expose them. Stop on a denial, unexpected RPC, partial write or duplicate.

## Manual deployment and installation

1. With read-only approval, record the active `(default)` release and compare its source to the active pilot in the manifest. Review any divergence before publishing. Confirm Spark, the approved fixture, outstanding holds and the rollback artifact hashes.
2. The full candidate allows all eligible workspaces. A build flag or APK distribution restriction cannot isolate a Rules release. Review and hash-pin a restricted derivative for the approved workspace, identities and operations. Obtain compiler-only approval, then separate approval to publish the derivative and execute the controlled UI transactions. Broaden the pilot scope with review and approval.
3. After the controlled runtime matrix passes and project-wide publication is approved, apply the exact membership candidate bytes in Firebase Console for `velora-73222`, Firestore `(default)`, then recheck the active release and source hash against the manifest. Leave the REST routes available throughout.
4. Separately verify `inventory_movements` in Firestore `(default)` → Indexes. If absent and creation is approved, create only the Collection-scope composite with `itemId ASC` and `createdAt DESC`. Wait for Enabled before Stock History acceptance. Add does not require this index. Preserve unrelated indexes.

Record the resulting release and confirm the published text. Keep the protected REST routes deployed for older clients. Check that an older client can read the new item/history fields and perform a fresh, explicitly authorized operation against the current version. REST checks for a digest at the same deterministic address. A matching SDK operation key yields a conflict on that older writer. Never substitute a fresh key to clear the conflict.

Check the APK checksum and signer against the delivery report and installed app. Under the owner's control, install over the existing package:

```powershell
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

A package or signature mismatch is a stop condition. Keep the original installation and data. For Web, build and stage the same flag at the intended HTTPS origin with the REAL Firebase configuration. Preserve the original origin for any unresolved browser journals. Web hosting publication is a separate manual milestone.

```powershell
flutter build apk --release --no-pub --dart-define=VELORA_FIREBASE_PROJECT=velora-73222 --dart-define=VELORA_PUBLIC_ORIGIN=https://rest-api.velora-smart-inventory.workers.dev --dart-define=VELORA_FIRESTORE_INVENTORY=true
flutter build web --release --no-pub --no-web-resources-cdn --dart-define=VELORA_FIREBASE_PROJECT=velora-73222 --dart-define=VELORA_PUBLIC_ORIGIN=https://rest-api.velora-smart-inventory.workers.dev --dart-define=VELORA_FIRESTORE_INVENTORY=true
```

## Controlled Owner and Staff acceptance

Use separately authorized, identifiable FYP fixtures in designated workspaces. Record before/after quantities, versions, audit counts, and outcomes. Use the shared login and individually verified, invited Staff accounts.

Start with one verified Owner and an isolated workspace in the actual app. Use a uniquely labeled item with quantity `1`, a supported unit and valid expiry. Record the preflight, the four singleton lookups and the Commit outcome. Confirm one item, one `initial_stock` movement and one `inventory_created` activity receipt with matching item ID, project/workspace, actor, operation-derived addresses, quantity and server timestamp. The item starts at logical version 1. Confirm exactly one of each after a refresh. If acknowledgement is lost, stop mutations and use the original journal's explicit read-only observation. Keep tokens, raw requests and unrelated workspace data out of evidence.

After the single Add passes, separately approve expanding the matrix to Edit including a no-op, Archive, Restore, Stock In, Stock Out, Stock History and Staff security. Exercise same-key recovery and conflict cases only with newly authorized fixture operations. Test unverified users, cross-workspace attempts, missing or tampered companion writes, and access after Staff removal before broadening participation.

| Scenario | Required observation |
|---|---|
| Owner and active Staff, Android and HTTPS Web | List, search, filter and open details. Add an item with integer initial stock, unit and expiry. Expect one item, one initial movement and one activity. Verify the shared workspace's other client sees it. |
| Edit and lifecycle | Edit metadata, submit a no-op, archive, then restore. Compare changed fields and versions. Stock is preserved. Archived stock/edit requests are denied. Hard deletion is denied. |
| Stock and projections | Exercise stock in and stock out, zero resulting quantity, insufficient stock, low stock threshold and near expiry. Compare list, Dashboard, Alerts, history quantity arithmetic, actor, timestamp and activity. |
| Concurrent clients | From the same displayed version, have Owner and Staff submit different adjustments. At most one commits at that expected version. Refresh, inspect history and obtain explicit confirmation before a new operation. |
| Receipt compatibility | Verify a repeated unchanged key and a conflicting payload affect stock at most once. Observe a historical result after a later stock change. Inspect the original historical movement and activity. |
| Denial matrix | Evaluate signed-out/unverified identities, inactive or removed Staff with an old token, a different workspace, inconsistent owner links, mismatched generation, forged actor/role, wrong types, extra fields and stale version. Expect denial with no partial write. |
| Atomic history | Check omitted or mismatched movement/activity, invalid quantities, altered receipt, independent history creation, and updates/deletion of historical records. Each invalid request must fail as a unit. Use the owner's controlled Rules evaluation first. |
| Backend independence | With Firebase reachable and the inventory Worker inaccessible, all supported SDK operations still work. Inspect Web request destinations or device telemetry with tokens and payloads redacted. Expect zero inventory Worker calls, including during explicit SDK reconciliation. |

## Offline and reconnection on both platforms

1. Sign in online and open Inventory, Dashboard, Alerts, Stock History and an available Saved Recipes list/detail. Open Add or Edit and enter an unsaved value. While the page stays mounted enable airplane mode on Android, or simulate offline on the HTTPS site. Repeat with the network available and Firestore specifically unreachable. Watch for the Firebase authority signal and cached-view banner with the last data sync time. A network icon alone does not establish Firebase availability.
2. Revisit previously loaded reads, check the displayed quantities and history, and confirm protected submit actions are disabled. A page never fetched in this session may be unavailable. Confirm the draft survives and no success appears. Leave the app foregrounded for more than 30 seconds. A transient outage should preserve the authenticated session. A cold restart requires online verification before private data can be shown.
3. Cut connectivity before submission. Check that a failed server preflight creates no dispatch or journal hold. Cut connectivity during a separately authorized submission, then restore it. In the ambiguous case expect a preserved operation ID and explicit recovery. Inspect the server and original journal when the server committed but the acknowledgement was lost. Reopening the app, reconnecting and refreshing must never create another movement.
4. Restore connectivity with unchanged membership. Wait for fresh Firebase Auth claims and canonical membership verification. Verify the banner clears, current data refreshes and the draft is still present. Submission requires another user action. If Firebase remains unreachable while Wi-Fi is available the app must continue to withhold writes.
5. With Staff offline, have the Owner revoke Staff in a separately authorized lifecycle exercise. Reconnect Staff. The original workspace and pushed routes must close. Sign in as a different user/workspace and confirm that the old list, history, recipe and form are absent. Check Android and two separate browser sessions. Cache is bounded to the verified session in memory. Journals remain durable across restart.

## Rollback

Pause rollout on unexpected authorization, an access-limit denial, inconsistent audit or receipt, a lost recovery hold, wrong project, artifact signature mismatch, or failed offline/reconnection acceptance. Capture the release identifiers and redacted observations before restoring the baseline.

Pause new submissions. Observe outstanding SDK records with the candidate client before switching back. SDK observation is a read-only transaction and also works under the prior membership-scoped read grants. Retain original journals for unresolved operations. The older REST observer cannot confirm SDK marker receipts. A missing or partial legacy receipt in the SDK observer remains unknown and needs the original REST observer.

Restore the exact saved Rules release in Firebase Console, or deploy an owner-reviewed rollback config pointing to its preserved Rules file with the same explicit project and Rules-only selector. Restore the prior APK using `adb install -r` and the previous Web build at its original origin. To retain an SDK observer, keep the candidate artifact available for an in-place update on the original device. Keep all committed items, versions, movement/activity records and journal history. Record deployment IDs, checksums, verified outcomes and remaining holds before resuming work.

## Verified local artifacts, 2026-11-28

The final Android release build used the installed Gradle 8.14 distribution with `--offline --no-daemon :app:assembleRelease`. The `dart-defines` property contained UTF-8 Base64 encodings of these exact values.

```text
VELORA_FIREBASE_PROJECT=velora-73222
VELORA_PUBLIC_ORIGIN=https://rest-api.velora-smart-inventory.workers.dev
VELORA_FIRESTORE_INVENTORY=true
```

| APK property | Verified value |
|---|---|
| Path | `build/app/outputs/flutter-apk/app-release.apk` |
| Package | `com.example.velora` |
| Version | `1.0.0`, code `1` |
| Build | Unflavored REAL release, direct SDK candidate |
| Size | 77,460,666 bytes |
| Minimum / target SDK | 24 / 36 |
| Native architectures | arm64-v8a, armeabi-v7a, x86_64 |
| Signer | `CN=Android Debug, O=Android, C=US` |
| Certificate SHA-256 | `d34d110ba42eb61d5a3643a9e8a9ac49e148e0074ab13268401564498abb403d` |
| APK SHA-256 | `BAC3BEE37CE905E07CD645265104829C8B6AFB0ADB2DCFE1D1D48478D0E32F5D` |

`apksigner verify --print-certs` and `aapt dump badging` passed on this APK. The build reported the existing Android SDK XML tooling mismatch and Gradle deprecation warnings. The prior REST APK was preserved at `.dart_tool/inventory-cutover/prior-rest-release.apk` and its SHA-256 remains `F837B8A5347BF0A0CC4C297CF5CCBC54DE4AF58917E62157EE0116F0A2BC0BF2`.

The local REAL Web release compiled with the command above plus `--no-wasm-dry-run`. Its output is `build/web` and `main.dart.js` SHA-256 is `2889286FCC10E3F10CE46EB80F5F19FD316CF52915DFD28BDC10DE1E73B6F799`. The generated Rules candidate SHA-256 is `8287968142E11C141BE5461A9CBBEB7384E4E1DBCF18E4A548107315C5376094`.

Local regression evidence is retained under `.dart_tool`.

| Check | Actual result | Evidence file |
|---|---|---|
| `flutter test --no-pub --reporter expanded` | 2,683 passed, 92 skipped, zero failures | `inventory-resume-full.log` |
| Final focused Flutter tests | 126 passed, zero skipped or failed | `inventory-resume-final-focused.log` |
| `npm test` in `functions` | 401 passed, zero skipped or failed | `inventory-resume-node.log` |
| Additional Node contracts | 242 passed, zero skipped or failed | `inventory-resume-node-contracts.log` |
| `dart --disable-analytics analyze` | Zero errors or warnings, five existing infos | `inventory-resume-final-analysis.log` |
| Final Android release | Build passed | `inventory-resume-apk-final.log` |
| Local Web release | Build passed | `inventory-resume-web-build.log` |

The final focused command used the installed Flutter SDK with `--suppress-analytics test --no-pub --reporter expanded` and the following files.

```text
test/firestore_inventory_mutations_test.dart
test/workspace_session_test.dart
test/activity_page_test.dart
test/workspace_inventory_movement_repository_test.dart
test/android_pilot_startup_workspace_test.dart
test/inventory_csv_export_test.dart
test/widget_test.dart
test/add_item_secure_test.dart
```

The additional Node command was `node --test test/firestore-policy-matrix.test.js test/firestore-policy-payload-design.test.js test/inventory-http.test.mjs test/inventory-recovery.test.js` from `functions`. Flutter analysis also completed successfully with seven informational lints, including two new brace findings subsequently corrected. The final Dart analysis confirmed the five pre-existing infos. The formatter checked all 38 milestone Dart files with zero changes, Node syntax checks passed, and `git diff --check` passed.

Rules compilation, runtime access-call behavior, adversarial enforcement, production reconciliation and device/browser offline acceptance remain unverified. The owner performs the manual acceptance above before cutover. The source default selects REST and the generated APK explicitly selects the SDK candidate. No production access, deployment, live REST request, device installation, dependency installation or Git staging/commit/push occurred during this local milestone.

## Milestone file manifest

The recovered migration and resumption add the following six source files.

```text
docs/firebase/inventory-cutover.md
docs/firebase/inventory-write.rules
functions/test/inventory-sdk-rules.test.cjs
lib/repositories/firestore_inventory_mutations.dart
test/firestore_inventory_mutations_test.dart
tool/prepare_inventory_rules.cjs
```

The following 40 existing files contain migration integration, offline read behavior, regression coverage or milestone documentation. Several already contained earlier uncommitted project work when the migration began.

```text
docs/PROJECT_STATUS.md
docs/ROADMAP.md
functions/package.json
functions/test/inventory-stock.test.js
lib/repositories/workspace_activity_repository.dart
lib/repositories/workspace_inventory_movement_repository.dart
lib/repositories/workspace_inventory_repository.dart
lib/repositories/workspace_saved_recipe_repository.dart
lib/screens/activity/activity_page.dart
lib/screens/alerts/alerts_page.dart
lib/screens/auth/workspace_session_boundary.dart
lib/screens/dashboard/dashboard_page.dart
lib/screens/home/home_page.dart
lib/screens/home/widgets_home/recent_activity_card.dart
lib/screens/inventory/add_item/add_item_page.dart
lib/screens/inventory/archived_items_page.dart
lib/screens/inventory/edit_item_page.dart
lib/screens/inventory/inventory_page.dart
lib/screens/inventory/item_details_page.dart
lib/screens/inventory/stock/stock_adjustment_page.dart
lib/screens/inventory/stock/stock_history_page.dart
lib/screens/inventory/widgets_inventory/inventory_empty_state.dart
lib/screens/inventory/widgets_inventory/inventory_lifecycle_action.dart
lib/screens/suggestions/saved_recipes_page.dart
lib/screens/suggestions/suggestions_page.dart
lib/services/real_inventory_journal.dart
lib/services/real_inventory_journal_web.dart
lib/services/workspace_inventory_https_transport.dart
lib/services/workspace_resolver.dart
lib/services/workspace_session.dart
lib/services/workspace_session_monitor.dart
test/activity_page_test.dart
test/add_item_secure_test.dart
test/android_pilot_startup_workspace_test.dart
test/home_saved_recipes_injection_test.dart
test/inventory_csv_export_test.dart
test/owner_email_verification_test.dart
test/workspace_inventory_movement_repository_test.dart
test/workspace_inventory_repository_test.dart
test/workspace_session_test.dart
```

Source deletion count is zero. Generated candidates, verification logs, Web output and APK artifacts stay in the existing ignored build directories.
