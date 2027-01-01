import '../logic/inventory_quantity_codec.dart';
import '../models/saved_recipe.dart';
import 'android_pilot_policy.dart';
import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'workspace_session.dart';

enum SecureAiFailure {
  signInRequired,
  emailUnverified,
  accountDisabled,
  ticketExpired,
  replayed,
  invalidRequest,
  workspaceBusy,
  outcomeUnknown,
  inventoryLimit,
  unavailable,
  quota,
  timeout,
  invalidResponse,
  providerRejected,
  providerRateLimited,
  providerAttemptsExhausted,
  quotaTransition,
  validationRejected,
  workspaceChanged,
  busy,
  denied,
}

class SecureAiException implements Exception {
  final SecureAiFailure failure;
  const SecureAiException(this.failure);
  @override
  String toString() => 'AI suggestions are unavailable.';
}

/// Future callable adapter boundary. No callable name, Firebase implementation,
/// credentials or HTTP fallback is supplied in this mock-only phase.
abstract interface class SecureAiTransport {
  bool get available;
  bool get isDemo;
  Future<Object?> call(Map<String, Object> data);
}

typedef SecureAiDailyQuota = ({
  int dailyLimit,
  int remaining,
  DateTime? resetAt,
});

abstract interface class SecureAiQuotaReader {
  Future<SecureAiDailyQuota?> readDailyQuota(WorkspaceSession session);
}

typedef SmartMenuSuggestion = ({
  List<SecureAiIngredient> ingredients,
  List<({String name, num quantity, String unit})> missingIngredients,
});

abstract interface class SmartMenuTransport {
  bool get supportsSmartMenu;
  String? pendingMenuName(WorkspaceSession workspace);
  Future<SmartMenuSuggestion> matchMenu(
    WorkspaceSession workspace,
    String name, {
    String? locale,
  });
}

abstract interface class SecureAiResultRecovery {
  Future<SecureAiResult?> recoverPending(
    WorkspaceSession session,
    int maxRecipes, {
    String? locale,
  });
}

class UnavailableSecureAiTransport implements SecureAiTransport {
  const UnavailableSecureAiTransport();
  @override
  bool get available => false;
  @override
  bool get isDemo => false;
  @override
  Future<Object?> call(Map<String, Object> data) async =>
      throw const SecureAiException(SecureAiFailure.unavailable);
}

class MockSecureAiTransport implements SecureAiTransport {
  final Future<Object?> Function(Map<String, Object>) respond;
  const MockSecureAiTransport(this.respond);
  @override
  bool get available => true;
  @override
  bool get isDemo => true;
  @override
  Future<Object?> call(Map<String, Object> data) =>
      respond(Map.unmodifiable(data));
}

/// Typed failures for a future adapter; raw backend messages must not reach UI.
class SecureAiTransportException implements Exception {
  final String code;
  final String? reason;
  const SecureAiTransportException(this.code, {this.reason});
}

const secureAiMaxResponseBytes = 65536;

/// Measures JSON data (SDK .data), not the HTTP protocol wrapper. Normalize safe
/// integral numbers so SDK doubles representing integer fields encode consistently.
int secureAiJsonBytes(Object? data) {
  Object? normalize(Object? value) {
    if (value == null || value is bool) return value;
    if (value is String) {
      for (var i = 0; i < value.length; i++) {
        final unit = value.codeUnitAt(i);
        if (unit >= 0xd800 && unit <= 0xdbff) {
          if (++i >= value.length ||
              value.codeUnitAt(i) < 0xdc00 ||
              value.codeUnitAt(i) > 0xdfff) {
            throw const SecureAiException(SecureAiFailure.invalidResponse);
          }
        } else if (unit >= 0xdc00 && unit <= 0xdfff) {
          throw const SecureAiException(SecureAiFailure.invalidResponse);
        }
      }
      return value;
    }
    if (value is num && value.isFinite) {
      return value == value.truncateToDouble() &&
              value.abs() <= 9007199254740991
          ? value.toInt()
          : value;
    }
    if (value is List) return value.map(normalize).toList();
    if (value is Map && value.keys.every((key) => key is String)) {
      return value.map(
        (key, entry) => MapEntry(normalize(key) as String, normalize(entry)),
      );
    }
    throw const SecureAiException(SecureAiFailure.invalidResponse);
  }

  try {
    return utf8.encode(jsonEncode(normalize(data))).length;
  } on SecureAiException {
    rethrow;
  } catch (_) {
    throw const SecureAiException(SecureAiFailure.invalidResponse);
  }
}

