import 'package:flutter_test/flutter_test.dart';
import 'package:velora/services/real_workspace_origin.dart';

void main() {
  const hosting = 'https://velora-73222.web.app';

  test('existing canonical origin remains approved', () {
    expect(isApprovedWorkspaceBrowserOrigin(realWorkspaceOrigin), isTrue);
  });

  test('Firebase Hosting origin is approved', () {
    expect(isApprovedWorkspaceBrowserOrigin(hosting), isTrue);
    expect(isApprovedWorkspaceFrontendOrigin(hosting), isTrue);
  });

  test('unrelated origins remain rejected', () {
    for (final origin in [
      'https://example.com',
      'http://velora-73222.web.app',
      'https://velora-73222.web.app.example.com',
      'https://velora-73222.firebaseapp.com',
      'null',
      '',
    ]) {
      expect(isApprovedWorkspaceBrowserOrigin(origin), isFalse);
      expect(isApprovedWorkspaceFrontendOrigin(origin), isFalse);
    }
  });

  test('localhost remains explicitly controlled', () {
    expect(
      isApprovedWorkspaceFrontendOrigin(
        realWorkspaceLocalOrigin,
        enableLocalFrontend: false,
      ),
      isFalse,
    );
    expect(
      isApprovedWorkspaceFrontendOrigin(
        realWorkspaceLocalOrigin,
        enableLocalFrontend: true,
      ),
      isTrue,
    );
  });

  test('hosted recipe controls retain feature flags', () {
    final enabled = workspaceRecipeFrontend(
      isWeb: true,
      origin: hosting,
      enableDiscover: true,
      enableSavedRecipes: true,
    );
    expect(enabled.discover, isTrue);
    expect(enabled.savedRecipes, isTrue);

    final disabled = workspaceRecipeFrontend(
      isWeb: true,
      origin: hosting,
      enableDiscover: false,
      enableSavedRecipes: false,
    );
    expect(disabled.discover, isFalse);
    expect(disabled.savedRecipes, isFalse);
  });
}
