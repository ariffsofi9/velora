import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../inventory/widgets_inventory/catalog_ingredient_text.dart';
import '../../../core/localization/recipe_title.dart';
import 'recipe_suggestions_content.dart';
import 'discover_recipe_thumbnail.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../models/inventory_item.dart';
import '../../../logic/recipe_stock_preview.dart';
import '../../../models/saved_recipe.dart';
import '../../../repositories/workspace_saved_recipe_repository.dart';
import '../../../services/secure_ai_service.dart';
import '../../../services/workspace_session.dart';
import '../../../widgets/loading_skeleton.dart';
import '../workspace_recipe_details.dart';
import '../../../services/workspace_inventory_https_transport.dart';

typedef _DiscoverOrigin = ({String ticketId, String provider});
typedef _DiscoverBookmark = ({String id, int version});
typedef _DiscoverCandidate = ({
  SecureAiResult result,
  Map<String, InventoryItem> inventory,
  DateTime generatedAt,
});

class _DiscoverLoadingRows extends StatelessWidget {
  const _DiscoverLoadingRows({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final skeleton = LoadingSkeleton(
      key: const ValueKey('discover-loading-skeleton'),
      label: label,
      child: SkeletonRows(
        count: count,
        leadingSize: MediaQuery.sizeOf(context).width < 360 ? 56 : 72,
        rowHeight: 84,
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return skeleton;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.65, end: 1),
      duration: const Duration(milliseconds: 180),
      child: skeleton,
      builder: (context, opacity, child) =>
          Opacity(opacity: opacity, child: child),
    );
  }
}

typedef _DiscoverPreview = ({
  SecureAiResult result,
  Map<String, InventoryItem>? inventory,
  int requested,
  bool restoredFromDisk,
  Map<SecureAiRecipe, _DiscoverBookmark> bookmarks,
  Map<SecureAiRecipe, _DiscoverOrigin> origins,
});

class SecureAiSuggestions extends StatefulWidget {
  final WorkspaceSession? workspaceSession;
  final SecureAiService service;
  final Map<String, InventoryItem>? ingredients;
  final bool? hasEligibleIngredients;
  final WorkspaceSavedRecipeRepository? savedRecipes;
  final bool canonical;
  final WorkspaceInventoryTransport? cookNow;
  final Widget? resultsHeading;
  final Widget? restockSection;
  final ValueNotifier<String?>? archivedRecipe;
  final ValueNotifier<String?>? restoredRecipe;
  const SecureAiSuggestions({
    super.key,
    required this.workspaceSession,
    required this.service,
    this.ingredients,
    this.hasEligibleIngredients,
    this.savedRecipes,
    this.canonical = false,
    this.cookNow,
    this.resultsHeading,
    this.restockSection,
    this.archivedRecipe,
    this.restoredRecipe,
  });
  @override
  State<SecureAiSuggestions> createState() => _SecureAiSuggestionsState();
}

class _SecureAiSuggestionsState extends State<SecureAiSuggestions> {
  bool _loading = false;
  int? _resultRequested;
  bool _showResultCount = true;
  SecureAiDailyQuota? _dailyQuota;
  int _quotaRevision = 0;
  bool _cancelled = false;
  int _revision = 0;
  int _restoreEpoch = 0;
  int _bookmarkEpoch = 0;
  bool _lookupRestoredBookmarks = false;
  bool _restoredFromDisk = false;
  bool _restoredFromCache = false;
  bool _canRetry = false;
  SecureAiResult? _result;
  Map<String, InventoryItem>? _resultInventory;
  String? _message;
  final _openDetails = <ValueNotifier<bool>>{};
  final _inventoryViews = <ValueNotifier<Map<String, InventoryItem>?>>{};
  final _resultsAnchor = GlobalKey();
  static const _previewCacheKey = 'discover-recipe-preview';
  String? _recipeLocale;
  static const _candidateCacheKey = 'discover-recipe-candidates';
  static const _candidateLimit = 8;
  final _origins = <SecureAiRecipe, _DiscoverOrigin>{};

  bool get _canGenerate =>
      _saving == null &&
      (widget.hasEligibleIngredients ?? widget.ingredients?.isEmpty != true);

  void _restoreResult() {
    final session = widget.workspaceSession;
    final service = widget.service;
    final epoch = ++_restoreEpoch;
    _lookupRestoredBookmarks = false;
    _restoredFromDisk = false;
    _restoredFromCache = false;
    if (widget.canonical && session != null && service.canReadCached(session)) {
      final cached = session.cached<_DiscoverPreview>((
        _previewCacheKey,
        _recipeLocale,
      ));
      _result = cached?.result;
      _restoredFromCache = _result != null;
      _resultInventory = cached?.inventory;
      _resultRequested = cached?.requested;
      if (cached != null) {
        _saved.addAll(cached.bookmarks);
        _origins.addAll(cached.origins);
        _restoredFromDisk = cached.restoredFromDisk;
        _lookupRestoredBookmarks = _restoredFromDisk;
        _reconcileRestoredBookmarks();
      }
      if (_result == null) {
        unawaited(_restorePersistent(service, session, epoch));
      }
    }
  }

  Future<void> _restorePersistent(
    SecureAiService service,
    WorkspaceSession session,
    int epoch,
  ) async {
    final cached = await service.restoreCached(session, locale: _recipeLocale);
    if (!mounted ||
        epoch != _restoreEpoch ||
        _result != null ||
        cached == null ||
        !service.canReadCached(session)) {
      return;
    }
    setState(() {
      _result = cached.result;
      _resultRequested = cached.requested;
      _restoredFromDisk = true;
      _restoredFromCache = true;
      _lookupRestoredBookmarks = true;
      _rememberResult();
    });
    _reconcileRestoredBookmarks();
  }