void validateSecureAiResponseBytes(Object? data) {
  if (secureAiJsonBytes(data) > secureAiMaxResponseBytes) {
    throw const SecureAiException(SecureAiFailure.invalidResponse);
  }
}

class SecureAiRequest {
  final String expectedCafeId;
  final int expectedMembershipGeneration;
  final int maxRecipes;
  final String? locale;
  SecureAiRequest(WorkspaceSession session, this.maxRecipes, {this.locale})
    : expectedCafeId = session.cafeId,
      expectedMembershipGeneration = session.membershipGeneration;
  Map<String, Object> issueData() => {
    'operation': 'issue',
    'expectedCafeId': expectedCafeId,
    'expectedMembershipGeneration': expectedMembershipGeneration,
    'maxRecipes': maxRecipes,
    'locale': ?locale,
  };
  Map<String, Object> generateData(String ticketId) => {
    ...issueData(),
    'operation': 'generate',
    'ticketId': ticketId,
  };
}

Map<String, Object?> _map(Object? value, Set<String> fields) {
  if (value is! Map ||
      value.keys.any((key) => key is! String) ||
      value.length != fields.length ||
      !value.keys.every(fields.contains)) {
    throw const SecureAiException(SecureAiFailure.invalidResponse);
  }
  return Map<String, Object?>.from(value);
}

bool _integer(Object? value) =>
    value is num &&
    value.isFinite &&
    value >= 0 &&
    value <= 9007199254740991 &&
    value == value.truncateToDouble();
bool _id(Object? value) =>
    value is String &&
    value.isNotEmpty &&
    value.length <= 128 &&
    value.trim() == value &&
    value != '.' &&
    value != '..' &&
    !RegExp(r'[\\/\x00-\x1f]').hasMatch(value);
String _text(Object? value, int limit) {
  if (value is! String ||
      value.isEmpty ||
      value.length > limit ||
      value.trim() != value ||
      RegExp(
        r'[\x00-\x1f\x7f]|gsk_[A-Za-z0-9]{20,}|-----BEGIN .*PRIVATE KEY-----',
      ).hasMatch(value)) {
    throw const SecureAiException(SecureAiFailure.invalidResponse);
  }
  return value;
}

class SecureAiIngredient {
  final String itemId;
  final double quantity;
  final String unit;
  const SecureAiIngredient(this.itemId, this.quantity, this.unit);

  String get quantityLabel => quantity == quantity.truncateToDouble()
      ? quantity.toInt().toString()
      : quantity.toString();
}

class SecureAiRecipe {
  final String title;
  final List<SecureAiIngredient> ingredients;
  final List<String> steps;
  final String whyRecommended;
  final String? provider;
  final List<RecipeMissingIngredient> missingIngredients;
  final RecipeClassification? classification;
  const SecureAiRecipe(
    this.title,
    this.ingredients,
    this.steps,
    this.whyRecommended, {
    this.provider,
    this.missingIngredients = const [],
    this.classification,
  });

  Map<String, Object?> toRecipeJson() => {
    'title': title,
    'steps': steps,
    'whyRecommended': whyRecommended,
    'ingredients': [
      for (final item in ingredients)
        {'itemId': item.itemId, 'quantity': item.quantity, 'unit': item.unit},
    ],
    if (missingIngredients.isNotEmpty)
      'missingIngredients': [
        for (final item in missingIngredients) item.toJson(),
      ],
    if (classification != null) 'classification': classification!.toJson(),
  };
}

