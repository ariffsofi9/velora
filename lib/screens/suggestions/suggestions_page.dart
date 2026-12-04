import '../../core/theme/app_tokens.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../logic/ai_cache_service.dart';
import '../../logic/ai_generate_service.dart';
import '../../logic/ai_inventory_checker.dart';
import '../../logic/ai_quota_service.dart';
import '../../logic/ai_recipe_save_service.dart';
import '../../logic/ai_reset_helper.dart';
import '../../logic/groq_service.dart';
import '../../logic/suggestion_helper.dart';
import '../../models/inventory_item.dart';
import '../../repositories/workspace_inventory_repository.dart';
import '../../repositories/workspace_saved_recipe_repository.dart' as saved;
import '../../services/workspace_session.dart';
import '../../services/secure_ai_service.dart';
import 'widgets_suggestions/secure_ai_suggestions.dart';

import '../../widgets/suggestions/empty_card.dart';
import '../../widgets/suggestions/suggestion_sections.dart';

import 'logic_suggestions/groq_recipe_formatter.dart';
import 'logic_suggestions/local_restock_formatter.dart';
import 'logic_suggestions/skipped_recipe_service.dart';
import 'restock_suggestion_service.dart';
import 'widgets_suggestions/recipe_suggestions_content.dart';
import 'saved_recipes_page.dart' as saved_ui;

part 'suggestions_foundation.dart';
part 'suggestions_generation.dart';

class SuggestionsPage extends StatefulWidget {
  final WorkspaceSession? workspaceSession;
  final WorkspaceInventoryRepository? repository;
  final saved.WorkspaceSavedRecipeRepository? savedRecipesRepository;
  final SecureAiService? aiService;
  final bool _discover;

  const SuggestionsPage({
    super.key,
    this.workspaceSession,
    this.repository,
    this.savedRecipesRepository,
    this.aiService,
  }) : _discover = false;

  const SuggestionsPage.discover({
    super.key,
    this.workspaceSession,
    this.repository,
    this.savedRecipesRepository,
    this.aiService,
  }) : _discover = true;

  @override
  State<SuggestionsPage> createState() => _SuggestionsPageState();
}

class _SuggestionsPageState extends _SuggestionsGeneration {
  WorkspaceInventoryRepository? _repository;
  Stream<List<InventoryItem>>? _itemsStream;
  StreamSubscription<void>? _savedRecipesSubscription;
  saved.WorkspaceSavedRecipeRepository? _savedRecipesRepository;
  saved.SavedRecipeSession? _savedRecipesSession;
  MaterialPageRoute<void>? _savedRecipesRoute;
  bool _openingSavedRecipes = false, _savedRecipesInvalidated = false;