  void _reconcileRestoredBookmarks() {
    final result = _result;
    final session = widget.workspaceSession;
    final repo = widget.savedRecipes;
    if (!_lookupRestoredBookmarks ||
        result == null ||
        session?.isActive != true ||
        repo?.canMutate != true ||
        !identical(repo!.currentSession()?.workspace, session)) {
      return;
    }
    _lookupRestoredBookmarks = false;
    final bookmarkEpoch = ++_bookmarkEpoch;
    final revision = _revision;
    final savedSession = repo.currentSession();
    for (final recipe in result.recipes) {
      unawaited(() async {
        try {
          final saved = await repo.findActiveContent(_content(recipe));
          if (!mounted ||
              !identical(_result, result) ||
              !identical(widget.savedRecipes, repo) ||
              !identical(widget.workspaceSession, session) ||
              session?.isActive != true ||
              bookmarkEpoch != _bookmarkEpoch ||
              revision != _revision ||
              !identical(repo.currentSession(), savedSession) ||
              _saving != null ||
              _saving == recipe) {
            return;
          }
          setState(() {
            if (saved == null) {
              _saved.remove(recipe);
            } else {
              _saved[recipe] = (id: saved.recipeId, version: saved.version);
            }
            _rememberResult();
          });
        } on Exception {
          // Bookmarks remain independent when the library is unavailable.
        }
      }());
    }
  }

  void _rememberResult() {
    final session = widget.workspaceSession;
    final result = _result;
    if (!widget.canonical ||
        session?.isActive != true ||
        !identical(widget.service.currentSession(), session) ||
        result == null) {
      return;
    }
    final _DiscoverPreview cached = (
      result: result,
      inventory: _resultInventory,
      requested: _resultRequested ?? result.recipes.length,
      restoredFromDisk: _restoredFromDisk,
      bookmarks: Map.unmodifiable(_saved),
      origins: Map.unmodifiable(_origins),
    );
    session!.remember((_previewCacheKey, _recipeLocale), cached);
  }

  @override
  void initState() {
    super.initState();
    widget.archivedRecipe?.addListener(_recipeArchived);
    widget.restoredRecipe?.addListener(_recipeRestored);
    widget.workspaceSession?.addListener(_reconcileRestoredBookmarks);
    widget.workspaceSession?.addListener(_quotaAuthorityChanged);
    unawaited(_refreshQuota());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = Localizations.localeOf(context).languageCode;
    final locale = language == 'ms' ? 'ms' : 'en';
    if (_recipeLocale == locale) return;
    _recipeLocale = locale;
    _revision++;
    _loading = false;
    _cancelled = false;
    _message = null;
    _invalidateDetails();
    _bookmarkEpoch++;
    _saved.clear();
    _origins.clear();
    _result = null;
    _resultInventory = null;
    _resultRequested = null;
    _restoreResult();
  }

  void _quotaAuthorityChanged() {
    setState(() => _dailyQuota = null);
    unawaited(_refreshQuota());
  }

  Future<void> _refreshQuota() async {
    final revision = ++_quotaRevision;
    final session = widget.workspaceSession;
    final service = widget.service;
    if (session == null ||
        !session.isActive ||
        !identical(service.currentSession(), session)) {
      return;
    }
    final authorityRevision = session.authorityRevision;
    final quota = await service.readDailyQuota(session);
    if (!mounted ||
        revision != _quotaRevision ||
        !session.isActive ||
        session.authorityRevision != authorityRevision ||
        !identical(service.currentSession(), session)) {
      return;
    }
    if (_dailyQuota != quota) setState(() => _dailyQuota = quota);
  }

  SavedRecipeContent _content(SecureAiRecipe recipe) =>
      SavedRecipeContent.parse(recipe.toRecipeJson());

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

  Set<String> _recipeTitles(SecureAiResult result) => {
    for (final recipe in result.recipes)
      switch (DiscoverRecipePhotoCatalog.normalize(recipe.title)) {
        'roti pisang' => 'banana bread',
        'pulled milk tea' => 'teh tarik',
        final title => title,
      },
  };

  Object _candidateScope(WorkspaceSession session) => (
    _candidateCacheKey,
    session.businessType,
    session.authorityRevision,
    _recipeLocale,
  );

  SecureAiResult? _chooseCachedResult(WorkspaceSession session, int count) {
    final stock = widget.ingredients;
    if (!widget.canonical ||
        widget.service.isDemo ||
        !widget.service.canReadCached(session) ||
        _message != null ||
        _cancelled ||
        stock == null) {
      return null;
    }
    final candidates = session.cached<List<_DiscoverCandidate>>(
      _candidateScope(session),
    );
    if (candidates == null || candidates.length < 3) return null;
    final recent = {
      if (_result?.recipes.firstOrNull case final recipe?)
        DiscoverRecipePhotoCatalog.normalize(recipe.title),
      for (final entry in candidates.take(2)) ..._recipeTitles(entry.result),
    };
    final now = DateTime.now();
    for (final entry in candidates.skip(2)) {
      final titles = _recipeTitles(entry.result);
      if (entry.result.recipes.length != count ||
          titles.length != count ||
          titles.any(recent.contains) ||
          entry.generatedAt.isAfter(now) ||
          now.difference(entry.generatedAt) >= const Duration(hours: 12)) {
        continue;
      }
      if (entry.result.recipes.every((recipe) {
        final content = _content(recipe);
        final previous = recipeInventoryState(content, entry.inventory);
        final current = recipeInventoryState(content, stock);
        return recipe.ingredients.every(
              (ingredient) =>
                  previous[ingredient.itemId]?.name ==
                  current[ingredient.itemId]?.name,
            ) &&
            previewRecipeAvailability(content, stock, now).issues.isEmpty;
      })) {
        return entry.result;
      }
    }
    return null;
  }

  void _rememberCandidate(WorkspaceSession session, SecureAiResult result) {
    final stock = widget.ingredients;
    if (!widget.canonical ||
        result.isDemo ||
        result.recipes.isEmpty ||
        stock == null) {
      return;
    }
    final scope = _candidateScope(session);
    final candidates = session.cached<List<_DiscoverCandidate>>(scope) ?? [];
    final previous = candidates.where(
      (entry) => entry.result.ticketId == result.ticketId,
    );
    final entry =
        previous.firstOrNull ??
        (
          result: result,
          inventory: Map.unmodifiable(stock),
          generatedAt: DateTime.now(),
        );
    session.remember(scope, <_DiscoverCandidate>[
      entry,
      ...candidates
          .where((entry) => entry.result.ticketId != result.ticketId)
          .take(_candidateLimit - 1),
    ]);
  }

