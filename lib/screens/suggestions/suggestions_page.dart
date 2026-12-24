import '../../services/business_insights_service.dart';
import 'business_insights_page.dart';
import '../../core/theme/app_tokens.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../logic/suggestion_helper.dart';
import '../../logic/inventory_business_date.dart';
import '../../models/inventory_item.dart';
import '../../repositories/workspace_inventory_repository.dart';
import '../../repositories/workspace_saved_recipe_repository.dart' as saved;
import '../../services/workspace_session.dart';
import '../../services/workspace_inventory_https_transport.dart';
import '../../services/secure_ai_service.dart';
import 'widgets_suggestions/secure_ai_suggestions.dart';

import '../../widgets/suggestions/empty_card.dart';
import '../../widgets/suggestions/suggestion_sections.dart';

import 'restock_suggestion_service.dart';
import 'widgets_suggestions/recipe_suggestions_content.dart';
import 'saved_recipes_page.dart' as saved_ui;

class SuggestionsPage extends StatefulWidget {
  final BusinessInsightsService? businessInsightsService;
  final BusinessSalesCoordinator? businessSalesCoordinator;
  final WorkspaceSession? workspaceSession;
  final WorkspaceInventoryRepository? repository;
  final saved.WorkspaceSavedRecipeRepository? savedRecipesRepository;
  final SecureAiService? aiService;
  final WorkspaceInventoryTransport? cookNow;
  final bool _discover;

  const SuggestionsPage({
    this.businessInsightsService,
    this.businessSalesCoordinator,
    super.key,
    this.workspaceSession,
    this.repository,
    this.savedRecipesRepository,
    this.aiService,
  }) : _discover = false,
       cookNow = null;

  const SuggestionsPage.discover({
    this.businessInsightsService,
    this.businessSalesCoordinator,
    super.key,
    this.workspaceSession,
    this.repository,
    this.savedRecipesRepository,
    this.aiService,
    this.cookNow,
  }) : _discover = true;

  @override
  State<SuggestionsPage> createState() => _SuggestionsPageState();
}

class _SuggestionsPageState extends State<SuggestionsPage> {
  final SuggestionHelper _helper = SuggestionHelper();
  final RestockSuggestionService _restockService = RestockSuggestionService();
  WorkspaceInventoryRepository? _repository;
  Stream<List<InventoryItem>>? _itemsStream;
  StreamSubscription<void>? _savedRecipesSubscription;
  saved.WorkspaceSavedRecipeRepository? _savedRecipesRepository;
  saved.SavedRecipeSession? _savedRecipesSession;
  MaterialPageRoute<void>? _savedRecipesRoute;
  bool _openingSavedRecipes = false, _savedRecipesInvalidated = false;
  final _archivedRecipe = ValueNotifier<String?>(null);
  final _restoredRecipe = ValueNotifier<String?>(null);

  @override
  void initState() {
    super.initState();
    _configureInventory();
    _configureSavedRecipes();
  }

  bool get _verified =>
      widget.workspaceSession?.canReadCached == true &&
      identical(_repository?.session, widget.workspaceSession);

  void _configureInventory() {
    final session = widget.workspaceSession;
    _repository = widget.repository;
    if (_repository == null && session?.canReadCached == true) {
      _repository = WorkspaceInventoryRepository(session: session!);
    }
    _itemsStream = _verified ? _repository!.watchItems() : null;
  }

  bool get _savedRecipesAvailable {
    final workspace = widget.workspaceSession;
    final repository = _savedRecipesRepository;
    final session = _savedRecipesSession;
    if (_savedRecipesInvalidated ||
        workspace?.canReadCached != true ||
        repository == null ||
        session == null ||
        !identical(repository, widget.savedRecipesRepository) ||
        !session.validForCachedRead ||
        !identical(session.workspace, workspace)) {
      return false;
    }
    try {
      return session.matches(repository.currentSession());
    } catch (_) {
      return false;
    }
  }