  @override
  void initState() {
    _configureInventory();
    _configureSavedRecipes();
    super.initState();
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
    _openingSavedRecipes = true;
    late final MaterialPageRoute<void> route;
    route = MaterialPageRoute<void>(
      builder: (_) => saved_ui.SavedRecipesPage(
        repository: repository,
        inventoryRepository: _repository,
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
    super.dispose();
  }

  void _retryInventory() {
    if (!_verified) return;
    setState(() => _itemsStream = _repository!.watchItems());
  }

  @override
  Future<void> _loadQuota() async {}

  @override
  void _handleAiError(String result) {
    final retrySeconds = _extractSeconds(result);

    if (retrySeconds > 0) {
      _startCooldown(retrySeconds);
    }

    setState(() {
      _resultText = result;
      _resultSignature = '';
      _isCached = false;
      _isLoading = false;
      _aiStatus = _statusFromError(result);
    });
  }

  @override
  Future<void> _saveGeneratedRecipes(
    String result,
    List<InventoryItem> items,
  ) async {}

  void _startCooldown(int seconds) {
    _cooldownTimer?.cancel();

    setState(() => _cooldownSeconds = seconds);

    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_cooldownSeconds <= 1) {
        timer.cancel();

        if (mounted) {
          setState(() => _cooldownSeconds = 0);
        }

        return;
      }

      if (mounted) {
        setState(() => _cooldownSeconds--);
      }
    });
  }

  int _extractSeconds(String text) {
    final match = RegExp(r'(\d+)\sseconds').firstMatch(text);

    return int.tryParse(match?.group(1) ?? '') ?? 0;
  }

  @override
  bool _isErrorResult(String text) {
    final lower = text.toLowerCase();

    return lower.contains('failed') ||
        lower.contains('rate limit') ||
        lower.contains('quota') ||
        lower.contains('api key') ||
        lower.contains('try again') ||
        lower.contains('something went wrong') ||
        lower.contains('no ai suggestion');
  }

  String _statusFromError(String text) {
    final lower = text.toLowerCase();

    if (lower.contains('quota') || lower.contains('rate limit')) {
      return 'Quota limited';
    }
    if (lower.contains('api key')) return 'API key error';
    if (lower.contains('network')) return 'Network error';

    return 'Temporary error';
  }

  @override
  void _showSnack(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final itemsStream = _itemsStream;
    final compactLibraryAction =
        MediaQuery.sizeOf(context).width <
        360 * (MediaQuery.textScalerOf(context).scale(14) / 14);
    final savedRecipesAction = TextButton(
      key: const ValueKey('discover-saved-recipes'),
      onPressed: _savedRecipesAvailable && !_openingSavedRecipes
          ? _openSavedRecipes
          : null,
      child: compactLibraryAction
          ? const Tooltip(
              message: 'Saved Recipes',
              excludeFromSemantics: true,
              child: Icon(
                Icons.bookmark_outline,
                semanticLabel: 'Saved Recipes',
              ),
            )
          : const Text('Saved Recipes'),
    );
    if (!_verified || itemsStream == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Discover'),
          actions: [savedRecipesAction],
        ),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                widget._discover
                    ? 'Discover is unavailable because workspace access was not verified.'
                    : 'AI Insights is unavailable because workspace access was not verified.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Discover'),
        actions: [savedRecipesAction],
      ),
      body: SafeArea(
        child: StreamBuilder<List<InventoryItem>>(
          stream: itemsStream,
          builder: (context, snapshot) {
            if (!_verified) {
              return const Center(child: Text('Workspace access unavailable.'));
            }
            if (snapshot.hasError &&
                snapshot.connectionState != ConnectionState.waiting) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Inventory is unavailable. Check your connection and try again.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        key: const ValueKey('discover-inventory-retry'),
                        onPressed: _verified ? _retryInventory : null,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              );
            }

            if (!snapshot.hasData ||
                snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            }

            final items = snapshot.data!;
            final nearExpiry = _helper.nearExpiryItems(items);
            final restockSuggestions = _restockService.generateSuggestions(
              items,
            );

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    MediaQuery.sizeOf(context).width < 375 ? 16 : 18,
                    18,
                    MediaQuery.sizeOf(context).width < 375 ? 16 : 18,
                    110,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget._discover)
                        _buildDiscover(items)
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
                      const SizedBox(height: AppSpacing.xl),
                      const SuggestionSectionTitle(title: 'Inventory Insights'),
                      const SizedBox(height: AppSpacing.lg),
                      const SuggestionSectionTitle(title: 'Near Expiry Items'),
                      const SizedBox(height: 12),
                      NearExpirySection(
                        nearExpiry: nearExpiry,
                        daysLeftText: _helper.daysLeftText,
                      ),
                      if (restockSuggestions.isNotEmpty) ...[
                        const SizedBox(height: 26),
                        const SuggestionSectionTitle(
                          title: 'Smart Restock Suggestions',
                        ),
                        const SizedBox(height: 12),
                        ...restockSuggestions.map(
                          (suggestion) =>
                              LocalRestockReminder(suggestion: suggestion),
                        ),
                      ],
                      const SizedBox(height: 26),
                      if (items.isEmpty)
                        const EmptyCard(
                          text: 'Add inventory items first to get AI insights.',
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildDiscover(List<InventoryItem> items) {
    final malaysiaNow = DateTime.now().toUtc().add(const Duration(hours: 8));
    final today = DateTime.utc(
      malaysiaNow.year,
      malaysiaNow.month,
      malaysiaNow.day,
    );
    final ingredients = {
      for (final item in items)
        if (item.lifecycleState == InventoryLifecycleState.active &&
            item.quantity > 0 &&
            !item.expiryDate.toUtc().isBefore(today))
          item.id: item,
    };
    final service = widget.aiService;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SuggestionSectionTitle(title: 'Recipe discovery'),
        if (widget.workspaceSession?.workspaceCategory case final category?)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              '$category workspace',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Make more of what you have.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (service != null && !service.isDemo)
          SecureAiSuggestions(
            workspaceSession: widget.workspaceSession,
            service: service,
            ingredients: ingredients,
            savedRecipes: _savedRecipesAvailable
                ? _savedRecipesRepository
                : null,
          )
        else
          const Card(
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SuggestionSectionTitle(title: 'AI recipe suggestions'),
                  SizedBox(height: AppSpacing.sm),
                  Text('Recipe generation is currently unavailable.'),
                ],
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.lg),
        const SuggestionSectionTitle(title: 'Available ingredients'),
        const SizedBox(height: AppSpacing.sm),
        if (ingredients.isEmpty)
          const EmptyCard(text: 'No in-stock, unexpired ingredients.')
        else ...[
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final item in ingredients.values.take(5))
                Chip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.surfaceContainerHighest,
                  label: Text(
                    '${item.name} · ${item.quantity} ${item.unit}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
            ],
          ),
          if (ingredients.length > 5)
            Text('+${ingredients.length - 5} more in Inventory'),
        ],
        if (!_savedRecipesAvailable) ...[
          const SizedBox(height: AppSpacing.lg),
          const Text('Shared Saved Recipes are currently unavailable.'),
        ],
      ],
    );
  }
}