class SecureAiResult {
  final String ticketId;
  final List<SecureAiRecipe> recipes;
  final int eligibleCount;
  final int usedCount;
  final bool isDemo;
  final String provider;
  final int requested;
  const SecureAiResult(
    this.ticketId,
    this.recipes,
    this.eligibleCount,
    this.usedCount,
    this.isDemo, {
    required this.requested,
    this.provider = 'groq',
  });

  factory SecureAiResult.parse(
    Object? raw,
    String ticketId,
    int maxRecipes, {
    required bool isDemo,
  }) {
    final mixed = raw is Map && raw['provider'] == 'mixed';
    final data = _map(raw, {
      'schemaVersion',
      'provider',
      if (mixed) 'recipeProviders',
      'ticketId',
      'status',
      'recipes',
      'inventorySelection',
    });
    final selection = _map(data['inventorySelection'], {
      'eligibleCount',
      'usedCount',
    });
    if (data['schemaVersion'] != 2 ||
        !['groq', 'deepseek', 'gemini', 'mixed'].contains(data['provider']) ||
        data['ticketId'] != ticketId ||
        !['ok', 'no_suggestions'].contains(data['status']) ||
        data['recipes'] is! List ||
        !_integer(selection['eligibleCount']) ||
        !_integer(selection['usedCount']) ||
        (selection['eligibleCount'] as num) > 100 ||
        (selection['usedCount'] as num) > 20 ||
        (selection['usedCount'] as num) > (selection['eligibleCount'] as num)) {
      throw const SecureAiException(SecureAiFailure.invalidResponse);
    }
    final values = data['recipes'] as List;
    final sources = data['recipeProviders'];
    if (mixed &&
        (sources is! List ||
            sources.length != values.length ||
            sources.any((p) => p != 'groq' && p != 'gemini') ||
            (values.isNotEmpty && sources.toSet().length != 2))) {
      throw const SecureAiException(SecureAiFailure.invalidResponse);
    }
    if (values.length > maxRecipes ||
        (data['status'] == 'ok') != values.isNotEmpty) {
      throw const SecureAiException(SecureAiFailure.invalidResponse);
    }
    final recipes = values.indexed
        .map((entry) {
          final recipe = _map(entry.$2, {
            'title',
            'ingredients',
            'steps',
            'whyRecommended',
            if (entry.$2 is Map &&
                (entry.$2 as Map).containsKey('missingIngredients'))
              'missingIngredients',
            if (entry.$2 is Map &&
                (entry.$2 as Map).containsKey('classification'))
              'classification',
          });
          if (recipe['ingredients'] is! List || recipe['steps'] is! List) {
            throw const SecureAiException(SecureAiFailure.invalidResponse);
          }
          final ingredients = recipe['ingredients'] as List;
          final steps = recipe['steps'] as List;
          if (ingredients.isEmpty ||
              ingredients.length > 10 ||
              steps.isEmpty ||
              steps.length > 8) {
            throw const SecureAiException(SecureAiFailure.invalidResponse);
          }
          final ids = <String>{};
          final parsed = ingredients
              .map((rawIngredient) {
                final ingredient = _map(rawIngredient, {
                  'itemId',
                  'quantity',
                  'unit',
                });
                final quantity = ingredient['quantity'];
                final unit = ingredient['unit'];
                if (!_id(ingredient['itemId']) ||
                    !ids.add(ingredient['itemId'] as String) ||
                    quantity is! num ||
                    !quantity.isFinite ||
                    quantity <= 0 ||
                    quantity > 1000000 ||
                    unit is! String) {
                  throw const SecureAiException(
                    SecureAiFailure.invalidResponse,
                  );
                }
                try {
                  InventoryQuantityCodec.parse(quantity.toString(), unit);
                } on FormatException {
                  throw const SecureAiException(
                    SecureAiFailure.invalidResponse,
                  );
                }
                return SecureAiIngredient(
                  ingredient['itemId'] as String,
                  quantity.toDouble(),
                  unit,
                );
              })
              .toList(growable: false);
          final missing = recipe.containsKey('missingIngredients')
              ? RecipeMissingIngredient.parseList(recipe['missingIngredients'])
              : const <RecipeMissingIngredient>[];

          if (parsed.length + missing.length > 10) {
            throw const FormatException('Invalid recipe ingredient count');
          }

          return SecureAiRecipe(
            _text(recipe['title'], 100),
            List.unmodifiable(parsed),
            List.unmodifiable(steps.map((step) => _text(step, 300))),
            _text(recipe['whyRecommended'], 300),
            missingIngredients: missing,
            classification: recipe.containsKey('classification')
                ? RecipeClassification.parse(
                    recipe['classification'],
                    parsed.length + missing.length,
                  )
                : null,
            provider: mixed
                ? (sources as List)[entry.$1] as String
                : data['provider'] as String,
          );
        })
        .toList(growable: false);
    return SecureAiResult(
      ticketId,
      List.unmodifiable(recipes),
      (selection['eligibleCount'] as num).toInt(),
      (selection['usedCount'] as num).toInt(),
      isDemo,
      requested: maxRecipes,
      provider: data['provider'] as String,
    );
  }
}

