import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../widgets/loading_skeleton.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/localization/recipe_title.dart';
import '../../models/saved_recipe.dart';
import '../../models/recipe_history.dart';
import '../../models/inventory_item.dart';
import '../../logic/inventory_expiry_policy.dart';
import '../../repositories/workspace_inventory_repository.dart';
import '../../repositories/workspace_saved_recipe_repository.dart'
    hide SavedRecipesPage;
import 'workspace_recipe_details.dart';
import '../../services/workspace_inventory_https_transport.dart';
import 'widgets_suggestions/discover_recipe_thumbnail.dart';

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
  final WorkspaceInventoryTransport? cookNow;
  final bool compact;
  final ValueChanged<String>? onArchived;
  final ValueChanged<String>? onRestored;
  const SavedRecipesPage({
    super.key,
    required this.repository,
    this.inventoryRepository,
    this.cookNow,
    this.compact = false,
    this.onArchived,
    this.onRestored,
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
  String _query = '';
  List<SavedRecipeSummary> _items = [];
  final _verifiedPhotoTitles = <String, String>{};
  SessionSavedRecipeCursor? _cursor;
  bool _loading = false;
  bool _pending = false;
  bool _lifecycleInFlight = false;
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
    _verifiedPhotoTitles.clear();
    _pending = false;
    _lifecycleInFlight = false;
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
    if (!ensureCurrent() ||
        _lifecycleInFlight ||
        _loading ||
        (more && _cursor == null)) {
      return;
    }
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
      if (!more) _verifiedPhotoTitles.clear();
      _cursor = page.nextCursor;
      _loading = false;
      refresh();
      unawaited(_verifyGuardedPhotos(_items, requestRevision));
    } catch (error) {
      if (!mounted || requestRevision != revision) return;
      if (rejectAccess(error)) return;
      _loading = false;
      _retryMore = more;
      _error = 'Saved recipes could not be loaded. Please try again.';
      refresh();
    }
  }

  Future<void> _verifyGuardedPhotos(
    List<SavedRecipeSummary> items,
    int requestRevision,
  ) async {
    final source = repository;
    final workspace = session?.workspace;
    final inventory = widget.inventoryRepository;
    final guarded = items
        .where(
          (item) =>
              !_verifiedPhotoTitles.containsKey(item.recipeId) &&
              DiscoverRecipePhotoCatalog.titleWithVerifiedIngredients(
                item.title,
                const [],
              ).isEmpty,
        )
        .toList();
    if (guarded.isEmpty || workspace == null) return;
    Map<String, InventoryItem> stock = const {};
    if (inventory != null &&
        identical(inventory.session, workspace) &&
        workspace.isActive &&
        !workspace.limitedOffline) {
      try {
        stock = {
          for (final item in await inventory.getItems().timeout(
            const Duration(seconds: 8),
          ))
            if (!item.isArchived) item.id: item,
        };
      } on Exception {
        // Missing ingredient evidence still uses the neutral thumbnail.
      }
    }
    for (final summary in guarded) {
      if (!accepts(requestRevision)) return;
      try {
        final item = await source.get(summary.recipeId);
        if (!accepts(requestRevision)) return;
        if (item.version != summary.version ||
            item.recipe.title != summary.title) {
          continue;
        }
        _verifiedPhotoTitles[summary.recipeId] =
            DiscoverRecipePhotoCatalog.titleWithVerifiedIngredients(
              item.recipe.title,
              [
                for (final ingredient in item.recipe.ingredients)
                  if (stock[ingredient.itemId] case final match?) match.name,
                for (final ingredient in item.recipe.missingIngredients)
                  ingredient.name,
              ],
            );
        refresh();
      } on Exception {
        // The list remains usable when a detail read fails.
      }
    }
  }

  void _filter(String mode) {
    if (!ensureCurrent() || _lifecycleInFlight || mode == _mode) return;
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
            cookNow: widget.cookNow,
            compact: widget.compact,
            access: access,
            parentCurrent: parentCurrent,
            onChanged: (archived) {
              if (parentCurrent()) {
                if (archived) {
                  widget.onArchived?.call(item.recipeId);
                } else {
                  widget.onRestored?.call(item.recipeId);
                }
              }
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

  bool get _ms => Localizations.localeOf(context).languageCode == 'ms';

  bool get _canChange =>
      current &&
      repository.canMutate &&
      !_lifecycleInFlight &&
      !_pending &&
      !_loading;

  Future<void> _remove(SavedRecipeSummary item) async {
    if (!ensureCurrent() ||
        !_canChange ||
        !_items.contains(item) ||
        item.isArchived) {
      return;
    }

    final activeSession = session!;
    final source = repository;
    final epoch = revision;
    final ownerBinding = binding;
    final ms = _ms;

    setState(() {
      _lifecycleInFlight = true;
      _error = null;
    });

    try {
      final acknowledgement = await source.lifecycle(
        SavedRecipeLifecycleIntent(
          expectedCafeId: activeSession.workspace.cafeId,
          expectedMembershipGeneration:
              activeSession.workspace.membershipGeneration,
          idempotencyKey: newSavedRecipeKey(),
          recipeId: item.recipeId,
          expectedVersion: item.version,
          action: 'archive',
        ),
      );

      if (!accepts(epoch) || !identical(source, repository)) {
        return;
      }

      if (acknowledgement.data['isArchived'] != true) {
        setState(() {
          _pending = true;
          _error = ms
              ? 'Semak status resipi sebelum mencuba lagi.'
              : 'Check recipe status before retrying.';
        });
        return;
      }

      setState(() {
        _items = _items
            .where((entry) => entry.recipeId != item.recipeId)
            .toList();
      });

      widget.onArchived?.call(item.recipeId);

      _lifecycleInFlight = false;
      await _load();

      if (!mounted ||
          !current ||
          binding != ownerBinding ||
          !identical(source, repository)) {
        return;
      }

      if (ModalRoute.of(context)?.isCurrent != true) return;
      final messenger = _notificationMessenger;
      if (messenger == null) return;
      messenger.clearSnackBars();
      messenger.removeCurrentSnackBar();

      _showRemovalNotification(
        messenger,
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          showCloseIcon: true,
          content: Text(
            ms ? 'Resipi dialih keluar.' : 'Recipe removed from saved recipes.',
          ),
          duration: const Duration(seconds: 4),
          action: acknowledgement.changed && !_pending && _error == null
              ? SnackBarAction(
                  label: ms ? 'Buat asal' : 'Undo',
                  onPressed: () => _undoRemove(
                    item,
                    acknowledgement.version,
                    ownerBinding,
                    source,
                  ),
                )
              : null,
        ),
      );
    } catch (error) {
      if (!accepts(epoch) || rejectAccess(error)) return;

      setState(() {
        _pending = error is SavedRecipeException && error.outcomeUnknown;
        _retryMore = false;
        _error = _pending
            ? (ms
                  ? 'Pengesahan belum selesai. Semak status resipi.'
                  : 'Confirmation pending. Check the result before retrying.')
            : (ms
                  ? 'Resipi tidak dapat dialih keluar.'
                  : 'Saved recipe could not be removed.');
      });
    } finally {
      if (accepts(epoch) && _lifecycleInFlight) {
        setState(() => _lifecycleInFlight = false);
      }
    }
  }

  Future<void> _undoRemove(
    SavedRecipeSummary item,
    int archivedVersion,
    int ownerBinding,
    WorkspaceSavedRecipeRepository source,
  ) async {
    if (!mounted ||
        binding != ownerBinding ||
        !identical(source, repository) ||
        !ensureCurrent()) {
      return;
    }

    final ms = _ms;

    if (!_canChange) {
      if (ModalRoute.of(context)?.isCurrent != true) return;
      final messenger = _notificationMessenger;
      if (messenger == null) return;
      messenger.clearSnackBars();
      messenger.removeCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            ms
                ? 'Resipi tidak dapat dipulihkan sekarang.'
                : 'Recipe cannot be restored right now.',
          ),
        ),
      );
      return;
    }

    final activeSession = session!;
    final epoch = revision;

    setState(() {
      _lifecycleInFlight = true;
      _error = null;
    });

    try {
      final acknowledgement = await source.lifecycle(
        SavedRecipeLifecycleIntent(
          expectedCafeId: activeSession.workspace.cafeId,
          expectedMembershipGeneration:
              activeSession.workspace.membershipGeneration,
          idempotencyKey: newSavedRecipeKey(),
          recipeId: item.recipeId,
          expectedVersion: archivedVersion,
          action: 'restore',
        ),
      );

      if (!accepts(epoch) || !identical(source, repository)) {
        return;
      }

      if (acknowledgement.data['isArchived'] != false) {
        setState(() {
          _pending = true;
          _error = ms
              ? 'Semak status resipi.'
              : 'Check recipe status before retrying.';
        });
        return;
      }

      widget.onRestored?.call(item.recipeId);
      _lifecycleInFlight = false;
      await _load();

      if (!mounted ||
          !current ||
          binding != ownerBinding ||
          !identical(source, repository)) {
        return;
      }

      if (ModalRoute.of(context)?.isCurrent != true) return;
      final messenger = _notificationMessenger;
      if (messenger == null) return;
      messenger.clearSnackBars();
      messenger.removeCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          content: Text(ms ? 'Resipi dipulihkan.' : 'Recipe restored.'),
        ),
      );
    } catch (error) {
      if (!accepts(epoch) || rejectAccess(error)) return;

      setState(() {
        _pending = error is SavedRecipeException && error.outcomeUnknown;
        _retryMore = false;
        _error = _pending
            ? (ms
                  ? 'Pengesahan belum selesai.'
                  : 'Restore confirmation pending.')
            : (ms
                  ? 'Resipi tidak dapat dipulihkan.'
                  : 'Recipe could not be restored.');
      });
    } finally {
      if (accepts(epoch) && _lifecycleInFlight) {
        setState(() => _lifecycleInFlight = false);
      }
    }
  }

  String _displayTitle(String title) =>
      recipeTitleForDisplay(title, _ms ? 'ms' : 'en');

  bool _matchesQuery(SavedRecipeSummary item) =>
      item.title.toLowerCase().contains(_query) ||
      _displayTitle(item.title).toLowerCase().contains(_query);

  Widget _compactRow(SavedRecipeSummary item) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      key: ValueKey('saved-row-${item.recipeId}'),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _open(item),
                    child: Row(
                      children: [
                        SizedBox(
                          key: ValueKey('saved-thumbnail-${item.recipeId}'),
                          width: 64,
                          height: 64,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: DiscoverRecipeThumbnail(
                              title:
                                  _verifiedPhotoTitles[item.recipeId] ??
                                  DiscoverRecipePhotoCatalog.titleWithVerifiedIngredients(
                                    item.title,
                                    const [],
                                  ),
                              ms: _ms,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _displayTitle(item.title),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  height: 1.35,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(
                                    Icons.calendar_today_outlined,
                                    size: 14,
                                    color: colors.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      _ms
                                          ? 'Disimpan pada ${MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(item.createdAt).toLocal())}'
                                          : 'Saved on ${MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(item.createdAt).toLocal())}',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            fontSize: 12,
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                key: ValueKey('saved-bookmark-${item.recipeId}'),
                tooltip: _canChange
                    ? (_ms ? 'Alih keluar resipi' : 'Unsave recipe')
                    : (_ms ? 'Resipi disimpan' : 'Saved recipe'),
                onPressed: _canChange ? () => _remove(item) : null,
                iconSize: 24,
                icon: Icon(Icons.bookmark_rounded, color: colors.primary),
              ),
            ],
          ),
        ),
        Divider(
          height: 1,
          thickness: 0.7,
          indent: 76,
          color: theme.brightness == Brightness.dark
              ? const Color(0xFF39393B)
              : const Color(0xFFE8E8EA),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ScaffoldMessenger(
    child: Builder(
      builder: (context) {
        _notificationContext = context;
        return _buildScaffold(context);
      },
    ),
  );

  BuildContext? _notificationContext;

  ScaffoldMessengerState? get _notificationMessenger {
    final target = _notificationContext;
    if (!mounted || target == null || !target.mounted) return null;
    return ScaffoldMessenger.maybeOf(target);
  }

  Timer? _removalNotificationTimer;

  @override
  void deactivate() {
    _removalNotificationTimer?.cancel();
    _removalNotificationTimer = null;
    super.deactivate();
  }

  void _showRemovalNotification(
    ScaffoldMessengerState messenger,
    SnackBar notification,
  ) {
    _removalNotificationTimer?.cancel();
    _removalNotificationTimer = null;

    final controller = messenger.showSnackBar(notification);
    final target = _notificationContext;

    if (target == null ||
        !target.mounted ||
        MediaQuery.of(target).accessibleNavigation) {
      return;
    }

    final timer = Timer(notification.duration, () {
      _removalNotificationTimer = null;

      if (!mounted || !messenger.mounted) return;
      controller.close();
    });

    _removalNotificationTimer = timer;

    unawaited(
      controller.closed.then<void>((_) {
        timer.cancel();

        if (identical(_removalNotificationTimer, timer)) {
          _removalNotificationTimer = null;
        }
      }),
    );
  }

  Widget _buildScaffold(BuildContext context) => Scaffold(
    appBar: AppBar(
      centerTitle: widget.compact ? true : null,
      title: Text(
        widget.compact && Localizations.localeOf(context).languageCode == 'ms'
            ? 'Resipi Disimpan'
            : 'Saved Recipes',
      ),
    ),
    body: !current
        ? const _Message(_expired)
        : Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: widget.compact
                    ? const EdgeInsets.fromLTRB(16, 8, 16, 20)
                    : const EdgeInsets.all(AppSpacing.lg),
                children: [
                  if (!widget.compact) const Text('Shared workspace library'),
                  if (widget.compact) ...[
                    if (session?.workspace.limitedOffline == true)
                      const Text('Offline · cached recipes'),
                    TextField(
                      key: const ValueKey('saved-recipe-search'),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search, size: 20),
                        isDense: true,
                        floatingLabelBehavior: FloatingLabelBehavior.never,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        filled: true,
                        fillColor:
                            Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFF303032)
                            : const Color(0xFFEBEBED),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        labelText:
                            Localizations.localeOf(context).languageCode == 'ms'
                            ? 'Cari resipi disimpan'
                            : 'Search saved recipes',
                      ),
                      onChanged: (value) =>
                          setState(() => _query = value.trim().toLowerCase()),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _query.isNotEmpty
                          ? (_ms
                                ? '${_items.where(_matchesQuery).length} resipi sepadan'
                                : '${_items.where(_matchesQuery).length} matching recipes')
                          : _cursor == null
                          ? (_ms
                                ? '${_items.length} resipi'
                                : '${_items.length} recipes')
                          : (_ms
                                ? '${_items.length} resipi dimuatkan'
                                : '${_items.length} recipes loaded'),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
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
                  if (!widget.compact) const SizedBox(height: 12),
                  if (!widget.compact)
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
                            selectedColor: Theme.of(
                              context,
                            ).colorScheme.primary,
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
                  SizedBox(height: widget.compact ? 8 : 16),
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
                  if (widget.compact &&
                      _items.isNotEmpty &&
                      _items.every((i) => !_matchesQuery(i)))
                    Text(
                      _ms
                          ? 'Tiada resipi sepadan.'
                          : 'No matching recipes in the loaded list.',
                    ),
                  for (final item in _items)
                    if (widget.compact)
                      if (_matchesQuery(item))
                        _compactRow(item)
                      else
                        const SizedBox.shrink()
                    else
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _displayTitle(item.title),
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
  final ValueChanged<bool> onChanged;
  final WorkspaceSavedRecipeRepository repository;
  final String recipeId;
  final WorkspaceInventoryRepository? inventoryRepository;
  final WorkspaceInventoryTransport? cookNow;
  final ValueNotifier<bool> access;
  final bool Function() parentCurrent;
  final bool compact;
  const _SavedRecipeDetailsPage({
    required this.repository,
    required this.recipeId,
    this.inventoryRepository,
    this.cookNow,
    required this.access,
    required this.parentCurrent,
    required this.onChanged,
    required this.compact,
  });
  @override
  State<_SavedRecipeDetailsPage> createState() => _SavedRecipeDetailsState();
}

class _SavedRecipeDetailsState extends _ReadState<_SavedRecipeDetailsPage> {
  bool _changing = false;
  Map<String, InventoryItem>? _currentInventory;
  final _inventoryView = ValueNotifier<Map<String, InventoryItem>?>(null);
  StreamSubscription<List<InventoryItem>>? _inventoryChanges;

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
    if (_changing || !ensureCurrent() || !repository.canMutate) return;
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
      widget.onChanged(!item.isArchived);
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
    unawaited(_inventoryChanges?.cancel());
    _inventoryView.dispose();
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
      _inventoryView.value = checkedInventory;
      if (widget.compact &&
          inventory != null &&
          identical(inventory.session, session?.workspace)) {
        unawaited(_inventoryChanges?.cancel());
        _inventoryChanges = inventory.watchItems().listen(
          (items) {
            if (accepts(requestRevision)) {
              _inventoryView.value = {for (final i in items) i.id: i};
            }
          },
          onError: (Object _) {
            if (accepts(requestRevision)) _inventoryView.value = null;
          },
        );
      }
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
    if (widget.compact && current && item != null && !_loading) {
      return WorkspaceRecipeDetails(
        recipe: item.recipe,
        inventory: _inventoryView,
        cookNow: item.isArchived ? null : widget.cookNow,
        access: widget.access,
        isCurrent: () => mounted && current,
        metadata: _error == null ? null : Text(_error!),
        bookmark: IconButton(
          tooltip: item.isArchived ? 'Restore recipe' : 'Remove saved recipe',
          icon: Icon(item.isArchived ? Icons.bookmark_outline : Icons.bookmark),
          onPressed: _changing || !repository.canMutate
              ? null
              : () async {
                  final language = Localizations.localeOf(context).languageCode;
                  final ms = language == 'ms';
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      scrollable: true,
                      title: Text(
                        item.isArchived
                            ? (ms ? 'Pulihkan resipi?' : 'Restore recipe?')
                            : (ms
                                  ? 'Alih keluar resipi tersimpan?'
                                  : 'Remove saved recipe?'),
                      ),
                      content: Text(
                        recipeTitleForDisplay(item.recipe.title, language),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: Text(ms ? 'Batal' : 'Cancel'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          style: item.isArchived
                              ? null
                              : FilledButton.styleFrom(
                                  backgroundColor: Theme.of(
                                    context,
                                  ).colorScheme.error,
                                  foregroundColor: Theme.of(
                                    context,
                                  ).colorScheme.onError,
                                ),
                          child: Text(ms ? 'Sahkan' : 'Confirm'),
                        ),
                      ],
                    ),
                  );
                  if (mounted &&
                      current &&
                      confirmed == true &&
                      identical(item, _item) &&
                      repository.canMutate) {
                    await _change(item);
                  }
                },
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Saved Recipe Details')),
      body: !current
          ? const _Message(_expired)
          : _loading
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox.square(
                      dimension: 28,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      Localizations.localeOf(context).languageCode == 'ms'
                          ? 'Memuatkan butiran resipi…'
                          : 'Loading recipe details…',
                      textAlign: TextAlign.center,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
            )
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
                    if (repository.canMutate)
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

/// Read-only generated recipe history for the current workspace.
class RecipeHistoryPage extends StatefulWidget {
  final WorkspaceSavedRecipeRepository repository;
  final WorkspaceInventoryRepository? inventoryRepository;

  const RecipeHistoryPage({
    super.key,
    required this.repository,
    this.inventoryRepository,
  });

  @override
  State<RecipeHistoryPage> createState() => _RecipeHistoryPageState();
}

class _RecipeHistoryPageState extends _ReadState<RecipeHistoryPage> {
  @override
  WorkspaceSavedRecipeRepository get repository => widget.repository;

  List<RecipeHistoryEntry> _entries = [];
  bool _loading = false;
  String? _error;
  RecipeHistoryEntry? _selected;
  Map<String, InventoryItem> _inventory = {};
  final Set<String> _savedHistoryIds = {};
  bool _saving = false;
  bool _saveOutcomeUnknown = false;
  String? _saveMessage;

  @override
  void clearData() {
    _inventory = {};
    _savedHistoryIds.clear();
    _saving = false;
    _saveOutcomeUnknown = false;
    _saveMessage = null;
    _entries = [];
    _selected = null;
    _loading = false;
    _error = null;
  }

  @override
  void initState() {
    super.initState();
    bind();
    _load();
  }

  @override
  void didUpdateWidget(covariant RecipeHistoryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.repository, repository)) {
      invalidate(notify: false);
      bind();
      _load();
    }
  }

  Future<void> _load() async {
    if (!ensureCurrent() || _loading || _saving) {
      return;
    }

    final requestRevision = ++revision;
    final source = repository;

    _loading = true;
    _error = null;
    _entries = [];
    _selected = null;
    refresh();

    try {
      final history = await source.history();

      if (!accepts(requestRevision) || !identical(source, repository)) {
        return;
      }

      final inventory = widget.inventoryRepository;
      Map<String, InventoryItem> names = {};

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
            names = {for (final item in items) item.id: item};
          }
        } catch (_) {
          // History remains readable when inventory cannot be loaded.
        }
      }

      if (!accepts(requestRevision) || !identical(source, repository)) {
        return;
      }

      _inventory = names;
      _entries = history.entries;
      _loading = false;
      refresh();
    } catch (error) {
      if (!mounted || requestRevision != revision) {
        return;
      }

      if (rejectAccess(error)) {
        return;
      }

      _loading = false;
      _error = 'Recipe history could not be loaded. Please try again.';
      refresh();
    }
  }

  void _open(RecipeHistoryEntry entry) {
    if (!ensureCurrent() || !_entries.contains(entry)) {
      return;
    }

    setState(() {
      _selected = entry;
      if (!_saveOutcomeUnknown) {
        _saveMessage = null;
      }
    });
  }

  void _backToHistory() {
    if (!ensureCurrent() || _saving) {
      return;
    }

    setState(() => _selected = null);
  }

  String _date(BuildContext context, DateTime date) {
    return MaterialLocalizations.of(context).formatShortDate(date.toLocal());
  }

  Future<void> _saveHistoryRecipe(RecipeHistoryEntry entry) async {
    if (_saving ||
        _saveOutcomeUnknown ||
        _savedHistoryIds.contains(entry.id) ||
        !ensureCurrent() ||
        !repository.canMutate ||
        !_entries.contains(entry)) {
      return;
    }

    final activeSession = session;
    if (activeSession == null || !activeSession.valid) {
      return;
    }

    final epoch = revision;
    final source = repository;

    setState(() {
      _saving = true;
      _saveMessage = null;
    });

    try {
      await source.save(
        SavedRecipeSaveIntent(
          expectedCafeId: activeSession.workspace.cafeId,
          expectedMembershipGeneration:
              activeSession.workspace.membershipGeneration,
          idempotencyKey: newSavedRecipeKey(),
          recipe: entry.recipe,
          attribution: SavedRecipeAttribution.parse({
            'kind': 'claimed-ai',
            'provider': entry.provider,
            'ticketId': null,
          }),
        ),
      );

      if (!accepts(epoch) || !identical(source, repository)) {
        return;
      }

      _savedHistoryIds.add(entry.id);
      _saveMessage = 'Recipe saved to Shared Saved Recipes.';
    } catch (error) {
      if (!accepts(epoch) || rejectAccess(error)) {
        return;
      }

      if (error is SavedRecipeException && error.outcomeUnknown) {
        _saveOutcomeUnknown = true;
        _saveMessage =
            'Save confirmation pending. Open Saved Recipes to check.';
      } else {
        _saveMessage = 'Recipe could not be saved. Please try again.';
      }
    } finally {
      if (mounted && epoch == revision && identical(source, repository)) {
        setState(() => _saving = false);
      }
    }
  }

  Widget _details(RecipeHistoryEntry entry) {
    final recipe = entry.recipe;
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _saving ? null : _backToHistory,
            icon: const Icon(Icons.arrow_back),
            label: const Text('Back to History'),
          ),
        ),
        Text(recipe.title, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text('Generated: ${_date(context, entry.generatedAt)}'),
        const SizedBox(height: 8),
        Text(
          entry.canPrepare
              ? 'Ingredients available at last check'
              : 'Some ingredients are unavailable',
        ),
        const SizedBox(height: 8),
        const Text('Availability is checked when history is loaded.'),
        const SizedBox(height: 16),
        if (repository.canMutate)
          FilledButton.icon(
            key: const ValueKey('history-save-recipe'),
            onPressed:
                _saving ||
                    _saveOutcomeUnknown ||
                    _savedHistoryIds.contains(entry.id)
                ? null
                : () => _saveHistoryRecipe(entry),
            icon: Icon(
              _savedHistoryIds.contains(entry.id)
                  ? Icons.check
                  : Icons.bookmark_add_outlined,
            ),
            label: Text(
              _saving
                  ? 'Saving...'
                  : _savedHistoryIds.contains(entry.id)
                  ? 'Saved'
                  : 'Save Recipe',
            ),
          ),
        if (_saveMessage != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(_saveMessage!),
          ),
        const SizedBox(height: 16),
        Text(recipe.whyRecommended),
        const SizedBox(height: 16),
        Text('Ingredients', style: theme.textTheme.titleLarge),
        for (final ingredient in recipe.ingredients)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              _inventory[ingredient.itemId]?.name ?? 'Ingredient unavailable',
            ),
            subtitle: Text('${ingredient.quantity} ${ingredient.unit}'),
            trailing: Icon(
              entry.missingIngredients.contains(ingredient.itemId)
                  ? Icons.warning_amber_rounded
                  : Icons.check_circle_outline,
              semanticLabel:
                  entry.missingIngredients.contains(ingredient.itemId)
                  ? 'Unavailable'
                  : 'Available at last check',
            ),
          ),
        const SizedBox(height: 16),
        Text('Preparation steps', style: theme.textTheme.titleLarge),
        for (var i = 0; i < recipe.steps.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('${i + 1}. ${recipe.steps[i]}'),
          ),
        const Divider(),
        const Text(
          'Viewing this recipe does not use AI quota or change stock.',
        ),
      ],
    );
  }

  Widget _content() {
    if (!current) {
      return const Center(
        child: Text('Workspace access changed. Reopen Recipe History.'),
      );
    }

    if (_loading) {
      return const Center(child: _Loading('Loading recipe history...'));
    }

    if (_error != null) {
      return Center(
        child: _Message(
          _error!,
          action: OutlinedButton(
            key: const ValueKey('history-retry'),
            onPressed: _load,
            child: const Text('Retry'),
          ),
        ),
      );
    }

    final selected = _selected;
    if (selected != null) {
      return _details(selected);
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Shared workspace recipe history'),
        const SizedBox(height: 8),
        const Text('Up to 50 recipes from the last 30 days.'),
        const SizedBox(height: 16),
        if (_entries.isEmpty)
          const _Message(
            'No recipe history yet. Generate a recipe to get started.',
          ),
        for (final entry in _entries)
          Card(
            child: ListTile(
              key: ValueKey('history-${entry.id}'),
              title: Text(entry.recipe.title),
              subtitle: Text(
                '${_date(context, entry.generatedAt)} - '
                '${entry.canPrepare ? 'Ingredients available' : 'Missing ingredients'}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(entry),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_selected == null ? 'Recipe History' : 'Recipe Details'),
        actions: [
          IconButton(
            key: const ValueKey('history-refresh'),
            tooltip: 'Refresh history',
            onPressed: current && !_loading && !_saving ? _load : null,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: _content(),
          ),
        ),
      ),
    );
  }
}
