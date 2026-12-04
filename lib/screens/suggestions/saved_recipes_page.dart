import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../widgets/loading_skeleton.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/saved_recipe.dart';
import '../../models/inventory_item.dart';
import '../../logic/inventory_expiry_policy.dart';
import '../../repositories/workspace_inventory_repository.dart';
import '../../repositories/workspace_saved_recipe_repository.dart'
    hide SavedRecipesPage;

const _expired = 'Workspace access changed. Reopen Saved Recipes.';

String _localDate(BuildContext context, Object? value) {
  final date = value is String ? DateTime.tryParse(value)?.toLocal() : null;
  if (date == null) return 'Unavailable';
  final locale = MaterialLocalizations.of(context);
  return '${locale.formatShortDate(date)} '
      '${locale.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
}

/// The workspace session owns the repository and its lifetime.
class SavedRecipesPage extends StatefulWidget {
  final WorkspaceSavedRecipeRepository repository;
  final WorkspaceInventoryRepository? inventoryRepository;
  const SavedRecipesPage({
    super.key,
    required this.repository,
    this.inventoryRepository,
  });
  @override
  State<SavedRecipesPage> createState() => _SavedRecipesPageState();
}

abstract class _ReadState<W extends StatefulWidget> extends State<W> {
  WorkspaceSavedRecipeRepository get repository;
  WorkspaceSavedRecipeRepository? captured;
  SavedRecipeSession? session;
  StreamSubscription<void>? _subscription;
  int revision = 0, binding = 0;
  bool expired = false;
  void clearData();
  bool get current {
    try {
      return mounted &&
          !expired &&
          identical(captured, repository) &&
          session?.validForCachedRead == true &&
          session!.matches(repository.currentSession());
    } catch (_) {
      return false;
    }
  }

  void refresh() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  void invalidate({bool notify = true}) {
    expired = true;
    revision++;
    clearData();
    if (notify) refresh();
  }

  bool ensureCurrent() {
    if (current) return true;
    invalidate();
    return false;
  }

  void bind() {
    unawaited(_subscription?.cancel());
    final epoch = ++binding;
    revision++;
    expired = false;
    clearData();
    captured = repository;
    try {
      session = repository.currentSession();
    } catch (_) {
      session = null;
    }
    _subscription = repository.sessionChanges.listen(
      (_) {
        if (binding == epoch && mounted) invalidate();
      },
      onError: (Object _) {
        if (binding == epoch && mounted) invalidate();
      },
      onDone: () {
        if (binding == epoch && mounted) invalidate();
      },
    );
    if (!current) expired = true;
  }

  bool accepts(int requestRevision) => current && requestRevision == revision;
  bool rejectAccess(Object error) {
    if (!current ||
        (error is SavedRecipeException &&
            [
              SavedRecipeFailure.session,
              SavedRecipeFailure.permission,
              SavedRecipeFailure.stale,
            ].contains(error.failure))) {
      invalidate();
      return true;
    }
    return false;
  }

  @override
  void dispose() {
    binding++;
    invalidate(notify: false);
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}

class _SavedRecipesPageState extends _ReadState<SavedRecipesPage> {
  @override
  WorkspaceSavedRecipeRepository get repository => widget.repository;
  String _mode = 'active';
  List<SavedRecipeSummary> _items = [];
  SessionSavedRecipeCursor? _cursor;
  bool _loading = false;
  bool _pending = false;
  bool _retryMore = false;
  String? _error;
  final _details = <ValueNotifier<bool>>{};
  void _closeDetails() {
    for (final signal in _details.toList()) {
      void close() {
        if (_details.contains(signal)) signal.value = false;
      }

      if (SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks) {
        WidgetsBinding.instance.addPostFrameCallback((_) => close());
      } else {
        close();
      }
    }
  }

  @override
  void clearData() {
    _items = [];
    _pending = false;
    _cursor = null;
    _loading = false;
    _error = null;
    _closeDetails();
  }

  @override
  void initState() {
    super.initState();
    bind();
    _load();
  }