  void _configureSavedRecipes() {
    unawaited(_savedRecipesSubscription?.cancel());
    _savedRecipesSubscription = null;
    _savedRecipesRepository = widget.savedRecipesRepository;
    _savedRecipesSession = null;
    _savedRecipesInvalidated = false;
    final repository = _savedRecipesRepository;
    try {
      _savedRecipesSession = repository?.currentSession();
    } catch (_) {
      _savedRecipesInvalidated = true;
    }
    if (!_savedRecipesAvailable || repository == null) {
      _savedRecipesInvalidated = true;
      return;
    }
    _savedRecipesSubscription = repository.sessionChanges.listen(
      (_) => _invalidateSavedRecipes(repository),
      onError: (Object _) => _invalidateSavedRecipes(repository),
      onDone: () => _invalidateSavedRecipes(repository),
    );
  }

  void _invalidateSavedRecipes(saved.WorkspaceSavedRecipeRepository source) {
    if (!identical(source, _savedRecipesRepository)) return;
    _savedRecipesInvalidated = true;
    _closeSavedRecipesRoute();
    if (mounted) setState(() {});
  }

  void _closeSavedRecipesRoute() {
    final route = _savedRecipesRoute;
    if (route == null || !route.isActive || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !route.isActive) return;
      final navigator = Navigator.of(context);
      navigator.popUntil((candidate) => candidate == route);
      if (route.isActive) navigator.pop();
    });
  }

  bool _savedRecipesCurrent(
    saved.WorkspaceSavedRecipeRepository repository,
    saved.SavedRecipeSession session,
  ) {
    if (!_savedRecipesAvailable ||
        !identical(repository, _savedRecipesRepository) ||
        !identical(session, _savedRecipesSession)) {
      return false;
    }
    try {
      return session.matches(repository.currentSession());
    } catch (_) {
      return false;
    }
  }

  Future<void> _openSavedRecipes() async {
    if (_openingSavedRecipes) return;
    final repository = _savedRecipesRepository;
    final session = _savedRecipesSession;
    if (repository == null ||
        session == null ||
        !_savedRecipesCurrent(repository, session)) {
      if (repository != null) _invalidateSavedRecipes(repository);
      return;
    }
    setState(() => _openingSavedRecipes = true);
    late final MaterialPageRoute<void> route;
    route = MaterialPageRoute<void>(
      builder: (_) => saved_ui.SavedRecipesPage(
        repository: repository,
        inventoryRepository: _repository,
        cookNow: widget.cookNow,
        compact: widget._discover,
        onArchived: (id) {
          if (_savedRecipesCurrent(repository, session)) {
            _archivedRecipe.value = id;
            _archivedRecipe.value = null;
          }
        },
        onRestored: (id) {
          if (_savedRecipesCurrent(repository, session)) {
            _restoredRecipe.value = id;
            _restoredRecipe.value = null;
          }
        },
      ),
    );
    _savedRecipesRoute = route;
    try {
      await Navigator.of(context).push<void>(route);
    } finally {
      if (identical(_savedRecipesRoute, route)) _savedRecipesRoute = null;
      _openingSavedRecipes = false;
      if (mounted) setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant SuggestionsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        !identical(oldWidget.repository, widget.repository)) {
      _configureInventory();
    }
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        !identical(
          oldWidget.savedRecipesRepository,
          widget.savedRecipesRepository,
        )) {
      _closeSavedRecipesRoute();
      _configureSavedRecipes();
    } else if (!_savedRecipesAvailable && _savedRecipesRepository != null) {
      _invalidateSavedRecipes(_savedRecipesRepository!);
    }
  }

  @override
  void dispose() {
    unawaited(_savedRecipesSubscription?.cancel());
    _archivedRecipe.dispose();
    _restoredRecipe.dispose();
    super.dispose();
  }

  void _retryInventory() {
    if (!_verified) return;
    setState(() => _itemsStream = _repository!.watchItems());
  }

  @override
  Widget build(BuildContext context) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final itemsStream = _itemsStream;
    final discoverWithResults =
        widget._discover &&
        widget.aiService != null &&
        !widget.aiService!.isDemo;
    final compactLibraryAction =
        MediaQuery.sizeOf(context).width <
        360 * (MediaQuery.textScalerOf(context).scale(14) / 14);
    final savedRecipesAction = TextButton(
      key: const ValueKey('discover-saved-recipes'),
      style: widget._discover
          ? TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: const Size.square(48),
              textStyle: Theme.of(context).textTheme.bodySmall,
            )
          : null,
      onPressed: _savedRecipesAvailable && !_openingSavedRecipes
          ? () => _openSavedRecipes()
          : null,
      child: widget._discover
          ? Tooltip(
              message: ms ? 'Resipi Disimpan' : 'Saved Recipes',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.bookmark_outline, size: 20),
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(child: Text(ms ? 'Disimpan' : 'Saved')),
                ],
              ),
            )
          : compactLibraryAction
          ? Tooltip(
              message: ms ? 'Resipi Disimpan' : 'Saved Recipes',
              excludeFromSemantics: true,
              child: Icon(
                Icons.bookmark_outline,
                semanticLabel: ms ? 'Resipi Disimpan' : 'Saved Recipes',
              ),
            )
          : const Text('Saved Recipes'),
    );
    final suggestionsHeading = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: _verified ? 0 : 16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  ms ? 'Cadangan AI' : 'AI Suggestions',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: savedRecipesAction,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!_verified || itemsStream == null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(widget._discover && ms ? 'Teroka' : 'Discover'),
          actions: [
            if (widget._discover &&
                _verified &&
                widget.workspaceSession?.isActive == true &&
                widget.businessInsightsService != null &&
                identical(
                  widget.businessInsightsService!.workspace,
                  widget.workspaceSession,
                ))
              IconButton(
                tooltip: Localizations.localeOf(context).languageCode == 'ms'
                    ? 'Analisis Perniagaan'
                    : 'Business Insights',
                icon: const Icon(Icons.insights_outlined),
                onPressed: () {
                  final service = widget.businessInsightsService!;
                  try {
                    service.requireCurrent();
                  } catch (_) {
                    return;
                  }

                  Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => BusinessInsightsPage(
                        service: service,
                        coordinator: widget.businessSalesCoordinator,
                        savedRecipes: _savedRecipesAvailable
                            ? _savedRecipesRepository
                            : null,
                        inventoryItems: _itemsStream,
                      ),
                    ),
                  );
                },
              ),
            if (!widget._discover) savedRecipesAction,
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (widget._discover) suggestionsHeading,
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      widget._discover
                          ? (ms
                                ? 'Teroka tidak tersedia kerana akses ruang kerja belum disahkan.'
                                : 'Discover is unavailable because workspace access was not verified.')
                          : 'AI Insights is unavailable because workspace access was not verified.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget._discover &&
                  Localizations.localeOf(context).languageCode == 'ms'
              ? 'Teroka'
              : 'Discover',
        ),
        actions: [
          if (widget._discover &&
              _verified &&
              widget.workspaceSession?.isActive == true &&
              widget.businessInsightsService != null &&
              identical(
                widget.businessInsightsService!.workspace,
                widget.workspaceSession,
              ))
            IconButton(
              tooltip: Localizations.localeOf(context).languageCode == 'ms'
                  ? 'Analisis Perniagaan'
                  : 'Business Insights',
              icon: const Icon(Icons.insights_outlined),
              onPressed: () {
                final service = widget.businessInsightsService!;
                try {
                  service.requireCurrent();
                } catch (_) {
                  return;
                }

                Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => BusinessInsightsPage(
                      service: service,
                      coordinator: widget.businessSalesCoordinator,
                      savedRecipes: _savedRecipesAvailable
                          ? _savedRecipesRepository
                          : null,
                      inventoryItems: _itemsStream,
                    ),
                  ),
                );
              },
            ),
          if (!widget._discover) savedRecipesAction,
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: StreamBuilder<List<InventoryItem>>(
                stream: itemsStream,
                builder: (context, snapshot) {
                  if (!_verified) {
                    return Center(
                      child: Text(
                        widget._discover && ms
                            ? 'Akses ruang kerja tidak tersedia.'
                            : 'Workspace access unavailable.',
                      ),
                    );
                  }
                  if (discoverWithResults) {
                    final waiting =
                        snapshot.connectionState == ConnectionState.waiting;
                    return Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
                          child: _buildDiscover(
                            snapshot.hasError || waiting ? null : snapshot.data,
                            inventoryLoading: waiting,
                            resultsHeading: suggestionsHeading,
                          ),
                        ),
                      ),
                    );
                  }
                  if (snapshot.hasError &&
                      snapshot.connectionState != ConnectionState.waiting) {
                    return Column(
                      children: [
                        if (widget._discover) suggestionsHeading,
                        Expanded(
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Inventory is unavailable. Check your connection and try again.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  OutlinedButton.icon(
                                    key: const ValueKey(
                                      'discover-inventory-retry',
                                    ),
                                    onPressed: _verified
                                        ? _retryInventory
                                        : null,
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  if (!snapshot.hasData ||
                      snapshot.connectionState == ConnectionState.waiting) {
                    return Column(
                      children: [
                        if (widget._discover) suggestionsHeading,
                        const Expanded(
                          child: Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  final items = snapshot.data!;
                  final nearExpiry = _helper.nearExpiryItems(items);

                  return Align(
                    alignment: widget._discover
                        ? Alignment.topCenter
                        : Alignment.center,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (widget._discover)
                              _buildDiscover(
                                items,
                                resultsHeading: suggestionsHeading,
                              )
                            else ...[
                              const SuggestionPageTitle(),
                              const SizedBox(height: 18),
                              if (widget.aiService != null)
                                SecureAiSuggestions(
                                  key: ObjectKey(widget.aiService),
                                  workspaceSession: widget.workspaceSession,
                                  service: widget.aiService!,
                                )
                              else
                                RecipeSuggestionsContent(
                                  workspaceSession: widget.workspaceSession,
                                ),
                            ],
                            if (!widget._discover) ...[
                              const SizedBox(height: AppSpacing.xl),
                              const SuggestionSectionTitle(
                                title: 'Inventory Insights',
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              const SuggestionSectionTitle(
                                title: 'Near Expiry Items',
                              ),
                              const SizedBox(height: 12),
                              NearExpirySection(
                                nearExpiry: nearExpiry,
                                daysLeftText: _helper.daysLeftText,
                              ),
                              _restockSection(items),
                              const SizedBox(height: 26),
                              if (items.isEmpty)
                                const EmptyCard(
                                  text:
                                      'Add inventory items first to get AI insights.',
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _restockSection(List<InventoryItem> inventory) {
    final suggestions = _restockService.generateSuggestions(inventory);
    if (suggestions.isEmpty) return const SizedBox.shrink();
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 26),
        SuggestionSectionTitle(
          title: ms ? 'Cadangan Tambah Stok' : 'Smart Restock Suggestions',
        ),
        const SizedBox(height: 12),
        for (final suggestion in suggestions)
          LocalRestockReminder(suggestion: suggestion),
      ],
    );
  }

  Widget _buildDiscover(
    List<InventoryItem>? inventory, {
    bool inventoryLoading = false,
    Widget? resultsHeading,
  }) {
    final items = inventory ?? const <InventoryItem>[];
    final now = DateTime.now();
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final stock = {for (final item in items) item.id: item};
    final ingredients = {
      for (final item in items)
        if (item.lifecycleState == InventoryLifecycleState.active &&
            item.quantity > 0 &&
            !InventoryBusinessDate.isExpired(item.expiryDate, now))
          item.id: item,
    };

    final service = widget.aiService;

    final restockSection = inventoryLoading
        ? Center(
            child: CircularProgressIndicator(
              semanticsLabel: ms
                  ? 'Inventori sedang dimuatkan'
                  : 'Loading inventory',
            ),
          )
        : inventory == null
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ms
                    ? 'Inventori tidak tersedia. Semak sambungan dan cuba lagi.'
                    : 'Inventory is unavailable. Check your connection and try again.',
              ),
              OutlinedButton.icon(
                key: const ValueKey('discover-inventory-retry'),
                onPressed: _retryInventory,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(ms ? 'Cuba lagi' : 'Retry'),
              ),
            ],
          )
        : ListenableBuilder(
            listenable: widget.workspaceSession!,
            builder: (context, _) {
              if (!_verified) return const SizedBox.shrink();
              final suggestions = _restockService.generateSuggestions(
                inventory,
              );
              final theme = Theme.of(context);
              final small = theme.textTheme.bodySmall?.copyWith(fontSize: 12);
              return ListTileTheme.merge(
                minVerticalPadding: 12,
                child: ExpansionTile(
                  key: ObjectKey(_itemsStream),
                  tilePadding: EdgeInsets.zero,
                  minTileHeight: 48,
                  collapsedShape: const Border(),
                  shape: const Border(),
                  expansionAnimationStyle:
                      MediaQuery.disableAnimationsOf(context)
                      ? AnimationStyle.noAnimation
                      : const AnimationStyle(
                          duration: Duration(milliseconds: 180),
                        ),
                  title: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              ms
                                  ? 'Cadangan Tambah Stok'
                                  : 'Restock Suggestions',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${suggestions.length}',
                              style: small?.copyWith(
                                color: theme.colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        ms
                            ? 'Bahan yang memerlukan perhatian anda.'
                            : 'Ingredients that need your attention.',
                        style: small,
                      ),
                    ],
                  ),
                  expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                  childrenPadding: const EdgeInsets.only(top: 12),
                  children: [
                    if (suggestions.isEmpty)
                      Text(
                        ms
                            ? 'Tiada cadangan tambah stok buat masa ini.'
                            : 'No restock suggestions right now.',
                        style: small,
                      ),
                    for (final suggestion in suggestions)
                      LocalRestockReminder(suggestion: suggestion),
                  ],
                ),
              );
            },
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (service != null && !service.isDemo)
          SecureAiSuggestions(
            canonical: true,
            cookNow: widget.cookNow,
            resultsHeading: resultsHeading,
            restockSection: restockSection,
            archivedRecipe: _archivedRecipe,
            restoredRecipe: _restoredRecipe,
            workspaceSession: widget.workspaceSession,
            service: service,
            ingredients: inventory == null ? null : stock,
            hasEligibleIngredients: ingredients.isNotEmpty,
            savedRecipes: _savedRecipesAvailable
                ? _savedRecipesRepository
                : null,
          )
        else ...[
          SuggestionSectionTitle(
            title: ms ? 'Apa yang boleh dimasak?' : 'What can you make?',
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            ms
                ? 'Cari resipi menggunakan bahan yang tersedia.'
                : 'Find recipes using your available ingredients.',
          ),
          const SizedBox(height: AppSpacing.sm),
          FilledButton(
            onPressed: null,
            child: Text(ms ? 'Jana Resipi' : 'Generate Recipes'),
          ),
          Text(
            ms
                ? 'Penjanaan resipi tidak tersedia.'
                : 'Recipe generation is currently unavailable.',
          ),
        ],

        if (service == null || service.isDemo) ...[
          const SizedBox(height: 20),
          restockSection,
          if (resultsHeading != null) ...[
            const SizedBox(height: 20),
            resultsHeading,
          ],
        ],
        if (!_savedRecipesAvailable) ...[
          const SizedBox(height: AppSpacing.lg),
          Text(
            ms
                ? 'Resipi Simpanan Bersama tidak tersedia buat masa ini.'
                : 'Shared Saved Recipes are currently unavailable.',
          ),
        ],
      ],
    );
  }
}
