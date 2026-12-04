import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'recipe_suggestions_content.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../models/inventory_item.dart';
import '../../../models/saved_recipe.dart';
import '../../../repositories/workspace_saved_recipe_repository.dart';
import '../../../services/secure_ai_service.dart';
import '../../../services/workspace_session.dart';

class SecureAiSuggestions extends StatefulWidget {
  final WorkspaceSession? workspaceSession;
  final SecureAiService service;
  final Map<String, InventoryItem>? ingredients;
  final WorkspaceSavedRecipeRepository? savedRecipes;
  const SecureAiSuggestions({
    super.key,
    required this.workspaceSession,
    required this.service,
    this.ingredients,
    this.savedRecipes,
  });
  @override
  State<SecureAiSuggestions> createState() => _SecureAiSuggestionsState();
}

class _SecureAiSuggestionsState extends State<SecureAiSuggestions> {
  bool _loading = false;
  int _revision = 0;
  SecureAiResult? _result;
  String? _message;
  final _openDetails = <ValueNotifier<bool>>{};

  bool _matchesInventory(SecureAiResult result) {
    final available = widget.ingredients;
    if (available == null) return true;
    return result.recipes.every(
      (recipe) => recipe.ingredients.every((ingredient) {
        final item = available[ingredient.itemId];
        return item != null &&
            item.unit == ingredient.unit &&
            item.quantity >= ingredient.quantity;
      }),
    );
  }

  static const _inventoryChanged =
      'Available ingredients changed. Request new suggestions.';

  SecureAiRecipe? _saving;
  final _saved = <SecureAiRecipe>{};
  Future<void> _save(SecureAiRecipe recipe) async {
    final repo = widget.savedRecipes,
        result = _result,
        session = widget.workspaceSession;
    final revision = _revision;
    if (_saving != null ||
        _saved.contains(recipe) ||
        repo?.canMutate != true ||
        result == null ||
        result.isDemo ||
        !result.recipes.contains(recipe) ||
        session == null ||
        !session.isActive ||
        !identical(repo!.currentSession()?.workspace, session) ||
        !_matchesInventory(result)) {
      return;
    }
    setState(() => _saving = recipe);
    String message;
    var confirmed = false;
    try {
      final ack = await repo.save(
        SavedRecipeSaveIntent(
          expectedCafeId: session.cafeId,
          expectedMembershipGeneration: session.membershipGeneration,
          idempotencyKey: newSavedRecipeKey(),
          recipe: SavedRecipeContent.parse({
            'title': recipe.title,
            'steps': recipe.steps,
            'whyRecommended': recipe.whyRecommended,
            'ingredients': [
              for (final i in recipe.ingredients)
                {'itemId': i.itemId, 'unit': i.unit, 'quantity': i.quantity},
            ],
          }),
          attribution: SavedRecipeAttribution.parse({
            'kind': 'claimed-ai',
            'provider': result.provider,
            'ticketId': result.ticketId,
          }),
        ),
      );
      confirmed = true;
      message = ack.data['isArchived'] == true
          ? 'Already in archived recipes.'
          : 'Saved to the workspace library.';
    } on SavedRecipeException catch (e) {
      message = e.outcomeUnknown
          ? 'Confirmation pending. Open Saved Recipes to check.'
          : e.failure == SavedRecipeFailure.permission
          ? 'Permission denied.'
          : 'Recipe could not be saved.';
    } catch (_) {
      message =
          'Recipe could not be saved. Check Saved Recipes before retrying.';
    }
    if (!mounted) return;
    setState(() {
      _saving = null;
      if (revision == _revision &&
          identical(repo, widget.savedRecipes) &&
          identical(repo.currentSession()?.workspace, session) &&
          session.isActive) {
        _message = message;
        if (confirmed) _saved.add(recipe);
      }
    });
  }

  void _invalidateDetails() {
    // Widget replacement/disposal can happen during a frame. Notify the route
    // after that frame rather than rebuilding a sibling Overlay during build.
    for (final access in _openDetails.toList()) {
      void invalidate() {
        if (_openDetails.contains(access)) access.value = false;
      }

      if (SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks) {
        WidgetsBinding.instance.addPostFrameCallback((_) => invalidate());
      } else {
        invalidate();
      }
    }
  }