class SecureAiService {
  final AndroidPilotPolicy pilotPolicy;
  final WorkspaceSession? Function() _currentSession;
  bool get _policyAllowed =>
      pilotPolicy.state == AndroidPilotState.normal ||
      pilotPolicy.permits(AndroidPilotCapability.liveAi);
  static WorkspaceSession? _noSession() => null;
  WorkspaceSession? Function() get currentSession =>
      _policyAllowed ? _currentSession : _noSession;
  final SecureAiTransport transport;
  final String? cacheProjectId;
  final WorkspaceSession? Function()? _currentCacheSession;
  final Duration timeout;
  bool _busy = false;
  bool get available => _policyAllowed && transport.available;
  bool get isDemo => _policyAllowed && transport.isDemo;

  bool canMatchMenu(WorkspaceSession workspace) {
    final adapter = transport;
    return available &&
        workspace.isActive &&
        identical(currentSession(), workspace) &&
        adapter is SmartMenuTransport &&
        (adapter as SmartMenuTransport).supportsSmartMenu;
  }

  String? pendingMenuName(WorkspaceSession workspace) {
    if (!canMatchMenu(workspace)) return null;
    return (transport as SmartMenuTransport).pendingMenuName(workspace);
  }

  Future<SmartMenuSuggestion> matchMenu(
    WorkspaceSession workspace,
    String name, {
    String? locale,
  }) async {
    if (!canMatchMenu(workspace)) {
      throw const SecureAiException(SecureAiFailure.denied);
    }
    if (_busy) throw const SecureAiException(SecureAiFailure.busy);
    final revision = workspace.authorityRevision;
    _busy = true;
    try {
      final result = await (transport as SmartMenuTransport).matchMenu(
        workspace,
        name,
        locale: locale,
      );
      _check(workspace, revision);
      return result;
    } finally {
      _busy = false;
    }
  }

  SecureAiService({
    required this.pilotPolicy,
    required WorkspaceSession? Function() currentSession,
    this.transport = const UnavailableSecureAiTransport(),
    this.cacheProjectId,
    WorkspaceSession? Function()? currentCacheSession,
    this.timeout = const Duration(seconds: 30),
  }) : _currentSession = currentSession,
       _currentCacheSession = currentCacheSession;

  bool canReadCached(WorkspaceSession session) =>
      _policyAllowed &&
      !isDemo &&
      session.canReadCached &&
      identical((_currentCacheSession ?? currentSession)(), session);

  String _cacheKey(WorkspaceSession session, String? locale) =>
      'discover-results.v4.${jsonEncode([cacheProjectId, session.uid, session.cafeId, session.ownerUid, session.role.name, session.membershipGeneration, session.businessType, locale])}';

  static bool isFreshPreview(int storedAt, {DateTime? now}) {
    final age = (now ?? DateTime.now()).millisecondsSinceEpoch - storedAt;
    return age >= 0 && age < const Duration(hours: 12).inMilliseconds;
  }

