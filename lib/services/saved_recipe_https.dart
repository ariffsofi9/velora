import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/saved_recipe.dart';
import '../repositories/workspace_saved_recipe_repository.dart';
import 'workspace_inventory_https_transport.dart' show HttpsWorkspaceInventory;

class SavedRecipeHttps
    implements
        SavedRecipeReadPort,
        SavedRecipeObservationPort,
        SavedRecipeMutationPort {
  final http.Client client;
  final SavedRecipeSession? Function() current;
  final Future<String?> Function() freshToken;
  final bool classifiedRecipes;
  SavedRecipeHttps(
    this.client,
    this.current,
    this.freshToken, {
    this.classifiedRecipes = false,
  });

  @override
  Future<Object?> read(
    SavedRecipeSession s,
    String op,
    Map<String, Object?> data,
  ) async {
    if (!['get', 'list', 'history'].contains(op)) {
      throw const SavedRecipeException(SavedRecipeFailure.invalid);
    }
    if (classifiedRecipes && op == 'get') {
      try {
        return await _post(s, op, {...data, 'recipeFormat': 2});
      } on SavedRecipeException catch (error) {
        if (error.failure != SavedRecipeFailure.invalid) rethrow;
      }
    }
    return _post(s, op, data);
  }

  @override
  Future<Object?> reconcile(SavedRecipeSession s, Map<String, Object?> data) =>
      _post(s, 'reconcile', data);
  @override
  Future<Object?> mutate(SavedRecipeSession s, SavedRecipeIntent intent) =>
      _post(s, intent.operation, intent.request);

  Future<Object?> _post(
    SavedRecipeSession s,
    String op,
    Map<String, Object?> data,
  ) async {
    var sent = false, closed = false;
    final abort = Completer<void>();
    final responseLimit = op == 'history' ? 1048576 : 65536;
    final mutation = op == 'save' || op == 'lifecycle';
    void check() {
      if (closed ||
          !s.valid ||
          !s.matches(current()) ||
          s.projectId != HttpsWorkspaceInventory.realProject) {
        throw SavedRecipeException(
          SavedRecipeFailure.session,
          outcomeUnknown: sent && mutation,
        );
      }
    }

    Future<Object?> send() async {
      check();
      final token = await freshToken();
      check();
      if (token == null || token.isEmpty) {
        throw const SavedRecipeException(SavedRecipeFailure.session);
      }
      final request =
          http.AbortableRequest(
              'POST',
              Uri.https(HttpsWorkspaceInventory.realHost, '/recipes/$op'),
              abortTrigger: abort.future,
            )
            ..followRedirects = false
            ..maxRedirects = 0
            ..headers.addAll({
              'authorization': 'Bearer $token',
              'content-type': 'application/json',
            })
            ..body = jsonEncode(data);
      sent = true;
      final response = await client.send(request);
      final bytes = <int>[];
      await for (final chunk in response.stream) {
        check();
        if (bytes.length + chunk.length > responseLimit) {
          throw const FormatException();
        }
        bytes.addAll(chunk);
      }
      check();
      if (response.headers['content-type']
              ?.split(';')
              .first
              .trim()
              .toLowerCase() !=
          'application/json') {
        throw const FormatException();
      }
      final body = jsonDecode(utf8.decode(bytes));
      if (response.statusCode == 200) return body;
      if (body is Map && body.length == 1) {
        final failure = switch ((response.statusCode, body['error'])) {
          (401, 'unauthenticated') => SavedRecipeFailure.session,
          (403, 'permission-denied') => SavedRecipeFailure.permission,
          (400, 'invalid-argument') => SavedRecipeFailure.invalid,
          (404, 'not-found') => SavedRecipeFailure.notFound,
          (409, 'already-exists' || 'failed-precondition' || 'aborted') =>
            SavedRecipeFailure.conflict,
          (429, 'resource-exhausted') => SavedRecipeFailure.unavailable,
          _ => null,
        };
        if (failure != null) throw SavedRecipeException(failure);
      }
      throw const FormatException();
    }

    try {
      return await send().timeout(const Duration(seconds: 25));
    } on SavedRecipeException {
      rethrow;
    } catch (_) {
      throw SavedRecipeException(
        SavedRecipeFailure.unavailable,
        outcomeUnknown: sent && mutation,
      );
    } finally {
      closed = true;
      abort.complete();
    }
  }
}