  @override
  void didUpdateWidget(covariant SavedRecipesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.repository, repository)) {
      invalidate(notify: false);
      bind();
      _mode = 'active';
      _load();
    }
  }

  Future<void> _load({bool more = false}) async {
    if (!ensureCurrent() || _loading || (more && _cursor == null)) return;
    final source = repository, mode = _mode, cursor = more ? _cursor : null;
    final requestRevision = ++revision;
    _loading = true;
    _error = null;
    refresh();
    try {
      if (!more && source.canMutate) {
        try {
          final pending = await source.recoverPending();
          if (!accepts(requestRevision)) return;
          _pending = pending;
        } catch (error) {
          if (!accepts(requestRevision) || rejectAccess(error)) return;
          // Recovery remains available even when a receipt cannot be observed.
          _pending = true;
        }
        if (!accepts(requestRevision)) return;
      }
      final page = await source.list(mode: mode, limit: 20, cursor: cursor);
      if (!accepts(requestRevision) ||
          !identical(source, repository) ||
          mode != _mode) {
        return;
      }
      _items = more ? [..._items, ...page.items] : page.items;
      _cursor = page.nextCursor;
      _loading = false;
      refresh();
    } catch (error) {
      if (!mounted || requestRevision != revision) return;
      if (rejectAccess(error)) return;
      _loading = false;
      _retryMore = more;
      _error = 'Saved recipes could not be loaded. Please try again.';
      refresh();
    }
  }

  void _filter(String mode) {
    if (!ensureCurrent() || mode == _mode) return;
    revision++;
    clearData();
    _mode = mode;
    _load();
  }

  Future<void> _open(SavedRecipeSummary item) async {
    if (!ensureCurrent() || !_items.contains(item) || _details.isNotEmpty) {
      return;
    }
    final source = repository, epoch = binding, mode = _mode;
    bool parentCurrent() =>
        current &&
        binding == epoch &&
        identical(source, repository) &&
        mode == _mode;
    final access = ValueNotifier(true);
    _details.add(access);
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => _SavedRecipeDetailsPage(
            repository: source,
            recipeId: item.recipeId,
            inventoryRepository: widget.inventoryRepository,
            access: access,
            parentCurrent: parentCurrent,
            onChanged: () {
              if (parentCurrent()) _load();
            },
          ),
        ),
      );
    } finally {
      _details.remove(access);
      access.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Theme.of(context).colorScheme.surface,
    appBar: AppBar(title: const Text('Saved Recipes')),
    body: !current
        ? const _Message(_expired)
        : Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  const Text('Shared workspace library'),
                  if (_pending) ...[
                    Semantics(
                      liveRegion: true,
                      child: const Text(
                        'A recipe change is awaiting confirmation.',
                      ),
                    ),
                    OutlinedButton(
                      onPressed: _loading ? null : () => _load(),
                      child: const Text('Check confirmation'),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final mode in ['active', 'archived', 'all'])
                        ChoiceChip(
                          key: ValueKey('saved-filter-$mode'),
                          label: Text(
                            '${mode[0].toUpperCase()}${mode.substring(1)}',
                          ),
                          selected: mode == _mode,
                          selectedColor: Theme.of(context).colorScheme.primary,
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerHighest,
                          checkmarkColor: Theme.of(
                            context,
                          ).colorScheme.onPrimary,
                          labelStyle: TextStyle(
                            color: mode == _mode
                                ? Theme.of(context).colorScheme.onPrimary
                                : Theme.of(context).colorScheme.onSurface,
                          ),
                          onSelected: (_) => _filter(mode),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_loading && _items.isEmpty)
                    const LoadingSkeleton(
                      key: ValueKey('saved-recipes-loading'),
                      label: 'Loading saved recipes',
                      child: SkeletonRows(count: 3, rowHeight: 100),
                    )
                  else if (_items.isEmpty && _error == null)
                    _Message(switch (_mode) {
                      'active' => 'No active saved recipes.',
                      'archived' => 'No archived saved recipes.',
                      _ => 'No saved recipes yet.',
                    }),
                  for (final item in _items)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            Text(item.isArchived ? 'Archived' : 'Active'),
                            _Provenance(item.provenance),
                            Text(
                              'Updated: ${_localDate(context, item.updatedAt)}',
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton(
                              onPressed: () => _open(item),
                              child: Text(
                                'View recipe: ${item.title}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_error != null) ...[
                    Semantics(liveRegion: true, child: Text(_error!)),
                    OutlinedButton(
                      key: const ValueKey('saved-read-retry'),
                      onPressed: _loading
                          ? null
                          : () => _load(more: _retryMore),
                      child: const Text('Retry'),
                    ),
                  ],
                  if (_loading && _items.isNotEmpty)
                    const _Loading('Loading more recipes…')
                  else if (_cursor != null && _error == null)
                    OutlinedButton(
                      key: const ValueKey('saved-load-more'),
                      onPressed: () => _load(more: true),
                      child: const Text('Load more'),
                    ),
                ],
              ),
            ),
          ),
  );
}