  bool _inventoryHasChanged(SecureAiResult result) {
    final before = _resultInventory;
    final current = widget.ingredients;
    if (before == null || current == null) return false;
    return result.recipes.any((recipe) {
      final content = _content(recipe);
      return !mapEquals(
        recipeInventoryState(content, before),
        recipeInventoryState(content, current),
      );
    });
  }

  static const _inventoryChanged =
      'Available ingredients changed. Request new suggestions.';

  SecureAiRecipe? _saving;
  final _saved = <SecureAiRecipe, _DiscoverBookmark>{};

  void _recipeArchived() {
    final id = widget.archivedRecipe?.value;
    if (id == null) return;
    _bookmarkEpoch++;
    if (_saved.values.any((ack) => ack.id == id)) {
      setState(() {
        _saved.removeWhere((_, ack) => ack.id == id);
        _rememberResult();
      });
    }
  }

  void _recipeRestored() {
    final id = widget.restoredRecipe?.value;
    if (!mounted || id == null) return;

    _bookmarkEpoch++;
    _lookupRestoredBookmarks = true;
    _reconcileRestoredBookmarks();
  }

  Future<void> _removeBookmark(SecureAiRecipe recipe) async {
    if (!mounted) return;
    final ack = _saved[recipe],
        repo = widget.savedRecipes,
        session = widget.workspaceSession;
    final revision = _revision;
    if (ack == null ||
        repo == null ||
        repo.canMutate != true ||
        session?.isActive != true ||
        _saving != null ||
        !identical(repo.currentSession()?.workspace, session)) {
      return;
    }
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    setState(() => _saving = recipe);
    String? message;
    var removed = false;
    try {
      final acknowledgement = await repo.lifecycle(
        SavedRecipeLifecycleIntent(
          expectedCafeId: session!.cafeId,
          expectedMembershipGeneration: session.membershipGeneration,
          idempotencyKey: newSavedRecipeKey(),
          recipeId: ack.id,
          expectedVersion: ack.version,
          action: 'archive',
        ),
      );
      removed = acknowledgement.data['isArchived'] == true;
      if (!removed) {
        message = _pendingConfirmation(ms);
        return;
      }
      message = ms
          ? 'Resipi dikeluarkan daripada senarai simpanan.'
          : 'Removed from Saved Recipes.';
    } on SavedRecipeException catch (error) {
      message = error.outcomeUnknown
          ? _pendingConfirmation(ms)
          : _removeFailure(ms);
    } catch (_) {
      message = _removeFailure(ms);
    } finally {
      if (mounted) {
        setState(() {
          _saving = null;
          if (revision == _revision &&
              identical(repo, widget.savedRecipes) &&
              identical(repo.currentSession()?.workspace, session) &&
              session?.isActive == true) {
            if (removed) {
              _saved.remove(recipe);
              _rememberResult();
            }
            _message = message;
          }
        });
      }
    }
  }

  String _pendingConfirmation(bool ms) => ms
      ? 'Menunggu pengesahan. Semak Resipi Disimpan.'
      : 'Confirmation pending. Open Saved Recipes to check.';

  String _removeFailure(bool ms) =>
      ms ? 'Resipi tidak dapat dikeluarkan.' : 'Recipe could not be removed.';

