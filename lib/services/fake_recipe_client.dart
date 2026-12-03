import 'package:firebase_auth/firebase_auth.dart';
import '../models/fake_recipe_response.dart';
import '../models/cafe_workspace.dart';
import 'workspace_resolver.dart';
import 'workspace_session.dart';

enum RecipeClientFailure {
  disabled,
  authentication,
  membership,
  contextChanged,
  duplicate,
  limited,
  invalidRequest,
  invalidResponse,
  unavailable,
}

class RecipeClientException implements Exception {
  final RecipeClientFailure failure;
  const RecipeClientException(this.failure);
  @override
  String toString() => 'Fake recipe connectivity failed: ${failure.name}.';
}

abstract interface class FakeRecipeCallable {
  String get projectId;
  Future<Map<String, dynamic>> invoke(Map<String, Object> data);
}

class FakeRecipeClient {
  static const _fixtureProject = 'demo-velora-ai-connectivity';
  final WorkspaceSession session;
  final FirebaseAuth? auth;
  final WorkspaceResolver? resolver;
  final FakeRecipeCallable? callable;
  FakeRecipeClient({
    required this.session,
    this.auth,
    this.resolver,
    this.callable,
  });
  bool get isAvailable =>
      callable?.projectId == _fixtureProject && hasOfflineSession;

  bool get hasOfflineSession =>
      auth != null &&
      resolver != null &&
      session.isActive &&
      auth!.currentUser?.uid == session.uid;

  Stream<User?> get authChanges =>
      auth?.authStateChanges() ?? const Stream.empty();
  Future<void> _authorize() async {
    if (auth!.currentUser?.uid != session.uid) {
      throw const RecipeClientException(RecipeClientFailure.authentication);
    }
    final context = await resolver!.resolve();
    if (auth!.currentUser?.uid != session.uid ||
        context.uid != session.uid ||
        context.cafeId != session.cafeId ||
        context.ownerUid != session.ownerUid ||
        context.role != session.role ||
        context.membershipGeneration != session.membershipGeneration ||
        !session.isActive) {
      throw const RecipeClientException(RecipeClientFailure.contextChanged);
    }
  }

  Future<FakeRecipeResponse> generate({
    required String requestId,
    int maxRecipes = 1,
  }) async {
    final transport = callable;
    if (transport == null ||
        transport.projectId != _fixtureProject ||
        auth == null ||
        resolver == null) {
      throw const RecipeClientException(RecipeClientFailure.disabled);
    }
    if (!RegExp(r'^[A-Za-z0-9_-]{16,64}$').hasMatch(requestId) ||
        maxRecipes < 1 ||
        maxRecipes > 3) {
      throw const RecipeClientException(RecipeClientFailure.invalidRequest);
    }
    final response = await withVerifiedSession(
      () =>
          transport.invoke({'requestId': requestId, 'maxRecipes': maxRecipes}),
    );
    try {
      return FakeRecipeResponse.parse(response, requestId, maxRecipes);
    } catch (_) {
      throw const RecipeClientException(RecipeClientFailure.invalidResponse);
    }
  }

  /// Shared session validation. Each preview checks its injected transport
  /// before calling this method. No role/cafe authority is sent.
  Future<T> withVerifiedSession<T>(Future<T> Function() action) async {
    if (auth == null || resolver == null) {
      throw const RecipeClientException(RecipeClientFailure.disabled);
    }
    final revision = session.authorityRevision;
    var changed = false;
    var uid = auth!.currentUser?.uid;
    final subscription = auth!.authStateChanges().listen(
      (user) {
        if (user?.uid != uid) changed = true;
        uid = user?.uid;
      },
      onError: (Object _) {
        changed = true;
      },
    );
    try {
      await _authorize();
      if (changed || session.authorityRevision != revision) {
        throw const RecipeClientException(RecipeClientFailure.contextChanged);
      }
      final response = await action();
      await _authorize();
      if (changed || session.authorityRevision != revision) {
        throw const RecipeClientException(RecipeClientFailure.contextChanged);
      }
      return response;
    } on RecipeClientException {
      rethrow;
    } on WorkspaceResolutionException catch (error) {
      throw RecipeClientException(
        error.failure == WorkspaceFailure.unavailable
            ? RecipeClientFailure.unavailable
            : RecipeClientFailure.membership,
      );
    } on FirebaseException catch (error) {
      throw RecipeClientException(switch (error.code) {
        'unauthenticated' => RecipeClientFailure.authentication,
        'permission-denied' => RecipeClientFailure.membership,
        'aborted' => RecipeClientFailure.contextChanged,
        'already-exists' => RecipeClientFailure.duplicate,
        'resource-exhausted' => RecipeClientFailure.limited,
        'invalid-argument' => RecipeClientFailure.invalidRequest,
        'failed-precondition' => RecipeClientFailure.disabled,
        _ => RecipeClientFailure.unavailable,
      });
    } catch (_) {
      throw const RecipeClientException(RecipeClientFailure.unavailable);
    } finally {
      await subscription.cancel();
    }
  }
}
