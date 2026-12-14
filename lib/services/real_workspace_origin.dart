import 'package:flutter/foundation.dart' show kDebugMode;

const realWorkspaceHost = 'rest-api.velora-smart-inventory.workers.dev';
const realWorkspaceOrigin = 'https://$realWorkspaceHost';
const realWorkspaceLocalOrigin = 'http://localhost:58561';

const _localFrontendEnabled = bool.fromEnvironment(
  'VELORA_ENABLE_LOCAL_FRONTEND',
  defaultValue: kDebugMode,
);

bool isApprovedWorkspaceBrowserOrigin(String origin) =>
    origin == realWorkspaceOrigin || origin == 'https://velora-73222.web.app';

/// Approved frontend origin for Workspace, Staff, and recipe endpoints.
/// Direct inventory HTTPS calls use [isApprovedWorkspaceBrowserOrigin].
bool isApprovedWorkspaceFrontendOrigin(
  String origin, {
  bool enableLocalFrontend = _localFrontendEnabled,
}) =>
    isApprovedWorkspaceBrowserOrigin(origin) ||
    (enableLocalFrontend && origin == realWorkspaceLocalOrigin);

({bool discover, bool savedRecipes}) workspaceRecipeFrontend({
  required bool isWeb,
  required String origin,
  bool enableLocalFrontend = _localFrontendEnabled,
  bool enableDiscover = const bool.fromEnvironment(
    'VELORA_DISCOVER_AI',
    defaultValue: true,
  ),
  bool enableSavedRecipes = const bool.fromEnvironment(
    'VELORA_SAVED_RECIPES',
    defaultValue: true,
  ),
}) {
  final approved =
      !isWeb ||
      isApprovedWorkspaceFrontendOrigin(
        origin,
        enableLocalFrontend: enableLocalFrontend,
      );
  return (
    discover: approved && enableDiscover,
    savedRecipes: approved && enableSavedRecipes,
  );
}
