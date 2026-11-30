const realWorkspaceHost = 'rest-api.velora-smart-inventory.workers.dev';
const realWorkspaceOrigin = 'https://$realWorkspaceHost';

bool isApprovedWorkspaceBrowserOrigin(String origin) =>
    origin == realWorkspaceOrigin;

/// Only the Workspace and Staff routes support the opted-in local frontend.
bool isApprovedWorkspaceFrontendOrigin(
  String origin, {
  bool enableLocalFrontend = const bool.fromEnvironment(
    'VELORA_ENABLE_LOCAL_FRONTEND',
  ),
}) =>
    isApprovedWorkspaceBrowserOrigin(origin) ||
    (enableLocalFrontend && origin == 'http://localhost:58561');