  Future<({SecureAiResult result, int requested})?> restoreCached(
    WorkspaceSession session, {
    String? locale,
  }) async {
    final cached = await restoreCachedPreview(session, locale: locale);
    if (cached == null || !canReadCached(session)) return null;
    return (result: cached.result, requested: cached.requested);
  }

  Future<({SecureAiResult result, int requested, int storedAt})?>
  restoreCachedPreview(WorkspaceSession session, {String? locale}) async {
    if (cacheProjectId == null || !canReadCached(session)) return null;
    final key = _cacheKey(session, locale);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!canReadCached(session)) return null;
      final encoded = prefs.getString(key);
      if (encoded == null || encoded.length > secureAiMaxResponseBytes + 2048) {
        return null;
      }
      final data = _map(jsonDecode(encoded), {
        'scope',
        'requested',
        'result',
        'storedAt',
      });
      final requested = data['requested'];
      final raw = data['result'];
      final storedAt = data['storedAt'];
      if (storedAt is! int ||
          !isFreshPreview(storedAt) ||
          data['scope'] != key ||
          requested is! int ||
          requested < 1 ||
          requested > 3 ||
          raw is! Map ||
          !SavedRecipeValidation.digest(raw['ticketId'])) {
        return null;
      }
      validateSecureAiResponseBytes(raw);
      return (
        result: SecureAiResult.parse(
          raw,
          raw['ticketId'] as String,
          requested,
          isDemo: false,
        ),
        requested: requested,
        storedAt: storedAt,
      );
    } on Exception {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<void> cacheSuccessfulResult(
    WorkspaceSession session,
    SecureAiResult result,
    int requested, {
    String? locale,
    int? storedAt,
  }) async {
    final timestamp = storedAt ?? DateTime.now().millisecondsSinceEpoch;
    if (!isFreshPreview(timestamp)) return;
    if (cacheProjectId == null || result.isDemo || !canReadCached(session)) {
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!session.isActive || !identical(currentSession(), session)) return;
      final key = _cacheKey(session, locale);
      final value = jsonEncode({
        'scope': key,
        'storedAt': timestamp,
        'requested': requested,
        'result': {
          'schemaVersion': 2,
          'ticketId': result.ticketId,
          'provider': result.provider,
          if (result.provider == 'mixed')
            'recipeProviders': [
              for (final recipe in result.recipes) recipe.provider,
            ],
          'status': result.recipes.isEmpty ? 'no_suggestions' : 'ok',
          'recipes': [
            for (final recipe in result.recipes) recipe.toRecipeJson(),
          ],
          'inventorySelection': {
            'eligibleCount': result.eligibleCount,
            'usedCount': result.usedCount,
          },
        },
      });
      await prefs.setString(key, value);
    } on Exception {
      // A storage failure leaves the accepted result available in this session.
    }
  }

  void _check(WorkspaceSession captured, int authorityRevision) {
    final current = currentSession();
    if (!captured.isActive ||
        captured.authorityRevision != authorityRevision ||
        !identical(current, captured) ||
        !current!.isActive) {
      throw const SecureAiException(SecureAiFailure.workspaceChanged);
    }
  }

  Future<SecureAiDailyQuota?> readDailyQuota(WorkspaceSession session) async {
    final reader = transport;
    if (!available ||
        reader is! SecureAiQuotaReader ||
        !session.isActive ||
        !identical(currentSession(), session)) {
      return null;
    }
    final authorityRevision = session.authorityRevision;
    try {
      final quota = await (reader as SecureAiQuotaReader)
          .readDailyQuota(session)
          .timeout(timeout);
      _check(session, authorityRevision);
      return quota;
    } on Exception {
      return null;
    }
  }

  Future<SecureAiResult> generate({int maxRecipes = 1, String? locale}) async {
    if (!_policyAllowed) throw const SecureAiPilotPolicyException();
    if (_busy) throw const SecureAiException(SecureAiFailure.busy);
    final session = currentSession();
    if (session == null ||
        !session.isActive ||
        !_id(session.cafeId) ||
        !_integer(session.membershipGeneration)) {
      throw const SecureAiException(SecureAiFailure.workspaceChanged);
    }
    if (maxRecipes < 1 ||
        maxRecipes > 3 ||
        (locale != null && locale != 'en' && locale != 'ms')) {
      throw const SecureAiException(SecureAiFailure.invalidResponse);
    }
    if (!available) throw const SecureAiException(SecureAiFailure.unavailable);
    final authorityRevision = session.authorityRevision;
    _busy = true;
    try {
      if (transport case final SecureAiResultRecovery recovery) {
        final recovered = await recovery
            .recoverPending(session, maxRecipes, locale: locale)
            .timeout(timeout);
        _check(session, authorityRevision);
        if (recovered != null) return recovered;
      }
      final request = SecureAiRequest(session, maxRecipes, locale: locale);
      final issued = _map(
        await transport.call(request.issueData()).timeout(timeout),
        {'schemaVersion', 'ticketId', 'expiresAt'},
      );
      _check(session, authorityRevision);
      final ticketId = issued['ticketId'];
      if (issued['schemaVersion'] != 2 ||
          ticketId is! String ||
          ticketId.length != 64 ||
          !RegExp(r'^[a-f0-9]{64}$').hasMatch(ticketId) ||
          !_integer(issued['expiresAt']) ||
          (issued['expiresAt'] as num) <= 0) {
        throw const SecureAiException(SecureAiFailure.invalidResponse);
      }
      final raw = await transport
          .call(request.generateData(ticketId))
          .timeout(timeout);
      _check(session, authorityRevision);
      validateSecureAiResponseBytes(raw);
      return SecureAiResult.parse(raw, ticketId, maxRecipes, isDemo: isDemo);
    } on SecureAiException {
      rethrow;
    } on TimeoutException {
      throw const SecureAiException(SecureAiFailure.timeout);
    } on SecureAiTransportException catch (error) {
      const reasons = {
        'sign-in-required': SecureAiFailure.signInRequired,
        'email-unverified': SecureAiFailure.emailUnverified,
        'account-disabled': SecureAiFailure.accountDisabled,
        'ticket-expired': SecureAiFailure.ticketExpired,
        'ticket-replayed': SecureAiFailure.replayed,
        'invalid-request': SecureAiFailure.invalidRequest,
        'workspace-busy': SecureAiFailure.workspaceBusy,
        'outcome-unknown': SecureAiFailure.outcomeUnknown,
        'inventory-capacity': SecureAiFailure.inventoryLimit,
        'invalid-response': SecureAiFailure.invalidResponse,
        'provider-rate-limited': SecureAiFailure.providerRateLimited,
        'provider-attempts-exhausted':
            SecureAiFailure.providerAttemptsExhausted,
        'quota-transition': SecureAiFailure.quotaTransition,
        'recipe-validation-rejected': SecureAiFailure.validationRejected,
      };
      if (reasons.containsKey(error.reason)) {
        throw SecureAiException(reasons[error.reason]!);
      }
      throw SecureAiException(switch (error.code) {
        'resource-exhausted' => SecureAiFailure.quota,
        'deadline-exceeded' => SecureAiFailure.timeout,
        'provider-timeout' => SecureAiFailure.timeout,
        'provider-rejected' => SecureAiFailure.providerRejected,
        'unauthenticated' => SecureAiFailure.signInRequired,
        'already-exists' => SecureAiFailure.replayed,
        'invalid-argument' => SecureAiFailure.invalidRequest,
        'data-loss' => SecureAiFailure.invalidResponse,
        'permission-denied' || 'aborted' => SecureAiFailure.denied,
        _ => SecureAiFailure.unavailable,
      });
    } catch (_) {
      throw const SecureAiException(SecureAiFailure.invalidResponse);
    } finally {
      _busy = false;
    }
  }
}

class SecureAiPilotPolicyException extends SecureAiException {
  const SecureAiPilotPolicyException() : super(SecureAiFailure.denied);
}
