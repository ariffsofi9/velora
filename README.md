# VELORA

VELORA is a Flutter and Dart inventory application for cafés, bakeries and restaurants. Android smartphones are the primary release target. Tablet acceptance is deferred, and Web and iOS are optional release targets.

## Current application

- Verified Owners and Staff manage workspace inventory, stock changes and histories. The app also provides a dashboard, profile, scoped CSV export where supported and Limited Offline Mode.
- Firebase Authentication and Firestore run on the Spark plan. Firestore SDK transactions are the default for REAL inventory writes. The protected HTTPS rollback path and persistent recovery journals preserve the original operation identity and transport.
- The Cloudflare Worker handles protected workspace creation and Staff management, including invitations and removal. Brevo delivers transactional email. Active Worker source and shared domains live in `functions/`.
- Discover, provider-backed recipe generation and Shared Saved Recipes remain gated. The local recipe preview and inventory insights are available independently. Menu remains gated.

## Local verification

Use the installed SDK and dependencies. Run `flutter analyze --no-pub --fatal-infos --fatal-warnings` from the repository root, and `flutter test --no-pub` with the desired offline test files. Run `npm test` from `functions/` for the default Node regression. The Worker and HTTP tests can also be run explicitly with `node --test` and their offline test paths.

Firebase Emulator and demo profiles are retired. The historical runbooks document earlier experiments. Live operations, deployment and device acceptance have separate authorization and verification.

- [Architecture](docs/ARCHITECTURE.md)
- [Maintenance and troubleshooting](docs/MAINTENANCE.md)
- [Project status and acceptance evidence](docs/PROJECT_STATUS.md)
- [Release roadmap](docs/ROADMAP.md)
- [Product specification](docs/SPEC.md)

## Canonical REAL Android build

Use all four accepted build configuration flags.
Omitting the avatar upload flag selects the legacy profile editor.

    flutter build apk --release --no-pub --dart-define=VELORA_FIREBASE_PROJECT=velora-73222 --dart-define=VELORA_PUBLIC_ORIGIN=https://rest-api.velora-smart-inventory.workers.dev --dart-define=VELORA_FIRESTORE_INVENTORY=true --dart-define=VELORA_PROFILE_AVATAR_UPLOAD=true

Firebase Spark, direct Firestore inventory and Cloudflare Workers REST remain the active architecture.

Keep the profile avatar flag enabled for the improved profile editor and dashboard avatars.
Never place provider API keys in Dart defines or mobile source code.
Do not enable unapproved AI flags.
Preserve a verified working APK before rebuilding.
Use in-place installation without uninstalling or clearing app data.
