# VELORA

VELORA is a Flutter and Dart AI smart inventory mobile application for food and beverage businesses. Android smartphones are the primary platform. Android tablets are an approved supported target with physical acceptance pending. iOS is cancelled. Web is excluded from FYP deliverables. Chrome is for internal development preview and testing only.

## Current application

- V22 UI/UX and approved functionality are locked. FYP Report Writing remains open. V23-A recorded the source audit. V23-B implements the local repair within existing files. It preserves recognized dish titles, uses locale-bound recipe content and requires one serving for new localized recipes. The Worker source caps the shared workspace budget at 20 admitted attempts per Malaysia day. Eligible cache reuse costs zero attempts. V23-C is published at `851b4c219a60481eaa13b2239888b6977613ad62`. V23-D1 reproduced the legacy rollback quota overrun offline. V23-D2 prepared and built a local rollback candidate with compatible quota and receipt enforcement. V23-D3 resolved seven outdated integration checks on canonical and candidate builds. V23-E published the two regression tests and six documentation files at `930fcc693b5a591cde3989e7e0bfd8b03442e608`. V23-F confirmed the active Worker and local candidate integrity. V23-F1 found no verified read-only path to private quota and receipt records and no authorized operator route to the private admission drain. V23-F2 subsequently supplied point-in-time Firebase Console evidence. V23-F3 verified the drain locally. Candidate upload and cutover remain blocked on an authorized operator barrier, impact approval and fresh cutover evidence. V23-G publication was verified at `0c3b5bafdc65d65d50f48ca5785cde5c3b9f20d5`. V23-I implements and verifies a scoped AI admission check locally and builds compatible bridge and rollback artifacts. V23-I publication is verified at `0682ade206337f0dabab08e078a561e5d1deec36`. V23-J production readback matched the existing Worker. V23-J publication is verified at `596f949e0f689f91c9bd04e51f80dc20759a2f22`. V23-K verified the local setter fixture and production metadata. V23 simplified finalization supersedes the previous V23-L tooling approval and cancels Google Cloud CLI installation, Google ADC setup and additional Firestore SDK operator tooling. The canceled tooling was neither installed nor used in this batch and is excluded from VELORA requirements. Complex production cutover remains deferred. Local verification covers AI contracts and exact recipe photo matching. Live Groq output quality, deployed quota and backend compatibility, physical acceptance and final release remain pending.
- Firebase Authentication and Cloud Firestore use the approved Spark architecture. Canonical Owner and Staff membership isolates workspace records. Ordinary inventory changes use direct Firestore SDK transactions.
- Cloudflare Workers hosts the protected JavaScript HTTPS REST API with Durable Object admission control. It handles workspace creation, Staff management, Groq generation and Shared Saved Recipes. Brevo sends transactional email.
- Discover uses Groq model `openai/gpt-oss-20b`, Smart Cache, recipe history and integrated Restock Suggestions. Local ingredient and recipe catalogs provide photos. Foreground Alerts are implemented; background push delivery remains unverified.
- Kotlin integrates the Android SQLite journal for durable recovery. Cloud Firestore holds authoritative business data and Limited Offline Mode is read-only. Flutter supports Light and Dark Mode and English and Bahasa Melayu, with Shared Preferences for local settings.


The scoped final cleanup removed an unreferenced Dashboard style helper. Existing catalogs, runtime dependencies and compatibility and recovery paths are retained. Google Cloud CLI installation, ADC setup and additional Firestore SDK operator tooling remain canceled. Production AI acceptance is deferred and final release is on hold.

Final system verification at `ac294924a8518f21498f3da36285359ff3f8821a` recorded 1134 Flutter passes, 4 opt-in screenshot skips, 1,294 backend passes and clean Flutter analysis. Approved UI/UX, functionality and architecture remain under permanent full lock. These are local results. Production AI acceptance is deferred and final release is on hold.

The read-only production AI compatibility checkpoint confirmed the existing Worker at 100% traffic. Version metadata does not establish V23 locale, one-serving, quota or receipt parity. The V23 APK remains on hold pending backend compatibility.

Prioritize production completion, final APK, physical acceptance and handover before resuming FYP Report Writing. The report remains open. Production remains blocked on an existing authorized admission-control setter and committed-state readback.

## Local verification

Use the installed SDK and dependencies. Run `flutter analyze --no-pub --fatal-infos --fatal-warnings` from the repository root, and `flutter test --no-pub` with the desired offline test files. Run `npm test` from `functions/` for the default Node regression. The Worker and HTTP tests can also be run explicitly with `node --test` and their offline test paths.

Firebase Emulator and demo profiles are retired. The historical runbooks document earlier experiments. Live operations, deployment and device acceptance have separate authorization and verification.

- [Architecture](docs/ARCHITECTURE.md)
- [Maintenance and troubleshooting](docs/MAINTENANCE.md)
- [Project status and acceptance evidence](docs/PROJECT_STATUS.md)
- [Release roadmap](docs/ROADMAP.md)
- [Product specification](docs/SPEC.md)

## REAL Android development build

Use the existing Flutter SDK and dependencies with the Android Gradle toolchain. The command below records the four baseline public configuration flags.
Omitting the avatar upload flag selects the legacy profile editor.

    flutter build apk --release --no-pub --dart-define=VELORA_FIREBASE_PROJECT=velora-73222 --dart-define=VELORA_PUBLIC_ORIGIN=https://rest-api.velora-smart-inventory.workers.dev --dart-define=VELORA_FIRESTORE_INVENTORY=true --dart-define=VELORA_PROFILE_AVATAR_UPLOAD=true

Firebase Spark, direct Firestore inventory and Cloudflare Workers REST remain the active architecture.

Keep the profile avatar flag enabled for the improved profile editor and dashboard avatars.
Never place provider API keys in Dart defines or mobile source code.
Discover and Saved Recipes use their supported REAL configuration. The baseline command omits the independent Cook Now client flag. A qualified production Cook Now build requires `VELORA_COOK_NOW_QUALIFICATION=production`, direct SDK preflight, durable storage and a matching Worker configuration. Check the approved build record before reproducing an APK; the accepted V22 embedded flags and signer were not reverified.
Preserve a verified working APK before rebuilding.
Use in-place installation without uninstalling or clearing app data.