  Future<void> _openRecipe(SecureAiRecipe recipe) async {
    final session = widget.workspaceSession;
    final service = widget.service;
    final result = _result;
    final revision = _revision;
    bool current() =>
        mounted &&
        revision == _revision &&
        session?.isActive == true &&
        identical(widget.workspaceSession, session) &&
        identical(widget.service, service) &&
        identical(service.currentSession(), session) &&
        identical(_result, result) &&
        result != null &&
        _matchesInventory(result);
    if (result == null || !result.recipes.contains(recipe) || !current()) {
      return;
    }
    final access = ValueNotifier(true);
    _openDetails.add(access);
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => RecipePresentationDetails(
            recipe: RecipePresentation.fromSecure(
              recipe,
              isDemo: result.isDemo,
              ingredientNames: widget.ingredients?.map(
                (id, item) => MapEntry(id, item.name),
              ),
            ),
            isDemo: false,
            access: access,
            isCurrent: current,
          ),
        ),
      );
    } finally {
      _openDetails.remove(access);
      access.dispose();
    }
  }

  @override
  void didUpdateWidget(covariant SecureAiSuggestions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workspaceSession != widget.workspaceSession ||
        oldWidget.service != widget.service) {
      _revision++;
      _invalidateDetails();
      _loading = false;
      _result = null;
      _message = null;
    } else if (_result case final result? when !_matchesInventory(result)) {
      _revision++;
      _invalidateDetails();
      _result = null;
      _message = _inventoryChanged;
    }
  }

  @override
  void dispose() {
    _revision++;
    _invalidateDetails();
    super.dispose();
  }

  Future<void> _generate() async {
    if (_loading || widget.ingredients?.isEmpty == true) return;
    final revision = ++_revision;
    _saved.clear();
    _invalidateDetails();
    final session = widget.workspaceSession;
    if (session == null ||
        !session.isActive ||
        !identical(widget.service.currentSession(), session)) {
      return;
    }
    setState(() {
      _loading = true;
      _message = null;
      _result = null;
    });
    try {
      final result = await widget.service.generate();
      if (!mounted ||
          revision != _revision ||
          !session.isActive ||
          !identical(widget.service.currentSession(), session)) {
        return;
      }
      setState(() {
        if (_matchesInventory(result)) {
          _result = result;
        } else {
          _message = _inventoryChanged;
        }
      });
    } on SecureAiException catch (error) {
      if (!mounted ||
          revision != _revision ||
          !session.isActive ||
          !identical(widget.service.currentSession(), session)) {
        return;
      }
      setState(() {
        _message = switch (error.failure) {
          SecureAiFailure.signInRequired =>
            'Sign in again to use AI suggestions.',
          SecureAiFailure.emailUnverified =>
            'Verify your email before requesting AI suggestions.',
          SecureAiFailure.accountDisabled =>
            'AI access is unavailable for this account.',
          SecureAiFailure.ticketExpired =>
            'This AI ticket expired. No automatic replacement was issued.',
          SecureAiFailure.replayed =>
            'This AI ticket was already used. Results cannot be retrieved.',
          SecureAiFailure.invalidRequest =>
            'The AI request is invalid. No automatic retry was made.',
          SecureAiFailure.workspaceBusy =>
            'Workspace AI is busy or paused. Inventory remains available.',
          SecureAiFailure.outcomeUnknown =>
            'AI request outcome is unknown. No automatic retry was made.',
          SecureAiFailure.inventoryLimit =>
            'AI supports up to 100 inventory records. Inventory remains available.',
          SecureAiFailure.quota =>
            'AI request limit reached. Inventory remains available.',
          SecureAiFailure.timeout =>
            'AI response timed out. No automatic retry was made.',
          SecureAiFailure.workspaceChanged || SecureAiFailure.denied =>
            'Workspace access changed. Reopen suggestions.',
          SecureAiFailure.invalidResponse =>
            'AI returned an invalid response. No suggestions were displayed.',
          _ => 'AI suggestions are unavailable. Inventory remains available.',
        };
      });
    } finally {
      if (mounted && revision == _revision) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final active =
        (widget.workspaceSession?.isActive ?? false) &&
        identical(widget.service.currentSession(), widget.workspaceSession);
    if (!active) _invalidateDetails();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.ingredients == null
                  ? 'Recipes for your café'
                  : 'AI recipe suggestions',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontSize: 16),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              widget.service.isDemo
                  ? 'Mock demo only. No AI provider is called.'
                  : widget.service.available
                  ? 'Discover recipes using ingredients available in your inventory.'
                  : 'AI suggestions are unavailable until secure service integration is approved.',
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed:
                  active &&
                      widget.service.available &&
                      !_loading &&
                      widget.ingredients?.isEmpty != true
                  ? _generate
                  : null,
              child: Text(
                _loading ? 'Loading suggestions…' : 'Generate Recipes',
              ),
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.md),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_message != null)
              Semantics(liveRegion: true, child: Text(_message!)),
            if (active && _result != null && _matchesInventory(_result!)) ...[
              Text(
                _result!.isDemo
                    ? 'Demo suggestions — sample data'
                    : 'AI suggestions',
              ),
              if (_result!.recipes.isEmpty)
                const Text('No suggestions for eligible inventory.'),
              for (final recipe in _result!.recipes) ...[
                const SizedBox(height: AppSpacing.md),
                const Divider(),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  recipe.title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                for (final ingredient in recipe.ingredients)
                  Text(
                    '${widget.ingredients?[ingredient.itemId]?.name ?? ingredient.itemId}: '
                    '${ingredient.quantityLabel} ${ingredient.unit}',
                  ),
                if (_result!.isDemo)
                  for (final step in recipe.steps) Text(step),
                Text(
                  recipe.whyRecommended,
                  maxLines: _result!.isDemo ? null : 3,
                  overflow: _result!.isDemo
                      ? TextOverflow.visible
                      : TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                if (widget.savedRecipes?.canMutate == true && !_result!.isDemo)
                  OutlinedButton(
                    onPressed: _saving == null && !_saved.contains(recipe)
                        ? () => _save(recipe)
                        : null,
                    child: Text(
                      identical(_saving, recipe)
                          ? 'Saving…'
                          : _saved.contains(recipe)
                          ? 'Saved'
                          : 'Save Recipe',
                    ),
                  ),
                TextButton.icon(
                  onPressed: () => _openRecipe(recipe),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: const Text('View recipe'),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