class _SavedRecipeDetailsPage extends StatefulWidget {
  final VoidCallback onChanged;
  final WorkspaceSavedRecipeRepository repository;
  final String recipeId;
  final WorkspaceInventoryRepository? inventoryRepository;
  final ValueNotifier<bool> access;
  final bool Function() parentCurrent;
  const _SavedRecipeDetailsPage({
    required this.repository,
    required this.recipeId,
    this.inventoryRepository,
    required this.access,
    required this.parentCurrent,
    required this.onChanged,
  });
  @override
  State<_SavedRecipeDetailsPage> createState() => _SavedRecipeDetailsState();
}

class _SavedRecipeDetailsState extends _ReadState<_SavedRecipeDetailsPage> {
  bool _changing = false;
  Map<String, InventoryItem>? _currentInventory;

  Widget _ingredientRow(SavedRecipeIngredient ingredient) {
    final item = _currentInventory?[ingredient.itemId];
    final available =
        item != null &&
        !item.isArchived &&
        item.unit == ingredient.unit &&
        item.quantity >= ingredient.quantity &&
        !InventoryExpiryPolicy.isExpired(item.expiryDate);

    final status = _currentInventory == null
        ? 'Current availability not confirmed'
        : available
        ? 'Available when checked'
        : 'Review inventory before use';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${ingredient.quantity} ${ingredient.unit} '
            '\u00b7 ${item?.name ?? 'Ingredient unavailable'}',
          ),
          Text(status, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }

  Future<void> _change(SavedRecipe item) async {
    if (_changing || !ensureCurrent() || !session!.workspace.isOwner) return;
    final epoch = revision;
    setState(() {
      _changing = true;
      _error = null;
    });
    try {
      await repository.lifecycle(
        SavedRecipeLifecycleIntent(
          expectedCafeId: item.cafeId,
          expectedMembershipGeneration: session!.workspace.membershipGeneration,
          idempotencyKey: newSavedRecipeKey(),
          recipeId: item.recipeId,
          expectedVersion: item.version,
          action: item.isArchived ? 'restore' : 'archive',
        ),
      );
      if (!accepts(epoch)) return;
      widget.onChanged();
      await _load();
    } catch (e) {
      if (!accepts(epoch) || rejectAccess(e)) return;
      _error = e is SavedRecipeException && e.outcomeUnknown
          ? 'Confirmation pending. Reopen Saved Recipes to check.'
          : 'Change failed. Reopen the recipe to refresh its version.';
    } finally {
      if (mounted) setState(() => _changing = false);
    }
  }

  @override
  WorkspaceSavedRecipeRepository get repository => widget.repository;
  @override
  bool get current =>
      super.current && widget.access.value && widget.parentCurrent();
  SavedRecipe? _item;
  bool _loading = false;
  String? _error;
  @override
  void clearData() {
    _item = null;
    _currentInventory = null;
    _loading = false;
    _error = null;
  }

  void _parentChanged() {
    if (!widget.access.value) invalidate();
  }

