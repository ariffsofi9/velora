// Historical recommendation presentation fixture. Production navigation does not use it.
import 'package:velora/services/business_insights_service.dart';
import 'package:velora/screens/suggestions/business_insights_page.dart';
import 'package:velora/core/theme/app_tokens.dart';

import 'package:flutter/material.dart';

import 'package:velora/logic/suggestion_helper.dart';
import 'package:velora/logic/inventory_business_date.dart';
import 'package:velora/models/inventory_item.dart';
import 'package:velora/repositories/workspace_inventory_repository.dart';
import 'package:velora/repositories/workspace_saved_recipe_repository.dart'
    as saved;
import 'package:velora/services/workspace_session.dart';
import 'package:velora/services/workspace_inventory_https_transport.dart';
import 'package:velora/services/secure_ai_service.dart';
import 'package:velora/screens/suggestions/widgets_suggestions/secure_ai_suggestions.dart';

import 'package:velora/widgets/suggestions/empty_card.dart';
import 'package:velora/widgets/suggestions/suggestion_sections.dart';

import 'package:velora/screens/suggestions/restock_suggestion_service.dart';
import 'package:velora/screens/suggestions/widgets_suggestions/recipe_suggestions_content.dart';

class SuggestionsPage extends StatefulWidget {
  final BusinessInsightsService? businessInsightsService;
  final BusinessSalesCoordinator? businessSalesCoordinator;
  final WorkspaceSession? workspaceSession;
  final WorkspaceInventoryRepository? repository;
  final saved.WorkspaceSavedRecipeRepository? savedRecipesRepository;
  final SecureAiService? aiService;
  final Future<void> Function(BuildContext, SecureAiRecipe, bool Function())?
  addToMenu;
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
    this.addToMenu,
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
    this.addToMenu,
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
  @override
  void initState() {
    super.initState();
    _configureInventory();
  }

  bool get _verified =>
      widget.workspaceSession?.canReadCached == true &&
      identical(_repository?.session, widget.workspaceSession);

  saved.WorkspaceSavedRecipeRepository? get _salesRecipeRepository {
    final repository = widget.savedRecipesRepository;
    if (!_verified || repository == null) return null;
    try {
      final session = repository.currentSession();
      if (session?.validForCachedRead == true &&
          identical(session?.workspace, widget.workspaceSession)) {
        return repository;
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  void _configureInventory() {
    final session = widget.workspaceSession;
    _repository = widget.repository;
    if (_repository == null && session?.canReadCached == true) {
      _repository = WorkspaceInventoryRepository(session: session!);
    }
    _itemsStream = _verified ? _repository!.watchItems() : null;
  }

  @override
  void didUpdateWidget(covariant SuggestionsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        !identical(oldWidget.repository, widget.repository)) {
      _configureInventory();
    }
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
                        savedRecipes: _salesRecipeRepository,
                        inventoryItems: _itemsStream,
                      ),
                    ),
                  );
                },
              ),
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
                      savedRecipes: _salesRecipeRepository,
                      inventoryItems: _itemsStream,
                    ),
                  ),
                );
              },
            ),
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
            workspaceSession: widget.workspaceSession,
            service: service,
            ingredients: inventory == null ? null : stock,
            hasEligibleIngredients: ingredients.isNotEmpty,
            addToMenu: widget.addToMenu,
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
      ],
    );
  }
}