  Future<void> _save(SecureAiRecipe recipe) async {
    if (!mounted) return;
    final repo = widget.savedRecipes,
        result = _result,
        session = widget.workspaceSession;
    final revision = _revision;
    final service = widget.service;
    if (_saving != null ||
        _loading ||
        _saved.containsKey(recipe) ||
        repo?.canMutate != true ||
        result == null ||
        result.isDemo ||
        !result.recipes.contains(recipe) ||
        session == null ||
        !session.isActive ||
        !identical(repo!.currentSession()?.workspace, session) ||
        !identical(service.currentSession(), session) ||
        (!widget.canonical && !_matchesInventory(result))) {
      return;
    }
    final origin = _origins[recipe];
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    setState(() => _saving = recipe);
    String message;
    SavedRecipeAcknowledgement? confirmed;
    try {
      var ack = await repo.save(
        SavedRecipeSaveIntent(
          expectedCafeId: session.cafeId,
          expectedMembershipGeneration: session.membershipGeneration,
          idempotencyKey: newSavedRecipeKey(),
          recipe: _content(recipe),
          attribution: SavedRecipeAttribution.parse({
            'kind': 'claimed-ai',
            'provider': recipe.provider ?? origin?.provider ?? result.provider,
            'ticketId': origin?.ticketId ?? result.ticketId,
          }),
        ),
      );
      if (widget.canonical &&
          ack.data['isArchived'] == true &&
          mounted &&
          revision == _revision &&
          session.isActive &&
          identical(service, widget.service) &&
          identical(service.currentSession(), session) &&
          identical(repo, widget.savedRecipes) &&
          identical(repo.currentSession()?.workspace, session) &&
          repo.canMutate) {
        ack = await repo.lifecycle(
          SavedRecipeLifecycleIntent(
            expectedCafeId: session.cafeId,
            expectedMembershipGeneration: session.membershipGeneration,
            idempotencyKey: newSavedRecipeKey(),
            recipeId: ack.data['recipeId'] as String,
            expectedVersion: ack.version,
            action: 'restore',
          ),
        );
      }
      if (ack.data['isArchived'] != true) confirmed = ack;
      message = ack.data['isArchived'] == true
          ? (ms
                ? 'Resipi ini sudah diarkibkan.'
                : 'Already in archived recipes.')
          : (ms
                ? 'Disimpan dalam pustaka ruang kerja.'
                : 'Saved to the workspace library.');
    } on SavedRecipeException catch (e) {
      message = e.outcomeUnknown
          ? _pendingConfirmation(ms)
          : e.failure == SavedRecipeFailure.permission
          ? (ms ? 'Akses ditolak.' : 'Permission denied.')
          : (ms
                ? 'Resipi tidak dapat disimpan.'
                : 'Recipe could not be saved.');
    } catch (_) {
      message = ms
          ? 'Resipi tidak dapat disimpan. Semak Resipi Disimpan sebelum mencuba lagi.'
          : 'Recipe could not be saved. Check Saved Recipes before retrying.';
    }
    if (!mounted) return;
    setState(() {
      if (revision == _revision && identical(_saving, recipe)) {
        _saving = null;
      }
      if (revision == _revision &&
          identical(service, widget.service) &&
          identical(service.currentSession(), session) &&
          identical(repo, widget.savedRecipes) &&
          identical(repo.currentSession()?.workspace, session) &&
          session.isActive) {
        _message = message;
        if (confirmed != null) {
          _saved[recipe] = (
            id: confirmed.data['recipeId'] as String,
            version: confirmed.version,
          );
          _rememberResult();
        }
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
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final session = widget.workspaceSession;
    final service = widget.service;
    final result = _result;
    final revision = _revision;
    bool current() =>
        mounted &&
        revision == _revision &&
        (widget.canonical
            ? session != null && service.canReadCached(session)
            : session?.isActive == true) &&
        identical(widget.workspaceSession, session) &&
        identical(widget.service, service) &&
        (widget.canonical || identical(service.currentSession(), session)) &&
        identical(_result, result) &&
        result != null &&
        (widget.canonical || _matchesInventory(result));
    if (result == null || !result.recipes.contains(recipe) || !current()) {
      return;
    }
    final access = ValueNotifier(true);
    final inventory = ValueNotifier(widget.ingredients);
    _openDetails.add(access);
    if (widget.canonical) _inventoryViews.add(inventory);
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => widget.canonical
              ? WorkspaceRecipeDetails(
                  recipe: _content(recipe),
                  inventory: inventory,
                  cookNow: widget.cookNow,
                  access: access,
                  isCurrent: current,
                  bookmark: widget.savedRecipes?.canMutate == true
                      ? StatefulBuilder(
                          builder: (context, refresh) => IconButton(
                            tooltip: _saved.containsKey(recipe)
                                ? 'Remove saved recipe'
                                : 'Save Recipe',
                            onPressed: () async {
                              if (!current()) return;
                              if (_saved.containsKey(recipe)) {
                                final confirmed = await showDialog<bool>(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    scrollable: true,
                                    title: Text(
                                      ms
                                          ? 'Alih keluar resipi tersimpan?'
                                          : 'Remove saved recipe?',
                                    ),
                                    content: Text(
                                      recipeTitleForDisplay(
                                        recipe.title,
                                        Localizations.localeOf(
                                          context,
                                        ).languageCode,
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, false),
                                        child: Text(ms ? 'Batal' : 'Cancel'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        style: FilledButton.styleFrom(
                                          backgroundColor: Theme.of(
                                            context,
                                          ).colorScheme.error,
                                          foregroundColor: Theme.of(
                                            context,
                                          ).colorScheme.onError,
                                        ),
                                        child: Text(
                                          ms ? 'Alih keluar' : 'Remove',
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirmed == true && current()) {
                                  await _removeBookmark(recipe);
                                }
                              } else {
                                await _save(recipe);
                              }
                              if (context.mounted && current()) {
                                refresh(() {});
                                if (_message case final message?) {
                                  ScaffoldMessenger.maybeOf(
                                    context,
                                  )?.showSnackBar(
                                    SnackBar(content: Text(message)),
                                  );
                                }
                              }
                            },
                            icon: Icon(
                              _saved.containsKey(recipe)
                                  ? Icons.bookmark
                                  : Icons.bookmark_outline,
                            ),
                          ),
                        )
                      : null,
                )
              : RecipePresentationDetails(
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
      _inventoryViews.remove(inventory);
      inventory.dispose();
      access.dispose();
    }
  }

  @override
  void didUpdateWidget(covariant SecureAiSuggestions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession)) {
      oldWidget.workspaceSession?.removeListener(_reconcileRestoredBookmarks);
      widget.workspaceSession?.addListener(_reconcileRestoredBookmarks);
      oldWidget.workspaceSession?.removeListener(_quotaAuthorityChanged);
      widget.workspaceSession?.addListener(_quotaAuthorityChanged);
    }
    if (!identical(oldWidget.archivedRecipe, widget.archivedRecipe)) {
      _bookmarkEpoch++;
      oldWidget.archivedRecipe?.removeListener(_recipeArchived);
      widget.archivedRecipe?.addListener(_recipeArchived);
    }
    if (!identical(oldWidget.restoredRecipe, widget.restoredRecipe)) {
      _bookmarkEpoch++;
      oldWidget.restoredRecipe?.removeListener(_recipeRestored);
      widget.restoredRecipe?.addListener(_recipeRestored);
    }
    if (oldWidget.workspaceSession != widget.workspaceSession ||
        oldWidget.service != widget.service) {
      _revision++;
      _invalidateDetails();
      _loading = false;
      _cancelled = false;
      _canRetry = false;
      _saving = null;
      _result = null;
      _resultInventory = null;
      _resultRequested = null;
      _showResultCount = true;
      _dailyQuota = null;
      _saved.clear();
      _origins.clear();
      _message = null;
      _restoreResult();
      unawaited(_refreshQuota());
    } else if (widget.canonical) {
      _reconcileRestoredBookmarks();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        for (final view in _inventoryViews.toList()) {
          view.value = widget.ingredients;
        }
      });
    } else if (_result case final result? when !_matchesInventory(result)) {
      _revision++;
      _invalidateDetails();
      _result = null;
      _message = _inventoryChanged;
    }
  }

  @override
  void dispose() {
    _bookmarkEpoch++;
    widget.archivedRecipe?.removeListener(_recipeArchived);
    widget.restoredRecipe?.removeListener(_recipeRestored);
    widget.workspaceSession?.removeListener(_reconcileRestoredBookmarks);
    widget.workspaceSession?.removeListener(_quotaAuthorityChanged);
    _revision++;
    _invalidateDetails();
    super.dispose();
  }

  Future<void> _generate() async {
    if (_loading || !_canGenerate) return;
    final revision = ++_revision;
    final session = widget.workspaceSession;
    final service = widget.service;
    if (session == null ||
        !session.isActive ||
        !identical(service.currentSession(), session)) {
      return;
    }
    final authorityRevision = session.authorityRevision;
    const requested = 1;
    final cached = _chooseCachedResult(session, requested);
    final previousTitles = _result == null
        ? const <String>{}
        : _recipeTitles(_result!);
    _invalidateDetails();
    setState(() {
      _loading = true;
      _cancelled = false;
      _canRetry = false;
      _message = null;
      _showResultCount = false;
    });
    try {
      final result =
          cached ??
          await service.generate(
            maxRecipes: requested,
            locale: widget.canonical ? _recipeLocale : null,
          );
      if (!mounted ||
          revision != _revision ||
          _cancelled ||
          session.authorityRevision != authorityRevision ||
          !session.isActive ||
          !identical(widget.service.currentSession(), session)) {
        return;
      }
      setState(() {
        if (widget.canonical &&
            result.recipes.isEmpty &&
            _result?.recipes.isNotEmpty == true) {
          _message = Localizations.localeOf(context).languageCode == 'ms'
              ? 'Tiada cadangan baharu. Resipi sebelumnya masih tersedia.'
              : 'No new suggestions. Previous recipes are still available.';
          return;
        }
        if (widget.canonical || _matchesInventory(result)) {
          final previous = _result;
          if (widget.canonical &&
              previous != null &&
              !result.isDemo &&
              !previous.isDemo &&
              result.recipes.isNotEmpty) {
            final titles = <String>{};
            final incoming = [
              for (final recipe in result.recipes)
                if (cached != null ||
                    !previousTitles.contains(
                      DiscoverRecipePhotoCatalog.normalize(recipe.title),
                    ))
                  recipe,
            ];
            final recipes = [
              for (final recipe in [...incoming, ...previous.recipes])
                if (titles.add(
                  DiscoverRecipePhotoCatalog.normalize(recipe.title),
                ))
                  recipe,
            ].take(_candidateLimit).toList(growable: false);
            for (final recipe in previous.recipes) {
              if (recipes.contains(recipe)) {
                _origins.putIfAbsent(
                  recipe,
                  () => (
                    ticketId: previous.ticketId,
                    provider: previous.provider,
                  ),
                );
              }
            }
            for (final recipe in incoming) {
              if (recipes.contains(recipe)) {
                _origins[recipe] = (
                  ticketId: result.ticketId,
                  provider: result.provider,
                );
              }
            }
            _origins.removeWhere((recipe, _) => !recipes.contains(recipe));
            _saved.removeWhere((recipe, _) => !recipes.contains(recipe));
            _result = SecureAiResult(
              result.ticketId,
              List.unmodifiable(recipes),
              result.eligibleCount,
              result.usedCount,
              result.isDemo,
              requested: result.requested,
              provider: result.provider,
            );
          } else {
            _origins.clear();
            _saved.clear();
            _result = result;
          }
          _showResultCount = true;
          if (widget.canonical) {
            final stock = widget.ingredients;
            _resultInventory = stock == null ? null : Map.unmodifiable(stock);
            _resultRequested = result.requested;
            _lookupRestoredBookmarks = false;
            _restoredFromDisk = false;
            _restoredFromCache = cached != null;
            _rememberCandidate(session, result);
            _rememberResult();
            if (cached == null) {
              unawaited(
                widget.service.cacheSuccessfulResult(
                  session,
                  result,
                  result.requested,
                  locale: _recipeLocale,
                ),
              );
              final titles = _recipeTitles(result);
              if (result.requested != requested) {
                _message = Localizations.localeOf(context).languageCode == 'ms'
                    ? 'Resipi terdahulu dipulihkan.'
                    : 'Previous recipes restored.';
              } else if (!result.isDemo &&
                  (titles.length < result.requested ||
                      (titles.isNotEmpty &&
                          titles.every(previousTitles.contains)))) {
                _message = Localizations.localeOf(context).languageCode == 'ms'
                    ? 'Bilangan resipi tersedia terhad.'
                    : 'Fewer recipes available.';
              }
            }
          }
        } else {
          _message = _inventoryChanged;
        }
      });
      if (widget.canonical && result.recipes.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || revision != _revision) return;
          final anchor = _resultsAnchor.currentContext;
          if (anchor != null) {
            Scrollable.ensureVisible(
              anchor,
              duration: MediaQuery.disableAnimationsOf(anchor)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
            );
          }
        });
      }
    } on SecureAiException catch (error) {
      if (!mounted ||
          revision != _revision ||
          _cancelled ||
          session.authorityRevision != authorityRevision ||
          !session.isActive ||
          !identical(widget.service.currentSession(), session)) {
        return;
      }
      setState(() {
        final ms = Localizations.localeOf(context).languageCode == 'ms';
        _canRetry = switch (error.failure) {
          SecureAiFailure.unavailable ||
          SecureAiFailure.invalidResponse ||
          SecureAiFailure.providerRejected => true,
          _ => false,
        };
        _message = switch (error.failure) {
          SecureAiFailure.signInRequired =>
            ms
                ? 'Log masuk semula untuk menggunakan cadangan AI.'
                : 'Sign in again to use AI suggestions.',
          SecureAiFailure.emailUnverified =>
            ms
                ? 'Sahkan e-mel sebelum meminta cadangan AI.'
                : 'Verify your email before requesting AI suggestions.',
          SecureAiFailure.accountDisabled =>
            ms
                ? 'Akses AI tidak tersedia untuk akaun ini.'
                : 'AI access is unavailable for this account.',
          SecureAiFailure.ticketExpired =>
            ms
                ? 'Tiket AI ini telah tamat tempoh. Tiada penggantian automatik dibuat.'
                : 'This AI ticket expired. No automatic replacement was issued.',
          SecureAiFailure.replayed =>
            ms
                ? 'Resipi tidak tersedia. Cuba lagi nanti.'
                : 'Unable to retrieve recipes. Please try again later.',
          SecureAiFailure.invalidRequest =>
            ms
                ? 'Permintaan AI tidak sah. Tiada percubaan semula automatik.'
                : 'The AI request is invalid. No automatic retry was made.',
          SecureAiFailure.workspaceBusy =>
            ms
                ? 'AI ruang kerja sedang sibuk atau dijeda. Inventori masih tersedia.'
                : 'Workspace AI is busy or paused. Inventory remains available.',
          SecureAiFailure.outcomeUnknown =>
            ms
                ? 'Hasil permintaan AI belum diketahui. Tiada percubaan semula automatik.'
                : 'AI request outcome is unknown. No automatic retry was made.',
          SecureAiFailure.inventoryLimit =>
            ms
                ? 'AI menyokong sehingga 100 rekod inventori. Inventori masih tersedia.'
                : 'AI supports up to 100 inventory records. Inventory remains available.',
          SecureAiFailure.quota =>
            ms
                ? 'Had permintaan AI dicapai. Inventori masih tersedia.'
                : 'AI request limit reached. Inventory remains available.',
          SecureAiFailure.timeout =>
            ms
                ? 'Respons AI tamat masa. Tiada percubaan semula automatik.'
                : 'AI response timed out. No automatic retry was made.',
          SecureAiFailure.providerAttemptsExhausted =>
            ms
                ? 'Had percubaan AI penyedia dicapai. Cuba semula kemudian.'
                : 'The AI provider attempt limit was reached. Try again later.',
          SecureAiFailure.quotaTransition =>
            ms
                ? 'Kuota AI sedang beralih. Cuba semula selepas waktu tetapan semula yang dipaparkan.'
                : 'AI quota is transitioning. Try again after the displayed reset time.',
          SecureAiFailure.providerRateLimited =>
            ms
                ? 'Penyedia AI sedang mengehadkan permintaan. Cuba lagi kemudian.'
                : 'The AI provider is rate limiting requests. Try again later.',
          SecureAiFailure.validationRejected =>
            ms
                ? 'Resipi yang dijana gagal semakan bahan atau kaedah memasak.'
                : 'The generated recipe failed ingredient or cooking method validation.',
          SecureAiFailure.providerRejected =>
            ms
                ? 'Permintaan resipi ditolak oleh penyedia AI.'
                : 'The AI provider declined the recipe request.',
          SecureAiFailure.workspaceChanged || SecureAiFailure.denied =>
            ms
                ? 'Akses ruang kerja telah berubah. Buka semula cadangan.'
                : 'Workspace access changed. Reopen suggestions.',
          SecureAiFailure.invalidResponse =>
            _result?.recipes.isNotEmpty == true
                ? (ms
                      ? 'Respons AI tidak sah. Resipi sebelumnya masih dipaparkan.'
                      : 'AI returned an invalid response. Previous recipes are still shown.')
                : (ms
                      ? 'AI mengembalikan respons yang tidak sah.'
                      : 'AI returned an invalid response.'),
          _ =>
            ms
                ? 'Cadangan AI tidak tersedia. Inventori masih tersedia.'
                : 'AI suggestions are unavailable. Inventory remains available.',
        };
      });
    } finally {
      if (mounted && revision == _revision) {
        setState(() => _loading = false);
      }
      if (mounted &&
          identical(widget.workspaceSession, session) &&
          identical(widget.service, service)) {
        unawaited(_refreshQuota());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final active =
        (widget.workspaceSession?.isActive ?? false) &&
        identical(widget.service.currentSession(), widget.workspaceSession);
    final session = widget.workspaceSession;
    final canRead =
        active ||
        (widget.canonical &&
            session != null &&
            widget.service.canReadCached(session));
    if (!canRead) _invalidateDetails();
    final hasRecipes = _result?.recipes.isNotEmpty == true;
    final compactStatus = Theme.of(context).textTheme.bodySmall;
    final quota = active ? _dailyQuota : null;
    final loadingLabel = ms
        ? 'Cadangan sedang dimuatkan…'
        : 'Loading suggestions…';
    final changed =
        _result != null &&
        (widget.canonical
            ? _inventoryHasChanged(_result!)
            : !_matchesInventory(_result!));
    final generation = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.canonical)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 32,
                height: 32,
                child: Image.asset(
                  Theme.of(context).brightness == Brightness.dark
                      ? 'assets/images/brand/symbol-dark.png'
                      : 'assets/images/brand/symbol-light.png',
                  key: const ValueKey('discover-brand-symbol'),
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ms ? 'Apa yang boleh dimasak?' : 'What can you make?',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.service.available
                          ? (ms
                                ? 'Cari resipi menggunakan bahan yang tersedia.'
                                : 'Find recipes using your available ingredients.')
                          : (ms
                                ? 'Cadangan resipi tidak tersedia.'
                                : 'Recipe suggestions are unavailable.'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          )
        else ...[
          Text(
            widget.ingredients == null
                ? 'Recipes for your café'
                : ms
                ? 'Apa yang boleh dimasak?'
                : 'What can you make?',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontSize: 16),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            widget.service.isDemo
                ? 'Mock demo only. No AI provider is called.'
                : widget.service.available
                ? widget.canonical
                      ? (ms
                            ? 'Cari resipi menggunakan bahan yang tersedia.'
                            : 'Find recipes using your available ingredients.')
                      : 'Discover recipes using ingredients available in your inventory.'
                : 'AI suggestions are unavailable until secure service integration is approved.',
          ),
        ],
        SizedBox(height: widget.canonical ? 8 : AppSpacing.md),
        if (widget.canonical)
          Align(
            alignment: Alignment.center,
            child: ConstrainedBox(
              constraints: const BoxConstraints(),
              child: FractionallySizedBox(
                widthFactor: 0.9,
                child: FilledButton(
                  key: const ValueKey('discover-generate-recipes'),
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        Theme.of(context).brightness == Brightness.light
                        ? AppBrandColors.cinnamon
                        : null,
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.sm,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.control),
                    ),
                  ),
                  onPressed:
                      active &&
                          widget.service.available &&
                          !_loading &&
                          _canGenerate
                      ? _generate
                      : null,
                  child: Text(
                    ms ? 'Jana Resipi' : 'Generate Recipe',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          )
        else
          FilledButton(
            onPressed:
                active && widget.service.available && !_loading && _canGenerate
                ? _generate
                : null,
            child: Text(
              _loading
                  ? 'Loading suggestions…'
                  : ms
                  ? 'Jana Resipi'
                  : 'Generate Recipes',
            ),
          ),
        if (quota != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            ms
                ? 'Kuota AI ruang kerja: Baki ${quota.remaining}/${quota.dailyLimit}'
                : 'Workspace AI quota: ${quota.remaining}/${quota.dailyLimit} remaining',
            textAlign: TextAlign.center,
            style: compactStatus,
          ),
          if (quota.resetAt case final resetAt?)
            Builder(
              builder: (context) {
                final local = resetAt.toLocal();
                final labels = MaterialLocalizations.of(context);
                final date = labels.formatMediumDate(local);
                final time = labels.formatTimeOfDay(
                  TimeOfDay.fromDateTime(local),
                  alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(
                    context,
                  ),
                );
                return Text(
                  ms
                      ? 'Kuota ditetapkan semula: $date, $time'
                      : 'Quota resets: $date, $time',
                  textAlign: TextAlign.center,
                  style: compactStatus,
                );
              },
            ),
        ],
      ],
    );