  @override
  void initState() {
    super.initState();
    widget.access.addListener(_parentChanged);
    bind();
    _load();
  }

  @override
  void dispose() {
    widget.access.removeListener(_parentChanged);
    super.dispose();
  }

  Future<void> _load() async {
    if (!ensureCurrent() || _loading) return;
    final requestRevision = ++revision;
    _loading = true;
    _error = null;
    refresh();
    try {
      final item = await repository.get(widget.recipeId);
      if (!accepts(requestRevision)) return;

      Map<String, InventoryItem>? checkedInventory;
      final inventory = widget.inventoryRepository;

      if (inventory != null &&
          identical(inventory.session, session?.workspace) &&
          inventory.session.isActive &&
          !inventory.session.limitedOffline) {
        try {
          final items = await inventory.getItems().timeout(
            const Duration(seconds: 8),
          );
          if (accepts(requestRevision) &&
              inventory.session.isActive &&
              !inventory.session.limitedOffline) {
            checkedInventory = {for (final i in items) i.id: i};
          }
        } catch (_) {
          // Saved recipes remain readable when fresh stock cannot be checked.
        }
      }

      if (!accepts(requestRevision)) return;
      _currentInventory = checkedInventory;
      _item = item;
      _loading = false;
      refresh();
    } catch (error) {
      if (!mounted || requestRevision != revision) return;
      if (rejectAccess(error)) return;
      _loading = false;
      _error =
          error is SavedRecipeException &&
              error.failure == SavedRecipeFailure.notFound
          ? 'This saved recipe is no longer available.'
          : 'Recipe details could not be loaded. Please try again.';
      refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(title: const Text('Saved Recipe Details')),
      body: !current
          ? const _Message(_expired)
          : _loading
          ? const _Loading('Loading recipe details…')
          : item == null
          ? _Message(
              _error ?? 'Recipe details are unavailable.',
              action: OutlinedButton(
                key: const ValueKey('saved-detail-retry'),
                onPressed: _load,
                child: const Text('Retry'),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      item.recipe.title,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    Text(item.isArchived ? 'Archived' : 'Active'),
                    if (session!.workspace.isOwner && repository.canMutate)
                      OutlinedButton(
                        onPressed: _changing ? null : () => _change(item),
                        child: Text(
                          _changing
                              ? 'Updating…'
                              : item.isArchived
                              ? 'Restore'
                              : 'Archive',
                        ),
                      ),
                    if (_error != null) Text(_error!),
                    _Provenance(item.provenance),
                    const SizedBox(height: 16),
                    Text(item.recipe.whyRecommended),
                    const SizedBox(height: 16),
                    Text(
                      'Ingredients',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    for (final ingredient in item.recipe.ingredients)
                      _ingredientRow(ingredient),
                    Text(
                      'Preparation steps',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    for (var i = 0; i < item.recipe.steps.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text('${i + 1}. ${item.recipe.steps[i]}'),
                      ),
                    const Divider(),
                    Text(
                      'Updated: ${_localDate(context, item.data['updatedAt'])}',
                    ),
                    if (item.isArchived)
                      Text(
                        'Archived: ${_localDate(context, item.data['archivedAt'])}',
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _Provenance extends StatelessWidget {
  final SavedRecipeProvenance provenance;
  const _Provenance(this.provenance);

  @override
  Widget build(BuildContext context) {
    final kind = provenance.attribution.kind;
    return Text(
      kind == 'sample'
          ? 'Sample recipe'
          : kind == 'mock'
          ? 'Mock recipe'
          : 'Saved workspace recipe',
      style: Theme.of(context).textTheme.bodySmall,
    );
  }
}

class _Message extends StatelessWidget {
  final String message;
  final Widget? action;
  const _Message(this.message, {this.action});
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [Text(message), ?action],
      ),
    ),
  );
}

class _Loading extends StatelessWidget {
  final String message;
  const _Loading(this.message);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: 16),
        Text(message, textAlign: TextAlign.center),
      ],
    ),
  );
}
