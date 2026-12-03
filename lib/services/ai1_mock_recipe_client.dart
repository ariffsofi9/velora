import 'package:firebase_auth/firebase_auth.dart';
import '../models/groq_recipe_response.dart';
import 'fake_recipe_client.dart';
import 'workspace_resolver.dart';
import 'workspace_session.dart';

/// Offline mock preserving the typed version 2 preview contract.
class Ai1MockRecipeClient {
  static const _fixtureProject = 'demo-velora-ai1';
  final WorkspaceSession session;
  final FakeRecipeCallable? callable;
  late final FakeRecipeClient _identity;
  Ai1MockRecipeClient({
    required this.session,
    FirebaseAuth? auth,
    WorkspaceResolver? resolver,
    this.callable,
  }) {
    _identity = FakeRecipeClient(
      session: session,
      auth: auth,
      resolver: resolver,
    );
  }
  bool get isAvailable =>
      callable?.projectId == _fixtureProject && _identity.hasOfflineSession;

  Stream<User?> get authChanges => _identity.authChanges;
  Future<GroqRecipeResponse> generate({
    required String requestId,
    int maxRecipes = 1,
  }) async {
    final transport = callable;
    if (transport == null || transport.projectId != _fixtureProject) {
      throw const RecipeClientException(RecipeClientFailure.disabled);
    }
    if (!RegExp(r'^[A-Za-z0-9_-]{16,64}$').hasMatch(requestId) ||
        maxRecipes < 1 ||
        maxRecipes > 3) {
      throw const RecipeClientException(RecipeClientFailure.invalidRequest);
    }
    final raw = await _identity.withVerifiedSession(
      () =>
          transport.invoke({'requestId': requestId, 'maxRecipes': maxRecipes}),
    );
    try {
      return GroqRecipeResponse.parse(raw, requestId, maxRecipes);
    } catch (_) {
      throw const RecipeClientException(RecipeClientFailure.invalidResponse);
    }
  }
}