    final panel = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.canonical)
          KeyedSubtree(
            key: const ValueKey('discover-generation-panel'),
            child: generation,
          )
        else
          generation,
        if (widget.canonical && widget.restockSection != null) ...[
          const Divider(height: 17),
          widget.restockSection!,
          const Divider(height: 17),
        ],
        if (widget.resultsHeading case final heading?)
          KeyedSubtree(key: _resultsAnchor, child: heading),
        if (widget.canonical &&
            widget.resultsHeading != null &&
            active &&
            widget.service.available &&
            widget.ingredients != null &&
            !_loading &&
            _message == null &&
            _result == null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Theme.of(context).colorScheme.surfaceContainerLow
                  : const Color(0xFFFCFBFA),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Theme.of(context).colorScheme.outlineVariant
                    : const Color(0xFFE7E1DB),
              ),
            ),
            child: Column(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Theme.of(context).colorScheme.primaryContainer,
                  ),
                  child: Icon(
                    Icons.restaurant_menu_outlined,
                    size: 24,
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  ms ? 'Belum ada resipi' : 'No recipes yet',
                  textAlign: TextAlign.center,
                  style: compactStatus?.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  ms
                      ? 'Jana resipi untuk bermula.'
                      : 'Generate a recipe to get started.',
                  textAlign: TextAlign.center,
                  style: compactStatus?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        if (_loading && !widget.canonical)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (widget.canonical && canRead && _loading && !_cancelled) ...[
          Semantics(
            liveRegion: hasRecipes,
            excludeSemantics: !hasRecipes,
            child: Text(loadingLabel, style: compactStatus),
          ),
          if (!hasRecipes) _DiscoverLoadingRows(label: loadingLabel, count: 1),
          TextButton(
            onPressed: () => setState(() {
              _cancelled = true;
              _message = ms
                  ? 'Paparan hasil dibatalkan. Permintaan mungkin masih selesai.'
                  : 'Results cancelled. The request may still finish.';
            }),
            child: Text(ms ? 'Batal' : 'Cancel'),
          ),
        ],
        if (widget.canonical && canRead && !active)
          Text(
            hasRecipes
                ? (ms
                      ? 'Luar talian · resipi tersimpan sementara'
                      : 'Offline · cached recipes')
                : (ms ? 'Luar talian' : 'Offline'),
            style: compactStatus,
          )
        else if (widget.canonical && active && hasRecipes && _restoredFromCache)
          Text(
            ms ? 'Resipi daripada cache' : 'Cached recipes',
            style: compactStatus,
          ),
        if (widget.canonical && changed && canRead)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              ms
                  ? 'Inventori berubah. Ketersediaan bahan dikemas kini.'
                  : 'Inventory changed. Ingredient availability updated.',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(fontSize: 11),
            ),
          ),
        if (_message != null)
          Semantics(
            liveRegion: true,
            child: widget.canonical
                ? Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text(
                      _message!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  )
                : Text(_message!),
          ),
        if (widget.canonical &&
            _canRetry &&
            active &&
            widget.service.available &&
            !_loading &&
            _canGenerate)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: _generate,
              child: Text(ms ? 'Cuba lagi' : 'Retry'),
            ),
          ),
        if (canRead &&
            _result != null &&
            (widget.canonical || !changed) &&
            !(widget.canonical && !hasRecipes && _loading && !_cancelled)) ...[
          if (widget.canonical &&
              !_result!.isDemo &&
              widget.resultsHeading == null)
            Padding(
              key: _resultsAnchor,
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                ms ? 'Cadangan AI' : 'AI Suggestions',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else if (widget.resultsHeading == null)
            Text(
              _result!.isDemo
                  ? 'Demo suggestions — sample data'
                  : 'AI suggestions',
              key: _resultsAnchor,
            ),
          if (_result!.recipes.isEmpty)
            Text(
              ms
                  ? 'Tiada cadangan untuk inventori yang layak.'
                  : 'No suggestions for eligible inventory.',
              style: widget.canonical ? compactStatus : null,
            )
          else if (widget.canonical &&
              _showResultCount &&
              _resultRequested != null &&
              _result!.recipes.length < _resultRequested!)
            Text(
              ms
                  ? '${_result!.recipes.length} daripada $_resultRequested resipi tersedia.'
                  : '${_result!.recipes.length} of $_resultRequested requested recipes available.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          if (widget.canonical && !_result!.isDemo)
            for (final recipe in _result!.recipes) ...[
              const SizedBox(height: AppSpacing.xs),
              Builder(
                builder: (context) {
                  final theme = Theme.of(context);
                  final colors = theme.colorScheme;
                  final availability = previewRecipeAvailability(
                    _content(recipe),
                    widget.ingredients,
                    DateTime.now(),
                  );
                  final unresolvedNames = [
                    for (final entry
                        in availability.declaredIngredients.entries)
                      if (entry.value != RecipeAvailability.available)
                        entry.key,
                  ];
                  final ready =
                      availability.issues.isEmpty && unresolvedNames.isEmpty;
                  final nearExpiry = availability.nearExpiry;

                  final previewItems = recipe.ingredients
                      .take(2)
                      .map(
                        (ingredient) => widget.ingredients?[ingredient.itemId],
                      )
                      .toList();
                  final remaining = recipe.ingredients.length - 2;

                  final dark = theme.brightness == Brightness.dark;

                  final statusColor = ready && !nearExpiry
                      ? (dark
                            ? const Color(0xFF86C99A)
                            : const Color(0xFF287744))
                      : (dark
                            ? const Color(0xFFF0C078)
                            : const Color(0xFF956118));

                  final missingCount = unresolvedNames.length;
                  final issues = availability.issues;
                  final status = issues.contains(RecipeAvailability.unknown)
                      ? (ms
                            ? 'Inventori tidak tersedia'
                            : 'Inventory unavailable')
                      : issues.contains(RecipeAvailability.expired)
                      ? (ms ? 'Bahan telah luput' : 'Expired ingredients')
                      : issues.contains(RecipeAvailability.unsupported)
                      ? (ms
                            ? 'Semak kuantiti bahan'
                            : 'Check ingredient quantities')
                      : issues.contains(RecipeAvailability.insufficient)
                      ? (ms ? 'Stok tidak mencukupi' : 'Insufficient stock')
                      : missingCount > 0
                      ? (ms
                            ? '$missingCount bahan tiada'
                            : missingCount == 1
                            ? '1 missing ingredient'
                            : '$missingCount missing ingredients')
                      : !ready
                      ? (ms ? 'Stok tiada' : 'Ingredient unavailable')
                      : nearExpiry
                      ? (ms ? 'Bahan hampir luput' : 'Use before expiry')
                      : (ms ? 'Sedia untuk dimasak' : 'Ready to make');

                  return Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.control),
                      onTap: () => _openRecipe(recipe),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 80),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              DiscoverRecipeThumbnail(
                                title:
                                    DiscoverRecipePhotoCatalog.titleWithVerifiedIngredients(
                                      recipe.title,
                                      [
                                        for (final ingredient
                                            in recipe.ingredients)
                                          if (widget.ingredients?[ingredient
                                                  .itemId]
                                              case final item?
                                              when item.id ==
                                                      ingredient.itemId &&
                                                  !item.isArchived)
                                            item.name,
                                        for (final ingredient
                                            in recipe.missingIngredients)
                                          ingredient.name,
                                      ],
                                    ),
                                ms: ms,
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      recipeTitleForDisplay(
                                        recipe.title,
                                        ms ? 'ms' : 'en',
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                            height: 1.35,
                                          ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      status,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            fontSize: 12,
                                            color: statusColor,
                                            fontWeight: FontWeight.w500,
                                          ),
                                    ),
                                    if (previewItems.isNotEmpty ||
                                        unresolvedNames.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      CatalogIngredientLabels(
                                        items: previewItems,
                                        builder: (label) {
                                          final names = previewItems
                                              .map(
                                                (item) => item == null
                                                    ? (ms
                                                          ? 'Bahan'
                                                          : 'Ingredient')
                                                    : label(item),
                                              )
                                              .join(', ');
                                          final preview =
                                              unresolvedNames.isNotEmpty
                                              ? unresolvedNames.join(', ')
                                              : remaining > 0
                                              ? '$names +$remaining ${ms ? 'lagi' : 'more'}'
                                              : names;
                                          return Text(
                                            preview,
                                            key: const ValueKey(
                                              'discover-generated-recipe-preview',
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  fontSize: 12,
                                                  color:
                                                      colors.onSurfaceVariant,
                                                ),
                                          );
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              if (widget.savedRecipes?.canMutate == true)
                                IconButton(
                                  key: ValueKey(
                                    'discover-quick-save-${recipe.title}',
                                  ),
                                  tooltip: _saved.containsKey(recipe)
                                      ? (ms ? 'Disimpan' : 'Saved')
                                      : (ms ? 'Simpan Resipi' : 'Save Recipe'),
                                  visualDensity: VisualDensity.standard,
                                  iconSize: 22,
                                  onPressed:
                                      widget.workspaceSession?.isActive ==
                                              true &&
                                          !_loading &&
                                          _saving == null
                                      ? () => _saved.containsKey(recipe)
                                            ? _removeBookmark(recipe)
                                            : _save(recipe)
                                      : null,
                                  icon: identical(_saving, recipe)
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : Icon(
                                          _saved.containsKey(recipe)
                                              ? Icons.bookmark_rounded
                                              : Icons.bookmark_border_rounded,
                                          color: _saved.containsKey(recipe)
                                              ? Theme.of(
                                                  context,
                                                ).colorScheme.primary
                                              : Theme.of(
                                                  context,
                                                ).colorScheme.onSurfaceVariant,
                                        ),
                                )
                              else
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: colors.onSurfaceVariant,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const Divider(height: 1, thickness: 0.5),
            ]
          else
            for (final recipe in _result!.recipes) ...[
              const SizedBox(height: AppSpacing.md),
              const Divider(),
              const SizedBox(height: AppSpacing.sm),
              Text(
                recipe.title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (widget.canonical)
                Text(
                  previewRecipeAvailability(
                        _content(recipe),
                        widget.ingredients,
                        DateTime.now(),
                      ).issues.isEmpty
                      ? (ms ? 'Sedia untuk dimasak' : 'Ready to make')
                      : (ms ? 'Semak bahan' : 'Check ingredients'),
                ),
              if (widget.canonical &&
                  previewRecipeAvailability(
                    _content(recipe),
                    widget.ingredients,
                    DateTime.now(),
                  ).nearExpiry)
                Text(
                  ms
                      ? 'Menggunakan bahan yang hampir luput'
                      : 'Uses ingredients nearing expiry',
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
                  onPressed: _saving == null && !_saved.containsKey(recipe)
                      ? () => _save(recipe)
                      : null,
                  child: Text(
                    identical(_saving, recipe)
                        ? 'Saving…'
                        : _saved.containsKey(recipe)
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
    );
    if (widget.canonical) return panel;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: panel,
      ),
    );
  }
}
